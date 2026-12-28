#!/bin/bash
# prepare-demo.sh stub 시험. OrbStack, 제공 앱, 네트워크를 사용하지 않는다.
set -uo pipefail
export LC_ALL=C
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P) || exit 1
if [ $# -eq 0 ]; then
  aggregate=$(mktemp -d "${TMPDIR:-/tmp}/b42-test-results.XXXXXX") || exit 1
  trap 'rm -rf -- "$aggregate"' EXIT
  cases=()
  for ((i=1; i<=43; i++)); do cases+=("legacy-$i"); done
  for name in ready fresh fallback-home fallback-app fallback-stop fallback-interrupt fallback-cleanup missing host-linux host-tool stopped start-fail start-timeout zip-candidates zip-wrong zip-none zip-explicit key-mismatch key-blank key-empty key-existing key-link key-parent-link key-link-into-repo key-new-parent-link key-dir-755 key-dir-writable key-repo key-guest key-size key-size-accept key-explicit non-tty-key lan-deny lan-read-fail lan-write-fail restart-approve restart-deny restart-machine restart-docker restart-k8s restart-query restart-docker-query restart-k8s-query restart-agent restart-fake restart-process-query app-running app-wrapper setup-fail probe-deny probe-lan probe-lan-ipv4 probe-lan-ipv6 probe-lsof-error probe-lsof-malformed probe-malformed-row probe-owner probe-start-fail probe-guest-query probe-cleanup probe-no-forward probe-ipv6 probe-interrupt verify-fail non-tty non-tty-lan conflict create-conflict; do
    cases+=("bootstrap-$name")
  done
  pids=()
  for ((worker=0; worker<6; worker++)); do
    (
      for ((i=worker; i<${#cases[@]}; i+=6)); do
        /bin/bash "$0" "${cases[i]}" >"$aggregate/$i.out" 2>&1
        echo $? >"$aggregate/$i.rc"
      done
    ) &
    pids+=("$!")
  done
  for pid in "${pids[@]}"; do wait "$pid"; done
  passed=0; failed=0; legacy_ok=1
  for ((i=0; i<${#cases[@]}; i++)); do
    sed '/^[0-9][0-9]* passed, [0-9][0-9]* failed$/d' "$aggregate/$i.out"
    if [ "$(cat "$aggregate/$i.rc")" = 0 ]; then passed=$((passed+1))
    else
      failed=$((failed+1))
      [ "$i" -ge 43 ] || legacy_ok=0
    fi
  done
  if [ "$legacy_ok" -eq 1 ]; then
    echo "PASS 호출 기록 안전성 (stdin, 쓰기 명령, config set, 앱 실행 없음)"
    passed=$((passed+1))
  else
    failed=$((failed+1))
  fi
  printf '%s passed, %s failed\n' "$passed" "$failed"
  [ "$failed" -eq 0 ]
  exit $?
fi
TMP=$(mktemp -d "${TMPDIR:-/tmp}/b42-prepare-test.XXXXXX") || exit 1
TMP=$(cd "$TMP" && pwd -P) || exit 1
trap 'rm -rf -- "$TMP"' EXIT
STUBS="$TMP/stubs"; FAKE_HOME="$TMP/fake home"; FIXTURE="$TMP/repo"
mkdir -p "$STUBS" "$FAKE_HOME/Downloads" "$FAKE_HOME/b42-private" \
  "$FAKE_HOME/.orbstack/bin" "$FIXTURE/scripts" "$FIXTURE/bin" "$FIXTURE/tests" || exit 1
LOG="$TMP/calls"; ALL_LOG="$TMP/all-calls"; OUT="$TMP/output"
: >"$ALL_LOG"
ZIP="$FAKE_HOME/Downloads/agent-app-leak.zip"
KEY="$FAKE_HOME/b42-private/secret.key"
printf 'synthetic ZIP fixture\n' >"$ZIP"
printf 'synthetic key fixture\n' >"$KEY"
# 설치 폴백은 실제 /Applications를 접근하지 않는 격리된 경로로 시험한다.
APP_BIN="$TMP/Applications/OrbStack.app/Contents/MacOS/bin"
mkdir -p "$APP_BIN"
sed "s|/Applications/OrbStack.app/Contents/MacOS/bin|$APP_BIN|g" "$REPO/scripts/prepare-demo.sh" >"$FIXTURE/scripts/prepare-demo.sh" || exit 1
for src in bin/monitor.sh bin/run-agent.sh bin/check-env.sh bin/supervise.py \
           tests/fake-agent.py tests/monitor-selftest.sh tests/exec-fail-fixture; do
  cp "$REPO/$src" "$FIXTURE/$src" || exit 1
done

# 제한된 PATH에는 필요한 로컬 도구의 래퍼와 아래 stub만 둔다.
# Git Bash의 shasum/Perl PATH 차이를 피하기 위해 가능한 경우 sha256sum을 쓴다.
BASH_BIN=$(command -v bash) || exit 1
if HASH_BIN=$(command -v sha256sum); then HASH_KIND=sha256sum
else HASH_BIN=$(command -v shasum) || exit 1; HASH_KIND=shasum; fi
export HASH_BIN HASH_KIND
cat >"$STUBS/shasum" <<'STUB'
#!/bin/bash
[ "$#" -eq 2 ] && [ "$1" = -a ] && [ "$2" = 256 ] || exit 99
if [ "$HASH_KIND" = sha256sum ]; then exec "$HASH_BIN"; fi
exec "$HASH_BIN" -a 256
STUB
chmod +x "$STUBS/shasum" || exit 1
for tool in bash dirname awk grep python3 unzip mktemp rm cut head wc basename; do
  real=$(command -v "$tool") || exit 1
  printf '#!/bin/bash\nexec "%s" "$@"\n' "$real" >"$STUBS/$tool"
  chmod +x "$STUBS/$tool" || exit 1
done

sha() { local value; value=$("$STUBS/shasum" -a 256) || return 1; printf '%s\n' "${value%% *}"; }
ZIP_SHA=$(sha <"$ZIP") || exit 1
X86_SHA=$(printf 'synthetic x86 binary\n' | sha) || exit 1
ARM_SHA=$(printf 'synthetic arm binary\n' | sha) || exit 1
export X86_SHA ARM_SHA
# 상수는 실제 프로젝트 값과 다른 합성 해시로 테스트한다.
{
  printf '#!/bin/bash\nZIP_SHA=%s\nX86_SHA=%s\nARM_SHA=%s\n' "$ZIP_SHA" "$X86_SHA" "$ARM_SHA"
  cat <<'STUB'
if IFS= read -r input; then
  echo "UNEXPECTED setup stdin" >>"$LOG"; exit 99
fi
printf 'setup' >>"$LOG"
printf ' <%s>' "$@" >>"$LOG"
printf '\n' >>"$LOG"
: >"$TMP/setup-done"
if [ "$CASE" = setup-fail ] || [ "$CASE" = bootstrap-setup-fail ]; then echo "stub setup failure"; exit 7; fi
exit 0
STUB
} >"$FIXTURE/scripts/setup-lab.sh"

cat >"$STUBS/uname" <<'STUB'
#!/bin/bash
case $1 in
  -s) if [ "$CASE" = host-linux ] || [ "$CASE" = bootstrap-host-linux ]; then echo Linux; else echo Darwin; fi;;
  -m) if [ "$CASE" = arm64 ]; then echo arm64; else echo x86_64; fi;;
  *) exit 99;;
esac
STUB

cat >"$STUBS/lsof" <<'STUB'
#!/bin/bash
[ "$*" = "-nP -iTCP:15034 -sTCP:LISTEN" ] || exit 99
if [[ $CASE = bootstrap-* ]] && [ -f "$TMP/probe-active" ]; then
  printf 'lsof active\n' >>"$LOG"
  case $CASE in
    bootstrap-probe-lsof-error) echo "stub lsof failure" >&2; exit 1;;
    bootstrap-probe-lsof-malformed) echo "invalid format"; exit 0;;
    bootstrap-probe-no-forward) exit 1;;
  esac
  address=127.0.0.1:15034
  [ "$CASE" != bootstrap-probe-ipv6 ] || address="[::1]:15034"
  [ "$CASE" != bootstrap-probe-lan-ipv4 ] || address="192.0.2.1:15034"
  [ "$CASE" != bootstrap-probe-lan-ipv6 ] || address="[2001:db8::1]:15034"
  [ "$CASE" != bootstrap-probe-malformed-row ] || address="[invalid]:15034"
  if [ "$CASE" = bootstrap-probe-lan ]; then
    count=0
    [ ! -f "$TMP/samples" ] || read -r count <"$TMP/samples"
    count=$((count+1))
    echo "$count" >"$TMP/samples"
    [ "$count" -lt 3 ] || address='*:15034'
  fi
  echo 'COMMAND PID USER FD TYPE DEVICE SIZE/OFF NODE NAME'
  echo "orb 123 user 3u IPv4 0x42 0t0 TCP $address (LISTEN)"
  exit 0
fi
case $CASE in
  mac-port) echo "test-listener TCP 127.0.0.1:15034 (LISTEN)"; exit 0;;
  lsof-error) echo "stub lsof error" >&2; exit 1;;
  *) exit 1;;
esac
STUB

cat >"$STUBS/orbctl" <<'STUB'
#!/bin/bash
printf 'orbctl %s\n' "$*" >>"$LOG"
# 호출자가 stdin을 전달하지 않았는지 확인 (시험 입력은 sentinel).
if IFS= read -r input; then
  echo "UNEXPECTED stdin" >>"$LOG"; exit 99
fi
case "$*" in
  status)
    if [ "$CASE" = orb-stopped ] || { [[ $CASE = bootstrap-stopped || $CASE = bootstrap-start-fail || $CASE = bootstrap-start-timeout || $CASE = bootstrap-fresh ]] && [ ! -f "$TMP/started" ]; }; then echo Stopped; else echo Running; fi;;
  start)
    [ "$CASE" != bootstrap-start-fail ] || exit 1
    [ "$CASE" = bootstrap-start-timeout ] || : >"$TMP/started";;
  stop) : >"$TMP/stopped";;
  "list -r -q")
    case $CASE in
      bootstrap-restart-query) exit 2;;
      bootstrap-fresh) ;;
      bootstrap-restart-machine) echo b4-1-other; echo b4-2-lab;;
      *) echo b4-2-lab;;
    esac;;
  "config set machines.expose_ports_to_lan false")
    [ "$CASE" != bootstrap-lan-write-fail ] || exit 1
    : >"$TMP/lan-off";;
  "info b4-2-lab")
    [ "$CASE" != machine-missing ] || exit 1
    if [ "$CASE" = bootstrap-fresh ] && [ ! -f "$TMP/setup-done" ]; then exit 1; fi
    if [ "$CASE" = machine-stopped ]; then echo "State: stopped"
    else echo "State: running"; fi;;
  "config show")
    if [[ $CASE = bootstrap-* ]]; then
      [ "$CASE" != bootstrap-lan-read-fail ] || exit 2
      case $CASE in
        bootstrap-fresh|bootstrap-lan-deny|bootstrap-lan-write-fail|bootstrap-non-tty-lan|bootstrap-restart-*)
          if [ -f "$TMP/lan-off" ]; then echo "machines.expose_ports_to_lan: false"
          else echo "machines.expose_ports_to_lan: true"; fi;;
        *) echo "machines.expose_ports_to_lan: false";;
      esac
      case $CASE in
        bootstrap-restart-k8s) echo 'k8s.enable: true';;
        bootstrap-restart-k8s-query) ;;
        *) echo 'k8s.enable: false';;
      esac
      exit 0
    fi
    case $CASE in
      lan-true) echo "docker.expose_ports_to_lan: false"; echo "machines.expose_ports_to_lan: true";;
      lan-missing) echo "docker.expose_ports_to_lan: false";;
      lan-error) echo "machines.expose_ports_to_lan: false"; exit 1;;
      lan-invalid) echo "machines.expose_ports_to_lan: false unknown";;
      *) echo "docker.expose_ports_to_lan: true"; echo "machines.expose_ports_to_lan: false";;
    esac;;
  "run -m b4-2-lab hostname")
    if [ "$CASE" = hostname-wrong ]; then echo other-host; else echo b4-2-lab; fi;;
  "run -m b4-2-lab cat /etc/os-release")
    if [ "$CASE" = guest-other-os ]; then echo ID=debian; else echo ID=ubuntu; fi;;
  "run -m b4-2-lab uname -m")
    case $CASE in arm64) echo aarch64;; arch-invalid) echo riscv64;; *) echo x86_64;; esac;;
  "run -m b4-2-lab sudo -n true") [ "$CASE" != sudo-fail ] || exit 1;;
  "run -m b4-2-lab id agent-runner") [ "$CASE" != user-missing ] || exit 1;;
  'run -m b4-2-lab sh -c for tool in ps top ss pstree python3 pgrep; do command -v "$tool" >/dev/null || printf "%s " "$tool"; done')
    if [ "$CASE" = missing-tool ]; then printf "pstree "; fi;;
  "run -m b4-2-lab sudo -n sha256sum /opt/agent-app/agent-leak-app")
    case $CASE in
      arm64) echo "$ARM_SHA  /opt/agent-app/agent-leak-app";;
      binary-mismatch|bootstrap-verify-fail) echo "$ARM_SHA  /opt/agent-app/agent-leak-app";;
      *) echo "$X86_SHA  /opt/agent-app/agent-leak-app";;
    esac;;
  "run -m b4-2-lab sha256sum /opt/agent-app/bin/"*|"run -m b4-2-lab sha256sum /opt/agent-lab/tests/"*)
    file=$5
    case $file in
      /opt/agent-app/bin/monitor.sh|/opt/agent-app/bin/run-agent.sh|/opt/agent-app/bin/check-env.sh|/opt/agent-app/bin/supervise.py)
        src="bin/${file##*/}";;
      /opt/agent-lab/tests/fake-agent.py|/opt/agent-lab/tests/monitor-selftest.sh|/opt/agent-lab/tests/exec-fail-fixture)
        src="tests/${file##*/}";;
      *) echo "UNEXPECTED hash path: $file" >>"$LOG"; exit 99;;
    esac
    if { [ "$CASE" = tool-mismatch ] && [ "$src" = bin/monitor.sh ]; } ||
       { [ "$CASE" = checker-mismatch ] && [ "$src" = bin/check-env.sh ]; }; then
      echo "$ARM_SHA  $file"
    else
      shasum -a 256 <"$FIXTURE/$src"
    fi;;
  "run -m b4-2-lab sudo -n /opt/agent-app/bin/check-env.sh --paths-only --as agent-runner")
    case $CASE in
      check-env-fail) echo "[OK]    PORT tcp/15034 is free"; echo "[ERROR] VALUE required variable missing"; exit 1;;
      guest-port) echo "[ERROR] PORT tcp/15034 is already LISTEN"; exit 1;;
      port-unverified) echo "[RESULT] OK errors=0 warnings=0"; exit 0;;
      *) echo "[OK]    PORT tcp/15034 is free"; echo "[RESULT] OK errors=0 warnings=0";;
    esac;;
  "run -m b4-2-lab sudo -n sh -c A=/opt/agent-app"*)
    case $CASE in perm-bad) echo "/opt/agent-app/bin/supervise.py checked";; perm-error) exit 1;; perm-empty) ;; *) echo checked;; esac;;
  "run -m b4-2-lab pgrep -f ^/opt/agent-app/agent-leak-app")
    case $CASE in app-running) echo 1234; exit 0;; pgrep-error) exit 2;; *) exit 1;; esac;;
  "run -m b4-2-lab sudo -n test -s /opt/agent-app/api_keys/secret.key")
    [ "$CASE" = bootstrap-key-guest ] || exit 1;;
  "run -m b4-2-lab pgrep -f "*)
    case $CASE in
      bootstrap-app-running|bootstrap-restart-agent) echo 4242; exit 0;;
      bootstrap-restart-fake)
        if [[ $* = *fake-agent* ]]; then echo 4242; exit 0; fi
        exit 1;;
      bootstrap-app-wrapper)
        if [[ $* = *run-agent* && $* = *supervise* ]]; then echo 4242; exit 0; fi
        exit 1;;
      bootstrap-restart-process-query) exit 2;;
      *) exit 1;;
    esac;;
  "run -m b4-2-lab sudo -n ss -H -ltnp sport = :15034")
    if [ -f "$TMP/probe-active" ]; then
      [ "$CASE" != bootstrap-probe-guest-query ] || exit 2
      pid=4242
      [ "$CASE" != bootstrap-probe-owner ] || pid=9999
      printf 'LISTEN 0 1 0.0.0.0:15034 0.0.0.0:* users:(("python3",pid=%s,fd=3))\n' "$pid"
    fi;;
  "run -m b4-2-lab timeout 60 python3 -c "*)
    printf '%s\n' "$9" >"$TMP/probe-marker"
    [ "$CASE" != bootstrap-probe-start-fail ] || exit 1
    : >"$TMP/probe-active"
    echo 4242
    for ((i=0; i<200; i++)); do
      [ ! -f "$TMP/probe-stop" ] || exit 0
      /bin/sleep 0.01
    done
    exit 1;;
  "run -m b4-2-lab sudo -n python3 -c "*)
    [ -f "$TMP/probe-marker" ] && [ "$9" = "$(</dev/null /bin/cat "$TMP/probe-marker")" ] ||
      { echo "UNEXPECTED probe marker" >>"$LOG"; exit 99; }
    if [ "$CASE" != bootstrap-probe-start-fail ] && [ "${10}" != 4242 ]; then
      echo "UNEXPECTED probe PID" >>"$LOG"; exit 99
    fi
    : >"$TMP/probe-stop"
    if [[ $CASE != bootstrap-probe-cleanup && $CASE != bootstrap-fallback-cleanup ]]; then /bin/rm -f "$TMP/probe-active"; fi;;
  *) echo "UNEXPECTED orbctl $*" >>"$LOG"; exit 99;;
esac
exit 0
STUB
cat >"$STUBS/docker" <<'STUB'
#!/bin/bash
[ "$DOCKER_HOST" = "unix://$HOME/.orbstack/run/docker.sock" ] && [ "$*" = "ps -q" ] || exit 99
printf 'docker ps -q\n' >>"$LOG"
case $CASE in
  bootstrap-restart-docker) echo container42;;
  bootstrap-restart-docker-query) exit 2;;
esac
STUB
cat >"$STUBS/sleep" <<'STUB'
#!/bin/bash
exec /bin/sleep 0.03
STUB
chmod +x "$STUBS/docker" "$STUBS/sleep"
chmod +x "$STUBS/uname" "$STUBS/lsof" "$STUBS/orbctl" || exit 1
export LOG FIXTURE TMP
PASSED=0; FAILED=0; CASE=normal
export CASE

run_demo() {
  : >"$LOG"
  PATH="$STUBS" HOME="$FAKE_HOME" "$BASH_BIN" "$FIXTURE/scripts/prepare-demo.sh" "$@" >"$OUT" 2>&1 <<<sentinel
  RC=$?
  cat "$LOG" >>"$ALL_LOG"
}
result() {
  local label=$1
  shift
  if "$@"; then printf 'PASS %s\n' "$label"; PASSED=$((PASSED+1))
  else
    printf 'FAIL %s (exit %s)\n' "$label" "${RC:-?}"
    cat "$OUT" "$LOG"
    FAILED=$((FAILED+1))
  fi
}
has() { grep -Fq -- "$1" "$OUT"; }
logged() { grep -Fq -- "$1" "$LOG"; }
no_guest() { ! grep -q '^orbctl run ' "$LOG"; }
expect() {
  [ "$RC" -eq "$1" ] && has "$2" || return 1
  case $1 in
    0) grep -Fxq '[DONE] 시연 준비 완료' "$OUT" && has 'docs/peer-review.md' &&
       has '이것은 제공 앱 실행 승인이 아님' && grep -Eq '^결과: PASS [0-9]+ / FAIL 0 / SKIP [0-9]+$' "$OUT";;
    1) grep -Fxq '[STOP] 시연 준비 미완료' "$OUT" && ! has '[DONE]' &&
       grep -Eq '^결과: PASS [0-9]+ / FAIL [1-9][0-9]* / SKIP [0-9]+$' "$OUT";;
    2) has '사용법:' && [ ! -s "$LOG" ];;
  esac
}
scenario() {
  CASE=$1; local rc=$2 marker=$3; shift 3
  run_demo "$@"
  result "$CASE" expect "$rc" "$marker"
}

# PTY 입력은 실제 프롬프트를 보고 보낸다. 키 입력은 ECHO가 꺼진 후에만 쓴다.
run_bootstrap() {
  local inputs=$1; shift
  : >"$LOG"
  if [[ $CASE = bootstrap-non-tty* || $CASE = bootstrap-*conflict ]]; then
    PATH="$STUBS" HOME="$FAKE_HOME" "$BASH_BIN" "$FIXTURE/scripts/prepare-demo.sh" --bootstrap "$@" >"$OUT" 2>&1 </dev/null
    RC=$?
  else
    python3 - "$inputs" "$OUT" "$STUBS" "$FAKE_HOME" "$BASH_BIN" "$FIXTURE/scripts/prepare-demo.sh" "$@" <<'PYTHON'
import errno, os, pty, select, signal, sys, termios, time
answers, output, path, home, bash, script, *args = sys.argv[1:]
answers = answers.split("|") if answers else []
pid, fd = pty.fork()
if pid == 0:
    signal.signal(signal.SIGINT, signal.SIG_DFL)
    os.environ.update(PATH=path, HOME=home, TMPDIR=os.environ["TMP"])
    os.execv(bash, [bash, script, "--bootstrap", *args])
buffer = b""
seen = 0
interrupted = False
deadline = time.monotonic() + 20
prompts = (b"[y/N] ", "키 입력 (".encode(), "키 다시 입력: ".encode())
with open(output, "wb") as log:
    while time.monotonic() < deadline:
        if select.select([fd], [], [], 0.05)[0]:
            try:
                chunk = os.read(fd, 65536)
            except OSError as exc:
                if exc.errno == errno.EIO:
                    break
                raise
            if not chunk:
                break
            log.write(chunk.replace(b"\r", b""))
            buffer += chunk
        if os.environ.get("CASE") in ("bootstrap-probe-interrupt", "bootstrap-fallback-interrupt") and not interrupted and "Mac: 루프백 전달".encode() in buffer:
            os.write(fd, b"\x03")
            interrupted = True
        # Count only fully printed prompts, not echoes or progress lines.
        count = buffer.count(prompts[0]) + buffer.count(prompts[2])
        count += sum(buffer.count(("키 입력 (%d/3): " % n).encode()) for n in range(1, 4))
        if count > seen and seen < len(answers):
            answer = answers[seen]
            if answer.startswith("key:"):
                if termios.tcgetattr(fd)[3] & termios.ECHO:
                    continue
                answer = answer[4:]
            os.write(fd, answer.encode() + b"\n")
            seen += 1
    else:
        os.kill(pid, 15)
        os.waitpid(pid, 0)
        sys.exit(124)
_, status = os.waitpid(pid, 0)
sys.exit(os.waitstatus_to_exitcode(status))
PYTHON
    RC=$?
  fi
  cat "$LOG" >>"$ALL_LOG"
}
bootstrap_expect() {
  [ "$RC" -eq "$1" ] && has "$2" || return 1
  if [ "$1" -eq 0 ]; then
    has '[11/11]' && has '[DONE]' && has 'STEP 0' && has '이것은 제공 앱 실행 승인이 아님' &&
      has 'FAIL 0' && [ "$(grep -Fc 'lsof active' "$LOG")" -eq 5 ] && logged 'timeout 60 python3' &&
      logged 'sudo -n python3 -c' || return 1
  elif [ "$1" -eq 1 ]; then
    has '[STOP]' && has '해결:' && ! has '[DONE]' || return 1
  else
    has '사용법:' && [ ! -s "$LOG" ] || return 1
  fi
}
bootstrap_case() {
  local name=$1 inputs=y rc=0 marker='[DONE]' stop_step=12
  local synthetic='synthetic-test-key'
  local args=()
  CASE="bootstrap-$name"
  case $name in
    ready|key-existing) ;;
    fresh) rm -rf "$FAKE_HOME/b42-private"; inputs="key:$synthetic|key:$synthetic|y|y|y";;
    fallback-home) mv "$STUBS/orbctl" "$FAKE_HOME/.orbstack/bin/"; marker='export PATH=';;
    fallback-app) mv "$STUBS/orbctl" "$APP_BIN/"; marker='export PATH=';;
    fallback-stop) mv "$STUBS/orbctl" "$FAKE_HOME/.orbstack/bin/"; rm "$ZIP"; rc=1; marker='일치하는 ZIP 없음'; stop_step=4;;
    fallback-interrupt) mv "$STUBS/orbctl" "$APP_BIN/"; rc=1; marker='포트 점검 중단'; stop_step=11;;
    fallback-cleanup) mv "$STUBS/orbctl" "$APP_BIN/"; rc=1; marker='포트 정리 실패'; stop_step=11;;
    missing) rm "$STUBS/orbctl"; rc=1; marker='OrbStack을 찾을 수 없습니다'; stop_step=2;;
    host-linux) rc=1; marker='macOS 환경이 아닙니다'; stop_step=2;;
    host-tool) rm "$STUBS/unzip"; rc=1; marker='호스트 명령 누락: unzip'; stop_step=2;;
    stopped) ;;
    start-fail|start-timeout) rc=1; marker='OrbStack 시작 실패'; stop_step=3;;
    zip-candidates) mv "$ZIP" "$FAKE_HOME/Downloads/agent-app-leak (1).zip"; echo invalid >"$ZIP"; marker='[WARN] ZIP 해시 불일치';;
    zip-wrong) echo invalid >"$ZIP"; rc=1; marker='일치하는 ZIP 없음'; stop_step=4;;
    zip-none) rm "$ZIP"; rc=1; marker='Safari'; stop_step=4;;
    zip-explicit) echo invalid >"$TMP/wrong ZIP"; args=(--zip "$TMP/wrong ZIP"); rc=1; marker='ZIP 없음'; stop_step=4;;
    key-mismatch) rm -rf "$FAKE_HOME/b42-private"; inputs='key:abc|key:def|key:abc|key:def|key:abc|key:def'; rc=1; marker='키 입력 실패'; stop_step=5;;
    key-blank) rm -rf "$FAKE_HOME/b42-private"; inputs='key:|key:|key: leading|key: leading|key:trailing |key:trailing '; rc=1; marker='키 입력 실패'; stop_step=5;;
    key-empty) printf '  \n' >"$KEY"; rc=1; marker='기존 키 파일'; stop_step=5;;
    key-link) mv "$KEY" "$TMP/saved-key"; ln -s "$TMP/saved-key" "$KEY"; rc=1; marker='심볼릭 링크'; stop_step=5;;
    key-parent-link) mkdir "$TMP/real-key-dir"; mv "$KEY" "$TMP/real-key-dir/secret.key"; rmdir "$FAKE_HOME/b42-private"; ln -s "$TMP/real-key-dir" "$FAKE_HOME/b42-private";;
    key-link-into-repo) mv "$KEY" "$FIXTURE/secret.key"; rmdir "$FAKE_HOME/b42-private"; ln -s "$FIXTURE" "$FAKE_HOME/b42-private"; rc=1; marker='저장소 내부'; stop_step=5;;
    key-new-parent-link) rm "$KEY"; mkdir "$TMP/real-key-dir"; rmdir "$FAKE_HOME/b42-private"; ln -s "$TMP/real-key-dir" "$FAKE_HOME/b42-private"; rc=1; marker='심볼릭 링크'; stop_step=5;;
    key-dir-755) rm "$KEY"; chmod 755 "$FAKE_HOME/b42-private"; inputs="key:$synthetic|key:$synthetic|y";;
    key-dir-writable) rm "$KEY"; chmod 775 "$FAKE_HOME/b42-private"; inputs="key:$synthetic|key:$synthetic"; rc=1; marker='키 파일 생성 실패'; stop_step=5;;
    key-repo) args=(--key-file "$FIXTURE/secret.key"); rc=1; marker='저장소 내부'; stop_step=5;;
    key-guest) rm "$KEY";;
    key-size) rm -rf "$FAKE_HOME/b42-private"; inputs='key:abc|key:abc|n'; rc=1; marker='키 생성 거부'; stop_step=5;;
    key-size-accept) rm -rf "$FAKE_HOME/b42-private"; inputs='key:short-fixture|key:short-fixture|y|y'; marker='19 bytes';;
    key-explicit) mkdir -m 700 "$TMP/custom"; args=(--key-file "$TMP/custom/custom key"); inputs="key:$synthetic|key:$synthetic|y";;
    non-tty-key) rm -rf "$FAKE_HOME/b42-private"; rc=1; marker='터미널 stdin'; stop_step=5;;
    lan-deny) inputs=n; rc=1; marker='LAN 설정 변경 거부'; stop_step=6;;
    lan-read-fail) rc=1; marker='LAN 설정 조회 실패'; stop_step=6;;
    lan-write-fail) rc=1; marker='LAN 설정 변경 또는 재확인 실패'; stop_step=6;;
    restart-approve) inputs='y|y|y';;
    restart-deny) inputs='y|n'; rc=1; marker='재시작 거부'; stop_step=7;;
    restart-machine|restart-docker|restart-k8s|restart-query|restart-docker-query|restart-k8s-query|restart-agent|restart-fake|restart-process-query)
      rc=1; marker='재시작 안전 확인 실패'; stop_step=7;;
    app-running|app-wrapper) rc=1; marker='실행 중인 앱 또는 래퍼'; stop_step=8;;
    setup-fail) rc=1; marker='setup-lab.sh 종료 코드 7'; stop_step=9;;
    probe-deny) inputs=n; rc=1; marker='포트 점검 거부'; stop_step=11;;
    probe-lan|probe-lan-ipv4|probe-lan-ipv6) rc=1; marker='LAN 노출'; stop_step=11;;
    probe-lsof-error) rc=1; marker='lsof 확인 실패'; stop_step=11;;
    probe-lsof-malformed|probe-malformed-row) rc=1; marker='lsof 출력 해석 실패'; stop_step=11;;
    probe-owner|probe-guest-query) rc=1; marker='주인 PID 불일치'; stop_step=11;;
    probe-start-fail) rc=1; marker='가짜 리스너 시작 실패'; stop_step=11;;
    probe-cleanup) rc=1; marker='포트 정리 실패'; stop_step=11;;
    probe-no-forward) marker='전달 없음';;
    probe-ipv6) marker='루프백 전달';;
    probe-interrupt) rc=1; marker='포트 점검 중단'; stop_step=11;;
    verify-fail) rc=1; marker='읽기 전용 점검 실패'; stop_step=10;;
    non-tty) rc=1; marker='터미널 stdin'; stop_step=11;;
    non-tty-lan) rc=1; marker='터미널 stdin'; stop_step=6;;
    conflict) args=(--setup); rc=2; marker='함께 사용할 수 없습니다';;
    create-conflict) args=(--create-machine); rc=2; marker='함께 사용할 수 없습니다';;
  esac
  [ ! -f "$KEY" ] || cp "$KEY" "$TMP/key-before"
  # Bash 3.2 empty arrays must not trigger nounset.
  run_bootstrap "$inputs" "${args[@]+${args[@]}}"
  bootstrap_assertions() {
    bootstrap_expect "$rc" "$marker" || return 1
    ! has "[$stop_step/11]" || return 1
    if [ "$stop_step" -le 8 ]; then ! logged 'setup ' || return 1; fi
    if [ "$stop_step" -le 10 ]; then ! logged 'timeout 60' || return 1; fi
    ! grep -Fq -- "$synthetic" "$OUT" "$LOG" || return 1
    case $name in
      ready|key-existing) [ "$(grep -Fc '[y/N]' "$OUT")" -eq 1 ] && cmp -s "$KEY" "$TMP/key-before" && ! logged 'config set' && ! logged 'orbctl stop';;
      fresh) [ "$(stat -f %Lp "$KEY")" = 600 ] && [ "$(stat -f %Lp "${KEY%/*}")" = 700 ] &&
        [ "$(cat "$KEY")" = "$synthetic" ] && logged 'config set machines.expose_ports_to_lan false' &&
        logged 'orbctl stop' && logged 'orbctl start' && logged '<--create-machine>';;
      stopped) logged 'orbctl start';;
      start-timeout) [ "$(grep -Fc 'orbctl status' "$LOG")" -eq 31 ];;
      key-size-accept) [ "$(cat "$KEY")" = short-fixture ] && ! grep -Fq 'short-fixture' "$OUT" "$LOG";;
      key-explicit) [ "$(cat "$TMP/custom/custom key")" = "$synthetic" ] && logged "$TMP/custom/custom key";;
      non-tty-key|key-blank) [ ! -e "$KEY" ] && ! logged 'setup ';;
      restart-approve) logged 'orbctl stop' && logged 'orbctl start' && logged 'setup ';;
      fallback-stop|fallback-interrupt|fallback-cleanup)
        has '해결: export PATH=' && { [ "$name" != fallback-cleanup ] || [ "$(grep -Fc '해결: export PATH=' "$OUT")" -ge 2 ]; };;
      key-parent-link) cmp -s "$KEY" "$TMP/key-before" && has '기존 키 파일 사용';;
      key-new-parent-link) [ ! -e "$KEY" ];;
      key-link-into-repo) cmp -s "$KEY" "$TMP/key-before";;
      key-dir-755) [ "$(stat -f %Lp "$FAKE_HOME/b42-private")" = 755 ] && [ "$(stat -f %Lp "$KEY")" = 600 ] && [ "$(cat "$KEY")" = "$synthetic" ];;
      key-dir-writable) [ ! -e "$KEY" ] && has 'chmod 700' && [ "$(stat -f %Lp "$FAKE_HOME/b42-private")" = 775 ];;
      key-empty) cmp -s "$KEY" "$TMP/key-before";;
      key-link) [ -L "$KEY" ] && [ "$(cat "$KEY")" = "$(cat "$TMP/key-before")" ];;
      key-mismatch|key-size) [ ! -e "$KEY" ];;
      key-guest) logged 'sudo -n test -s' && ! logged '<--key-file>';;
      key-repo) [ ! -e "$FIXTURE/secret.key" ];;
      lan-deny|lan-read-fail|non-tty-lan) ! logged 'config set';;
      lan-write-fail) logged 'config set' && ! logged 'orbctl stop';;
      restart-*) ! logged 'orbctl stop' && ! logged 'setup ';;
      app-running|app-wrapper) ! logged 'setup ';;
      probe-deny|non-tty|verify-fail) ! logged 'timeout 60';;
      probe-lan) [ "$(cat "$TMP/samples")" -eq 3 ] && [ ! -e "$TMP/probe-active" ] && has "Owner에게 알리세요" && has "orbctl stop && orbctl start";;
      probe-lan-ipv4|probe-lan-ipv6) [ ! -e "$TMP/probe-active" ] && has "Owner에게 알리세요" && has "orbctl stop && orbctl start";;
      probe-lsof-error|probe-lsof-malformed|probe-malformed-row) logged 'sudo -n python3 -c' && [ ! -e "$TMP/probe-active" ] && has 'lsof -nP -iTCP:15034 -sTCP:LISTEN 직접 확인' && ! has 'orbctl stop';;
      probe-owner|probe-interrupt|probe-start-fail|probe-guest-query) logged 'sudo -n python3 -c' && [ ! -e "$TMP/probe-active" ];;
      probe-cleanup) [ -e "$TMP/probe-active" ];;
      zip-candidates) logged 'agent-app-leak (1).zip';;
      *) return 0;;
    esac
  }
  if [ "$name" = ready ]; then
    if ! bootstrap_assertions; then
      result "$CASE" false
      return
    fi
    rm -f "$TMP/probe-stop"
    run_bootstrap "$inputs"
  fi
  result "$CASE" bootstrap_assertions
}

case $1 in
  legacy-1)
scenario normal 0 '[PASS] 게스트 아키텍처: x86_64 (amd64)'
    ;;
  legacy-2)
run_demo
cp "$OUT" "$TMP/first-output"
cp "$LOG" "$TMP/first-calls"
run_demo
repeat_same() { expect 0 '[DONE]' && cmp -s "$OUT" "$TMP/first-output" && cmp -s "$LOG" "$TMP/first-calls"; }
result '2회 반복 실행 동일' repeat_same
    ;;
  legacy-3)
scenario arm64 0 '[PASS] 게스트 아키텍처: aarch64 (arm64)'
    ;;
  legacy-4)
mv "$STUBS/orbctl" "$TMP/orbctl"
CASE=orb-missing; run_demo
orb_missing() { expect 1 '[FAIL] orbctl' && [ ! -s "$LOG" ]; }
result 'OrbStack 없음' orb_missing
    ;;
  legacy-5)
mv "$STUBS/orbctl" "$FAKE_HOME/.orbstack/bin/orbctl"
scenario fallback-path 0 '[PASS] orbctl'
mv "$FAKE_HOME/.orbstack/bin/orbctl" "$STUBS/orbctl"
    ;;
  legacy-6)
CASE=orb-stopped; run_demo
orb_stopped() { expect 1 '[FAIL] OrbStack 상태' && no_guest; }
result 'OrbStack 정지' orb_stopped
    ;;
  legacy-7)
CASE=machine-missing; run_demo
machine_missing() { expect 1 '[FAIL] Machine' && no_guest; }
result 'Machine 없음' machine_missing
    ;;
  legacy-8)
CASE=machine-stopped; run_demo
machine_stopped() { expect 1 '[FAIL] Machine' && no_guest && has '[SKIP] 게스트 OS'; }
result 'Machine 정지: orbctl run 0회' machine_stopped
    ;;
  legacy-9)
CASE=hostname-wrong; run_demo
wrong_host() { expect 1 '[FAIL] 게스트 hostname' && [ "$(grep -c '^orbctl run ' "$LOG")" -eq 1 ]; }
result 'hostname 불일치: 후속 게스트 조회 없음' wrong_host
    ;;
  legacy-10)
scenario host-linux 1 '[FAIL] 호스트 OS/아키텍처'
    ;;
  legacy-11)
scenario guest-other-os 1 '[FAIL] 게스트 OS'
    ;;
  legacy-12)
scenario arch-invalid 1 '[FAIL] 게스트 아키텍처'
    ;;
  legacy-13)
scenario user-missing 1 '[FAIL] agent-runner 계정'
    ;;
  legacy-14)
scenario missing-tool 1 '[FAIL] 게스트 도구'
    ;;
  legacy-15)
CASE=tool-mismatch; run_demo
other_tool() { expect 1 '[FAIL] 배포 도구 monitor.sh' && logged 'check-env.sh --paths-only --as agent-runner' && has '[PASS] Mac tcp/15034'; }
result '도구 불일치 및 나머지 점검 지속' other_tool
    ;;
  legacy-16)
CASE=checker-mismatch; run_demo
checker_mismatch() { expect 1 '[FAIL] 배포 도구 check-env.sh' && ! logged 'check-env.sh --paths-only' && has '[SKIP] check-env'; }
result 'check-env 해시 불일치 시 실행 생략' checker_mismatch
    ;;
  legacy-17)
scenario binary-mismatch 1 '[FAIL] 게스트 바이너리 SHA-256'
    ;;
  legacy-18)
CASE=check-env-fail; run_demo
check_env_fail() { expect 1 '[FAIL] check-env: 종료 코드 1' && has '[ERROR] VALUE required variable missing' && has '[PASS] 게스트 tcp/15034'; }
result 'check-env 실패 및 ERROR 표시' check_env_fail
    ;;
  legacy-19)
CASE=guest-port; run_demo
guest_port() { expect 1 '[FAIL] 게스트 tcp/15034' && [ "$(grep -Fc '[ERROR] PORT tcp/15034 is already LISTEN' "$OUT")" -eq 1 ]; }
result '게스트 포트 점유: 오류 한 번 표시' guest_port
    ;;
  legacy-20)
CASE=perm-bad; run_demo
perm_bad() { expect 1 '[FAIL] 실행 파일 권한: 조건 불일치 또는 확인 실패: /opt/agent-app/bin/supervise.py' && ! logged 'check-env.sh --paths-only' && has '[SKIP] check-env'; }
result '권한 불일치 시 check-env 실행 생략' perm_bad
    ;;
  legacy-21)
scenario perm-empty 1 '[FAIL] 실행 파일 권한'
    ;;
  legacy-22)
scenario perm-error 1 '[FAIL] 실행 파일 권한'
    ;;
  legacy-23)
scenario port-unverified 1 '[FAIL] 게스트 tcp/15034'
    ;;
  legacy-24)
scenario app-running 1 '[FAIL] 제공 앱 프로세스: 실행 중인 앱 발견'
    ;;
  legacy-25)
scenario pgrep-error 1 '[FAIL] 제공 앱 프로세스: pgrep 확인 실패'
    ;;
  legacy-26)
scenario lan-true 1 'Owner 결정 사항, docs/hands-on-guide.md §0'
    ;;
  legacy-27)
scenario lan-missing 1 '[FAIL] LAN 포트 노출'
    ;;
  legacy-28)
scenario lan-error 1 '[FAIL] LAN 포트 노출'
    ;;
  legacy-29)
scenario lan-invalid 1 '[FAIL] LAN 포트 노출'
    ;;
  legacy-30)
scenario mac-port 1 '[FAIL] Mac tcp/15034: LISTEN 발견'
    ;;
  legacy-31)
scenario lsof-error 1 '[FAIL] Mac tcp/15034: lsof 확인 실패'
    ;;
  legacy-32)
scenario zip-missing 0 '[SKIP] 제공 ZIP SHA-256' --zip "$TMP/no such ZIP"
    ;;
  legacy-33)
printf 'wrong ZIP fixture\n' >"$TMP/wrong ZIP"
scenario zip-mismatch 1 '[FAIL] 제공 ZIP SHA-256' --zip "$TMP/wrong ZIP"
    ;;
  legacy-34)
CASE=sudo-fail; run_demo
sudo_fail() { expect 1 '[FAIL] 게스트 sudo' && has '[SKIP] check-env' && ! logged 'check-env.sh --paths-only' && has '[PASS] Mac tcp/15034'; }
result 'sudo 불가' sudo_fail
    ;;
  legacy-35)
scenario create-alone 2 '--create-machine은 --setup과 함께' --create-machine
    ;;
  legacy-36)
scenario unknown-option 2 '알 수 없는 옵션' --unknown
    ;;
  legacy-37)
scenario missing-value 2 '파일 경로가 필요합니다' --zip
    ;;
  legacy-38)
scenario key-missing 2 '--key-file 파일이 없습니다' --key-file "$TMP/no key"
    ;;
  legacy-39)
CASE=help; run_demo --help
help_ok() { [ "$RC" -eq 0 ] && has '사용법:' && [ ! -s "$LOG" ]; }
result 'help' help_ok
    ;;
  legacy-40)
cp "$ZIP" "$TMP/explicit ZIP"
cp "$KEY" "$TMP/explicit key"
CASE=setup; run_demo --setup --create-machine --zip "$TMP/explicit ZIP" --key-file "$TMP/explicit key"
setup_args() {
  expect 0 '[PASS] 환경 준비' &&
  [ "$(head -1 "$LOG")" = "setup <--zip> <$TMP/explicit ZIP> <--key-file> <$TMP/explicit key> <--create-machine>" ]
}
result 'setup 명시 인자 전달 및 선행 호출' setup_args
    ;;
  legacy-41)
CASE=setup; run_demo --setup
setup_defaults() { expect 0 '[PASS] 환경 준비' && [ "$(head -1 "$LOG")" = "setup <--zip> <$ZIP> <--key-file> <$KEY>" ]; }
result 'setup 기본 ZIP 및 키' setup_defaults
    ;;
  legacy-42)
mv "$KEY" "$TMP/saved-key"
CASE=setup; run_demo --setup
setup_no_key() { expect 0 '[PASS] 환경 준비' && [ "$(head -1 "$LOG")" = "setup <--zip> <$ZIP>" ]; }
result 'setup 기본 키 없는 경우 생략' setup_no_key
    ;;
  legacy-43)
CASE=setup-fail; run_demo --setup
setup_fail() { expect 1 'setup-lab.sh 종료 코드 7' && has 'stub setup failure' && ! logged orbctl && ! has '호스트 OS'; }
result 'setup 실패 시 점검 중단' setup_fail
    ;;
  bootstrap-*) bootstrap_case "${1#bootstrap-}";;
  *) exit 2;;
esac

# 허용 목록에 없는 모든 orbctl 호출은 stub이 UNEXPECTED로 기록한다.
# 해시/pgrep argv에는 앱 경로가 등장하지만 실행 명령으로 등장하면 실패한다.
safe_calls() {
  ! grep -Eq 'UNEXPECTED|orbctl (config set|start|create)|--approved-app-run|orbctl run -m [^ ]+ (mkdir|cp|tee|install|rm|systemctl|/opt/agent-app/agent-leak-app)( |$)' "$ALL_LOG"
}
if [[ $1 = legacy-* ]] && ! safe_calls; then
  echo "FAIL legacy call safety"
  exit 1
fi
if grep -Eq 'UNEXPECTED|--approved-app-run|orbctl run -m [^ ]+ /opt/agent-app/agent-leak-app( |$)' "$ALL_LOG"; then
  echo "FAIL forbidden or unexpected call"
  exit 1
fi

printf '%s passed, %s failed\n' "$PASSED" "$FAILED"
[ "$FAILED" -eq 0 ]
