#!/bin/bash
# Demo uses only isolated copies, stub orbctl/lsof/open, and synthetic logs.
set -uo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." || exit 1
python3 -B - "$PWD" <<'PY'
import concurrent.futures
import contextlib
import errno
import io
import hashlib
import importlib.util
import os
import pathlib
import pty
import re
import select
import shutil
import signal
import subprocess
import sys
import tempfile
import termios
import time

ROOT = pathlib.Path(sys.argv[1])
STUB = r"""
import os, pathlib, sys, time, signal, termios
p = pathlib.Path(os.environ["FIXTURE"])
a = sys.argv[1:]
mode = os.environ["CASE"]
tool = pathlib.Path(sys.argv[0]).name
with (p/"calls").open("a") as f:
    f.write(tool + " " + " ".join(a) + "\n")
if tool == "open":
    sys.exit(0)
if tool == "lsof":
    if (p/"running").exists():
        if mode == "int-lsof":
            (p/"lsof-wait").touch()
            time.sleep(8)
        if mode == "lan" or mode == "error":
            if mode == "error":
                print("lsof failed", file=sys.stderr)
                sys.exit(2)
            print("COMMAND PID USER FD TYPE DEVICE SIZE/OFF NODE NAME")
            print("orb 1 user 3u IPv4 0x0 0t0 TCP *:15034 (LISTEN)")
            sys.exit(0)
        print("COMMAND PID USER FD TYPE DEVICE SIZE/OFF NODE NAME")
        print("orb 1 user 3u IPv4 0x0 0t0 TCP 127.0.0.1:15034 (LISTEN)")
        sys.exit(0)
    sys.exit(1)
assert a[:5] == ["run", "-m", "b4-2-lab", "sudo", "-n"], a
def raw(fd, flags):
    state = termios.tcgetattr(fd)
    state[1] &= ~termios.OPOST
    state[3] &= ~flags
    termios.tcsetattr(fd, termios.TCSANOW, state)
# The real orbctl puts the terminal in raw mode if any standard stream is a tty,
# and does not fully restore it when it is terminated.
for fd in (0, 1, 2):
    if os.isatty(fd):
        (p/"tty-raw").touch()
        raw(fd, termios.ICANON | termios.ECHO | termios.ISIG)
a = a[5:]
if a[0] == "awk":
    print("0" if a[-1] == "/proc/vmstat" else
          ("yes_kill_unconfirmed" if mode in ("left", "unconfirmed") else "yes_already_gone" if mode == "gone" else "yes_killed" if (p/"term").exists() else "no"))
elif a[0] == "pgrep":
    if mode == "left":
        print("77 /opt/agent-app/agent-leak-app")
        sys.exit(0)
    sys.exit(1)
elif a[0] == "ss":
    sys.exit(0)
elif a[0] == "python3":
    code = sys.stdin.read()
    if a[3] == "live" and mode == "viewer":
        print("fixture viewer error", file=sys.stderr)
        sys.exit(1)
    if a[3] == "live" and mode in ("raw", "int"):
        # Something else damaged the terminal: demo.sh must put it back.
        raw(os.open("/dev/tty", os.O_RDWR), termios.ICANON | termios.ECHO)
        (p/"damaged").touch()
    args = a[3:]
    args[3] = str(p/"exp")
    sys.argv = ["viewer"] + args
    code = code.replace('"/var/log/agent-app/agent_app.log"', repr(str(p/"agent.log")))
    exec(compile(code, "viewer", "exec"), {"__name__":"__main__"})
elif a[0] == "/opt/agent-app/bin/run-agent.sh":
    if mode.startswith("refuse"):
        rc = int(mode[6:])
        print(f"[run-agent] fixture wrapper refused ({rc})", file=sys.stderr)
        if rc == 66:
            print("app sha256 " + "a"*64 + " is not a published value", file=sys.stderr)
        sys.exit(rc)
    name = a[a.index("--name")+1]
    limit = a[a.index("--max-runtime")+1]
    exp = p/"exp"
    (exp/"worker").mkdir(parents=True, exist_ok=True)
    logfile = p/"agent.log"
    old = "2026-12-04 00:00:00,000 [CRITICAL] OLD RUN\n"
    log = "2026-12-04 12:00:00,000 [INFO] >>> Scenario Selected: [Synthetic]  spaces\n"
    logfile.write_text(old+log)
    (exp/"app-logdir-before.txt").write_text("agent_app.log %s 2026-12-04T12:00:00\n" % (len(old.encode()) + 10000 if mode == "offset" else len(old.encode())))
    (exp/"worker/proc.csv").write_text("ts,epoch_ms,elapsed_s,pid,state,proc_cpu_pct,sys_cpu_pct,rss_kib,threads\n2026-12-04T12:00:00.000+0900,1796353200000,0,77,S,,,1024,3\n2026-12-04T12:00:03.000+0900,1796353203000,3,77,S,4,1,2048,3\n")
    (exp/"worker/threads.csv").write_text("ts,epoch_ms,pid,tid,comm,state,cpu_pct,wchan\n2026-12-04T12:00:03.000+0900,1796353203000,77,78,worker,S,0,futex_wait\n")
    meta = "start_ts=2026-12-04T12:00:00.000+0900\nworker_pid=77\nmax_runtime_s="+limit+"\n"
    meta += "".join("env_"+a[i+1]+"\n" for i in range(len(a)) if a[i]=="--set")
    (exp/"run.txt").write_text(meta)
    def finish(stop, worker):
        (p/"running").unlink(missing_ok=True)
        with (exp/"run.txt").open("a") as f:
            f.write("duration_ms=3000\nstop_reason="+stop+"\nwrapper_sent=TERM\nsignal=TERM\nexit_status=143\nworker_left_running="+worker+"\nobservation=complete\napp_logs_copied=1\n")
    def term(sig, frame):
        (p/"term").write_text(str(sig))
        finish("operator_TERM", "yes_killed")
        sys.exit(143)
    signal.signal(signal.SIGTERM, term)
    (p/"running").touch()
    path = "/invalid/experiment" if mode == "bad-path" else "/var/lib/agent-lab/experiments/20261204T120000-"+name
    print("[run-agent] started pid=76 as agent-runner -> "+path, flush=True)
    time.sleep(2.6)
    finish("none" if mode=="unexpected" else "max_runtime", "yes_kill_unconfirmed" if mode in ("left", "unconfirmed") else "yes_already_gone" if mode=="gone" else "no")
    sys.exit(143)
else:
    raise AssertionError(a)
"""


CLEAR = b"\x1b[2J\x1b[H"


def snapshot(root):
    return {str(p.relative_to(root)): hashlib.sha256(p.read_bytes()).digest()
            for p in root.rglob("*") if p.is_file()}


def fixture(path, case):
    repo = path / "repo"
    (repo / "scripts").mkdir(parents=True)
    for name in ("demo.sh", "demo_view.py"):
        shutil.copy2(ROOT / "scripts" / name, repo / "scripts" / name)
    shutil.copytree(ROOT / "docs/evidence/m1.2-m1.4", repo / "docs/evidence/m1.2-m1.4")
    prep = repo/"scripts/prepare-demo.sh"
    prep.write_text('#!/bin/bash\necho prepare >> "$FIXTURE/calls"\n' +
                    ('echo "[FAIL] fixture"; echo "       해결: fixture"; exit 1\n' if case == "prepare" else
                     'n=$(grep -c "^prepare$" "$FIXTURE/calls"); if { [ "$CASE" = preflight ] && [ "$n" -gt 1 ]; } || { [ "$CASE" = fallback ] && [ "$n" -gt 2 ]; }; then echo "[FAIL] 재점검"; echo "       해결: fixture"; exit 1; fi\nexit 0\n'))
    stubs = path / "stubs"
    stubs.mkdir()
    for tool in ("orbctl", "lsof", "open"):
        target = stubs/tool
        target.write_text("#!" + sys.executable + "\n" + STUB)
        target.chmod(0o755)
    env = dict(os.environ, FIXTURE=str(path), CASE=case, TERM="xterm-256color", NO_COLOR="1",
               PATH=str(stubs)+os.pathsep+os.environ["PATH"])
    if case in ("non-tty", "prepare", "record", "record-flow", "screens", "record-screens"):
        del env["NO_COLOR"]
    if case == "dumb":
        env["TERM"] = "dumb"
    return repo, env


class Terminal:
    def __init__(self, repo, env):
        self.master, slave = pty.openpty()
        # Obtain a controlling terminal in the new session before exec.
        # Do this in the child interpreter, rather than preexec_fn in a threaded test.
        # A background test runner inherits an ignored SIGINT, which Bash cannot trap.
        command = ("import fcntl, os, signal, termios; "
                   "signal.signal(signal.SIGINT, signal.SIG_DFL); "
                   "fcntl.ioctl(0, termios.TIOCSCTTY, 0); "
                   "os.tcsetpgrp(0, os.getpgrp()); "
                   "os.execv('/bin/bash', ['/bin/bash', 'scripts/demo.sh'])")
        self.proc = subprocess.Popen([sys.executable, "-c", command], cwd=repo, env=env,
                                     stdin=slave, stdout=slave, stderr=slave, start_new_session=True)
        os.close(slave)
        os.set_blocking(self.master, False)
        self.output = b""
        self.pos = 0
        self.eof = False

    def drain(self, timeout=0.2):
        if self.eof:
            time.sleep(timeout)
            return False
        if not select.select([self.master], [], [], timeout)[0]:
            return False
        try:
            data = os.read(self.master, 65536)
        except BlockingIOError:
            return False
        except OSError as error:
            if error.errno != errno.EIO:
                raise
            data = b""
        self.output += data
        self.eof = not data
        return bool(data)

    def expect(self, value):
        needle = value.encode()
        deadline = time.monotonic() + 15
        while needle not in self.output[self.pos:]:
            if time.monotonic() > deadline or self.eof:
                raise AssertionError("missing "+value+"\n"+self.output.decode(errors="replace")[-4000:])
            self.drain()
        self.pos = self.output.index(needle, self.pos) + len(needle)

    def wait(self, timeout=12):
        # macOS may block the final slave close until its output is consumed.
        deadline = time.monotonic() + timeout
        while self.proc.poll() is None:
            if time.monotonic() > deadline:
                raise AssertionError("PTY exit timed out\n"+self.output.decode(errors="replace")[-4000:])
            self.drain()
        while self.drain(0):
            pass
        return self.proc.returncode

    def send(self, text):
        os.write(self.master, (text+"\n").encode())

    def check_modes(self):
        state = termios.tcgetattr(self.master)
        assert state[1] & termios.OPOST and state[1] & termios.ONLCR, "output processing is off"
        for flag in ("ICANON", "ECHO", "ISIG"):
            assert state[3] & getattr(termios, flag), flag + " is off"

    def interrupt(self):
        os.write(self.master, b"\x03")

    def answer(self, prompt, value=""):
        self.expect(prompt)
        self.send(value)

    def start(self, menu="1"):
        self.answer("모드를 선택하세요:", "1")
        self.answer("번호를 선택하세요:", menu)
        self.answer("Enter로 계속하세요:")
        self.answer("[화면 2/10] Enter로 실행을 시작하세요:")

    def after(self):
        for _ in range(2):
            self.answer("Enter로 계속하세요:")
        self.answer("[화면 6/10] Enter로 실행을 시작하세요:")

    def back(self):
        self.answer("Enter를 누르면 메뉴로 돌아갑니다:")

    def close(self):
        try:
            if self.proc.poll() is None:
                self.proc.send_signal(signal.SIGTERM)
            self.wait()
        finally:
            os.close(self.master)

    def __enter__(self):
        return self

    def __exit__(self, error_type, error, traceback):
        try:
            self.close()
        except Exception as cleanup_error:
            if error_type is None:
                raise
            print("PTY cleanup:", repr(cleanup_error), file=sys.stderr)


def check_screens(case, data):
    """Split at each clear: what is left between two clears is what one screen shows."""
    before, *screens = data.decode(errors="replace").split(CLEAR.decode())
    assert not before.strip(), "text before the first clear"
    screens = [re.sub(r"\x1b\[[0-9;]*m", "", screen) for screen in screens]
    assert "시작 점검" in screens[0] and "B4-2 시스템 장애 분석" in screens[1]
    for screen in screens:
        # One step per screen, and a wait for the user before it disappears.
        assert len(re.findall(r"(?m)^화면 \d+ / \d+ · ", screen)) <= 1, screen
        assert re.search(r"(계속하세요|돌아갑니다|메뉴로|선택하세요|시작하세요)[^\n]*\s*$", screen), screen
    if case not in ("screens", "record-screens"):
        return
    demo = [s for s in screens if re.search(r"(?m)^화면 \d+ / ", s)]
    watching = "③ Agent 실행 · ④ 로그 관찰 · ⑤ Linux 관제"
    one = lambda label: ([f"② 실행 조건 — {label}"] + [f"{watching} — {label}", f"⑥ 결과 요약 — {label}"])
    actual = case == "screens"
    steps = (["① 실험 목적"] + one("Before (변경 전)") + ["⑦ 조치"] + one("After (변경 후)") +
             ["⑧ Before & After 비교", "⑨ 관련 미션 스토리"])
    assert len(demo) == len(steps), len(demo)
    subject, mode = ("메모리 누수", "실제 시연") if actual else ("CPU 과점유", "기록 학습")
    for number, (screen, step) in enumerate(zip(demo, steps), 1):
        top = screen.splitlines()
        assert top[0].startswith(f"[{subject}] {step}"), top[:3]
        assert top[1] == f"화면 {number} / {len(steps)} · {mode}", top[:3]
        assert screen.count("기존 실측 기록(2026-12-04)") == (0 if actual else 1), screen
        # The live log, the summary and the comparison never share a screen.
        assert ("[앱 로그]" in screen) == ("[Linux 관제]" in screen) == ("④" in step), screen
        assert ("Worker 잔류" in screen) == ("⑥" in step), screen
        assert ("생존(초)" in screen) == ("⑧" in step), screen


def check_case(case):
    with tempfile.TemporaryDirectory(prefix="b42-demo-test-") as directory:
        path = pathlib.Path(directory)
        repo, env = fixture(path, case)
        initial = snapshot(repo)
        if case in ("non-tty", "prepare", "record", "record-flow"):
            inputs = {"non-tty":"1\n1\n\n\ny\n5\n", "prepare":"4\n\n\n5\n",
                      "record":"2\n4\n\n\n5\n", "record-flow":"2\n2\n" + "\n"*10 + "5\n"}[case]
            result = subprocess.run(["/bin/bash", "scripts/demo.sh"], cwd=repo, env=env,
                                    input=inputs, text=True, capture_output=True, timeout=12)
            output = result.stdout
            assert result.returncode == 0, result.stderr
            assert "\x1b" not in output + result.stderr, "control characters in piped output"
            assert "번호를 선택하세요" in output
            if case == "prepare":
                assert "[FAIL] fixture" in output and "해결: fixture" in output
            if case in ("prepare", "record", "record-flow"):
                assert "기존 실측 기록(2026-12-04)" in output
                assert "orbctl" not in (path/"calls").read_text()
            if case == "record-flow":
                screens = re.split(r"Enter로 계속하세요: |번호를 선택하세요: ",
                                   output.split("모드를 선택하세요: ", 1)[1])
                for screen in screens:
                    if screen.strip():
                        assert screen.count("기존 실측 기록(2026-12-04)") == 1, screen
                assert output.count("⑧ Before & After") == 1
                assert "② 실행 조건 — Before (변경 전)" in output
                assert "② 실행 조건 — After (변경 후)" in output
                assert "Current Load 최대" in output and "50.61%" in output and "30.00%" in output
        else:
            with Terminal(repo, env) as tty:
                waiting = case in ("menu-term", "menu-hup", "menu-int", "pause-int", "approve-int")
                if waiting:
                    tty.answer("모드를 선택하세요:", "1")
                    if case in ("pause-int", "approve-int"):
                        tty.answer("번호를 선택하세요:", "1")
                        if case == "approve-int":
                            tty.answer("Enter로 계속하세요:")
                            tty.expect("Enter로 실행을 시작하세요:")
                        else:
                            tty.expect("Enter로 계속하세요:")
                    else:
                        tty.expect("번호를 선택하세요:")
                    if case == "menu-term":
                        tty.proc.send_signal(signal.SIGTERM)
                    elif case == "menu-hup":
                        tty.proc.send_signal(signal.SIGHUP)
                    else:
                        tty.interrupt()
                    assert tty.wait(timeout=6) == 0
                elif case == "preflight":
                    tty.answer("모드를 선택하세요:", "1")
                    tty.answer("번호를 선택하세요:", "1")
                    tty.answer("Enter로 계속하세요:")
                    tty.answer("Enter로 실행을 시작하세요:")
                    tty.expect("[FAIL] 재점검")
                    tty.back()
                elif case in ("record-screens", "dumb"):
                    tty.answer("모드를 선택하세요:", "2")
                    tty.answer("번호를 선택하세요:", "x")
                    tty.expect("메뉴 번호를 다시 선택하세요.")
                    tty.answer("번호를 선택하세요:", "2")
                    for number in range(1, 10):
                        tty.answer(f"[화면 {number}/10] Enter로 계속하세요:")
                    tty.answer("[화면 10/10] o: 첫 화면 열기")
                elif case == "deny":
                    # Extra Enters before the run prompt do not start the app; Ctrl-C there declines.
                    tty.answer("모드를 선택하세요:", "1")
                    tty.answer("번호를 선택하세요:", "1")
                    tty.answer("Enter로 계속하세요:", "\n\n")
                    tty.expect("Enter로 실행을 시작하세요:")
                    time.sleep(1)
                    tty.drain()
                    assert tty.output.endswith("시작하세요: ".encode()), "typeahead started the app"
                    tty.interrupt()
                    assert tty.wait() == 0
                    waiting = True
                elif case == "typeahead":
                    tty.start()
                    tty.expect("Scenario Selected")
                    tty.send("\n\n\n")
                    tty.expect("정리 확인")
                    tty.expect("[화면 3/10] Enter로 계속하세요:")
                    time.sleep(1)
                    tty.drain()
                    assert "⑥ 결과 요약" not in tty.output.decode(errors="replace"), "typeahead skipped a screen"
                    tty.send("")
                    tty.expect("⑥ 결과 요약")
                    tty.expect("[화면 4/10] Enter로 계속하세요:")
                    tty.interrupt()
                    assert tty.wait() == 0
                    waiting = True
                else:
                    menu = {"cpu":"2", "lock":"3"}.get(case, "1")
                    tty.start(menu)
                    if case in ("int", "hup", "int-lsof"):
                        tty.expect("④ 로그 관찰")
                        deadline = time.monotonic()+5
                        marker = path / {"int-lsof": "lsof-wait", "int": "damaged"}.get(case, "running")
                        while not marker.exists() and time.monotonic()<deadline:
                            time.sleep(0.03)
                        assert marker.exists()
                        if case == "hup":
                            tty.proc.send_signal(signal.SIGHUP)
                        else:
                            tty.interrupt()
                        tty.expect("중단된 실행")
                    elif case in ("lan", "error", "viewer", "offset"):
                        tty.expect("중단된 실행")
                    elif case.startswith("refuse"):
                        tty.expect("실행 기록 경로 확인 실패")
                        tty.expect("fixture wrapper refused (" + case[6:] + ")")
                        tty.expect("정리 확인")
                    elif case in ("left", "unconfirmed", "bad-path"):
                        tty.expect("다음 실제 실행 차단")
                        tty.back()
                        tty.answer("번호를 선택하세요:", "m")
                        tty.expect("기록 학습 모드만 사용할 수 있습니다.")
                    else:
                        tty.answer("[화면 3/10] Enter로 계속하세요:")
                        tty.expect("⑥ 결과 요약")
                        if case == "unexpected":
                            tty.expect("예상한 결과와 다릅니다")
                        tty.after()
                        if case == "fallback":
                            tty.expect("[FAIL] 재점검")
                            tty.back()
                            tty.answer("번호를 선택하세요:", "4")
                        else:
                            tty.answer("[화면 7/10] Enter로 계속하세요:")
                            tty.expect("⑥ 결과 요약")
                            tty.answer("Enter로 계속하세요:")
                        tty.expect("⑧ Before & After")
                        tty.expect("이번 실측")
                        if case == "fallback":
                            tty.expect("기존 기록")
                        tty.answer("Enter로 계속하세요:")
                        tty.answer("o: 첫 화면 열기", "o")
                if case in ("lan","error","viewer","offset","int","hup","int-lsof"):
                    tty.expect("정리 확인")
                if case in ("lan","error","viewer","offset","int","int-lsof") or case.startswith("refuse"):
                    tty.back()
                if case != "hup" and not waiting:
                    tty.expect("번호를 선택하세요:")
                    tty.check_modes()
                    tty.send("5")
                assert tty.wait() == 0
                # A bare LF leaves the cursor in the middle of the line (staircase output).
                text = tty.output
                if case in ("raw", "int"):
                    assert (path/"damaged").exists()
                    text = re.sub("④.*?정리 확인".encode(), b"", text, flags=re.S)
                assert not re.search(rb"(?<!\r)\n", text), "bare LF on the terminal"
                if case == "dumb":
                    assert CLEAR not in tty.output
                elif not waiting and case != "hup":
                    check_screens(case, tty.output)
                if "NO_COLOR" in env:
                    assert b"\x1b" not in tty.output.replace(CLEAR, b""), "NO_COLOR is set"
                output = tty.output.decode(errors="replace")
        if case in ("lock", "record"):
            base = "https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen="
            expected = (
                [(9, "스레드와 공유 자원", "9"),
                 (10, "교착상태의 발생 원리", "10"),
                 (11, "교착상태의 관찰과 진단", "11"),
                 (12, "교착상태의 조치와 예방", "12&v=2")]
                if case == "lock" else [(13, "세 가지 장애 종합 정리", "13")]
            )
            story = output.split("⑨ 관련 미션 스토리", 1)[1]
            story = story.split("o: 첫 화면 열기" if case == "lock" else "Enter로 계속하세요:", 1)[0]
            actual = [line for line in story.splitlines()
                      if re.match(r"^\d+\. |^https://", line)]
            expected_lines = [line for number, title, address in expected
                              for line in (f"{number}. {title}", base + address)]
            assert actual == expected_lines, (actual, expected_lines)
        assert not (path/"tty-raw").exists(), "orbctl was given a terminal"
        if case == "viewer":
            assert "fixture viewer error" in output, output
        calls = (path/"calls").read_text()
        runs = [line for line in calls.splitlines() if "/opt/agent-app/bin/run-agent.sh" in line]
        if case in ("non-tty","prepare","record","record-flow","deny","preflight","menu-term","menu-hup","menu-int","pause-int","approve-int","record-screens","dumb"):
            assert not runs, runs
        if case in ("lan","error","viewer","offset","int","hup","int-lsof"):
            assert (path/"term").read_text() == str(int(signal.SIGTERM))
            assert "⑥ 결과 요약" not in output, output
            assert "정리 확인" in output, output
            if case == "int-lsof":
                assert "Mac lsof 확인 실패" not in output, output
        if case.startswith("refuse"):
            assert len(runs) == 1 and "다음 실제 실행 차단" not in output, output
            assert "/run.txt" not in calls and "pgrep -af" in calls and "ss -H -ltn" in calls
            if case == "refuse66":
                assert "app sha256 [해시 생략] is not a published value" in output
                assert "a"*64 not in output
        if case in ("mem","cpu","lock","fallback","unexpected","gone"):
            kind = case if case in ("cpu","lock") else "mem"
            expected = {"mem":[(128,80,"false",60),(256,80,"false",60)],
                        "cpu":[(512,100,"false",60),(512,30,"false",60)],
                        "lock":[(512,30,"true",40),(512,30,"false",40)]}[kind]
            assert len(runs) == (1 if case=="fallback" else 2), runs
            for run, phase, (mem,cpu,multi,limit) in zip(runs, ("before","after"), expected):
                assert run == ("orbctl run -m b4-2-lab sudo -n /opt/agent-app/bin/run-agent.sh "
                               f"--approved-app-run --name demo-{kind}-{phase} --interval 1 --max-runtime {limit} "
                               f"--set MEMORY_LIMIT={mem} --set CPU_MAX_OCCUPY={cpu} --set MULTI_THREAD_ENABLE={multi} "
                               "-- /opt/agent-app/agent-leak-app"), run
            assert "OLD RUN" not in output and "12:00:00 >>> Scenario Selected: [Synthetic]  spaces" in output
            assert "open https://" in calls
        if case in ("left", "unconfirmed", "bad-path"):
            assert not (path/"term").exists() and len(runs)==1
            assert "확인 후 demo.sh를 다시 시작하세요." in output
        assert snapshot(repo) == initial, "repository changed"
        return case


def evidence():
    spec = importlib.util.spec_from_file_location("view", ROOT/"scripts/demo_view.py")
    view = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(view)
    root = ROOT/"docs/evidence/m1.2-m1.4"
    expected = [(17467,44521,146368,4.01),(32709,42496,274464,5.01),
                (24046,45476,18540,4.01),(150023,45832,530856,10.02),
                (90026,48536,18560,0),(150023,45832,530856,10.02)]
    for (kind,phase), (duration,pid,rss,cpu) in zip(
            [(k,p) for k in view.SOURCES for p in ("before","after")],expected):
        data = view.recorded(root,kind,phase)
        result = view.summary(*data,kind,phase)
        assert round(result["duration"]*1000)==duration and int(result["worker"])==pid, result
        assert result["rss"]*1024==rss and result["cpu"]==cpu, result
        assert result["oom"]==["0","0"] and result["expected"], result
    assert not view.cycle(["[Worker-Thread-1] WAITING for [A]"])
    assert view.complete("one\ntwo") == ["one"]
    assert view.safe("hello\x1bworld") == "hello?world"

    def render(kind, phase):
        data = view.recorded(root,kind,phase)
        result = view.summary(*data,kind,phase)
        with contextlib.redirect_stdout(io.StringIO()) as stream:
            view.display(*data[:4],kind,phase,False)
            view.show(result)
        return stream.getvalue(), result

    cpu_before, before = render("cpu", "before")
    cpu_after, after = render("cpu", "after")
    lock_before, _ = render("lock", "before")
    lock_after, _ = render("lock", "after")
    assert before["app_load"] == 50.61 and after["app_load"] == 30.00
    assert "프로세스 CPU –(첫 표본)" in cpu_before and "미확인%" not in cpu_before
    assert cpu_before.index(" 0초째") < cpu_before.index("[앱 로그]    12:")
    assert cpu_before.index("[앱 로그]    12:") < cpu_before.index(" 9초째") < cpu_before.index("CRITICAL")
    assert "[MemoryWorker]" not in cpu_after and "[CpuWorker]" not in lock_after
    assert "… 중간 " in cpu_after and "원문은 상세 기록" in cpu_after
    assert lock_before.count("작업 TID별 대기 지점") == 1
    assert lock_before.index("작업 TID별 대기 지점") > lock_before.index("89초째")
    assert "48601: futex_wait 81회, do_select 2회" in lock_before
    with contextlib.redirect_stdout(io.StringIO()) as stream:
        view.notes(dict(before, cpu=20.0))
    assert "OS CPU 최대 20.00% 관측" in stream.getvalue()
    assert "급상승은 관측되지 않음" not in stream.getvalue()

    # Screen form: shorter lines, same time and content; the source stays readable without color.
    line = "2026-12-04 12:10:52,876 [CRITICAL] [CpuWorker] CPU Threshold Violated! (50.61000000000001%)."
    assert view.short(line) == "12:10:52 [CRITICAL] [CpuWorker] CPU Threshold Violated! (50.61000000000001%)."
    assert view.short("2026-12-04 12:10:30,951 [INFO] [CpuWorker] Current Load: 5.00%") == "12:10:30 [CpuWorker] Current Load: 5.00%"
    assert view.short("2026-12-04 12:10:30,951 [WARNING] x [INFO] y") == "12:10:30 [WARNING] x [INFO] y"
    assert view.short("no timestamp [INFO]") == "no timestamp [INFO]"
    screens = {}
    for color in (False, True):
        data = view.recorded(root,"cpu","before")
        with contextlib.redirect_stdout(io.StringIO()) as stream:
            view.display(*data[:4],"cpu","before",color)
        screens[color] = stream.getvalue()
    assert "\033" not in screens[False]
    assert re.sub(r"\033\[[0-9;]*m", "", screens[True]) == screens[False]
    for row in screens[True].splitlines():
        code = re.match(r"\033\[([0-9;]+)m", row)
        want = ("1;31" if "CRITICAL" in row else "94" if "[Linux 관제]" in row else
                "32" if "[실행 종료]" in row else None)
        assert (code and code[1]) == want and (not code or row.endswith("\033[0m")), row
    assert "Worker 잔류" in cpu_before and "Worker 소멸" not in cpu_before and "(no)" not in cpu_before
    with contextlib.redirect_stdout(io.StringIO()) as stream:
        view.show(dict(before, cleanup="yes_kill_unconfirmed"))
    assert re.search(r"Worker 잔류 +\| yes_kill_unconfirmed", stream.getvalue())

    data = view.recorded(root,"cpu","after")
    logs = list(data[1])
    critical = logs[len(logs)//2][:23] + " [CRITICAL] fixture middle"
    logs.insert(len(logs)//2, critical)
    with contextlib.redirect_stdout(io.StringIO()) as stream:
        view.display(data[0], logs, data[2], data[3], "cpu", "after", False)
    assert view.short(critical) in stream.getvalue() and "… 중간 " in stream.getvalue()


cases = ["raw","mem","cpu","lock","deny","non-tty","prepare","preflight","record","record-flow","lan","error",
         "int","hup","int-lsof","viewer","offset","left","unconfirmed","gone","fallback","unexpected",
         "menu-term","menu-hup","menu-int","pause-int","approve-int","refuse65","refuse66","refuse70","bad-path",
         "screens","record-screens","dumb","typeahead"]
passed=0
with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
    futures={pool.submit(check_case,case):case for case in cases}
    for future in concurrent.futures.as_completed(futures):
        try:
            print("PASS",future.result(),flush=True)
            passed+=1
        except Exception as error:
            print("FAIL",futures[future],repr(error),flush=True)
try:
    evidence()
    print("PASS record parser / six runs / chronological display / compact logs / CPU load / thread counts",flush=True)
    passed+=1
except Exception as error:
    print("FAIL evidence",error,flush=True)
print(f"{passed} passed, {len(cases)+1-passed} failed")
sys.exit(passed!=len(cases)+1)
PY
