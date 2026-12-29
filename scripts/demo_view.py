#!/usr/bin/env python3
"""B4-2 demo: read existing Watch/Wrapper records and render observations."""
import csv
import datetime as dt
import json
import re
import sys
import time
import unicodedata
from pathlib import Path

RECORD = "기존 실측 기록(2026-12-04) · 지금 앱을 실행하지 않음"
SOURCES = {
    "mem": ("oom-memoryguard.txt", "m12-oom-limit128", "oom-memoryguard.txt", "m12-oom-limit256"),
    "cpu": ("cpu-threshold.txt", "m13-cpu-occ100", "cpu-threshold.txt", "m13-cpu-occ30"),
    "lock": ("deadlock.txt", "m14-deadlock-mt-true", "cpu-threshold.txt", "m13-cpu-occ30"),
}
NAMES = {"mem": "메모리 누수", "cpu": "CPU 과점유", "lock": "교착상태(데드락)"}
CLEAN = {"no": "없음", "yes_killed": "없음 (정리 절차가 종료시킴)",
         "yes_already_gone": "없음 (정리 시점에 이미 종료됨)"}
BLUE, GREEN, RED, BOLD = "94", "32", "1;31", "1"
LOG = "[앱 로그]    "  # Same width as WATCH: Hangul takes two columns.
WATCH = "[Linux 관제] "


def complete(data):
    return data.split("\n")[:-1]


def read(path, optional=False):
    try:
        return path.read_text(encoding="utf-8", errors="replace")
    except FileNotFoundError:
        if optional:
            return ""
        raise


def meta(lines):
    return dict(line.split("=", 1) for line in lines if "=" in line)


def rows(lines):
    if not lines:
        return []
    return [row for row in csv.DictReader(lines) if None not in row and None not in row.values()]


def recorded(root, kind, phase):
    filename, name = SOURCES[kind][0:2] if phase == "before" else SOURCES[kind][2:4]
    path = root / filename
    sections = re.split(r"(?m)^=+ run ", read(path))
    block = next(s for s in sections if s and s.splitlines()[0].endswith("-" + name))
    parts = re.split(r"(?m)^--- ", block)
    info = meta(parts[1].splitlines()[1:])
    logs = parts[2].splitlines()[1:]
    header, *samples = parts[4].splitlines()
    proc = rows([header.split(": ", 1)[1]] + samples)
    threads = []
    for line in parts[5].splitlines()[1:]:
        count, values = line.split(maxsplit=1)
        tid, state, wchan = values.split(",")
        threads.append(dict(tid=tid, state=state, wchan=wchan, count=int(count)))
    checks = re.split(r"(?m)^=== ", read(root / "wrapper-and-kernel-checks.txt"))
    check = next(s for s in checks if s and s.splitlines()[0] == name)
    oom = re.search(r"oom_kill_before=(\d+) oom_kill_after=(\d+)", check)
    return info, logs, proc, threads, (oom[1], oom[2]), str(path), True


def live_data(exp):
    info = meta(complete(read(exp / "run.txt", optional=True)))
    offset = 0
    for line in complete(read(exp / "app-logdir-before.txt")):
        if line.startswith("agent_app.log "):
            offset = int(line.split()[1])
            break
    log = Path("/var/log/agent-app/agent_app.log")
    try:
        with log.open("rb") as stream:
            if stream.seek(0, 2) < offset:
                raise ValueError("앱 로그가 실행 전 오프셋보다 작아졌습니다")
            stream.seek(offset)
            logs = complete(stream.read().decode("utf-8", errors="replace"))
    except FileNotFoundError:
        if offset:
            raise ValueError("실행 전 앱 로그가 사라졌습니다")
        logs = []
    proc = rows(complete(read(exp / "worker/proc.csv", optional=True)))
    threads = rows(complete(read(exp / "worker/threads.csv", optional=True)))
    return info, logs, proc, threads


def safe(line):
    return "".join(c if c.isprintable() else "?" for c in line)


def filtered(line, kind, phase):
    keywords = {
        "mem": ("Current Heap", "MemoryGuard"),
        "cpu": ("CpuWorker",),
        "lock": ("LOCK ACQUIRED", "Need resource", "WAITING", "BLOCKED"),
    }[kind]
    if phase == "after":
        keywords += ("All tasks completed",)
        if kind != "cpu":
            keywords += ("MemoryWorker",)
        if kind != "lock":
            keywords += ("CpuWorker",)
    return any(key in line for key in ("Scenario Selected", "CRITICAL") + keywords)


def paint(text, code, color):
    print(f"\033[{code}m{text}\033[0m" if color else text, flush=True)


def short(line):
    """Screen form of an app log line: the date, milliseconds and [INFO] are dropped."""
    line = re.sub(r"^\d{4}-\d\d-\d\d (\d\d:\d\d:\d\d),\d{3}(?= )", r"\1", line)
    return re.sub(r"^(\d\d:\d\d:\d\d) \[INFO\]", r"\1", line)


def log_line(line, color):
    text = LOG + safe(short(line))
    if "CRITICAL" in line:
        paint(text, RED, color)
    elif any(key in line for key in ("LOCK ACQUIRED", "BLOCKED", "All tasks completed")):
        paint(text, BOLD, color)
    else:
        print(text, flush=True)


def intro(info, kind, color):
    print(f"실행 날짜 {info.get('start_ts', '미확인')[:10]} · 앱 로그의 날짜·밀리초·[INFO]는 줄여 표시합니다(원문은 상세 기록).", flush=True)
    if kind == "cpu":
        paint(WATCH + "프로세스 CPU는 코어 하나를 100%로 계산합니다.", BLUE, color)


def ending(info, color):
    seconds = num(float(info["duration_ms"]) / 1000, 1) if info.get("duration_ms") else "미확인"
    paint(f"[실행 종료] {seconds}초 · 신호 {info.get('signal', '없음')}", GREEN, color)


def sample_time(row, info):
    if row.get("epoch_ms"):
        return int(row["epoch_ms"]) / 1000
    date = info["start_ts"][:10]
    return dt.datetime.strptime(date + "T" + row["time"] + info["start_ts"][-5:], "%Y-%m-%dT%H:%M:%S.%f%z").timestamp()


def log_time(line, info):
    try:
        return dt.datetime.strptime(line[:23] + info["start_ts"][-5:], "%Y-%m-%d %H:%M:%S,%f%z").timestamp()
    except (ValueError, KeyError):
        return None


def silence(row, logs, info):
    at = sample_time(row, info)
    prior = [t for line in logs if (t := log_time(line, info)) is not None and t <= at]
    return at - max(prior) if prior else None


def num(value, digits=2):
    return f"{float(value):.{digits}f}" if value not in ("", None) else "미확인"


def cpu_text(value, first=False):
    if value in ("", None):
        return "–(첫 표본)" if first else "미확인"
    return num(value) + "%"


def thread_text(row, threads, info):
    tids = {t["tid"]: t for t in threads if t["tid"] != info.get("worker_pid") and
            t.get("epoch_ms") == row.get("epoch_ms")}
    return " ".join(f'{t["tid"]}:{t["state"]}/{t["wchan"] or "미확인"}' for t in tids.values()) or "미확인"


def record_threads(threads, info, color):
    # The evidence excerpt has counts, without timestamps for individual TIDs.
    counts = {}
    for thread in threads:
        if thread["tid"] == info.get("worker_pid"):
            continue
        waits = counts.setdefault(thread["tid"], {})
        point = thread["wchan"] or "미확인"
        waits[point] = waits.get(point, 0) + thread.get("count", 1)
    paint(WATCH + "작업 TID별 대기 지점 (전체 기록의 표본 수)", BLUE, color)
    for tid, waits in counts.items():
        detail = ", ".join(f"{point} {count}회" for point, count in
                           sorted(waits.items(), key=lambda item: -item[1]))
        paint(WATCH + safe(f"{tid}: {detail}"), BLUE, color)
    if not counts:
        paint(WATCH + "작업 TID 미확인", BLUE, color)


def sample_line(row, first, logs, info, kind, color):
    zone = dt.datetime.strptime(info["start_ts"][-5:], "%z").tzinfo
    clock = dt.datetime.fromtimestamp(sample_time(row, info), zone).strftime("%H:%M:%S")
    rss = float(row["rss_kib"]) / 1024
    cpu = cpu_text(row.get("proc_cpu_pct"), row is first)
    if kind == "mem":
        delta = rss - float(first["rss_kib"]) / 1024
        detail = f"RSS {rss:.1f} MiB (처음 대비 {delta:+.1f})"
    elif kind == "cpu":
        detail = f"프로세스 CPU {cpu} · 서버 전체 {cpu_text(row.get('sys_cpu_pct'), row is first)}"
    else:
        gap = silence(row, logs, info)
        detail = f"PID {info.get('worker_pid', '미확인')} 생존 · 로그 정지 {num(gap, 1)}초 · CPU {cpu} · RSS {rss:.1f} MiB"
    paint(WATCH + safe(f"{clock} {num(row['elapsed_s'], 0)}초째 · {detail}"), BLUE, color)


def display(info, logs, proc, threads, kind, phase, color):
    selected = [i for i, line in enumerate(logs) if filtered(line, kind, phase)]
    kept = set(selected)
    if len(selected) > 24:
        kept = set(selected[:12] + selected[-8:]) | {i for i in selected if "CRITICAL" in logs[i]}
    omitted = [i for i in selected if i not in kept]
    events = []
    for i in selected:
        if i in kept:
            events.append((log_time(logs[i], info), "log", logs[i]))
        elif i == omitted[0]:
            events.append((log_time(logs[i], info), "omission", len(omitted)))
    if proc:
        stride = max(3, (len(proc) + 10) // 11)
        indices = sorted(set(range(0, len(proc), stride)) | {len(proc) - 1})
        events.extend((sample_time(proc[i], info), "sample", proc[i]) for i in indices)

    intro(info, kind, color)
    for _, event, data in sorted(events, key=lambda item: item[0] if item[0] is not None else float("inf")):
        if event == "log":
            log_line(data, color)
        elif event == "sample":
            sample_line(data, proc[0], logs, info, kind, color)
        else:
            print(f"{LOG}… 중간 {data}줄 생략 (원문은 상세 기록)")
    if kind == "lock":
        record_threads(threads, info, color)
    print(f"{LOG}화면에 표시하지 않은 줄: 모두 {len(logs) - len(kept)}줄")
    ending(info, color)


def live(exp, kind, phase, color, limit):
    count = 0
    last = -3.0
    states = None
    started = False
    deadline = time.monotonic() + limit + 30
    while time.monotonic() < deadline:
        info, logs, proc, threads = live_data(exp)
        if len(logs) < count:
            raise ValueError("앱 로그가 줄어들었습니다")
        if not started and "start_ts" in info:
            intro(info, kind, color)
            started = True
        for line in logs[count:]:
            if filtered(line, kind, phase):
                log_line(line, color)
        count = len(logs)
        done = "observation" in info and ("app_logs_copied" in info or "app_logs_error" in info)
        if proc and (float(proc[-1]["elapsed_s"]) >= last + 3 or
                     (done and float(proc[-1]["elapsed_s"]) > last)):
            sample_line(proc[-1], proc[0], logs, info, kind, color)
            # The per-thread states repeat for the whole run: print them only when they change.
            if kind == "lock" and thread_text(proc[-1], threads, info) not in (states, "미확인"):
                states = thread_text(proc[-1], threads, info)
                paint(WATCH + "작업 TID별 상태/대기 지점: " + safe(states), BLUE, color)
            last = float(proc[-1]["elapsed_s"])
        if done:
            if kind == "lock":
                record_threads(threads, info, color)
            print(f"{LOG}화면에 표시하지 않은 줄: 모두 {sum(not filtered(line, kind, phase) for line in logs)}줄", flush=True)
            ending(info, color)
            return
        time.sleep(0.5)
    raise ValueError("뷰어 종료 기록 대기 시간 초과")


def peak(proc, key):
    values = [float(row[key]) for row in proc if row.get(key) not in ("", None)]
    return max(values) if values else None


def cycle(logs):
    held, waiting = {}, {}
    last_wait = -1
    for i, line in enumerate(logs):
        match = re.search(r"\[Worker-Thread-([^\]]+)\] (LOCK ACQUIRED:|WAITING for) \[([^\]]+)\]", line)
        if match:
            who, action, resource = match.groups()
            if action == "LOCK ACQUIRED:":
                held[resource] = who
            else:
                waiting[who] = resource
                last_wait = i
    for start in waiting:
        seen, who = set(), start
        while who in waiting and who not in seen:
            seen.add(who)
            who = held.get(waiting[who])
        if who == start and len(seen) > 1 and last_wait == len(logs) - 1:
            return True
    return False


def summary(info, logs, proc, threads, oom, source, record, kind, phase):
    stop = info.get("stop_reason")
    worker = info.get("worker_pid")
    duration = float(info["duration_ms"]) / 1000 if "duration_ms" in info else None
    max_cpu = peak(proc, "proc_cpu_pct")
    loads = [float(match[1]) for line in logs
             if (match := re.search(r"\bCurrent Load:\s*(\d+(?:\.\d+)?)%", line))]
    rss = peak(proc, "rss_kib")
    gap = silence(proc[-1], logs, info) if proc else None
    deadlock = bool(cycle(logs) and gap is not None and gap >= 3 and worker and proc
                    and proc[-1].get("state") not in ("Z", "X", "x"))
    owner = "예상한 결과와 다릅니다"
    if stop == "max_runtime":
        owner = "시간 제한으로 Wrapper가 종료(앱 스스로 끝난 것이 아님)"
    elif (stop or "").startswith("operator_"):
        owner = "중단"
    elif info.get("wrapper_sent") == "none":
        if (worker and oom[0] == oom[1] and oom[0].isdigit() and
                any("[MemoryGuard]" in line and re.search(r"Self-terminating process " + re.escape(worker) + r"\b", line) for line in logs)):
            owner = "앱의 MemoryGuard에 의한 자체 종료로 판단(추론)"
        elif any("CPU Threshold Violated" in line for line in logs):
            owner = "앱 내부 CPU 보호 기능의 자체 종료로 추론"
    expected = (owner.startswith("앱의 MemoryGuard") if kind == "mem" else
                owner.startswith("앱 내부 CPU 보호") if kind == "cpu" and phase == "before" else
                stop == "max_runtime" and deadlock if kind == "lock" and phase == "before" else
                stop == "max_runtime" and not deadlock and any("All tasks completed" in line for line in logs))
    return dict(source=source, record=record, kind=kind, phase=phase, duration=duration,
                limit=info.get("max_runtime_s"), worker=worker, rss=rss / 1024 if rss is not None else None,
                cpu=max_cpu, sys_cpu=peak(proc, "sys_cpu_pct"), app_load=max(loads, default=None), signal=info.get("signal", "없음" if info.get("exit_kind") == "exit" else None),
                exit_status=info.get("exit_status"), stop=stop, wrapper=info.get("wrapper_sent"),
                cleanup=info.get("worker_left_running"), oom=list(oom), owner=owner, expected=expected,
                deadlock=deadlock, gap=gap, threads=peak(proc, "threads"),
                watchdog=any("Watchdog" in line for line in logs),
                first_rss=float(proc[0]["rss_kib"]) / 1024 if proc else None,
                conditions=[info.get("env_" + key) for key in ("MEMORY_LIMIT", "CPU_MAX_OCCUPY", "MULTI_THREAD_ENABLE")])


def norm(value):
    return str(value) if value is not None else "미확인"


def survival(s):
    if s["stop"] == "max_runtime":
        return f'{norm(s["limit"])}초 제한까지 생존, 이후는 미확인'
    return f'{num(s["duration"], 1)}초'


def table(headers, values):
    def width(value):
        return sum(2 if unicodedata.east_asian_width(c) in "WF" else 1 for c in value)
    all_rows = [headers] + values
    widths = [max(width(row[i]) for row in all_rows) for i in range(len(headers))]
    for row in all_rows:
        print(" | ".join(value + " " * (size - width(value)) for value, size in zip(row, widths)).rstrip())


def notes(s):
    if s["kind"] == "mem":
        print("Heap(앱 내부 Heap 지표)과 RSS(Linux 상주 메모리)는 서로 다른 측정값입니다. Heap의 계산 방식은 미확인입니다.")
        print("한도 상향은 종료를 늦출 뿐 누수 해결이 아닙니다.")
    elif s["kind"] == "cpu":
        print("Current Load는 앱 자체 지표이고 Linux CPU%와 다릅니다.")
        if not s["watchdog"]:
            print("로그에 Watchdog이라는 이름은 없습니다.")
        # B4-1 monitor.sh의 기본 CPU 경고 기준은 CPU > 20%이다.
        if s["cpu"] is not None and s["cpu"] < 20 and s["sys_cpu"] is not None and s["sys_cpu"] < 20:
            print(f"OS CPU 급상승은 관측되지 않음 (프로세스 최대 {cpu_text(s['cpu'])}, 서버 전체 최대 {cpu_text(s['sys_cpu'])}).")
        elif s["cpu"] is not None or s["sys_cpu"] is not None:
            print(f"OS CPU 최대 {cpu_text(s['cpu'])} 관측 (프로세스), 서버 전체 최대 {cpu_text(s['sys_cpu'])}.")
    else:
        if s["deadlock"]:
            print(f"교착상태(순환 대기)로 추론 · PID 생존 표본에서 마지막 로그 이후 {num(s['gap'], 1)}초.")
        if s["phase"] == "after":
            print(f"false 조건의 최대 전체 스레드 수: {num(s['threads'], 0)} (주 스레드 포함).")
            if s["threads"] == 3:
                print("false에서도 작업 스레드 두 개가 관측됨. 스레드 수 감소로 설명할 수 없습니다.")
        print("스택 추적 미확보로 코드 위치는 미확인. false는 회피이지 근본 해결이 아닙니다.")


def show(s):
    cpu_rows = [["최대 CPU 표본", cpu_text(s["cpu"])]]
    if s["kind"] == "cpu":
        cpu_rows = [["앱 Current Load 최대", cpu_text(s["app_load"])],
                    ["Linux 프로세스 CPU 최대", cpu_text(s["cpu"])],
                    ["Linux 서버 전체 CPU 최대", cpu_text(s["sys_cpu"])]]
    table(["관측 항목", "값"], [
        ["생존 시간", survival(s)], ["Worker PID", norm(s["worker"])],
        ["최대 RSS 표본", num(s["rss"], 1) + " MiB"], *cpu_rows,
        ["종료 신호 / 상태", norm(s["signal"]) + " / " + norm(s["exit_status"])],
        ["종료 주체", s["owner"]], ["Worker 잔류", CLEAN.get(s["cleanup"]) or norm(s["cleanup"])],
        ["oom_kill 전후", " → ".join(s["oom"])],
    ])
    if not s["expected"]:
        print("예상한 결과와 다릅니다. 관측값을 확인하세요.")
    notes(s)
    print("상세 기록: " + s["source"])


def compare(kind, cache, root, fallback=False, mode="actual"):
    values = []
    results = []
    for key in SOURCES if kind == "all" else [kind]:
        for phase in ("before", "after"):
            path = cache / f"{key}-{phase}.json"
            if path.exists() and not (fallback and phase == "after"):
                s = json.loads(read(path))
            else:
                s = summary(*recorded(root, key, phase), key, phase)
            results.append(s)
            duration = num(s["duration"], 1)
            if s["stop"] == "max_runtime":
                duration = norm(s["limit"]) + " (제한)"
            values.append([NAMES[key], phase.capitalize(), "/".join(map(norm, s["conditions"])),
                           duration, num(s["rss"], 1), num(s["cpu"]),
                           "기존 기록" if s["record"] else "이번 실측", norm(s["limit"])])
    # demo.sh already shows this line at the top of every record-mode screen.
    if mode != "record" and any(s["record"] for s in results):
        print("출처가 '기존 기록'인 행: " + RECORD)
    table(["장애", "단계", "조건", "생존(초)", "RSS MiB", "CPU%", "출처", "제한(초)"], values)
    if any(s["stop"] == "max_runtime" for s in results):
        print("제한까지 생존한 실행은 이후 동작 미확인.")
    for s in results:
        print(f'{NAMES[s["kind"]]} {s["phase"].capitalize()} · {s["owner"]}')
        if not s["expected"]:
            print("  예상한 결과와 다릅니다.")
        if s["kind"] == "mem":
            print(f"  처음 RSS {num(s['first_rss'], 1)} → 최대 {num(s['rss'], 1)} MiB, oom_kill {' → '.join(s['oom'])}.")
        elif s["kind"] == "cpu":
            print(f"  앱 Current Load 최대 {cpu_text(s['app_load'])} · Linux CPU 최대: 프로세스 {cpu_text(s['cpu'])}, 서버 전체 {cpu_text(s['sys_cpu'])}.")
        if s["deadlock"]:
            print(f"  순환 대기·PID 생존, 마지막 로그 이후 {num(s['gap'], 1)}초로 교착상태 추론.")
    for key in SOURCES if kind == "all" else [kind]:
        if key == "mem":
            print("메모리: Heap·RSS 상승과 MemoryGuard 로그 확인 → 한도 128→256 (임시 조치).")
        elif key == "cpu":
            print("CPU: 앱의 임계 위반 로그와 OS CPU 표본 확인 → 한도 100→30.")
            print("  한도 조정으로 확인하는 것은 앱 내부 종료의 회피입니다. OS CPU가 낮아졌다는 뜻이 아닙니다.")
        else:
            print("교착상태: 락 획득·대기, 로그 정지와 PID 확인 → true→false로 회피.")


def main(args):
    command = args[0]
    if command == "record-conditions":
        kind, phase, root, color = args[1:]
        info = recorded(Path(root), kind, phase)[0]
        change = {"mem": "MEMORY_LIMIT", "cpu": "CPU_MAX_OCCUPY", "lock": "MULTI_THREAD_ENABLE"}[kind]
        for key in ("MEMORY_LIMIT", "CPU_MAX_OCCUPY", "MULTI_THREAD_ENABLE"):
            line = f"{key}={info['env_' + key]}"
            if key == change:
                line += " (변경 대상)"
                if color == "1":
                    line = "\033[1m" + line + "\033[0m"
            print(line)
        print(f"기존 기록의 Wrapper 최대 {info['max_runtime_s']}초")
    elif command == "record":
        kind, phase, root, color = args[1:]
        data = recorded(Path(root), kind, phase)
        print("원본 기록: " + data[5])
        display(*data[:4], kind, phase, color == "1")
    elif command == "record-summary":
        kind, phase, root = args[1:]
        show(summary(*recorded(Path(root), kind, phase), kind, phase))
    elif command == "live":
        kind, phase, exp, color, limit = args[1:]
        live(Path(exp), kind, phase, color == "1", int(limit))
    elif command == "summary":
        kind, phase, exp, before, after = args[1:]
        data = live_data(Path(exp))
        if (not data[0].get("duration_ms") or not data[0].get("observation") or not data[2]
                or data[0].get("stop_reason", "").startswith("operator_")
                or data[0].get("worker_left_running") not in CLEAN):
            raise ValueError("완료된 실행 또는 worker 표본이 없습니다")
        print(json.dumps(summary(*data, (before, after), exp, False, kind, phase), ensure_ascii=False))
    elif command == "show":
        show(json.loads(read(Path(args[1]))))
    elif command == "compare":
        kind, cache, root, fallback, mode = args[1:]
        compare(kind, Path(cache), Path(root), fallback == "1", mode)
    else:
        raise ValueError("알 수 없는 명령")


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except (OSError, ValueError, KeyError, StopIteration, IndexError) as error:
        print("뷰어 오류: " + safe(str(error)), file=sys.stderr, flush=True)
        sys.exit(1)
