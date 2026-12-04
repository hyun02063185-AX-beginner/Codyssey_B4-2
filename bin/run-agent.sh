#!/bin/bash
# run-agent.sh - B4-2 experiment run wrapper: one run = one experiment directory.
# Deploy path: /opt/agent-app/bin/run-agent.sh (root:root 0755). Run with sudo.
#
# usage: sudo run-agent.sh --name NAME --set MEMORY_LIMIT=N --set CPU_MAX_OCCUPY=N --set MULTI_THREAD_ENABLE=B
#                          [--interval SEC] [--max-runtime SEC] [--user USER] [--exp-root DIR]
#                          [--approved-app-run] -- /abs/command [args...]
#   --name NAME        experiment label [A-Za-z0-9_-], 1-40 chars (directory <YYYYmmddTHHMMSS>-NAME)
#   --set KEY=VALUE    the three experiment values, each exactly once per run (never taken from the env file)
#   --interval SEC     monitor.sh watch sampling interval 0.2-60, up to 2 decimals (default 1)
#   --max-runtime SEC  stop the command with SIGTERM after SEC seconds (SIGKILL 10 s later); 0 = none
#   --user USER        run user (default agent-runner); checked by check-env.sh --as
#   --exp-root DIR     experiment root (default /var/lib/agent-lab/experiments)
#   --approved-app-run phase approval: the command must then be exactly /opt/agent-app/agent-leak-app
# Allowed commands: without --approved-app-run only the deployed synthetic test tools /opt/agent-lab/tests/
# {fake-agent.py,exec-fail-fixture}; with it only the provided app, whose SHA-256 must be one of the published
# values. Every path component must be root-owned and not group/other writable. Anything else is refused (66).
#
# What it does: argument and allow-list checks -> preflight (check-env.sh --as USER) -> experiment directory
# -> exec supervise.py, which starts the command as USER (own process group, clean environment,
# no_new_privs), starts `monitor.sh watch`, forwards stop requests (Ctrl-C/SIGTERM/SIGHUP on the wrapper,
# --max-runtime) as SIGTERM then SIGKILL after 10 s, and records the exact end (exit code vs signal) in run.txt.
# Tool paths are fixed (no environment overrides).
#
# exit: the command's exit code, or 128+signal if a signal killed it (run.txt tells which);
#       64 usage  65 preflight failed  66 command not allowed in this phase  70 wrapper error / exec failed

set -u
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 022

readonly BIN_DIR=/opt/agent-app/bin TESTS_DIR=/opt/agent-lab/tests ENV_FILE=/etc/default/agent-app
readonly MONITOR=$BIN_DIR/monitor.sh CHECK=$BIN_DIR/check-env.sh SUPERVISE=$BIN_DIR/supervise.py
readonly APP_PATH=/opt/agent-app/agent-leak-app
readonly TEST_TOOLS=(fake-agent.py exec-fail-fixture)   # the only synthetic tools deployed by guest-setup.sh
# published SHA-256 of the provided binaries (docs/mission/START.md): x86-64, arm64
readonly APP_SHA=(7e0a19cfa80ece6b547a5008273661f0d4d71e526e96b51e0d0f341dd1bb3e40 2edd8eb1b6ae40ac611afe880b864f0399ff0977bfd72d9d0fd98aa41ca6d1ff)
NAME=""; INTERVAL=1; MAXRT=0; RUN_USER=agent-runner; EXP_ROOT=/var/lib/agent-lab/experiments; APPROVED=0
SETS=(); declare -A SEEN=()

cln() { local s=${1//[^[:print:]]/?}; printf '%s' "${s:0:80}"; }   # user input in messages: printable, short
die() { printf 'run-agent.sh: %s\n' "$2" >&2; exit "$1"; }
usage() { sed -n '4,16p' "$0" | sed 's/^# \{0,1\}//'; }

while [ $# -gt 0 ]; do
  case $1 in
    --name|--set|--interval|--max-runtime|--user|--exp-root)
      [ $# -ge 2 ] || die 64 "$1 needs a value"
      case $1 in
        --name) NAME=$2;; --interval) INTERVAL=$2;; --max-runtime) MAXRT=$2;; --user) RUN_USER=$2;; --exp-root) EXP_ROOT=$2;;
        --set) k=${2%%=*}
               case $k in MEMORY_LIMIT|CPU_MAX_OCCUPY|MULTI_THREAD_ENABLE) ;;
                 *) die 64 "--set accepts MEMORY_LIMIT, CPU_MAX_OCCUPY, MULTI_THREAD_ENABLE only: '$(cln "$2")'";; esac
               [[ $2 == *=* ]] || die 64 "--set needs KEY=VALUE: '$(cln "$2")'"
               [ -z "${SEEN[$k]:-}" ] || die 64 "--set $k given twice"
               SEEN[$k]=1; SETS+=(--set "$2");;
      esac; shift 2;;
    --approved-app-run) APPROVED=1; shift;;
    -h|--help) usage; exit 0;;
    --) shift; break;;
    *) usage >&2; die 64 "unknown argument: $(cln "$1") (put the command after --)";;
  esac
done
[ $# -ge 1 ] || { usage >&2; die 64 "command missing (after --)"; }
[ "$EUID" -eq 0 ] || die 64 "must run as root (sudo) to switch to the run user"
[[ $NAME =~ ^[A-Za-z0-9_-]{1,40}$ ]] || die 64 "--name must match [A-Za-z0-9_-]{1,40}: '$(cln "$NAME")'"
[[ $MAXRT =~ ^[0-9]{1,5}$ ]] || die 64 "--max-runtime must be 0-99999 seconds: '$(cln "$MAXRT")'"
MAXRT=$(( 10#$MAXRT ))
# same rule as monitor.sh watch, checked here so a bad interval can never leave a run without observation
[[ $INTERVAL =~ ^([0-9]{1,2})(\.([0-9]{1,2}))?$ ]] || die 64 "--interval must be 0.2-60 (max 2 decimals): '$(cln "$INTERVAL")'"
frac=${BASH_REMATCH[3]}00; ics=$(( 10#${BASH_REMATCH[1]}*100 + 10#${frac:0:2} ))
(( ics >= 20 && ics <= 6000 )) || die 64 "--interval must be 0.2-60: '$(cln "$INTERVAL")'"
[[ $EXP_ROOT == /* ]] || die 64 "--exp-root must be absolute: '$(cln "$EXP_ROOT")'"
[ -L "$EXP_ROOT" ] && die 64 "--exp-root must not be a symlink: '$(cln "$EXP_ROOT")'"

# ---------------------------------------------------------------- tools (fixed paths, root-owned)
for t in "$MONITOR" "$CHECK" "$SUPERVISE"; do
  [ -f "$t" ] && [ ! -L "$t" ] && [ -x "$t" ] || die 70 "tool missing: $t"
  m=$(stat -c '%U %a' -- "$t"); case $m in "root "*[0-7][0145][0145]) ;; *) die 70 "tool must be root-owned, not group/other writable ($m): $t";; esac
done

# ---------------------------------------------------------------- command allow-list (phase approval gate)
[[ $1 == /* ]] || die 64 "command must be an absolute path: '$(cln "$1")'"
CMD=$(readlink -e -- "$1") && [ -f "$CMD" ] && [ -x "$CMD" ] || die 64 "command is not an executable file: '$(cln "$1")'"
APP=$(readlink -e -- "$APP_PATH" 2>/dev/null) || APP=$APP_PATH
is_app() { [ "$CMD" = "$APP" ] || { [ -e "$APP" ] && [ "$(stat -c %d:%i -- "$CMD")" = "$(stat -c %d:%i -- "$APP")" ]; }; }
if [ "$APPROVED" -eq 1 ]; then
  [ "$CMD" = "$APP" ] || die 66 "--approved-app-run allows only the provided app $APP_PATH (got '$(cln "$CMD")'); nothing was started"
  for p in /opt /opt/agent-app "$CMD"; do
    m=$(stat -c '%U %a' -- "$p"); case $m in "root "*[0-7][0145][0145]) ;; *) die 66 "app path must be root-owned and not group/other writable ($m): $p";; esac
  done
  sum=$(sha256sum -- "$CMD" | cut -d' ' -f1)
  case " ${APP_SHA[*]} " in *" $sum "*) ;; *) die 66 "app sha256 $sum is not a published value of the provided binary; nothing was started";; esac
else
  is_app && die 66 "refusing to start the provided app ($APP) without --approved-app-run (phase approval gate)"
  ok_tool=0; for t in "${TEST_TOOLS[@]}"; do [ "$CMD" = "$TESTS_DIR/$t" ] && ok_tool=1; done
  [ "$ok_tool" -eq 1 ] || die 66 "without --approved-app-run only the synthetic test tools $TESTS_DIR/{$(IFS=,; echo "${TEST_TOOLS[*]}")} may run (got '$(cln "$CMD")'); nothing was started"
  for p in /opt /opt/agent-lab "$TESTS_DIR" "$CMD"; do   # every path component is root-owned, not writable by others
    m=$(stat -c '%U %a' -- "$p"); case $m in "root "*[0-7][0145][0145]) ;; *)
      die 66 "test tool path must be root-owned and not group/other writable ($m): $p";; esac
  done
fi

# ---------------------------------------------------------------- preflight (single source of truth)
for k in MEMORY_LIMIT CPU_MAX_OCCUPY MULTI_THREAD_ENABLE; do
  [ -n "${SEEN[$k]:-}" ] || die 65 "--set $k=... is required for every run (preflight refused; nothing was started)"
done
PRE=$(mktemp) || die 70 "mktemp failed"
if ! ENVLINES=$("$CHECK" --env-file "$ENV_FILE" "${SETS[@]}" --as "$RUN_USER" --emit 2>"$PRE"); then
  cat "$PRE" >&2; rm -f "$PRE"; die 65 "preflight failed; nothing was started"
fi
declare -A E=(); ENVARGS=()
while IFS= read -r l; do
  [ -n "$l" ] || continue; E[${l%%=*}]=${l#*=}
  case ${l%%=*} in AGENT_PROCESS_PATTERN) ;; *) ENVARGS+=(--env "$l");; esac   # the app gets the 8 official variables only
done <<<"$ENVLINES"

# ---------------------------------------------------------------- experiment directory
install -d -m 0755 -o root -g root "$EXP_ROOT" || { rm -f "$PRE"; die 70 "cannot create $EXP_ROOT"; }
printf -v STAMP '%(%Y%m%dT%H%M%S)T' -1
EXP="$EXP_ROOT/$STAMP-$NAME"
mkdir -m 0755 -- "$EXP" 2>/dev/null || { rm -f "$PRE"; die 70 "experiment directory exists or cannot be created: $EXP"; }
mv -- "$PRE" "$EXP/preflight.txt"; chmod 0644 "$EXP/preflight.txt"
META="$EXP/run.txt"
meta() { printf '%s=%s\n' "$1" "${2//[^[:print:]]/?}" >>"$META"; }   # one line per key; full value, printable only
meta name "$NAME"; meta experiment_dir "$EXP"; meta host "$(hostname)"; meta run_user "$RUN_USER"
meta invoked_by "${SUDO_USER:-root}"; meta command "$*"; meta command_resolved "$CMD"
meta is_provided_app "$(is_app && echo yes || echo no)"; meta approved_app_run "$([ "$APPROVED" -eq 1 ] && echo yes || echo no)"
for k in MEMORY_LIMIT CPU_MAX_OCCUPY MULTI_THREAD_ENABLE AGENT_PORT; do meta "env_$k" "${E[$k]:-}"; done
meta interval_s "$INTERVAL"; meta max_runtime_s "$MAXRT"
meta tools_sha256 "$(cd "$BIN_DIR" && sha256sum monitor.sh run-agent.sh check-env.sh supervise.py | awk '{printf "%s%s:%s", (NR>1?",":""), $2, substr($1,1,12)}')"
find "${E[AGENT_LOG_DIR]}" -maxdepth 1 -type f -printf '%f %s %TY-%Tm-%TdT%TH:%TM:%TS\n' 2>/dev/null | sort >"$EXP/app-logdir-before.txt"

# ---------------------------------------------------------------- start, observe, record (supervise.py)
shift
exec /usr/bin/python3 -I "$SUPERVISE" --exp "$EXP" --user "$RUN_USER" --cwd "${E[AGENT_HOME]}" \
  --interval "$INTERVAL" --max-runtime "$MAXRT" --port "${E[AGENT_PORT]}" --log-dir "${E[AGENT_LOG_DIR]}" \
  --monitor "$MONITOR" "${ENVARGS[@]}" -- "$CMD" "$@"
die 70 "cannot exec $SUPERVISE"
