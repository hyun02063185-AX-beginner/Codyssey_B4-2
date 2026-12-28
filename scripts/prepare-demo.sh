#!/bin/bash
# prepare-demo.sh - B4-2 시연 전 점검. 환경 준비는 setup-lab.sh에 위임한다.
set -uo pipefail
export LC_ALL=C

readonly MACHINE=b4-2-lab
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P) || exit 1
ZIP="$HOME/Downloads/agent-app-leak.zip"
KEY=""; SETUP=0; CREATE=0; BOOTSTRAP=0; ZIP_EXPLICIT=0
PASS=0; FAIL=0; SKIP=0
path_added=""

usage() {
  echo "사용법: scripts/prepare-demo.sh [--bootstrap | --setup [--create-machine]] [--zip FILE] [--key-file FILE] [-h|--help]"
  echo "--bootstrap은 새 Mac에서도 시연 환경을 준비하고 전달 경로를 확인합니다."
  echo "기본값은 읽기 전용 점검입니다. --setup은 setup-lab.sh로 환경을 준비합니다."
}
bad_usage() { echo "$1" >&2; usage >&2; exit 2; }
pass() { printf '[PASS] %s: %s\n' "$1" "$2"; PASS=$((PASS+1)); }
fail() { printf '[FAIL] %s: %s\n       해결: %s\n' "$1" "$2" "$3"; FAIL=$((FAIL+1)); }
skip() { printf '[SKIP] %s: %s\n' "$1" "$2"; SKIP=$((SKIP+1)); }

# --bootstrap may appear after --key-file; determine its presence before parsing.
for option in "$@"; do
  [ "$option" != --bootstrap ] || BOOTSTRAP=1
done
while [ $# -gt 0 ]; do
  case $1 in
    --bootstrap) BOOTSTRAP=1; shift;;
    --setup) SETUP=1; shift;;
    --create-machine) CREATE=1; shift;;
    --zip|--key-file)
      [ $# -ge 2 ] && [ -n "$2" ] && [[ $2 != -* ]] || bad_usage "$1 파일 경로가 필요합니다."
      if [ "$1" = --zip ]; then ZIP=$2; ZIP_EXPLICIT=1
      else
        [ "$BOOTSTRAP" -eq 1 ] || [ -f "$2" ] || bad_usage "--key-file 파일이 없습니다."
        KEY=$2
      fi
      shift 2;;
    -h|--help) usage; exit 0;;
    *) bad_usage "알 수 없는 옵션: $1";;
  esac
done
[ "$BOOTSTRAP" -eq 0 ] || { [ "$SETUP" -eq 0 ] && [ "$CREATE" -eq 0 ]; } || bad_usage "--bootstrap은 --setup/--create-machine과 함께 사용할 수 없습니다."
[ "$CREATE" -eq 0 ] || [ "$SETUP" -eq 1 ] || bad_usage "--create-machine은 --setup과 함께 사용하세요."
if [ "$BOOTSTRAP" -eq 0 ] && [ -z "$KEY" ] && [ -e "$HOME/b42-private/secret.key" ]; then
  KEY="$HOME/b42-private/secret.key"
  [ -f "$KEY" ] || bad_usage "기본 키 경로가 일반 파일이 아닙니다."
fi

# GUI 설치 후 PATH에 orbctl이 없을 수 있다.
if [ "$BOOTSTRAP" -eq 0 ]; then
  command -v orbctl >/dev/null 2>&1 || export PATH="$PATH:$HOME/.orbstack/bin"
fi
orb() { orbctl "$@" </dev/null; }
guest() { orb run -m "$MACHINE" "$@"; }

run_setup() {
  set -- --zip "$ZIP"
  [ -z "$KEY" ] || set -- "$@" --key-file "$KEY"
  [ "$CREATE" -eq 0 ] || set -- "$@" --create-machine
  bash "$REPO/scripts/setup-lab.sh" "$@" </dev/null
}

# setup-lab.sh의 상수를 읽기만 한다. 스크립트를 source하지 않는다.
expected_sha() {
  local value
  value=$(awk -F= -v key="$1" '$1 == key { sub(/\r$/, "", $2); print $2 }' "$REPO/scripts/setup-lab.sh") || return 1
  [[ $value =~ ^[0-9a-f]{64}$ ]] || return 1
  printf '%s\n' "$value"
}
host_sha() {
  local value
  [ -f "$1" ] && [ -r "$1" ] || return 1
  value=$(shasum -a 256 <"$1") || return 1
  printf '%s\n' "${value%% *}"
}

check_readonly() {
# 호스트에서 필요한 명령은 읽기 전용 점검에도 사용한다.
host_os=$(uname -s 2>/dev/null) || host_os=미확인
host_arch=$(uname -m 2>/dev/null) || host_arch=미확인
case "$host_os/$host_arch" in
  Darwin/x86_64|Darwin/arm64) pass "호스트 OS/아키텍처" "macOS $host_arch";;
  *) fail "호스트 OS/아키텍처" "$host_os $host_arch" "교육장 macOS의 일반 터미널에서 실행하세요.";;
esac
missing=""
for tool in uname dirname awk grep shasum lsof; do
  command -v "$tool" >/dev/null 2>&1 || missing="$missing $tool"
done
if [ -z "$missing" ]; then pass "호스트 명령" "필요한 명령 확인 완료"
else fail "호스트 명령" "누락:$missing" "해당 명령을 사용할 수 있는 macOS 터미널에서 다시 실행하세요."; fi

if [ ! -e "$ZIP" ]; then
  skip "제공 ZIP SHA-256" "파일 없음 (게스트에 이미 배치되었다면 시연 가능)"
elif want=$(expected_sha ZIP_SHA) && got=$(host_sha "$ZIP" 2>/dev/null) && [ "$got" = "$want" ]; then
  pass "제공 ZIP SHA-256" "기대값과 일치"
else
  fail "제공 ZIP SHA-256" "해시 불일치 또는 확인 실패" "제공 ZIP과 setup-lab.sh를 확인하고 올바른 ZIP을 지정하세요."
fi

# running 확인 전에는 게스트 명령을 호출하지 않는다.
orb_ready=0; guest_ready=0
if command -v orbctl >/dev/null 2>&1; then
  pass "orbctl" "명령 사용 가능"
  if status=$(orb status 2>/dev/null) && [ "$status" = Running ]; then
    pass "OrbStack 상태" "Running"
    orb_ready=1
  else
    fail "OrbStack 상태" "Running 확인 실패" "OrbStack을 시작하고 일반 호스트 터미널에서 다시 확인하세요."
  fi
else
  fail "orbctl" "명령을 찾을 수 없음" "OrbStack 설치 및 PATH를 확인하세요."
  skip "OrbStack 상태" "orbctl 사용 불가"
fi

if [ "$orb_ready" -eq 1 ]; then
  if info=$(orb info "$MACHINE" 2>/dev/null); then
    if printf '%s\n' "$info" | grep -Eq '^State:[[:blank:]]*running[[:blank:]]*$'; then
      pass "Machine" "$MACHINE running"
      if hostname=$(guest hostname 2>/dev/null) && [ "$hostname" = "$MACHINE" ]; then
        pass "게스트 hostname" "$MACHINE"
        guest_ready=1
      else
        fail "게스트 hostname" "$MACHINE 확인 실패" "전용 Machine의 hostname을 확인하세요."
      fi
    else
      fail "Machine" "$MACHINE running 상태가 아님" "--setup 또는 Owner의 Machine 시작 후 다시 확인하세요."
      skip "게스트 hostname" "Machine running 미확인"
    fi
  else
    fail "Machine" "$MACHINE 정보 조회 실패" "Machine이 없다면 bash scripts/prepare-demo.sh --bootstrap (또는 --setup --create-machine)을 사용하세요."
    skip "게스트 hostname" "Machine 정보 조회 실패"
  fi
else
  skip "Machine" "OrbStack Running 미확인"
  skip "게스트 hostname" "OrbStack Running 미확인"
fi

if [ "$guest_ready" -eq 1 ]; then
  if os=$(guest cat /etc/os-release 2>/dev/null) &&
     printf '%s\n' "$os" | grep -Eq '^ID=(ubuntu|"ubuntu")$'; then
    pass "게스트 OS" "Ubuntu"
  else
    fail "게스트 OS" "Ubuntu 확인 실패" "b4-2-lab의 Ubuntu 환경을 확인하세요."
  fi

  arch=$(guest uname -m 2>/dev/null) || arch=""
  arch_key=""
  case $arch in
    x86_64) arch_key=X86_SHA; pass "게스트 아키텍처" "x86_64 (amd64)";;
    aarch64) arch_key=ARM_SHA; pass "게스트 아키텍처" "aarch64 (arm64)";;
    *) fail "게스트 아키텍처" "지원 아키텍처 확인 실패" "x86_64 또는 aarch64 Ubuntu 환경을 확인하세요.";;
  esac

  sudo_ok=0
  if guest sudo -n true >/dev/null 2>&1; then
    pass "게스트 sudo" "sudo -n 사용 가능"
    sudo_ok=1
  else
    fail "게스트 sudo" "sudo -n 사용 불가" "게스트의 비대화형 sudo 권한을 확인하세요."
  fi
  if guest id agent-runner >/dev/null 2>&1; then
    pass "agent-runner 계정" "계정 존재"
  else
    fail "agent-runner 계정" "계정 확인 실패" "--setup으로 환경을 준비하세요."
  fi

  if missing=$(guest sh -c 'for tool in ps top ss pstree python3 pgrep; do command -v "$tool" >/dev/null || printf "%s " "$tool"; done' 2>/dev/null) &&
     [ -z "$missing" ]; then
    pass "게스트 도구" "ps top ss pstree python3 pgrep 확인 완료"
  else
    fail "게스트 도구" "누락 또는 확인 실패: $missing" "--setup 후 게스트 도구 설치 상태를 확인하세요."
  fi

  if [ "$sudo_ok" -eq 0 ] || [ -z "$arch_key" ]; then
    skip "게스트 바이너리 SHA-256" "sudo 또는 아키텍처 미확인"
  elif want=$(expected_sha "$arch_key") &&
       got=$(guest sudo -n sha256sum /opt/agent-app/agent-leak-app 2>/dev/null) &&
       [ "${got%% *}" = "$want" ]; then
    pass "게스트 바이너리 SHA-256" "아키텍처의 기대값과 일치"
  else
    fail "게스트 바이너리 SHA-256" "해시 불일치 또는 확인 실패" "바이너리 상태를 확인하고 --setup으로 준비하세요."
  fi

  # guest-setup.sh의 TOOLS와 같은 배포 경로. 모든 파일을 비교한다.
  check_env_ok=0
  for src in bin/monitor.sh bin/run-agent.sh bin/check-env.sh bin/supervise.py \
             tests/fake-agent.py tests/monitor-selftest.sh tests/exec-fail-fixture; do
    case $src in
      bin/*) dst="/opt/agent-app/$src";;
      tests/*) dst="/opt/agent-lab/$src";;
    esac
    if want=$(host_sha "$REPO/$src" 2>/dev/null) &&
       [[ $want =~ ^[0-9a-f]{64}$ ]] &&
       got=$(guest sha256sum "$dst" 2>/dev/null) && [ "${got%% *}" = "$want" ]; then
      pass "배포 도구 ${src##*/}" "저장소 SHA-256과 일치"
      [ "$src" != bin/check-env.sh ] || check_env_ok=1
    else
      fail "배포 도구 ${src##*/}" "해시 불일치 또는 확인 실패" "--setup으로 도구를 다시 배포하세요."
    fi
  done

  # run-agent.sh와 같은 조건: root 소유, group/other 쓰기 금지, 링크가 아닌 실행 파일.
  perm_ok=0
  perm_probe='A=/opt/agent-app
owned() { case "$(stat -c "%U %a" "$1")" in "root "*[0-7][0145][0145]) ;; *) return 1;; esac; }
for p in /opt "$A" "$A/bin"; do [ -d "$p" ] && [ ! -L "$p" ] && owned "$p" || printf "%s " "$p"; done
for p in "$A/agent-leak-app" "$A/bin/monitor.sh" "$A/bin/run-agent.sh" "$A/bin/check-env.sh" "$A/bin/supervise.py"; do
  [ -f "$p" ] && [ ! -L "$p" ] && [ -x "$p" ] && owned "$p" || printf "%s " "$p"
done
echo checked'
  if [ "$sudo_ok" -eq 1 ]; then
    bad=$(guest sudo -n sh -c "$perm_probe" 2>/dev/null) || bad="검사 실행 실패"
    if [ "$bad" = checked ]; then
      pass "실행 파일 권한" "root 소유, 다른 계정 쓰기 불가, 실행 가능"
      perm_ok=1
    else
      fail "실행 파일 권한" "조건 불일치 또는 확인 실패: ${bad% checked}" "소유자와 권한을 확인하고 --setup으로 복구하세요."
    fi
  else
    skip "실행 파일 권한" "sudo 미확인"
  fi

  # 환경, 권한, 키 및 게스트 포트는 검증된 check-env.sh에 위임한다.
  if [ "$perm_ok" -eq 1 ] && [ "$check_env_ok" -eq 1 ]; then
    report=$(guest sudo -n /opt/agent-app/bin/check-env.sh --paths-only --as agent-runner 2>&1)
    rc=$?
    if [ "$rc" -eq 0 ] && ! printf '%s\n' "$report" | grep -q '^\[ERROR\]'; then
      pass "check-env" "종료 코드 0"
    else
      fail "check-env" "종료 코드 $rc 또는 ERROR 발견" "아래 오류를 확인하고 --setup 또는 가이드에 따라 해결하세요."
    fi
    printf '%s\n' "$report" | grep '^\[ERROR\]' | grep -v '^\[ERROR\] PORT ' || true
    if printf '%s\n' "$report" | grep -q '^\[ERROR\] PORT '; then
      fail "게스트 tcp/15034" "check-env 포트 점검 실패" "리스너 또는 ss 오류를 확인하세요."
      printf '%s\n' "$report" | grep '^\[ERROR\] PORT '
    elif printf '%s\n' "$report" | grep -Eq '^\[OK\][[:blank:]]+PORT tcp/15034 is free$'; then
      pass "게스트 tcp/15034" "LISTEN 없음 (check-env)"
    else
      fail "게스트 tcp/15034" "check-env에서 포트 상태를 확인하지 못함" "check-env 오류를 해결한 뒤 다시 점검하세요."
    fi
  else
    skip "check-env" "sudo, 실행 파일 권한 또는 check-env.sh 해시 미확인"
    skip "게스트 tcp/15034" "check-env 실행 불가"
  fi

  guest pgrep -f '^/opt/agent-app/agent-leak-app' >/dev/null 2>&1
  rc=$?
  case $rc in
    1) pass "제공 앱 프로세스" "실행 중인 앱 없음";;
    0) fail "제공 앱 프로세스" "실행 중인 앱 발견" "진행 중인 실습 상태를 확인하고 Owner와 종료 여부를 결정하세요.";;
    *) fail "제공 앱 프로세스" "pgrep 확인 실패 (종료 코드 $rc)" "게스트 프로세스 조회 상태를 확인하세요.";;
  esac
else
  for item in "게스트 OS" "게스트 아키텍처" "게스트 sudo" "agent-runner 계정" "게스트 도구" \
              "게스트 바이너리 SHA-256" "배포 도구 7종" "실행 파일 권한" "check-env" "게스트 tcp/15034" "제공 앱 프로세스"; do
    skip "$item" "running Machine 및 hostname 미확인"
  done
fi

if command -v lsof >/dev/null 2>&1; then
  listeners=$(lsof -nP -iTCP:15034 -sTCP:LISTEN 2>&1)
  rc=$?
  if [ "$rc" -eq 1 ] && [ -z "$listeners" ]; then
    pass "Mac tcp/15034" "LISTEN 없음"
  elif [ "$rc" -eq 0 ] && [ -n "$listeners" ]; then
    fail "Mac tcp/15034" "LISTEN 발견" "리스너의 소유자와 사용 상태를 확인하세요."
  else
    fail "Mac tcp/15034" "lsof 확인 실패 (종료 코드 $rc)" "Mac에서 lsof를 실행할 수 있는지 확인하세요."
  fi
else
  skip "Mac tcp/15034" "lsof 사용 불가"
fi

lan=$(config_value machines.expose_ports_to_lan) || lan=""
case $lan in
  false) pass "LAN 포트 노출" "machines.expose_ports_to_lan: false";;
  true) fail "LAN 포트 노출" "machines.expose_ports_to_lan: true" "Owner 결정 사항, docs/hands-on-guide.md §0";;
  *) fail "LAN 포트 노출" "machines.expose_ports_to_lan 값을 확인할 수 없음" "Owner 결정 사항, docs/hands-on-guide.md §0";;
esac
  [ "$FAIL" -eq 0 ] && [ "$guest_ready" -eq 1 ]
}

config_value() {
  local config
  config=$(orb config show 2>/dev/null) || return 1
  printf '%s\n' "$config" | awk -v key="$1" '{
    line=$0; sub(/^[[:blank:]]*/, "", line)
    i=index(line, ":"); if (i && substr(line, 1, i-1)==key) {
      value=substr(line, i+1); gsub(/^[[:blank:]]+|[[:blank:]]+$/, "", value); print value
    }
  }'
}

finish_readonly() {
  skip "전달 경로 실측" "제공 앱 실행 전에 bash scripts/prepare-demo.sh --bootstrap 또는 docs/hands-on-guide.md §0-1을 수행하세요."
  echo "결과: PASS $PASS / FAIL $FAIL / SKIP $SKIP"
  if [ "$FAIL" -eq 0 ] && [ "$guest_ready" -eq 1 ]; then
    echo "[DONE] 시연 준비 완료"
    echo "다음 문서: docs/peer-review.md"
    echo "이것은 제공 앱 실행 승인이 아님"
    exit 0
  fi
  echo "[STOP] 시연 준비 미완료"
  exit 1
}

auto_step() { printf '[%s/11] %s\n' "$1" "$2"; }
path_hint() {
  [ -z "$path_added" ] || printf 'export PATH=%q:"$PATH"\n' "$path_added"
}
bootstrap_stop() {
  local hint
  hint=$(path_hint)
  if [ -n "$hint" ]; then
    fail "bootstrap" "$1" "$hint"$'\n'"       $2"
  else
    fail "bootstrap" "$1" "$2"
  fi
  echo "결과: PASS $PASS / FAIL $FAIL / SKIP $SKIP"
  echo "[STOP] 시연 준비 미완료"
  exit 1
}
retry='bash scripts/prepare-demo.sh --bootstrap'
approve() {
  local answer
  if [ ! -t 0 ]; then
    echo "터미널 stdin이 없어 승인을 받을 수 없습니다."
    return 1
  fi
  printf '%s [y/N] ' "$1"
  IFS= read -r answer && [[ $answer = y || $answer = Y ]]
}
wait_running() {
  local attempt status
  for ((attempt=0; attempt<30; attempt++)); do
    status=$(orb status 2>/dev/null) && [ "$status" = Running ] && return 0
    sleep 1 </dev/null
  done
  return 1
}
machine_running() {
  local info
  info=$(orb info "$MACHINE" 2>/dev/null) &&
    printf '%s\n' "$info" | grep -Eq '^State:[[:blank:]]*running[[:blank:]]*$'
}
# pgrep 1은 일치 없음, 그 외 오류는 확인 실패로 처리한다.
check_processes() {
  local pattern=$1 found rc
  found=$(guest pgrep -f "$pattern" 2>/dev/null)
  rc=$?
  case $rc in
    0) echo "실행 중인 게스트 작업 PID: $found"; return 1;;
    1) return 0;;
    *) echo "게스트 프로세스 조회 실패 ($rc)"; return 1;;
  esac
}
app_pattern='(^|[ /])(agent-leak-app|run-agent\.sh|supervise\.py)([[:space:]]|$)'
key_path_check() {
  python3 -I -c '
import os, sys
path, repo = map(os.path.abspath, sys.argv[1:])
real = os.path.realpath(path)
if os.path.islink(path) or os.path.commonpath([real, repo]) == repo:
    sys.exit(1)
if not os.path.exists(path) and real != path:
    sys.exit(1)
' "$KEY" "$REPO" </dev/null
}
create_key() {
  # 전달은 파이프만 사용하고, 파일과 디렉터리는 배타적으로 생성한다.
  python3 -I -c '
import os, stat, sys
path, repo = map(os.path.abspath, sys.argv[1:])
if os.path.realpath(path) != path or os.path.commonpath([path, repo]) == repo:
    sys.exit(1)
os.umask(0o077)
parent, name = os.path.split(path)
os.makedirs(parent, mode=0o700, exist_ok=True)
fd = os.open(parent, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
try:
    info = os.fstat(fd)
    if info.st_uid != os.geteuid() or stat.S_IMODE(info.st_mode) & 0o022:
        sys.exit(1)
    keyfd = os.open(name, os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW, 0o600, dir_fd=fd)
    with os.fdopen(keyfd, "wb") as out:
        out.write(sys.stdin.buffer.read())
finally:
    os.close(fd)
' "$KEY" "$REPO" 2>/dev/null
}
prepare_key() {
  local first second attempt folder_fix
  set +x
  export -n first second
  [ -n "$KEY" ] || KEY="$HOME/b42-private/secret.key"
  key_path_check || bootstrap_stop "키 경로가 심볼릭 링크이거나 저장소 내부입니다." "$retry --key-file ~/b42-private/secret.key"
  if [ -e "$KEY" ]; then
    [ -f "$KEY" ] && [ -r "$KEY" ] && grep -q '[^[:space:]]' "$KEY" </dev/null ||
      bootstrap_stop "기존 키 파일이 비어 있거나 읽을 수 없습니다." "파일을 직접 고치거나 옮긴 뒤 $retry"
    echo "기존 키 파일 사용 (내용 미출력)"
    return
  fi
  if machine_running && guest sudo -n test -s /opt/agent-app/api_keys/secret.key >/dev/null 2>&1; then
    KEY=""
    echo "게스트의 기존 키를 사용합니다."
    return
  fi
  [ -t 0 ] || bootstrap_stop "터미널 stdin이 없어 키를 입력할 수 없습니다." "$retry"
  for ((attempt=1; attempt<=3; attempt++)); do
    printf '키 입력 (%s/3): ' "$attempt"
    IFS= read -rs first || break
    echo
    printf '키 다시 입력: '
    IFS= read -rs second || break
    echo
    if [ -z "$first" ] || [[ $first = [[:space:]]* || $first = *[[:space:]] ]] || [ "$first" != "$second" ]; then
      echo "빈 값, 앞뒤 공백 또는 입력 불일치입니다."
      continue
    fi
    if [ "$((${#first}+1))" -ne 19 ]; then
      echo "공개된 파일 크기(줄바꿈 포함 19 bytes)와 다릅니다."
      approve "계속할까요?" || bootstrap_stop "키 생성 거부" "$retry"
    fi
    if (umask 077; printf '%s\n' "$first" | create_key); then
      unset first second
      echo "새 키 파일 생성"
      return
    fi
    printf -v folder_fix 'chmod 700 %q' "$(dirname -- "$KEY")"
    bootstrap_stop "키 파일 생성 실패 (기존 파일 또는 디렉터리 소유자·권한 확인)" "본인 소유 폴더라면 $folder_fix 실행 후 $retry"
  done
  bootstrap_stop "키 입력 실패" "$retry"
}

restart_if_safe() {
  local running machines containers k8s blocked=0
  echo "OrbStack 전체 재시작 전 실행 중인 작업을 확인합니다."
  if running=$(orb list -r -q 2>/dev/null); then
    machines=$(printf '%s\n' "$running" | awk 'NF && $0 != "b4-2-lab"')
    if [ -n "$machines" ]; then echo "다른 Machine: $machines"; blocked=1; fi
  else echo "Machine 목록 조회 실패"; running=""; blocked=1; fi
  if containers=$(DOCKER_HOST="unix://$HOME/.orbstack/run/docker.sock" docker ps -q </dev/null 2>/dev/null); then
    if [ -n "$containers" ]; then echo "실행 중 컨테이너: $containers"; blocked=1; fi
  else echo "컨테이너 조회 실패"; blocked=1; fi
  k8s=$(config_value k8s.enable) || k8s=""
  case $k8s in false) ;; true) echo "k8s.enable: true"; blocked=1;; *) echo "Kubernetes 설정 조회 실패"; blocked=1;; esac
  # 목록에 현재 Machine이 들어 있을 때만 게스트로 접근한다.
  if printf '%s\n' "$running" | grep -Fxq "$MACHINE"; then
    check_processes "$app_pattern|(^|[ /])fake-agent\.py([[:space:]]|$)" || blocked=1
  fi
  [ "$blocked" -eq 0 ] || bootstrap_stop "재시작 안전 확인 실패" "다른 작업을 확인하고 종료한 뒤 orbctl stop && orbctl start && $retry"
  approve "OrbStack 전체를 재시작할까요?" ||
    bootstrap_stop "재시작 거부" "orbctl stop && orbctl start && $retry"
  orb stop && orb start && wait_running ||
    bootstrap_stop "OrbStack 재시작 실패" "orbctl start 후 $retry"
  echo "OrbStack 재시작 완료 (Running)"
}

probe_ss() { guest sudo -n ss -H -ltnp 'sport = :15034'; }
mac_sample() {
  local output rc verdict
  output=$(lsof -nP -iTCP:15034 -sTCP:LISTEN </dev/null 2>&1)
  rc=$?
  if [ "$rc" -eq 1 ] && [ -z "$output" ]; then
    echo "Mac: 전달 없음"
    return 0
  fi
  if [ "$rc" -ne 0 ] || [ -z "$output" ]; then
    echo "Mac lsof 확인 실패 ($rc)"
    return 1
  fi
  verdict=$(printf '%s\n' "$output" | awk '
    NR==1 { if ($9!="NAME") bad=1; next }
    NF!=10 || $10!="(LISTEN)" { bad=1; next }
    $9=="127.0.0.1:15034" || $9=="[::1]:15034" { next }
    $9 ~ /^(\*|[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+|\[[0-9a-fA-F:.]*:[0-9a-fA-F:.]*(%[[:alnum:]_.-]+)?\]):15034$/ { lan=1; next }
    { bad=1 }
    END {
      if (lan) print "lan"
      else if (bad || NR<2) print "bad"
      else print "ok"
    }') || verdict=bad
  case $verdict in
    ok) echo "Mac: 루프백 전달"; return 0;;
    lan) echo "Mac: LAN 노출"; return 2;;
    *) echo "Mac: lsof 출력 해석 실패"; return 1;;
  esac
}
# 표식은 이번 실행마다 새로 만들며, pidfd로 PID 재사용 중 오종료를 막는다.
probe_kill() {
  guest sudo -n python3 -c '
import os, signal, sys
marker = sys.argv[1].encode()
expected = sys.argv[2]
for name in [expected] if expected else os.listdir("/proc"):
    if not name.isdigit():
        continue
    try:
        fd = os.pidfd_open(int(name))
    except ProcessLookupError:
        continue
    try:
        try:
            with open("/proc/" + name + "/cmdline", "rb") as stream:
                args = stream.read().split(b"\0")
        except (FileNotFoundError, ProcessLookupError):
            continue
        if len(args) >= 5 and args[0] == b"python3" and args[1] == b"-c" and args[-2] == marker:
            try:
                signal.pidfd_send_signal(fd, signal.SIGTERM)
            except ProcessLookupError:
                pass
    finally:
        os.close(fd)
' "$probe_marker" "${probe_pid:-}"
}
probe_cleanup() {
  local attempt sockets mac rc
  [ -n "${probe_dir:-}" ] || return 0
  # 실행 직후 신호가 도착해도 표식으로 찾고, 정리될 때까지 재확인한다.
  for ((attempt=0; attempt<10; attempt++)); do
    probe_kill >/dev/null 2>&1 || break
    sockets=$(probe_ss 2>/dev/null) || break
    mac=$(lsof -nP -iTCP:15034 -sTCP:LISTEN </dev/null 2>&1)
    rc=$?
    if [ -z "$sockets" ] && [ "$rc" -eq 1 ] && [ -z "$mac" ] &&
       { [ -z "$probe_job" ] || ! kill -0 "$probe_job" 2>/dev/null; }; then
      [ -z "$probe_job" ] || wait "$probe_job" 2>/dev/null || true
      rm -rf -- "$probe_dir"
      probe_dir=""
      return 0
    fi
    sleep 1 </dev/null
  done
  echo "가짜 리스너 정리 확인 실패 (timeout 60 안전장치 유지)."
  return 1
}
probe_exit() {
  local rc=$?
  trap - EXIT
  if ! probe_cleanup; then
    if [ -n "$path_added" ]; then
      printf '해결: '
      path_hint
      echo "       60초 후 포트 상태를 확인하고 $retry"
    else
      echo "해결: 60초 후 포트 상태를 확인하고 $retry"
    fi
    echo "[STOP] 시연 준비 미완료"
    rc=1
  fi
  [ -z "${probe_dir:-}" ] || rm -rf -- "$probe_dir"
  exit "$rc"
}
port_probe() {
  local sockets pid attempt sample_rc
  echo "게스트 0.0.0.0:15034에 가짜 Python 리스너를 최대 60초 열고 데이터는 송신하지 않습니다. 제공 앱은 실행하지 않습니다."
  approve "포트 전달 경로를 확인할까요?" || bootstrap_stop "포트 점검 거부" "$retry"
  [ "$(config_value machines.expose_ports_to_lan)" = false ] ||
    bootstrap_stop "LAN 설정 재확인 실패" "$retry"
  sockets=$(probe_ss) && [ -z "$sockets" ] ||
    bootstrap_stop "게스트 포트가 비어 있지 않거나 조회 실패" "orbctl run -m b4-2-lab ss -H -ltn 'sport = :15034'"
  probe_dir=$(mktemp -d </dev/null) || bootstrap_stop "임시 디렉터리 생성 실패" "$retry"
  probe_marker="b42-port-probe-${probe_dir##*/}-$$"
  probe_pid=""
  probe_job=""
  : >"$probe_dir/pid"
  trap probe_exit EXIT
  trap 'bootstrap_stop "포트 점검 중단" "$retry"' INT TERM HUP
  guest timeout 60 python3 -c 'import os,socket,time; s=socket.socket(); s.bind(("0.0.0.0",15034)); s.listen(1); print(os.getpid(),flush=True); time.sleep(60)' "$probe_marker" >"$probe_dir/pid" 2>"$probe_dir/error" &
  probe_job=$!
  pid=""
  for ((attempt=0; attempt<10; attempt++)); do
    if IFS= read -r pid <"$probe_dir/pid" && [[ $pid =~ ^[1-9][0-9]*$ ]]; then break; fi
    sleep 1 </dev/null
  done
  [[ $pid =~ ^[1-9][0-9]*$ ]] ||
    bootstrap_stop "가짜 리스너 시작 실패" "$retry"
  probe_pid=$pid
  for ((attempt=0; attempt<5; attempt++)); do
    sockets=$(probe_ss) &&
      printf '%s\n' "$sockets" | awk -v pid="$pid" '
        NR==1 && $1=="LISTEN" && $4=="0.0.0.0:15034" &&
          $6 ~ ("^users:\\(\\(\"python3\",pid=" pid ",fd=[0-9]+\\)\\)$") { ok=1 }
        END { exit !(NR==1 && ok) }' ||
      bootstrap_stop "게스트 리스너 주소 또는 주인 PID 불일치" "$retry"
    mac_sample
    sample_rc=$?
    case $sample_rc in
      0) ;;
      2) bootstrap_stop "LAN 노출 확인" "제공 앱을 실행하지 말고 Owner에게 알리세요. 다른 작업이 없는지 확인한 뒤 orbctl stop && orbctl start && $retry";;
      *) bootstrap_stop "lsof 확인 실패 또는 출력 해석 실패" "lsof -nP -iTCP:15034 -sTCP:LISTEN 직접 확인 후 $retry";;
    esac
    [ "$attempt" -eq 4 ] || sleep 1 </dev/null
  done
  probe_cleanup || bootstrap_stop "포트 정리 실패" "60초 후 포트를 확인하고 $retry"
  trap - EXIT INT TERM HUP
  pass "전달 경로 실측" "5회 표본과 포트 정리 확인"
}

bootstrap() {
  local directory tool candidate want got lan changed=0
  auto_step 1 "설치 확인"
  case "$(uname -s </dev/null)/$(uname -m </dev/null)" in Darwin/x86_64|Darwin/arm64) ;; *)
    bootstrap_stop "macOS 환경이 아닙니다." "macOS 터미널에서 $retry";; esac
  for tool in uname dirname awk grep shasum lsof python3 unzip bash mktemp rm sleep cut head wc basename; do
    command -v "$tool" >/dev/null 2>&1 ||
      bootstrap_stop "호스트 명령 누락: $tool" "해당 명령을 설치한 뒤 $retry"
  done
  if ! command -v orbctl >/dev/null 2>&1; then
    for directory in "$HOME/.orbstack/bin" /Applications/OrbStack.app/Contents/MacOS/bin; do
      if [ -x "$directory/orbctl" ]; then path_added=$directory; break; fi
    done
    [ -n "$path_added" ] ||
      bootstrap_stop "OrbStack을 찾을 수 없습니다. https://orbstack.dev 에서 설치 방법을 확인하세요." "$retry"
  fi
  echo "macOS 및 필요한 호스트 명령, orbctl 확인 완료"
  auto_step 2 "PATH 및 OrbStack 시작"
  if [ -n "$path_added" ]; then export PATH="$path_added:$PATH"; fi
  if [ "$(orb status 2>/dev/null)" != Running ]; then
    orb start && wait_running || bootstrap_stop "OrbStack 시작 실패" "orbctl start 후 $retry"
  fi
  echo "OrbStack Running"
  auto_step 3 "제공 ZIP 확인"
  want=$(expected_sha ZIP_SHA) || bootstrap_stop "ZIP 기대 해시 확인 실패" "$retry"
  if [ "$ZIP_EXPLICIT" -eq 0 ]; then
    ZIP=""
    for candidate in "$HOME"/Downloads/agent-app-leak*.zip; do
      [ -f "$candidate" ] || continue
      if got=$(host_sha "$candidate" 2>/dev/null) && [ "$got" = "$want" ]; then
        [ -n "$ZIP" ] || ZIP=$candidate
      else
        printf '[WARN] ZIP 해시 불일치: %s\n' "$candidate"
      fi
    done
  fi
  if [ -z "$ZIP" ] || ! got=$(host_sha "$ZIP" 2>/dev/null) || [ "$got" != "$want" ]; then
    bootstrap_stop "일치하는 ZIP 없음. 코디세이에서 다시 받으세요. Safari가 자동으로 압축을 풀었을 수 있습니다." "$retry --zip ~/Downloads/agent-app-leak.zip"
  fi
  printf '선택된 ZIP: %s\n' "$ZIP"
  auto_step 4 "키 준비"
  prepare_key
  auto_step 5 "LAN 노출 설정"
  lan=$(config_value machines.expose_ports_to_lan) || lan=""
  case $lan in
    false) ;;
    true)
      echo "OrbStack 전체 설정이라 다른 Machine에도 적용됩니다."
      approve "LAN 포트 노출을 끌까요?" || bootstrap_stop "LAN 설정 변경 거부" "$retry"
      orb config set machines.expose_ports_to_lan false &&
        [ "$(config_value machines.expose_ports_to_lan)" = false ] ||
        bootstrap_stop "LAN 설정 변경 또는 재확인 실패" "orbctl config show 후 $retry"
      changed=1;;
    *) bootstrap_stop "LAN 설정 조회 실패" "orbctl config show 후 $retry";;
  esac
  echo "LAN 노출 꺼짐"
  auto_step 6 "재시작 필요 여부"
  if [ "$changed" -eq 0 ]; then echo "재시작 필요 없음"; else restart_if_safe; fi
  auto_step 7 "Machine 준비"
  # running 목록 조회 실패 시 기존 도구를 덮어쓰지 않는다.
  local running
  running=$(orb list -r -q 2>/dev/null) ||
    bootstrap_stop "Machine 목록 조회 실패" "orbctl list -r -q 후 $retry"
  if printf '%s\n' "$running" | grep -Fxq "$MACHINE"; then
    check_processes "$app_pattern" ||
      bootstrap_stop "실행 중인 앱 또는 래퍼 확인 실패" "진행 중인 실습을 확인한 뒤 $retry"
    echo "실행 중인 앱 또는 래퍼 없음"
  else
    echo "실행 중인 b4-2-lab 없음 (setup-lab.sh에서 준비)"
  fi
  auto_step 8 "구성 (setup-lab.sh)"
  CREATE=1
  run_setup || bootstrap_stop "setup-lab.sh 종료 코드 $?" "위 오류를 해결한 뒤 $retry"
  auto_step 9 "읽기 전용 점검"
  check_readonly </dev/null || bootstrap_stop "읽기 전용 점검 실패" "위 오류를 해결한 뒤 $retry"
  auto_step 10 "포트 점검"
  port_probe
  auto_step 11 "시연 안내"
  echo "결과: PASS $PASS / FAIL $FAIL / SKIP $SKIP"
  echo "[DONE] 시연 준비 완료"
  if [ -n "$path_added" ]; then
    echo "새 Mac 터미널마다 다음 명령을 입력하세요."
    path_hint
  fi
  echo "터미널 A: orbctl run -m b4-2-lab bash"
  echo "터미널 B: orbctl run -m b4-2-lab bash"
  echo "다음 문서: docs/peer-review.md STEP 0"
  echo "이것은 제공 앱 실행 승인이 아님"
}

if [ "$BOOTSTRAP" -eq 1 ]; then
  bootstrap
  exit 0
fi
if [ "$SETUP" -eq 1 ]; then
  if run_setup; then
    pass "환경 준비" "setup-lab.sh 완료"
  else
    rc=$?
    fail "환경 준비" "setup-lab.sh 종료 코드 $rc" "위 오류를 해결한 뒤 --setup으로 다시 실행하세요."
    echo "결과: PASS $PASS / FAIL $FAIL / SKIP $SKIP"
    echo "[STOP] 시연 준비 미완료"
    exit 1
  fi
fi
check_readonly
finish_readonly
