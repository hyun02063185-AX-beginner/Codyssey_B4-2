#!/bin/bash
# run-thresholds.sh - 자원 임계 실험을 순차 실행한다 (Mac에서 실행, 기존 run-agent.sh를 호출만 한다).
# 사용법: bash scripts/experiments/run-thresholds.sh OUT_DIR NAME:MEMORY_LIMIT:CPU_MAX_OCCUPY ...
#   예: bash scripts/experiments/run-thresholds.sh ~/b42-out th-cpu-010-r1:512:10 th-mem-050-r1:50:30
# 전제: 단계 승인과 `prepare-demo.sh --bootstrap` 통과. 고정값: 스레드 false, 관제 1초, 회당 150초.
# 실행 전후로 앱 프로세스·게스트 포트·Mac 포트·LAN 설정·커널 oom_kill을 확인하고, 하나라도 어긋나면 전체를 멈춘다.
# 실행 중에는 Mac 포트를 1초마다 보고, 루프백이 아닌 리스너가 보이면 그 실행을 중단한다.
set -uo pipefail
export LC_ALL=C
command -v orbctl >/dev/null 2>&1 || export PATH="$PATH:$HOME/.orbstack/bin"
readonly M=b4-2-lab RUNTIME=150
[ $# -ge 2 ] || { sed -n '2,8p' "$0"; exit 64; }
OUT=$1; shift
mkdir -p "$OUT" || exit 70
guest() { orbctl run -m "$M" "$@" </dev/null 2>/dev/null; }
say() { printf '%s %s\n' "$(date +%Y-%m-%dT%H:%M:%S%z)" "$*" | tee -a "$OUT/driver.log"; }
stop() { say "STOP $*"; exit 1; }
mac_port() {   # none | loopback | exposed | error
  local o rc; o=$(lsof -nP -iTCP:15034 -sTCP:LISTEN -Fn 2>/dev/null); rc=$?
  if [ -z "$o" ]; then [ "$rc" -eq 1 ] && echo none || echo error; return; fi
  printf '%s\n' "$o" | awk '/^n/ { if ($0!="n127.0.0.1:15034" && $0!="n[::1]:15034") bad=1; n++ }
    END { print (bad ? "exposed" : n ? "loopback" : "error") }'
}
idle() {       # 이전 실행의 프로세스와 포트가 남아 있지 않은가
  local rc p
  guest pgrep -f '^/opt/agent-app/agent-leak-app|/opt/agent-app/bin/(supervise\.py|run-agent\.sh)' >/dev/null; rc=$?
  [ "$rc" -eq 1 ] || { echo "process rc=$rc"; return 1; }
  p=$(guest ss -H -ltn 'sport = :15034') || { echo "ss failed"; return 1; }
  [ -z "$p" ] || { echo "guest port busy"; return 1; }
  [ "$(mac_port)" = none ] || { echo "mac port $(mac_port)"; return 1; }
}
wait_idle() { local i r; for i in 1 2 3 4 5 6 7 8 9 10; do r=$(idle) && return 0; sleep 1; done; echo "$r"; return 1; }
oom() { guest awk '/^oom_kill /{print $2}' /proc/vmstat; }

JOB=""
trap '[ -z "$JOB" ] || { kill -TERM "$JOB" 2>/dev/null; wait "$JOB"; }; say "INTERRUPTED"; exit 130' INT TERM HUP
for spec in "$@"; do
  [[ $spec =~ ^([A-Za-z0-9_-]{1,40}):([0-9]+):([0-9]+)$ ]] || stop "bad spec $spec"
  name=${BASH_REMATCH[1]} mem=${BASH_REMATCH[2]} cpu=${BASH_REMATCH[3]}
  guest sh -c 'ls -d /var/lib/agent-lab/experiments/*-"$1"' sh "$name" >/dev/null && stop "name already used: $name"
  r=$(wait_idle) || stop "$name: not idle before the run ($r)"
  [ "$(orbctl config show </dev/null 2>/dev/null | awk '$1=="machines.expose_ports_to_lan:"{print $2}')" = false ] ||
    stop "$name: LAN exposure is not off"
  before=$(oom); [[ $before =~ ^[0-9]+$ ]] || stop "$name: cannot read oom_kill"
  say "START $name MEMORY_LIMIT=$mem CPU_MAX_OCCUPY=$cpu"
  orbctl run -m "$M" sudo -n /opt/agent-app/bin/run-agent.sh --approved-app-run --name "$name" \
    --interval 1 --max-runtime "$RUNTIME" --set MEMORY_LIMIT="$mem" --set CPU_MAX_OCCUPY="$cpu" \
    --set MULTI_THREAD_ENABLE=false -- /opt/agent-app/agent-leak-app </dev/null >"$OUT/$name.wrapper.txt" 2>&1 &
  JOB=$!; loop=0; none=0; bad=""
  while kill -0 "$JOB" 2>/dev/null; do
    case $(mac_port) in loopback) loop=$((loop+1));; none) none=$((none+1));;
      *) bad=1; kill -TERM "$JOB" 2>/dev/null; break;; esac
    sleep 1
  done
  wait "$JOB"; rc=$?; JOB=""
  [ -z "$bad" ] || stop "$name: Mac port not loopback-only; run stopped"
  r=$(wait_idle) || stop "$name: not cleaned up ($r)"
  after=$(oom)
  dir=$(guest sh -c 'ls -d /var/lib/agent-lab/experiments/*-"$1"' sh "$name") || stop "$name: no experiment directory"
  obs=$(guest awk -F= '/^(worker_observation|observation|worker_left_running)=/{printf "%s=%s ", $1, $2}' "$dir/run.txt")
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$name" "$mem" "$cpu" "$(basename "$dir")" "$before" "$after" "$loop" "$none" >>"$OUT/driver.tsv"
  say "END $name rc=$rc oom_kill=$before->$after mac_loopback=$loop mac_none=$none $obs"
  [ "$before" = "$after" ] || stop "$name: kernel oom_kill changed"
  case $obs in *"worker_observation=complete "*) ;; *) stop "$name: worker observation incomplete";; esac
done
say "DONE $# runs"
