#!/bin/bash
# run-agent.sh - B4-2 experiment run wrapper: one run = one experiment directory.
# Deploy path: /opt/agent-app/bin/run-agent.sh (root:root 0755). Run with sudo.
#
# usage: sudo run-agent.sh --name NAME [--set KEY=VALUE]... [--interval SEC] [--max-runtime SEC]
#                          [--user USER] [--exp-root DIR] [--approved-app-run] -- /abs/command [args...]
#   --name NAME        experiment label [A-Za-z0-9_-], 1-40 chars (directory <YYYYmmddTHHMMSS>-NAME)
#   --set KEY=VALUE    experiment value (MEMORY_LIMIT, CPU_MAX_OCCUPY, MULTI_THREAD_ENABLE); all three are
#                      required for a run. Validated by check-env.sh before anything starts.
#   --interval SEC     monitor.sh watch sampling interval (default 1)
#   --max-runtime SEC  stop the command with SIGTERM after SEC seconds (then SIGKILL after 10 s); 0 = none
#   --user USER        run user (default agent-runner); must be a regular non-sudo user
#   --exp-root DIR     experiment root (default /var/lib/agent-lab/experiments)
#   --approved-app-run required when the command is $AGENT_HOME/agent-leak-app (phase approval gate)
#
# What it does: preflight (check-env.sh --as USER) -> create experiment dir -> start the command as USER
# via setpriv (exec chain, so the recorded PID is the command's own PID) with a clean environment
# (env -i + validated variables only) -> start `monitor.sh watch --pid PID --start-ticks T` -> wait ->
# record exit status / signal, timing, app log snapshot. Ctrl-C (or SIGTERM) on the wrapper is recorded
# as an operator stop and forwarded to the command as SIGTERM.
# Note: background commands of a non-interactive shell start with SIGINT/SIGQUIT ignored, so a Ctrl-C
# in the terminal reaches only this wrapper; the command is stopped by the forwarded SIGTERM.
#
# exit: the command's own status (0-255) when it ran; 64 usage  65 preflight failed
#       66 app run not approved  70 wrapper error (nothing started or start failed)

set -u
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 022

BIN_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
MONITOR=${B42_MONITOR:-$BIN_DIR/monitor.sh}
CHECK=${B42_CHECK_ENV:-$BIN_DIR/check-env.sh}
ENV_FILE=${B42_ENV_FILE:-/etc/default/agent-app}
NAME=""; INTERVAL=1; MAXRT=0; RUN_USER=agent-runner; EXP_ROOT=/var/lib/agent-lab/experiments; APPROVED=0
SETS=()

die() { printf 'run-agent.sh: %s\n' "$2" >&2; exit "$1"; }
usage() { sed -n '4,15p' "$0" | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
  case $1 in
    --name|--set|--interval|--max-runtime|--user|--exp-root)
      [ $# -ge 2 ] || die 64 "$1 needs a value"
      case $1 in
        --name) NAME=$2;; --set) SETS+=(--set "$2");; --interval) INTERVAL=$2;;
        --max-runtime) MAXRT=$2;; --user) RUN_USER=$2;; --exp-root) EXP_ROOT=$2;;
      esac; shift 2;;
    --approved-app-run) APPROVED=1; shift;;
    -h|--help) usage; exit 0;;
    --) shift; break;;
    *) usage >&2; die 64 "unknown argument: $1 (put the command after --)";;
  esac
done
[ $# -ge 1 ] || { usage >&2; die 64 "command missing (after --)"; }
[ "$EUID" -eq 0 ] || die 64 "must run as root (sudo) to switch to the run user"
[[ $NAME =~ ^[A-Za-z0-9_-]{1,40}$ ]] || die 64 "--name must match [A-Za-z0-9_-]{1,40}: '$NAME'"
[[ $MAXRT =~ ^[0-9]{1,5}$ ]] || die 64 "--max-runtime must be 0-99999 seconds: '$MAXRT'"
[[ $1 == /* ]] || die 64 "command must be an absolute path: '$1'"
[ -f "$1" ] && [ -x "$1" ] || die 64 "command is not an executable file: '$1'"
[[ $EXP_ROOT == /* ]] || die 64 "--exp-root must be absolute: '$EXP_ROOT'"
[ -x "$MONITOR" ] || die 70 "monitor.sh not found: $MONITOR"
[ -x "$CHECK" ] || die 70 "check-env.sh not found: $CHECK"

# ---------------------------------------------------------------- preflight (single source of truth)
PRE=$(mktemp) || die 70 "mktemp failed"
if ! ENVLINES=$("$CHECK" --env-file "$ENV_FILE" "${SETS[@]}" --as "$RUN_USER" --emit 2>"$PRE"); then
  cat "$PRE" >&2; rm -f "$PRE"; die 65 "preflight failed; nothing was started"
fi
declare -A E=(); APP_ENV=()
while IFS= read -r l; do [ -n "$l" ] || continue; E[${l%%=*}]=${l#*=}; APP_ENV+=("$l"); done <<<"$ENVLINES"

APP=$(readlink -f -- "${E[AGENT_HOME]}/agent-leak-app")
CMD=$(readlink -f -- "$1")
if [ "$CMD" = "$APP" ] && [ "$APPROVED" -ne 1 ]; then
  rm -f "$PRE"; die 66 "refusing to start the provided app ($APP) without --approved-app-run (phase approval gate)"
fi

# ---------------------------------------------------------------- experiment directory
install -d -m 0755 -o root -g root "$EXP_ROOT" || die 70 "cannot create $EXP_ROOT"
printf -v STAMP '%(%Y%m%dT%H%M%S)T' -1
EXP="$EXP_ROOT/$STAMP-$NAME"
mkdir -m 0755 -- "$EXP" 2>/dev/null || die 70 "experiment directory exists or cannot be created: $EXP"
mv -- "$PRE" "$EXP/preflight.txt"; chmod 0644 "$EXP/preflight.txt"
META="$EXP/run.txt"
meta() { printf '%s=%s\n' "$1" "$2" >>"$META"; }
nowms() { local r=${EPOCHREALTIME/./}; NOW_MS=$(( 10#$r / 1000 )); printf -v NOW_TS '%(%Y-%m-%dT%H:%M:%S)T.%03d%(%z)T' $(( NOW_MS/1000 )) $(( NOW_MS%1000 )) $(( NOW_MS/1000 )); }
logsnap() { # file listing of AGENT_LOG_DIR (name size mtime)
  find "${E[AGENT_LOG_DIR]}" -maxdepth 1 -type f -printf '%f %s %TY-%Tm-%TdT%TH:%TM:%TS\n' 2>/dev/null | sort; }

meta name "$NAME"; meta experiment_dir "$EXP"; meta host "$(hostname)"; meta run_user "$RUN_USER"
meta invoked_by "${SUDO_USER:-root}"; meta command "$*"; meta command_resolved "$CMD"
meta is_provided_app "$([ "$CMD" = "$APP" ] && echo yes || echo no)"
for k in MEMORY_LIMIT CPU_MAX_OCCUPY MULTI_THREAD_ENABLE AGENT_PORT; do meta "env_$k" "${E[$k]:-}"; done
meta interval_s "$INTERVAL"; meta max_runtime_s "$MAXRT"
logsnap >"$EXP/app-logdir-before.txt"

# ---------------------------------------------------------------- start
RU_HOME=$(getent passwd "$RUN_USER" | cut -d: -f6); [ -n "$RU_HOME" ] || RU_HOME=/nonexistent
cd -- "${E[AGENT_HOME]}" || die 70 "cannot cd to ${E[AGENT_HOME]}"
nowms; START_MS=$NOW_MS; meta start_ts "$NOW_TS"; meta start_epoch_ms "$NOW_MS"
setpriv --reuid "$RUN_USER" --regid "$RUN_USER" --init-groups --inh-caps=-all --no-new-privs -- \
  env -i PATH=/usr/bin:/bin LANG=C.UTF-8 HOME="$RU_HOME" USER="$RUN_USER" LOGNAME="$RUN_USER" "${APP_ENV[@]}" \
  "$@" </dev/null >"$EXP/app.stdout.log" 2>"$EXP/app.stderr.log" &
PID=$!
TICKS=""
if s=$(cat "/proc/$PID/stat" 2>/dev/null); then r=${s##*) }; read -r -a f <<<"$r"; TICKS=${f[19]}; fi
meta pid "$PID"; meta start_ticks "${TICKS:-unknown}"
printf '[run-agent] %s started pid=%s as %s -> %s\n' "$NOW_TS" "$PID" "$RUN_USER" "$EXP"

WPID=""
if [ -n "$TICKS" ]; then
  "$MONITOR" watch --pid "$PID" --start-ticks "$TICKS" --out "$EXP" --interval "$INTERVAL" --port "${E[AGENT_PORT]}" \
    >"$EXP/watch.stdout.log" 2>&1 &
  WPID=$!
else
  meta watch_note "command exited before its start time could be read; no watch"
fi

# ---------------------------------------------------------------- stop handling
STOP_REASON=self; TRAPPED=0; KILLER=""; TIMER=""
stop_app() { # reason
  TRAPPED=1
  [ "$STOP_REASON" = self ] || return 0
  STOP_REASON=$1; nowms; meta stop_requested_ts "$NOW_TS"; meta stop_reason "$1"
  printf '[run-agent] %s stop (%s): SIGTERM -> pid %s\n' "$NOW_TS" "$1" "$PID"
  kill -TERM "$PID" 2>/dev/null
  ( sleep 10; kill -0 "$PID" 2>/dev/null && kill -KILL "$PID" 2>/dev/null ) & KILLER=$!
}
trap 'stop_app operator_SIGINT' INT
trap 'stop_app operator_SIGTERM' TERM
trap 'stop_app max_runtime' USR1
if [ "$MAXRT" -gt 0 ]; then ( sleep "$MAXRT"; kill -USR1 $$ 2>/dev/null ) & TIMER=$!; fi

while :; do
  TRAPPED=0; wait "$PID"; RC=$?
  [ "$TRAPPED" -eq 1 ] && kill -0 "$PID" 2>/dev/null && continue
  [ "$TRAPPED" -eq 1 ] && { wait "$PID" 2>/dev/null; r2=$?; [ "$r2" -ne 127 ] && RC=$r2; }
  break
done
nowms; END_MS=$NOW_MS
trap - INT TERM USR1
for t in $TIMER $KILLER; do pkill -P "$t" 2>/dev/null; kill "$t" 2>/dev/null; wait "$t" 2>/dev/null; done   # also its sleep child

meta end_ts "$NOW_TS"; meta end_epoch_ms "$END_MS"; meta duration_ms $(( END_MS - START_MS ))
meta exit_status "$RC"
if [ "$RC" -gt 128 ] && [ "$RC" -lt 160 ]; then
  meta exit_kind signal; meta signal "$(kill -l $(( RC - 128 )) 2>/dev/null || echo $(( RC - 128 )))"
  meta exit_note "status>128 read as 128+signal by the shell; an app could also exit with this code itself"
else
  meta exit_kind exit; meta exit_code "$RC"
fi
[ "$STOP_REASON" = self ] && meta stop_reason self

# ---------------------------------------------------------------- watcher, app logs
if [ -n "$WPID" ]; then
  for _ in $(seq 1 100); do kill -0 "$WPID" 2>/dev/null || break; sleep 0.1; done
  kill -0 "$WPID" 2>/dev/null && kill -TERM "$WPID" 2>/dev/null
  wait "$WPID"; meta watch_exit "$?"
fi
logsnap >"$EXP/app-logdir-after.txt"
if [ -s "$EXP/app-logdir-after.txt" ]; then
  mkdir -m 0755 "$EXP/app-logs" && find "${E[AGENT_LOG_DIR]}" -maxdepth 1 -type f -exec cp -p -t "$EXP/app-logs" {} +
  chmod -R a+rX "$EXP/app-logs"
fi
chmod 0644 "$EXP"/*.log "$EXP"/*.txt "$EXP"/*.csv 2>/dev/null
printf '[run-agent] %s ended pid=%s status=%s stop=%s duration_ms=%s\n' "$NOW_TS" "$PID" "$RC" "$STOP_REASON" $(( END_MS - START_MS ))
printf '[run-agent] records: %s\n' "$EXP"
exit "$RC"
