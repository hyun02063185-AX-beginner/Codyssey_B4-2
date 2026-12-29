#!/bin/bash
# B4-2 동료평가 시연. Wrapper/Watch 기록을 읽는 호스트 메뉴.
set -u
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." || exit 1
if ! command -v orbctl >/dev/null 2>&1; then
  for directory in "$HOME/.orbstack/bin" /Applications/OrbStack.app/Contents/MacOS/bin; do
    if [ -x "$directory/orbctl" ]; then export PATH="$directory:$PATH"; break; fi
  done
fi
PY=python3
command -v "$PY" >/dev/null 2>&1 || PY=python
command -v "$PY" >/dev/null 2>&1 || { echo "기록 학습에 Python 3.9 이상이 필요합니다."; exit 1; }
TMP=$(mktemp -d /tmp/b42-demo.XXXXXX) || exit 1
EVIDENCE=docs/evidence/m1.2-m1.4
VIEW=scripts/demo_view.py
RECORD='기존 실측 기록(2026-12-04) · 지금 앱을 실행하지 않음'
WATCHING='③ Agent 실행 · ④ 로그 관찰 · ⑤ Linux 관제'
color=0
[ -t 1 ] && [ -z "${NO_COLOR+x}" ] && [ "${TERM:-dumb}" != dumb ] && color=1
# Screens are cleared only when a person is at a terminal; files and pipes stay plain text.
clearing=0
[ -t 0 ] && [ -t 1 ] && [ "${TERM:-dumb}" != dumb ] && clearing=1
tty_state=
[ ! -t 0 ] || tty_state=$(stty -g 2>/dev/null) || tty_state=
ready=0; blocked=0; mode=record; interrupted=; app_pid=; viewer_pid=; relay_pid=; exp=
sent=0; wait_exhausted=0; waiting=0
subject=; page=0; pages=0; notice=
# orbctl puts the terminal in raw mode if stdin, stdout or stderr is a tty: LF no longer
# returns to column 1 and Ctrl-C sends no signal. Never pass it any of the three.
orb() { orbctl run -m b4-2-lab sudo -n "$@"; }
view() { "$PY" -B "$VIEW" "$@"; }
guest_view() { orb python3 -I - "$@" <"$VIEW"; }
restore_tty() { [ -z "$tty_state" ] || stty "$tty_state" 2>/dev/null || :; }
paint() {
  if [ "$color" = 1 ]; then printf '\033[%sm%s\033[0m\n' "$1" "$2"; else printf '%s\n' "$2"; fi
}
active() { [ -n "$1" ] && kill -0 "$1" 2>/dev/null; }

signal_received() {
  # Bash 3.2 can resume a blocked read after the trap returns.
  if [ "$waiting" = 1 ]; then
    printf '\n'
    exit 0
  fi
  case "$interrupted" in TERM|HUP) ;; *) interrupted=$1;; esac
}
trap 'signal_received INT' INT
trap 'signal_received TERM' TERM
trap 'signal_received HUP' HUP

stop_app() {
  local until
  if active "$app_pid" && [ "$sent" = 0 ]; then
    sent=1
    kill -TERM "$app_pid" 2>/dev/null || :
  fi
  until=$((SECONDS+25))
  while active "$app_pid" && [ "$SECONDS" -lt "$until" ]; do sleep 1; done
  if active "$app_pid"; then blocked=1; wait_exhausted=1; return 1; fi
  if [ -n "$app_pid" ]; then wait "$app_pid" 2>/dev/null || :; fi
  app_pid=
}
cleanup() {
  if [ -n "$app_pid" ] && [ "$wait_exhausted" = 0 ]; then stop_app || :; fi
  if active "$viewer_pid"; then kill -TERM "$viewer_pid" 2>/dev/null || :; fi
  if active "$relay_pid"; then kill -TERM "$relay_pid" 2>/dev/null || :; fi
  restore_tty
  rm -rf -- "$TMP"
}
trap cleanup EXIT

read_input() {
  local rc
  waiting=1
  if [ -n "$interrupted" ]; then
    printf '\n'
    exit 0
  fi
  printf '%s' "$2"
  IFS= read -r "$1"
  rc=$?
  waiting=0
  return "$rc"
}

preflight() {
  if bash scripts/prepare-demo.sh </dev/null >"$TMP/prepare" 2>&1; then
    ready=1
    return 0
  fi
  ready=0
  grep -E '^\[FAIL\]|^[[:space:]]*해결:' "$TMP/prepare" || cat "$TMP/prepare"
  return 1
}
state() {
  if [ "$blocked" = 1 ]; then echo '다음 실제 실행 차단'
  elif [ "$ready" = 1 ]; then echo '준비 완료'
  else echo '준비 미완료'; fi
}
clear_screen() {
  if [ "$clearing" = 1 ]; then printf '\033[2J\033[H'; else printf '\n'; fi
}
mode_name() { if [ "$mode" = actual ]; then echo '실제 시연'; else echo '기록 학습'; fi; }
# Start the next screen of a demo: subject, step, position and mode are always at the top.
screen() {
  page=$((page+1))
  clear_screen
  paint 1 "[$subject] $1"
  printf '화면 %s / %s · %s\n' "$page" "$pages" "$(mode_name)"
  [ "$mode" != record ] || printf '%s\n' "$RECORD"
  printf '%s\n\n' '============================================================'
}
pause() {
  [ -z "$interrupted" ] || return 1
  read_input ignored $'\n'"[화면 $page/$pages] Enter로 계속하세요: "
}
# The menu clears the screen, so a failure or refusal message must be acknowledged first.
hold() {
  [ "$clearing" = 1 ] || return 0
  case "$interrupted" in TERM|HUP) return 0;; esac
  interrupted=
  read_input ignored $'\nEnter를 누르면 메뉴로 돌아갑니다: ' || :
}
# Enter pressed while watching the live log must not skip the screens that follow it.
discard_typeahead() {
  [ ! -t 0 ] || "$PY" -c 'import termios; termios.tcflush(0, termios.TCIFLUSH)' 2>/dev/null || :
}
choose_mode() {
  if [ "$ready" = 1 ] && [ "$blocked" = 0 ]; then
    printf '1. 실제 시연  /  2. 기록 학습\n'
    read_input choice '모드를 선택하세요: ' || return 1
    case "$choice" in 1) mode=actual;; 2) mode=record;; *) notice='1 또는 2를 선택하세요.';; esac
  else
    mode=record
    notice='기록 학습 모드만 사용할 수 있습니다.'
  fi
}
check_mac() {
  local output rc
  output=$(lsof -nP -iTCP:15034 -sTCP:LISTEN 2>&1)
  rc=$?
  if [ "$rc" = 1 ] && [ -z "$output" ]; then return 0; fi
  if [ "$rc" != 0 ] || [ -z "$output" ]; then
    [ -n "$interrupted" ] || echo "!!! Mac lsof 확인 실패 (종료 코드 $rc) !!!"
    return 2
  fi
  if ! printf '%s\n' "$output" | awk '
    NR==1 {if($9!="NAME") bad=1; next}
    NF!=10 || $10!="(LISTEN)" {bad=1; next}
    $9!="127.0.0.1:15034" && $9!="[::1]:15034" {bad=1}
    END {exit (bad || NR<2)}'; then
    [ -n "$interrupted" ] || echo '!!! LAN 노출 또는 lsof 출력 해석 실패 — 실행 중단 !!!'
    return 2
  fi
  return 1
}
oom_count() {
  local output
  output=$(orb awk '$1=="oom_kill" {print $2}' /proc/vmstat </dev/null 2>&1) || return 1
  [[ "$output" =~ ^[0-9]+$ ]] || return 1
  printf '%s\n' "$output"
}
find_exp() {
  local candidate
  candidate=$(awk '/started pid=[0-9]+.* -> / {print $NF}' "$TMP/run.out")
  if [[ "$candidate" =~ ^/var/lib/agent-lab/experiments/[0-9]{8}T[0-9]{6}-${name}$ ]]; then
    exp=$candidate
    return 0
  fi
  return 1
}
verify_cleanup() {
  local proc port rc record i mac_ok=0 ok=1
  proc=$(orb pgrep -af '^/opt/agent-app/agent-leak-app' </dev/null 2>&1)
  rc=$?
  [ "$rc" = 1 ] && [ -z "$proc" ] || ok=0
  port=$(orb ss -H -ltn 'sport = :15034' </dev/null 2>&1) && [ -z "$port" ] || ok=0
  for i in 1 2 3 4 5; do
    if check_mac; then mac_ok=1; break; fi
    sleep 1
  done
  [ "$mac_ok" = 1 ] || ok=0
  if [ -n "$exp" ]; then
    record=$(orb awk -F= '$1=="worker_left_running" {print $2}' "$exp/run.txt" </dev/null 2>&1) || ok=0
    case "$record" in no|yes_killed|yes_already_gone) ;; *) ok=0;; esac
  elif grep -q 'started pid=' "$TMP/run.out"; then
    # A start was reported but its record path could not be validated.
    ok=0
  fi
  if [ "$ok" = 1 ] && [ "$blocked" = 0 ]; then
    paint 32 '[정리 확인] 게스트 앱·포트 및 Mac 포트 잔류 없음.'
    return 0
  fi
  blocked=1
  mode=record
  paint '1;31' '!!! 정리 미확인 — 다음 실제 실행 차단 !!!'
  echo "orbctl run -m b4-2-lab sudo -n pgrep -af '^/opt/agent-app/agent-leak-app'"
  echo "orbctl run -m b4-2-lab sudo -n ss -H -ltn 'sport = :15034'"
  echo 'lsof -nP -iTCP:15034 -sTCP:LISTEN'
  [ -z "$exp" ] || printf 'orbctl run -m b4-2-lab sudo -n cat %s/run.txt\n' "$exp"
  echo '확인 후 demo.sh를 다시 시작하세요.'
  return 1
}

conditions() {
  local phase=$1
  screen "② 실행 조건 — $label"
  if [ "$mode" = record ]; then
    view record-conditions "$kind" "$phase" "$EVIDENCE" "$color"
    return
  fi
  case "$kind:$phase" in
    mem:before) mem=128; cpu=80; multi=false; limit=60;;
    mem:after)  mem=256; cpu=80; multi=false; limit=60;;
    cpu:before) mem=512; cpu=100; multi=false; limit=60;;
    cpu:after)  mem=512; cpu=30; multi=false; limit=60;;
    lock:before) mem=512; cpu=30; multi=true; limit=40;;
    lock:after)  mem=512; cpu=30; multi=false; limit=40;;
  esac
  name=demo-$kind-$phase
  for key in MEMORY_LIMIT CPU_MAX_OCCUPY MULTI_THREAD_ENABLE; do
    case "$key" in MEMORY_LIMIT) val=$mem;; CPU_MAX_OCCUPY) val=$cpu;; *) val=$multi;; esac
    case "$kind:$key" in mem:MEMORY_LIMIT|cpu:CPU_MAX_OCCUPY|lock:MULTI_THREAD_ENABLE)
      if [ "$color" = 1 ]; then printf '\033[1m%s=%s (변경 대상)\033[0m\n' "$key" "$val"
      else printf '%s=%s (변경 대상)\n' "$key" "$val"; fi;;
      *) printf '%s=%s\n' "$key" "$val";;
    esac
  done
  echo "Wrapper 최대 ${limit}초"
}

run_actual() {
  local phase=$1 approve before after start rc bad=0 view_done=0 until
  screen "실행 승인 — $label"
  [ "$blocked" = 0 ] || return 1
  echo '실습 환경을 다시 점검합니다.'
  preflight || return 1
  [ -z "$interrupted" ] || return 1
  echo "실제 제공 Agent를 b4-2-lab에서 최대 ${limit}초 실행합니다."
  echo "MEMORY_LIMIT=$mem CPU_MAX_OCCUPY=$cpu MULTI_THREAD_ENABLE=$multi"
  echo 'prepare-demo.sh --bootstrap의 포트 전달 확인을 마친 환경이어야 합니다.'
  approve=
  rc=1
  if [ -t 0 ]; then
    read_input approve '실행을 승인하시겠습니까? [y/N] '
    rc=$?
  fi
  if [ "$rc" != 0 ] || [[ "$approve" != y && "$approve" != Y ]]; then
    echo '실행 거부. 앱을 실행하지 않습니다.'
    return 2
  fi
  before=$(oom_count) || { echo 'oom_kill 확인 실패'; return 1; }
  [ -z "$interrupted" ] || return 1
  screen "$WATCHING — $label"
  echo "MEMORY_LIMIT=$mem CPU_MAX_OCCUPY=$cpu MULTI_THREAD_ENABLE=$multi · 최대 ${limit}초 · 중단: Ctrl-C"
  exp=; sent=0; wait_exhausted=0; viewer_pid=
  : >"$TMP/run.out"
  # Direct call: the saved PID is the orbctl process that forwards TERM.
  orbctl run -m b4-2-lab sudo -n /opt/agent-app/bin/run-agent.sh \
    --approved-app-run --name "$name" --interval 1 --max-runtime "$limit" \
    --set "MEMORY_LIMIT=$mem" --set "CPU_MAX_OCCUPY=$cpu" --set "MULTI_THREAD_ENABLE=$multi" \
    -- /opt/agent-app/agent-leak-app </dev/null >"$TMP/run.out" 2>&1 &
  app_pid=$!
  start=$SECONDS
  while :; do
    check_mac; rc=$?
    if [ "$rc" -eq 2 ] || [ -n "$interrupted" ]; then bad=1; break; fi
    if [ -z "$exp" ]; then
      if find_exp; then
        cat <"$TMP/view" &
        relay_pid=$!
        orbctl run -m b4-2-lab sudo -n python3 -I - live "$kind" "$phase" "$exp" "$color" "$limit" <"$VIEW" >"$TMP/view" 2>&1 &
        viewer_pid=$!
      elif [ $((SECONDS-start)) -ge 15 ] || ! active "$app_pid"; then
        echo '!!! 실행 기록 경로 확인 실패 !!!'; bad=1; break
      fi
    fi
    if [ -n "$viewer_pid" ] && ! active "$viewer_pid"; then
      if wait "$viewer_pid"; then view_done=1; else echo '!!! 뷰어 실패 !!!'; bad=1; break; fi
      viewer_pid=
    fi
    if ! active "$app_pid" && [ "$view_done" = 1 ]; then break; fi
    if [ $((SECONDS-start)) -gt $((limit+40)) ]; then echo '!!! 실행 종료 대기 시간 초과 !!!'; bad=1; break; fi
    sleep 1
  done
  if [ "$bad" = 1 ] || [ -n "$interrupted" ]; then
    echo '중단된 실행: 결과·비교에 사용하지 않습니다.'
    stop_app || :
    if active "$viewer_pid"; then kill -TERM "$viewer_pid" 2>/dev/null || :; fi
    until=$((SECONDS+5))
    while active "$viewer_pid" && [ "$SECONDS" -lt "$until" ]; do sleep 1; done
    if [ -n "$viewer_pid" ] && ! active "$viewer_pid"; then wait "$viewer_pid" 2>/dev/null || :; fi
  else
    wait "$app_pid" 2>/dev/null || :
    app_pid=
  fi
  viewer_pid=
  if [ -n "$relay_pid" ]; then
    # EOF follows the viewer's exit; an interrupted run does not wait for it.
    if [ "$bad" = 1 ] || [ -n "$interrupted" ]; then kill -TERM "$relay_pid" 2>/dev/null || :; fi
    wait "$relay_pid" 2>/dev/null || :
    relay_pid=
  fi
  restore_tty
  discard_typeahead
  if [ -z "$exp" ] && ! find_exp; then
    echo 'Wrapper 실행 출력:'
    # Preserve the refusal reason without printing a binary digest.
    sed -E 's/[[:xdigit:]]{64}/[해시 생략]/g' "$TMP/run.out"
  fi
  if ! verify_cleanup || [ "$bad" != 0 ] || [ -n "$interrupted" ]; then
    [ -z "$exp" ] || echo "상세 기록: $exp"
    return 1
  fi
  after=$(oom_count) || { echo 'oom_kill 확인 실패'; return 1; }
  if guest_view summary "$kind" "$phase" "$exp" "$before" "$after" >"$TMP/result.json" 2>"$TMP/result.err" &&
     view show "$TMP/result.json" >"$TMP/result.txt" 2>>"$TMP/result.err"; then
    [ -z "$interrupted" ] || return 1
    mv "$TMP/result.json" "$TMP/$kind-$phase.json"
    pause || return 1
    screen "⑥ 결과 요약 — $label · 이번 실측"
    cat "$TMP/result.txt"
    return 0
  fi
  cat "$TMP/result.err"
  echo '!!! 결과 읽기 실패 — 비교에 사용하지 않습니다 !!!'
  return 1
}

run_phase() {
  local phase=$1 label='Before (변경 전)'
  [ "$phase" = before ] || label='After (변경 후)'
  conditions "$phase" || return 1
  pause || return 1
  if [ "$mode" = actual ]; then run_actual "$phase"; else
    screen "$WATCHING — $label"
    view record "$kind" "$phase" "$EVIDENCE" "$color" || return 1
    pause || return 1
    screen "⑥ 결과 요약 — $label"
    view record-summary "$kind" "$phase" "$EVIDENCE"
  fi
}

story() {
  local first title number numbers answer
  screen '⑨ 관련 미션 스토리'
  case "$1" in mem) numbers='5 6';; cpu) numbers='7 8';; lock) numbers='9 10 11';; *) numbers=12;; esac
  first=
  for number in $numbers; do
    case "$number" in
      5) title='메모리 누수';; 6) title='메모리 보호와 종료';;
      7) title='CPU 사용률';; 8) title='CPU 장애와 보호 기능';;
      9) title='스레드와 공유 자원';; 10) title='교착상태의 발생';;
      11) title='교착상태 진단과 회피';; 12) title='세 가지 장애 종합 정리';;
    esac
    url="https://hyun02063185-ax-beginner.github.io/codyssey-mission-tech-glossary/#/missions/main-M08/story?screen=$number"
    [ -n "$first" ] || first=$url
    printf '%s. %s\n%s\n' "$number" "$title" "$url"
  done
  if [ -t 0 ] && [ -t 1 ] && command -v open >/dev/null 2>&1; then
    read_input answer $'\n'"[화면 $page/$pages] o: 첫 화면 열기 / Enter: 메뉴로: " || return 1
    [ "$answer" != o ] || open "$first"
  else pause; fi
}

experiment() {
  local kind=$1 rc fallback=0 cache=$TMP
  page=0; pages=10
  [ "$mode" != actual ] || pages=12  # Each actual run also has an approval screen.
  case "$kind" in mem) subject='메모리 누수';; cpu) subject='CPU 과점유';; lock) subject='교착상태(데드락)';; esac
  screen '① 실험 목적'
  case "$kind" in
    mem) echo '메모리를 계속 사용하는 Agent가 어떤 근거로 종료되는지 살펴봅니다.';;
    cpu) echo '앱 내부 CPU 보호 동작과 Linux에서 잰 CPU 사용률을 비교합니다.';;
    lock) echo '프로세스가 살아 있는데도 작업이 멈춘 이유를 로그와 스레드로 추론합니다.';;
  esac
  pause || return
  if [ "$mode" = record ]; then cache="$TMP/record-only"; fi
  run_phase before || return
  pause || return
  screen '⑦ 조치'
  case "$kind" in
    mem) echo 'MEMORY_LIMIT을 128에서 256으로 높여 종료 시점이 늦어지는지 살펴봅니다.';;
    cpu) echo 'CPU_MAX_OCCUPY를 100에서 30으로 낮춰 내부 보호 종료를 회피하는지 확인합니다.';;
    lock) echo 'MULTI_THREAD_ENABLE을 true에서 false로 바꿔 순환 대기를 회피하는지 확인합니다.';;
  esac
  pause || return
  run_phase after; rc=$?
  if [ "$rc" = 2 ]; then fallback=1; page=$((pages-2)); echo "$RECORD · After 승인 거부로 기존 기록을 사용합니다."
  elif [ "$rc" != 0 ]; then return; fi
  pause || return
  screen '⑧ Before & After 비교'
  view compare "$kind" "$cache" "$EVIDENCE" "$fallback" "$mode" || return
  pause || return
  story "$kind"
}

mkdir "$TMP/record-only"
mkfifo "$TMP/view" || exit 1
clear_screen
paint 1 'B4-2 시스템 장애 분석 · 시작 점검'
if preflight; then echo '실습 환경 상태: 준비 완료'; else echo '실습 환경 상태: 준비 미완료'; hold; fi
choose_mode || exit 0
while :; do
  case "$interrupted" in TERM|HUP) exit 0;; INT) interrupted=;; esac
  clear_screen
  [ "$mode" != record ] || printf '%s\n' "$RECORD"
  paint 1 'B4-2 시스템 장애 분석'
  printf '실습 환경 상태: %s      모드: %s\n' "$(state)" "$(mode_name)"
  printf '1. 메모리 누수 시연\n2. CPU 과점유 시연\n3. 교착상태(데드락) 시연\n4. 장애별 실험 결과 비교\n5. 종료\nm. 모드 바꾸기\n'
  if [ -n "$notice" ]; then printf '\n%s\n' "$notice"; notice=; fi
  read_input selection '번호를 선택하세요: ' || break
  case "$selection" in
    1) experiment mem || hold;; 2) experiment cpu || hold;; 3) experiment lock || hold;;
    4) subject='세 장애 종합'; page=0; pages=2
       screen '⑧ Before & After 비교'
       { view compare all "$TMP" "$EVIDENCE" 0 "$mode" && pause && story all; } || hold;;
    5) break;;
    m) if [ "$ready" = 1 ] && [ "$blocked" = 0 ]; then
         clear_screen; paint 1 'B4-2 시스템 장애 분석 · 모드 선택'
       fi
       choose_mode || break;;
    *) notice='메뉴 번호를 다시 선택하세요.';;
  esac
done
