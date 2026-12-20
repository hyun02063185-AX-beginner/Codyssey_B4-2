#!/bin/bash
# prepare-demo.sh stub 시험. OrbStack, 제공 앱, 네트워크를 사용하지 않는다.
set -uo pipefail
export LC_ALL=C
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P) || exit 1
TMP=$(mktemp -d "${TMPDIR:-/tmp}/b42-prepare-test.XXXXXX") || exit 1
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
cp "$REPO/scripts/prepare-demo.sh" "$FIXTURE/scripts/" || exit 1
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
for tool in bash dirname awk grep; do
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
printf 'setup' >>"$LOG"
printf ' <%s>' "$@" >>"$LOG"
printf '\n' >>"$LOG"
if [ "$CASE" = setup-fail ]; then echo "stub setup failure"; exit 7; fi
exit 0
STUB
} >"$FIXTURE/scripts/setup-lab.sh"

cat >"$STUBS/uname" <<'STUB'
#!/bin/bash
case $1 in
  -s) if [ "$CASE" = host-linux ]; then echo Linux; else echo Darwin; fi;;
  -m) if [ "$CASE" = arm64 ]; then echo arm64; else echo x86_64; fi;;
  *) exit 99;;
esac
STUB

cat >"$STUBS/lsof" <<'STUB'
#!/bin/bash
[ "$*" = "-nP -iTCP:15034 -sTCP:LISTEN" ] || exit 99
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
    if [ "$CASE" = orb-stopped ]; then echo Stopped; else echo Running; fi;;
  "info b4-2-lab")
    [ "$CASE" != machine-missing ] || exit 1
    if [ "$CASE" = machine-stopped ]; then echo "State: stopped"
    else echo "State: running"; fi;;
  "config show")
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
      binary-mismatch) echo "$ARM_SHA  /opt/agent-app/agent-leak-app";;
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
  *) echo "UNEXPECTED orbctl $*" >>"$LOG"; exit 99;;
esac
exit 0
STUB
chmod +x "$STUBS/uname" "$STUBS/lsof" "$STUBS/orbctl" || exit 1
export LOG FIXTURE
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

scenario normal 0 '[PASS] 게스트 아키텍처: x86_64 (amd64)'
cp "$OUT" "$TMP/first-output"
cp "$LOG" "$TMP/first-calls"
run_demo
repeat_same() { expect 0 '[DONE]' && cmp -s "$OUT" "$TMP/first-output" && cmp -s "$LOG" "$TMP/first-calls"; }
result '2회 반복 실행 동일' repeat_same
scenario arm64 0 '[PASS] 게스트 아키텍처: aarch64 (arm64)'

mv "$STUBS/orbctl" "$TMP/orbctl"
CASE=orb-missing; run_demo
orb_missing() { expect 1 '[FAIL] orbctl' && [ ! -s "$LOG" ]; }
result 'OrbStack 없음' orb_missing
mv "$TMP/orbctl" "$FAKE_HOME/.orbstack/bin/orbctl"
scenario fallback-path 0 '[PASS] orbctl'
mv "$FAKE_HOME/.orbstack/bin/orbctl" "$STUBS/orbctl"

CASE=orb-stopped; run_demo
orb_stopped() { expect 1 '[FAIL] OrbStack 상태' && no_guest; }
result 'OrbStack 정지' orb_stopped
CASE=machine-missing; run_demo
machine_missing() { expect 1 '[FAIL] Machine' && no_guest; }
result 'Machine 없음' machine_missing
CASE=machine-stopped; run_demo
machine_stopped() { expect 1 '[FAIL] Machine' && no_guest && has '[SKIP] 게스트 OS'; }
result 'Machine 정지: orbctl run 0회' machine_stopped
CASE=hostname-wrong; run_demo
wrong_host() { expect 1 '[FAIL] 게스트 hostname' && [ "$(grep -c '^orbctl run ' "$LOG")" -eq 1 ]; }
result 'hostname 불일치: 후속 게스트 조회 없음' wrong_host

scenario host-linux 1 '[FAIL] 호스트 OS/아키텍처'
scenario guest-other-os 1 '[FAIL] 게스트 OS'
scenario arch-invalid 1 '[FAIL] 게스트 아키텍처'
scenario user-missing 1 '[FAIL] agent-runner 계정'
scenario missing-tool 1 '[FAIL] 게스트 도구'
CASE=tool-mismatch; run_demo
other_tool() { expect 1 '[FAIL] 배포 도구 monitor.sh' && logged 'check-env.sh --paths-only --as agent-runner' && has '[PASS] Mac tcp/15034'; }
result '도구 불일치 및 나머지 점검 지속' other_tool
CASE=checker-mismatch; run_demo
checker_mismatch() { expect 1 '[FAIL] 배포 도구 check-env.sh' && ! logged 'check-env.sh --paths-only' && has '[SKIP] check-env'; }
result 'check-env 해시 불일치 시 실행 생략' checker_mismatch
scenario binary-mismatch 1 '[FAIL] 게스트 바이너리 SHA-256'
CASE=check-env-fail; run_demo
check_env_fail() { expect 1 '[FAIL] check-env: 종료 코드 1' && has '[ERROR] VALUE required variable missing' && has '[PASS] 게스트 tcp/15034'; }
result 'check-env 실패 및 ERROR 표시' check_env_fail
CASE=guest-port; run_demo
guest_port() { expect 1 '[FAIL] 게스트 tcp/15034' && [ "$(grep -Fc '[ERROR] PORT tcp/15034 is already LISTEN' "$OUT")" -eq 1 ]; }
result '게스트 포트 점유: 오류 한 번 표시' guest_port
CASE=perm-bad; run_demo
perm_bad() { expect 1 '[FAIL] 실행 파일 권한: 조건 불일치 또는 확인 실패: /opt/agent-app/bin/supervise.py' && ! logged 'check-env.sh --paths-only' && has '[SKIP] check-env'; }
result '권한 불일치 시 check-env 실행 생략' perm_bad
scenario perm-empty 1 '[FAIL] 실행 파일 권한'
scenario perm-error 1 '[FAIL] 실행 파일 권한'
scenario port-unverified 1 '[FAIL] 게스트 tcp/15034'
scenario app-running 1 '[FAIL] 제공 앱 프로세스: 실행 중인 앱 발견'
scenario pgrep-error 1 '[FAIL] 제공 앱 프로세스: pgrep 확인 실패'
scenario lan-true 1 'Owner 결정 사항, docs/hands-on-guide.md §0'
scenario lan-missing 1 '[FAIL] LAN 포트 노출'
scenario lan-error 1 '[FAIL] LAN 포트 노출'
scenario lan-invalid 1 '[FAIL] LAN 포트 노출'
scenario mac-port 1 '[FAIL] Mac tcp/15034: LISTEN 발견'
scenario lsof-error 1 '[FAIL] Mac tcp/15034: lsof 확인 실패'
scenario zip-missing 0 '[SKIP] 제공 ZIP SHA-256' --zip "$TMP/no such ZIP"
printf 'wrong ZIP fixture\n' >"$TMP/wrong ZIP"
scenario zip-mismatch 1 '[FAIL] 제공 ZIP SHA-256' --zip "$TMP/wrong ZIP"
CASE=sudo-fail; run_demo
sudo_fail() { expect 1 '[FAIL] 게스트 sudo' && has '[SKIP] check-env' && ! logged 'check-env.sh --paths-only' && has '[PASS] Mac tcp/15034'; }
result 'sudo 불가' sudo_fail
scenario create-alone 2 '--create-machine은 --setup과 함께' --create-machine
scenario unknown-option 2 '알 수 없는 옵션' --unknown
scenario missing-value 2 '파일 경로가 필요합니다' --zip
scenario key-missing 2 '--key-file 파일이 없습니다' --key-file "$TMP/no key"
CASE=help; run_demo --help
help_ok() { [ "$RC" -eq 0 ] && has '사용법:' && [ ! -s "$LOG" ]; }
result 'help' help_ok

cp "$ZIP" "$TMP/explicit ZIP"
cp "$KEY" "$TMP/explicit key"
CASE=setup; run_demo --setup --create-machine --zip "$TMP/explicit ZIP" --key-file "$TMP/explicit key"
setup_args() {
  expect 0 '[PASS] 환경 준비' &&
  [ "$(head -1 "$LOG")" = "setup <--zip> <$TMP/explicit ZIP> <--key-file> <$TMP/explicit key> <--create-machine>" ]
}
result 'setup 명시 인자 전달 및 선행 호출' setup_args
CASE=setup; run_demo --setup
setup_defaults() { expect 0 '[PASS] 환경 준비' && [ "$(head -1 "$LOG")" = "setup <--zip> <$ZIP> <--key-file> <$KEY>" ]; }
result 'setup 기본 ZIP 및 키' setup_defaults
mv "$KEY" "$TMP/saved-key"
CASE=setup; run_demo --setup
setup_no_key() { expect 0 '[PASS] 환경 준비' && [ "$(head -1 "$LOG")" = "setup <--zip> <$ZIP>" ]; }
result 'setup 기본 키 없는 경우 생략' setup_no_key
CASE=setup-fail; run_demo --setup
setup_fail() { expect 1 'setup-lab.sh 종료 코드 7' && has 'stub setup failure' && ! logged orbctl && ! has '호스트 OS'; }
result 'setup 실패 시 점검 중단' setup_fail

# 허용 목록에 없는 모든 orbctl 호출은 stub이 UNEXPECTED로 기록한다.
# 해시/pgrep argv에는 앱 경로가 등장하지만 실행 명령으로 등장하면 실패한다.
safe_calls() {
  ! grep -Eq 'UNEXPECTED|orbctl (config set|start|create)|--approved-app-run|orbctl run -m [^ ]+ (mkdir|cp|tee|install|rm|systemctl|/opt/agent-app/agent-leak-app)( |$)' "$ALL_LOG"
}
result '호출 기록 안전성 (stdin, 쓰기 명령, config set, 앱 실행 없음)' safe_calls

printf '%s passed, %s failed\n' "$PASSED" "$FAILED"
[ "$FAILED" -eq 0 ]
