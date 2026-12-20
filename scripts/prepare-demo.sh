#!/bin/bash
# prepare-demo.sh - B4-2 시연 전 점검. 환경 준비는 setup-lab.sh에 위임한다.
set -uo pipefail
export LC_ALL=C

readonly MACHINE=b4-2-lab
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P) || exit 1
ZIP="$HOME/Downloads/agent-app-leak.zip"
KEY=""; SETUP=0; CREATE=0
PASS=0; FAIL=0; SKIP=0

usage() {
  echo "사용법: scripts/prepare-demo.sh [--setup [--create-machine]] [--zip FILE] [--key-file FILE] [-h|--help]"
  echo "기본값은 읽기 전용 점검입니다. --setup은 setup-lab.sh로 환경을 준비합니다."
}
bad_usage() { echo "$1" >&2; usage >&2; exit 2; }
pass() { printf '[PASS] %s: %s\n' "$1" "$2"; PASS=$((PASS+1)); }
fail() { printf '[FAIL] %s: %s\n       해결: %s\n' "$1" "$2" "$3"; FAIL=$((FAIL+1)); }
skip() { printf '[SKIP] %s: %s\n' "$1" "$2"; SKIP=$((SKIP+1)); }

while [ $# -gt 0 ]; do
  case $1 in
    --setup) SETUP=1; shift;;
    --create-machine) CREATE=1; shift;;
    --zip|--key-file)
      [ $# -ge 2 ] && [ -n "$2" ] && [[ $2 != -* ]] || bad_usage "$1 파일 경로가 필요합니다."
      if [ "$1" = --zip ]; then ZIP=$2
      else
        [ -f "$2" ] || bad_usage "--key-file 파일이 없습니다."
        KEY=$2
      fi
      shift 2;;
    -h|--help) usage; exit 0;;
    *) bad_usage "알 수 없는 옵션: $1";;
  esac
done
[ "$CREATE" -eq 0 ] || [ "$SETUP" -eq 1 ] || bad_usage "--create-machine은 --setup과 함께 사용하세요."
if [ -z "$KEY" ] && [ -e "$HOME/b42-private/secret.key" ]; then
  KEY="$HOME/b42-private/secret.key"
  [ -f "$KEY" ] || bad_usage "기본 키 경로가 일반 파일이 아닙니다."
fi

# GUI 설치 후 PATH에 orbctl이 없을 수 있다.
command -v orbctl >/dev/null 2>&1 || export PATH="$PATH:$HOME/.orbstack/bin"
orb() { orbctl "$@" </dev/null; }
guest() { orb run -m "$MACHINE" "$@"; }

if [ "$SETUP" -eq 1 ]; then
  set -- --zip "$ZIP"
  [ -z "$KEY" ] || set -- "$@" --key-file "$KEY"
  [ "$CREATE" -eq 0 ] || set -- "$@" --create-machine
  if bash "$REPO/scripts/setup-lab.sh" "$@" </dev/null; then
    pass "환경 준비" "setup-lab.sh 완료"
  else
    rc=$?
    fail "환경 준비" "setup-lab.sh 종료 코드 $rc" "위 오류를 해결한 뒤 --setup으로 다시 실행하세요."
    echo "결과: PASS $PASS / FAIL $FAIL / SKIP $SKIP"
    echo "[STOP] 시연 준비 미완료"
    exit 1
  fi
fi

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
    fail "Machine" "$MACHINE 정보 조회 실패" "Machine이 없다면 --setup --create-machine을 사용하세요."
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

lan=""
if command -v orbctl >/dev/null 2>&1 && config=$(orb config show 2>/dev/null); then
  lan=$(printf '%s\n' "$config" | awk '/^[[:blank:]]*machines\.expose_ports_to_lan:[[:blank:]]*/ {
      sub(/^[[:blank:]]*machines\.expose_ports_to_lan:[[:blank:]]*/, "")
      sub(/[[:blank:]]*$/, "")
      print
    }')
fi
case $lan in
  false) pass "LAN 포트 노출" "machines.expose_ports_to_lan: false";;
  true) fail "LAN 포트 노출" "machines.expose_ports_to_lan: true" "Owner 결정 사항, docs/hands-on-guide.md §0";;
  *) fail "LAN 포트 노출" "machines.expose_ports_to_lan 값을 확인할 수 없음" "Owner 결정 사항, docs/hands-on-guide.md §0";;
esac
skip "전달 경로 실측" "제공 앱 실행 전에 docs/hands-on-guide.md §0-1을 수동 수행하세요."

echo "결과: PASS $PASS / FAIL $FAIL / SKIP $SKIP"
if [ "$FAIL" -eq 0 ] && [ "$guest_ready" -eq 1 ]; then
  echo "[DONE] 시연 준비 완료"
  echo "다음 문서: docs/peer-review.md"
  echo "이것은 제공 앱 실행 승인이 아님"
  exit 0
fi
echo "[STOP] 시연 준비 미완료"
exit 1
