#!/bin/bash
# monitor.sh - B4-2 monitoring (Bash only). Based on Codyssey_B4-1@7657111 bin/monitor.sh.
# Deploy path: $AGENT_HOME/bin/monitor.sh   (/opt/agent-app/bin/monitor.sh)
#
# Two modes:
#   monitor.sh [health]   B4-1 system health check, unchanged behaviour (sections A-D below).
#   monitor.sh watch ...  B4-2 per-process continuous observation to CSV (section W). See --help.
#
# ---- health mode (B4-1) ----
# Checks: Agent process, TCP LISTEN, UFW state, CPU/MEM/DISK.
# Output: detailed checks on stdout; $AGENT_LOG_DIR/monitor.log (written by this script itself;
#         override path: MONITOR_LOG_FILE) gets ONE official record per run:
#         [YYYY-MM-DD HH:MM:SS] PID:<n|N/A> CPU:<n>% MEM:<n>% DISK_USED:<n>%
#         No secret values are ever printed or logged (only fixed fields, never AGENT_KEY_PATH's value).
#         B4-2 layout: /var/log/agent-app is agent-runner 0755, so a regular user cannot append monitor.log
#         (ERROR LOG, exit 2 when otherwise healthy). Run it with sudo, or set MONITOR_LOG_FILE to a writable file.
#
# Exit codes:
#   0  healthy: Agent process confirmed AND 0.0.0.0:PORT LISTEN AND the listener PID is
#      confirmed to be the Agent process (warnings/unknown allowed)
#   1  health check failed or cannot be confirmed (process missing, process identification
#      not configured [PENDING], port not LISTEN / wrong bind / PID mismatch / owner or
#      IPv4 reachability unconfirmed [PENDING])
#   2  monitoring/config error (bad config, missing tool, collection failure, log write failure)
#      -- only when no confirmed failure (exit 1 takes precedence)
#
# Config is loaded explicitly from /etc/default/agent-app (override: MONITOR_ENV_FILE).
# It never relies on login-shell files. Warning thresholds are the official B4-1 values:
# CPU > 20%, MEM > 10%, DISK_USED > 80% (strictly greater: a value exactly equal to the threshold is OK).
# B4-2 deploy owner/mode: root:root 0755 (no B4-1 accounts/groups; any user may run it, only root may change it).

set -u
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin

ENV_FILE="${MONITOR_ENV_FILE:-/etc/default/agent-app}"

FAILS=0; WARNS=0; UNKNOWNS=0; PENDINGS=0; ERRORS=0

ts()  { date '+%Y-%m-%d %H:%M:%S'; }

# ---- logging -------------------------------------------------------------
# Console: every check prints its detailed line (INFO/OK/WARNING/FAIL/...) to stdout.
# monitor.log: exactly ONE official-format resource record per run, appended at the end of the run:
#     [YYYY-MM-DD HH:MM:SS] PID:<agent pid|N/A> CPU:<n>% MEM:<n>% DISK_USED:<n>%
# (a value that could not be measured is written as N/A; a PID is never invented.)
# The file is opened only for that one append (open, single write, close), so a logrotate rename
# between runs can never leave a long-lived descriptor on the rotated file, and concurrent runs
# append whole lines (O_APPEND, one short write). The file is never truncated. Log problems are
# reported as ERROR (exit 2 unless a real failure already makes the exit code 1).
# Runs that stop before the resource stage (config/tool errors) write no record.
# LOG_STATE: pending (path not known yet) | ok (path validated) | failed | disabled
LOG_STATE=pending; LOG_FILE=""
REC_PID="N/A"; REC_CPU="N/A"; REC_MEM="N/A"; REC_DISK="N/A"
umask 007   # new log file: 0660 (when the directory has no default ACL)

bump() {
  case "$1" in
    FAIL) FAILS=$((FAILS+1));; WARNING) WARNS=$((WARNS+1));;
    UNKNOWN) UNKNOWNS=$((UNKNOWNS+1));; PENDING) PENDINGS=$((PENDINGS+1));;
    ERROR) ERRORS=$((ERRORS+1));;
  esac
}
say() { # level category message  -> stdout only (monitor.log gets only the official record)
  local msg="${3//$'\n'/ }"
  printf '%s [%s] %s %s\n' "$(ts)" "$1" "$2" "$msg"
  bump "$1"
}
init_log() {
  local dir="${AGENT_LOG_DIR:-}" err
  LOG_FILE="${MONITOR_LOG_FILE:-}"
  [ -z "$LOG_FILE" ] && [ -n "$dir" ] && LOG_FILE="$dir/monitor.log"
  if [ -z "$LOG_FILE" ]; then LOG_STATE=disabled; return; fi
  if [ -L "$LOG_FILE" ]; then
    LOG_STATE=failed; say ERROR LOG "refusing symlink log path: $LOG_FILE"; return
  fi
  if [ -e "$LOG_FILE" ] && [ ! -f "$LOG_FILE" ] && [ "${MONITOR_LOG_ALLOW_SPECIAL:-0}" != 1 ]; then
    LOG_STATE=failed; say ERROR LOG "log path exists but is not a regular file: $LOG_FILE"; return
  fi
  # append-open test (creates the file if missing; never truncates)
  err=$( { : >>"$LOG_FILE"; } 2>&1 ) || {
    LOG_STATE=failed; say ERROR LOG "cannot open log for append: ${err##*: }"; return; }
  LOG_STATE=ok
}
write_record() { # official one-line record
  [ "$LOG_STATE" = ok ] || return 0
  local line err
  pc() { if [ "$1" = N/A ]; then printf 'N/A'; else printf '%s%%' "$1"; fi; }
  line="[$(ts)] PID:$REC_PID CPU:$(pc "$REC_CPU") MEM:$(pc "$REC_MEM") DISK_USED:$(pc "$REC_DISK")"
  if [ -L "$LOG_FILE" ]; then LOG_STATE=failed; say ERROR LOG "log path became a symlink: $LOG_FILE"; return; fi
  err=$( { printf '%s\n' "$line" >>"$LOG_FILE"; } 2>&1 ) || {
    LOG_STATE=failed; say ERROR LOG "append to $LOG_FILE failed: ${err##*: }"; return; }
  say INFO LOG "record appended to $LOG_FILE: ${line#\[*\] }"
}
summary_line() {
  local lg
  case "$LOG_STATE" in ok) lg="$LOG_FILE";; failed) lg="FAILED";; *) lg="disabled";; esac
  printf '%s [INFO] SUMMARY result=%s exit=%s fail=%s pending=%s warning=%s unknown=%s error=%s log=%s' \
    "$(ts)" "$1" "$2" "$FAILS" "$PENDINGS" "$WARNS" "$UNKNOWNS" "$ERRORS" "$lg"
}
verdict() {
  if [ $((FAILS+PENDINGS)) -gt 0 ]; then V_CODE=1; V_RESULT=UNHEALTHY
  elif [ "$ERRORS" -gt 0 ]; then V_CODE=2; V_RESULT=MONITOR_ERROR
  else V_CODE=0; V_RESULT=HEALTHY; fi
}
finish() {
  verdict; printf '%s\n' "$(summary_line "$V_RESULT" "$V_CODE")"
  exit "$V_CODE"
}
is_uint()  { [[ "${1:-}" =~ ^[0-9]+$ ]]; }
is_pct()   { [[ "${1:-}" =~ ^[0-9]+(\.[0-9]+)?$ ]] && awk -v v="$1" 'BEGIN{exit !(v>=0 && v<=100)}'; }
is_pos()   { [[ "${1:-}" =~ ^[0-9]+(\.[0-9]+)?$ ]] && awk -v v="$1" 'BEGIN{exit !(v>0 && v<=10)}'; }
gt()       { awk -v a="$1" -v b="$2" 'BEGIN{exit !(a>b)}'; }

# ======================================================================= W. Process watch (B4-2)
# `monitor.sh watch ...` observes ONE process continuously for the B4-2 fault experiments.
# It is separate from the health check: it never writes monitor.log and does not use the
# health-check exit codes. Output (one directory per run, never overwritten):
#   proc.csv     one row per sample: process + system values on the same time axis
#   threads.csv  one row per thread per sample (TID, state, CPU, wchan)
#   events.log   watch start/end, target identity, PID reuse, disappearance time, errors
# CPU basis (two different numbers, never mixed):
#   proc_cpu_pct = 100 * d(utime+stime of the target, all threads) / (CLK_TCK * d(elapsed seconds))
#                  100 = one CPU core fully busy; can exceed 100 when several threads run.
#   sys_cpu_pct  = 100 * (dTotal - dIdle) / dTotal of the aggregate 'cpu' line in /proc/stat
#                  100 = every CPU of the machine busy (same formula as the health check, D below).
#   threads.csv cpu_pct = proc_cpu_pct formula for one TID. First sample of a PID/TID has no delta (empty).
# rss_kib = VmRSS of /proc/PID/status (resident memory seen by the kernel, KiB). It is NOT assumed to
# equal any memory figure the application reports itself (e.g. an internal MemoryGuard value).
# Disappearance: the true end lies between the last sample that saw the process (last_seen) and the
# first sample that did not (first_missing). The exit code is collected by the run wrapper, not here.
# Time: ts/epoch_ms are wall-clock (for matching app log lines). elapsed_s and the sampling schedule use
# the monotonic /proc/uptime (10 ms resolution). The CPU denominator uses the wall-clock delta unless it
# differs from the monotonic delta by more than 50 ms (clock step/adjustment): then the monotonic delta is
# used and a CLOCK_ADJUST event is written.
# Identity: every row is written only after the start tick of the PID is re-checked AFTER all values of
# that sample were read, so values of a different (reused) PID never land in a row. Per-thread CPU history
# is keyed by TID + thread start tick.

W_EXIT_OK=0; W_EXIT_TARGET=1; W_EXIT_USAGE=2
watch_usage() {
  cat <<'EOF'
usage: monitor.sh [health]                      B4-1 health check (default; writes monitor.log)
       monitor.sh watch (--pid PID | --exe PATH) [options]
  --pid PID          target process ID
  --start-ticks N    expected start time of PID (field 22 of /proc/PID/stat); refuse if it differs
  --exe PATH         find the single process whose executable (or argv[0]) is exactly PATH
  --wait-start SEC   with --exe: wait up to SEC seconds for the process to appear (default 0)
  --out DIR          output directory (created; must not already hold watch files)
                     default: ./watch-<YYYYmmddTHHMMSS>-<pid>
  --interval SEC     sampling interval 0.2-60, up to 2 decimals (default 1)
  --duration SEC     stop after SEC seconds, 0 = until the process ends (default 0)
  --port N           TCP port checked for LISTEN (default $AGENT_PORT or 15034)
  --no-threads       do not write threads.csv rows
exit: 0 watch finished (target ended / duration / interrupted)  1 target not found, ambiguous or
      PID reused at start  2 usage error, or output could not be created/written (records incomplete)
EOF
}
w_err() { printf 'monitor.sh watch: ERROR %s\n' "$*" >&2; }
w_now() { # -> W_EPOCH_US W_EPOCH_MS W_TS (local ISO-8601, ms, UTC offset); no fork
  local r=$EPOCHREALTIME s us
  s=${r%.*}; us=${r#*.}
  W_EPOCH_US=$(( s*1000000 + 10#$us )); W_EPOCH_MS=$(( W_EPOCH_US/1000 ))
  printf -v W_TS '%(%Y-%m-%dT%H:%M:%S)T.%03d%(%z)T' "$s" $(( 10#$us/1000 )) "$s"
}
w_event() { # event line -> events.log and stdout. Keeps the current sample's time (W_TS/W_EPOCH_*) intact.
  local s_us=${W_EPOCH_US:-} s_ms=${W_EPOCH_MS:-} s_ts=${W_TS:-} line
  w_now; line="$W_TS $W_EPOCH_MS $*"
  W_EPOCH_US=$s_us; W_EPOCH_MS=$s_ms; W_TS=$s_ts
  printf '%s\n' "$line" >&"$W_EFD" || W_WERR=1; printf '%s\n' "$line"
}
w_up_cs() { # -> W_UP_CS monotonic centiseconds since boot (/proc/uptime); no fork
  local u r; read -r u r </proc/uptime; W_UP_CS=$(( 10#${u/./} ))
}
w_pct2() { # numerator denominator -> REPLY = num/den with 2 decimals ("" when den<=0)
  if (( $2 <= 0 )); then REPLY=""; return; fi
  local x=$(( ($1*100 + $2/2) / $2 )); (( x < 0 )) && x=0
  printf -v REPLY '%d.%02d' $(( x/100 )) $(( x%100 ))
}
w_read_stat() { # /proc/.../stat -> W_ST_STATE W_ST_TICKS W_ST_START ; 1 if unreadable
  local s rest; local -a f
  { s=$(<"$1"); } 2>/dev/null || return 1
  [ -n "$s" ] || return 1
  rest=${s##*) }; read -r -a f <<<"$rest"
  W_ST_STATE=${f[0]}; W_ST_TICKS=$(( f[11] + f[12] )); W_ST_START=${f[19]}
}
w_read_status() { # -> W_RSS W_VSZ W_THR W_VCS W_NVCS (KiB / counts; empty if absent)
  W_RSS=""; W_VSZ=""; W_THR=""; W_VCS=""; W_NVCS=""
  local k v rest
  { while read -r k v rest; do
      case $k in VmRSS:) W_RSS=$v;; VmSize:) W_VSZ=$v;; Threads:) W_THR=$v;;
        voluntary_ctxt_switches:) W_VCS=$v;; nonvoluntary_ctxt_switches:) W_NVCS=$v;; esac
    done <"$1"; } 2>/dev/null
}
w_read_mem() { # -> W_MT W_MA W_ST W_SF (KiB)
  W_MT=""; W_MA=""; W_SWT=""; W_SWF=""
  local k v rest
  while read -r k v rest; do
    case $k in MemTotal:) W_MT=$v;; MemAvailable:) W_MA=$v;; SwapTotal:) W_SWT=$v;; SwapFree:) W_SWF=$v;; esac
  done </proc/meminfo
}
w_read_sys() { # -> W_SYS_T W_SYS_I (aggregate cpu line, same fields as the health check)
  local c u n s i w q sq st rest
  read -r c u n s i w q sq st rest </proc/stat
  W_SYS_T=$(( u+n+s+i+w+q+sq+st )); W_SYS_I=$(( i+w ))
}
w_listen() { # -> W_LISTEN yes|no|error, W_OWNER yes|no|unknown|na (owner hidden from non-root)
  local out
  if ! out=$(ss -H -ltnp "sport = :$W_PORT" 2>/dev/null); then W_LISTEN=error; W_OWNER=na; return; fi
  if [ -z "$out" ]; then W_LISTEN=no; W_OWNER=na; return; fi
  W_LISTEN=yes
  case $out in *"pid=$W_PID,"*) W_OWNER=yes;; *pid=*) W_OWNER=no;; *) W_OWNER=unknown;; esac
}
w_threads() { # threads.csv rows for this sample -> W_TROWS (written only after the identity re-check)
  local d tid s rest comm wch ticks pct key; local -a f
  W_TROWS=""; W_TNEXT=()
  for d in /proc/"$W_PID"/task/[0-9]*; do
    tid=${d##*/}
    { s=$(<"$d/stat"); } 2>/dev/null || continue
    comm=${s#*(}; comm=${comm%) *}; comm=${comm//[[:cntrl:],\"]/_}
    rest=${s##*) }; read -r -a f <<<"$rest"
    ticks=$(( f[11] + f[12] )); key="$tid:${f[19]}"
    { wch=$(<"$d/wchan"); } 2>/dev/null || wch=""
    [ "$wch" = 0 ] && wch=""; wch=${wch//[[:cntrl:],\"]/_}
    pct=""
    if [ -n "${W_TPREV[$key]:-}" ] && (( W_DUS > 0 )); then
      w_pct2 $(( (ticks - W_TPREV[$key]) * 100000000 )) $(( W_CLK * W_DUS )); pct=$REPLY
    fi
    W_TNEXT[$key]=$ticks
    W_TROWS+="$W_TS,$W_EPOCH_MS,$W_PID,$tid,$comm,${f[0]},$pct,$wch"$'\n'
  done
}
w_find_exe() { # -> W_FOUND (space separated PIDs) and W_FOUND_BASIS
  local p e a0 want="$1"; W_FOUND=""; W_FOUND_BASIS=""
  for p in /proc/[0-9]*; do
    p=${p##*/}; [ "$p" = "$$" ] && continue
    if e=$(readlink "/proc/$p/exe" 2>/dev/null); then
      [ "$e" = "$want" ] && { W_FOUND="$W_FOUND $p"; W_FOUND_BASIS="$W_FOUND_BASIS exe"; }
    else  # exe link of another user's process is not readable without root: fall back to argv[0]
      a0=""; { IFS= read -r -d '' a0 <"/proc/$p/cmdline"; } 2>/dev/null
      [ -n "$a0" ] && [ "$a0" = "$want" ] && { W_FOUND="$W_FOUND $p"; W_FOUND_BASIS="$W_FOUND_BASIS argv0"; }
    fi
  done
  W_FOUND=${W_FOUND# }; W_FOUND_BASIS=${W_FOUND_BASIS# }
}
w_sleep_until() { # absolute monotonic centiseconds; interruptible by the trap
  local rem; w_up_cs; rem=$(( $1 - W_UP_CS ))
  (( rem > 0 )) || return 0
  sleep "$(printf '%d.%02d' $(( rem/100 )) $(( rem%100 )))" & W_SLEEP=$!
  wait "$W_SLEEP" 2>/dev/null; W_SLEEP=""
}

watch_main() {
  local W_EXE="" W_TICKS="" W_OUT="" W_INTERVAL=1 W_DURATION=0 W_THREADS=1 W_WAIT=0 a
  W_PID=""; W_PORT="${AGENT_PORT:-15034}"
  while [ $# -gt 0 ]; do
    a=$1
    case $a in
      --pid|--start-ticks|--exe|--wait-start|--out|--interval|--duration|--port)
        [ $# -ge 2 ] || { w_err "$a needs a value"; return $W_EXIT_USAGE; }
        case $a in
          --pid) W_PID=$2;; --start-ticks) W_TICKS=$2;; --exe) W_EXE=$2;; --wait-start) W_WAIT=$2;;
          --out) W_OUT=$2;; --interval) W_INTERVAL=$2;; --duration) W_DURATION=$2;; --port) W_PORT=$2;;
        esac; shift 2;;
      --no-threads) W_THREADS=0; shift;;
      -h|--help) watch_usage; return 0;;
      *) w_err "unknown argument: $a"; watch_usage >&2; return $W_EXIT_USAGE;;
    esac
  done
  # ---- validate
  if [ -n "$W_PID" ] && [ -n "$W_EXE" ]; then w_err "use either --pid or --exe, not both"; return $W_EXIT_USAGE; fi
  if [ -z "$W_PID" ] && [ -z "$W_EXE" ]; then w_err "--pid or --exe is required"; watch_usage >&2; return $W_EXIT_USAGE; fi
  if [ -n "$W_PID" ] && ! [[ $W_PID =~ ^[1-9][0-9]{0,9}$ ]]; then w_err "--pid must be a positive integer: '$W_PID'"; return $W_EXIT_USAGE; fi
  if [ -n "$W_TICKS" ] && ! [[ $W_TICKS =~ ^[0-9]{1,20}$ ]]; then w_err "--start-ticks must be an integer: '$W_TICKS'"; return $W_EXIT_USAGE; fi
  if [ -n "$W_TICKS" ] && [ -z "$W_PID" ]; then w_err "--start-ticks needs --pid"; return $W_EXIT_USAGE; fi
  if [ -n "$W_EXE" ] && [[ $W_EXE != /* ]]; then w_err "--exe must be an absolute path: '$W_EXE'"; return $W_EXIT_USAGE; fi
  [[ $W_WAIT =~ ^[0-9]{1,3}$ ]] && (( 10#$W_WAIT <= 600 )) || { w_err "--wait-start must be 0-600: '$W_WAIT'"; return $W_EXIT_USAGE; }
  [[ $W_DURATION =~ ^[0-9]{1,5}$ ]] && (( 10#$W_DURATION <= 86400 )) || { w_err "--duration must be 0-86400: '$W_DURATION'"; return $W_EXIT_USAGE; }
  is_uint "$W_PORT" && (( 10#$W_PORT >= 1 && 10#$W_PORT <= 65535 )) || { w_err "--port must be 1-65535: '$W_PORT'"; return $W_EXIT_USAGE; }
  if ! [[ $W_INTERVAL =~ ^([0-9]{1,2})(\.([0-9]{1,2}))?$ ]]; then w_err "--interval must be 0.2-60 (max 2 decimals)"; return $W_EXIT_USAGE; fi
  local frac=${BASH_REMATCH[3]}00; local W_ICS=$(( 10#${BASH_REMATCH[1]}*100 + 10#${frac:0:2} ))
  (( W_ICS >= 20 && W_ICS <= 6000 )) || { w_err "--interval must be 0.2-60"; return $W_EXIT_USAGE; }
  local W_CLK; W_CLK=$(getconf CLK_TCK 2>/dev/null) && is_uint "$W_CLK" && (( W_CLK > 0 )) || { w_err "cannot read CLK_TCK"; return $W_EXIT_USAGE; }

  # ---- resolve target (before creating any output, so a bad target leaves nothing behind)
  local basis="pid" deadline
  if [ -n "$W_EXE" ]; then
    deadline=$(( ${EPOCHREALTIME%.*} + 10#$W_WAIT ))
    while :; do
      w_find_exe "$W_EXE"
      [ -n "$W_FOUND" ] && break
      (( ${EPOCHREALTIME%.*} >= deadline )) && break
      sleep 0.2
    done
    case $W_FOUND in
      "") w_err "no process runs $W_EXE"; return $W_EXIT_TARGET;;
      *" "*) w_err "ambiguous: several processes run $W_EXE (pids: $W_FOUND); use --pid"; return $W_EXIT_TARGET;;
    esac
    W_PID=$W_FOUND; basis="exe-match:$W_FOUND_BASIS"
  fi
  if ! w_read_stat "/proc/$W_PID/stat"; then w_err "PID $W_PID does not exist"; return $W_EXIT_TARGET; fi
  local start_ticks=$W_ST_START
  if [ -n "$W_TICKS" ] && [ "$W_TICKS" != "$start_ticks" ]; then
    w_err "PID $W_PID start ticks $start_ticks != expected $W_TICKS: PID was reused by another process"; return $W_EXIT_TARGET
  fi
  local btime k v; while read -r k v; do [ "$k" = btime ] && { btime=$v; break; }; done </proc/stat
  local start_s=$(( btime + start_ticks / W_CLK )) start_cs=$(( (start_ticks % W_CLK) * 100 / W_CLK )) start_iso
  printf -v start_iso '%(%Y-%m-%dT%H:%M:%S)T.%02d%(%z)T' "$start_s" "$start_cs" "$start_s"
  local exe_now; exe_now=$(readlink "/proc/$W_PID/exe" 2>/dev/null) || exe_now="(not readable as uid $EUID)"

  # ---- output directory (one per run; never overwrite)
  umask 022
  if [ -z "$W_OUT" ]; then printf -v W_OUT 'watch-%(%Y%m%dT%H%M%S)T-%s' -1 "$W_PID"; fi
  if [ -L "$W_OUT" ]; then w_err "refusing symlink output path: $W_OUT"; return $W_EXIT_USAGE; fi
  mkdir -p -- "$W_OUT" 2>/dev/null || { w_err "cannot create output dir: $W_OUT"; return $W_EXIT_USAGE; }
  local fn; for fn in proc.csv threads.csv events.log; do
    [ -e "$W_OUT/$fn" ] && { w_err "$W_OUT/$fn already exists; use a new --out directory"; return $W_EXIT_USAGE; }
  done
  W_WERR=0
  set -C   # noclobber: create the three files exclusively (a concurrent watch cannot share them)
  if ! { exec {W_PFD}>"$W_OUT/proc.csv"; } 2>/dev/null || ! { exec {W_TFD}>"$W_OUT/threads.csv"; } 2>/dev/null \
     || ! { exec {W_EFD}>"$W_OUT/events.log"; } 2>/dev/null; then
    set +C; w_err "cannot create watch files in $W_OUT (exists or not writable)"; return $W_EXIT_USAGE
  fi
  set +C
  printf '%s\n' 'ts,epoch_ms,elapsed_s,pid,start_time,state,proc_cpu_pct,sys_cpu_pct,ncpu,rss_kib,vmsize_kib,threads,vol_ctxt,nonvol_ctxt,mem_total_kib,mem_avail_kib,swap_total_kib,swap_free_kib,port,listen,listen_owner' >&"$W_PFD" || W_WERR=1
  printf '%s\n' 'ts,epoch_ms,pid,tid,comm,state,cpu_pct,wchan' >&"$W_TFD" || W_WERR=1

  local ncpu; ncpu=$(getconf _NPROCESSORS_ONLN 2>/dev/null) || ncpu=""
  w_event "WATCH_START pid=$W_PID start_ticks=$start_ticks start_time=$start_iso identified_by=$basis exe=$exe_now" \
          "interval_s=$W_INTERVAL duration_s=$W_DURATION port=$W_PORT clk_tck=$W_CLK ncpu=$ncpu uid=$EUID out=$W_OUT"

  # ---- sampling loop
  local -A W_TPREV=() W_TNEXT=()
  local W_STOP="" W_SLEEP="" W_TROWS="" reason="" samples=0 st_state st_ticks
  local p_ticks="" p_us="" p_cs="" s_t="" s_i="" t0_cs="" next_cs W_DUS last_seen_ts="" last_seen_ms="" pcpu scpu el d_real d_mono
  trap 'W_STOP=signal; [ -n "$W_SLEEP" ] && kill "$W_SLEEP" 2>/dev/null' INT TERM
  w_up_cs; next_cs=$W_UP_CS
  while :; do
    w_now; w_up_cs
    [ -z "$t0_cs" ] && t0_cs=$W_UP_CS
    if ! w_read_stat "/proc/$W_PID/stat"; then
      reason=target_gone
      w_event "TARGET_GONE pid=$W_PID last_seen=${last_seen_ts:-none} last_seen_ms=${last_seen_ms:-none} first_missing=$W_TS first_missing_ms=$W_EPOCH_MS"
      break
    fi
    if [ "$W_ST_START" != "$start_ticks" ]; then
      reason=pid_reused
      w_event "PID_REUSED pid=$W_PID start_ticks=$W_ST_START expected=$start_ticks last_seen=${last_seen_ts:-none} first_missing=$W_TS (original process is gone; new process not sampled)"
      break
    fi
    st_state=$W_ST_STATE; st_ticks=$W_ST_TICKS
    W_DUS=0
    if [ -n "$p_us" ]; then
      d_real=$(( W_EPOCH_US - p_us )); d_mono=$(( (W_UP_CS - p_cs) * 10000 ))
      if (( d_real - d_mono > 50000 || d_mono - d_real > 50000 )); then
        W_DUS=$d_mono; w_event "CLOCK_ADJUST wall_delta_us=$d_real monotonic_delta_us=$d_mono (monotonic used for this sample)"
      else W_DUS=$d_real; fi
    fi
    w_read_status "/proc/$W_PID/status"; w_read_mem; w_read_sys; w_listen
    W_TROWS=""; (( W_THREADS )) && w_threads
    # identity re-check AFTER reading everything: never write values of another process
    if ! w_read_stat "/proc/$W_PID/stat" || [ "$W_ST_START" != "$start_ticks" ]; then
      continue   # the next iteration records TARGET_GONE / PID_REUSED with this sample time
    fi
    pcpu=""; scpu=""
    if (( W_DUS > 0 )); then
      w_pct2 $(( (st_ticks - p_ticks) * 100000000 )) $(( W_CLK * W_DUS )); pcpu=$REPLY
      w_pct2 $(( (W_SYS_T - s_t - (W_SYS_I - s_i)) * 100 )) $(( W_SYS_T - s_t )); scpu=$REPLY
    fi
    el=$(( W_UP_CS - t0_cs )); printf -v el '%d.%02d' $(( el/100 )) $(( el%100 ))
    printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' \
      "$W_TS" "$W_EPOCH_MS" "$el" "$W_PID" "$start_iso" "$st_state" "$pcpu" "$scpu" "$ncpu" \
      "$W_RSS" "$W_VSZ" "$W_THR" "$W_VCS" "$W_NVCS" "$W_MT" "$W_MA" "$W_SWT" "$W_SWF" \
      "$W_PORT" "$W_LISTEN" "$W_OWNER" >&"$W_PFD" || W_WERR=1
    if (( W_THREADS )); then
      printf '%s' "$W_TROWS" >&"$W_TFD" || W_WERR=1
      W_TPREV=(); local key; for key in "${!W_TNEXT[@]}"; do W_TPREV[$key]=${W_TNEXT[$key]}; done
    fi
    samples=$(( samples + 1 ))
    p_ticks=$st_ticks; p_us=$W_EPOCH_US; p_cs=$W_UP_CS; s_t=$W_SYS_T; s_i=$W_SYS_I
    last_seen_ts=$W_TS; last_seen_ms=$W_EPOCH_MS
    if [ "$st_state" = Z ]; then
      w_event "TARGET_EXITED pid=$W_PID state=Z (exited, not yet reaped by its parent) at=$W_TS"
      reason=target_exited_zombie; break
    fi
    if (( 10#$W_DURATION > 0 && W_UP_CS - t0_cs >= 10#$W_DURATION * 100 )); then reason=duration_reached; break; fi
    [ -n "$W_STOP" ] && { reason=interrupted; break; }
    next_cs=$(( next_cs + W_ICS )); w_up_cs
    (( next_cs < W_UP_CS )) && next_cs=$W_UP_CS   # never burst to catch up
    w_sleep_until "$next_cs"
    [ -n "$W_STOP" ] && { reason=interrupted; break; }
  done
  trap - INT TERM
  (( W_WERR )) && w_event "WRITE_ERROR some rows or events could not be written; records are incomplete"
  w_event "WATCH_END pid=$W_PID reason=$reason samples=$samples write_errors=$W_WERR"
  exec {W_PFD}>&- {W_TFD}>&- {W_EFD}>&-
  (( W_WERR )) && return $W_EXIT_USAGE
  return $W_EXIT_OK
}

# ---------------------------------------------------------------- mode dispatch
case "${1:-}" in
  watch) shift; watch_main "$@"; exit $?;;
  ""|health) [ $# -gt 0 ] && shift; [ $# -eq 0 ] || { printf 'monitor.sh: health takes no arguments\n' >&2; watch_usage >&2; exit 2; };;
  -h|--help|help) watch_usage; exit 0;;
  *) printf 'monitor.sh: unknown mode: %s\n' "$1" >&2; watch_usage >&2; exit 2;;
esac

# ---------------------------------------------------------------- tools
for t in ss pgrep df awk date sleep; do
  command -v "$t" >/dev/null 2>&1 || { say ERROR TOOLS "required command not found: $t"; finish; }
done

# ---------------------------------------------------------------- config
# trigger: who started this run (crontab sets MONITOR_TRIGGER=cron); anything else is logged as given
# (sanitized, max 16 chars), default "manual". groups: effective supplementary groups of this process.
TRIG="${MONITOR_TRIGGER:-manual}"; TRIG="${TRIG//[^A-Za-z0-9_-]/_}"; TRIG="${TRIG:0:16}"
say INFO START "user=$(id -un) uid=$EUID groups=$(id -Gn | tr ' ' ,) trigger=$TRIG host=$(hostname) env_file=$ENV_FILE"
if [ ! -r "$ENV_FILE" ]; then
  LOG_STATE=disabled; say ERROR CONFIG "env file not readable: $ENV_FILE (log disabled: AGENT_LOG_DIR unknown)"; finish
fi
# shellcheck disable=SC1090
set -a; . "$ENV_FILE"; set +a
init_log

cfg_bad=0
for v in AGENT_HOME AGENT_PORT AGENT_UPLOAD_DIR AGENT_LOG_DIR; do
  if [ -z "${!v:-}" ]; then say ERROR CONFIG "required variable missing or empty: $v"; cfg_bad=1; fi
done
if [ -n "${AGENT_PORT:-}" ]; then
  if ! is_uint "$AGENT_PORT" || [ "$AGENT_PORT" -lt 1 ] || [ "$AGENT_PORT" -gt 65535 ]; then
    say ERROR CONFIG "AGENT_PORT invalid (need integer 1-65535): '$AGENT_PORT'"; cfg_bad=1
  fi
fi
# official thresholds (overridable for tests via MONITOR_*_WARN)
CPU_WARN="${MONITOR_CPU_WARN:-20}"; MEM_WARN="${MONITOR_MEM_WARN:-10}"; DISK_WARN="${MONITOR_DISK_WARN:-80}"
DISK_PATH="${MONITOR_DISK_PATH:-/}"; CPU_INTERVAL="${MONITOR_CPU_INTERVAL:-1}"
is_pct "$CPU_WARN"  || { say ERROR CONFIG "MONITOR_CPU_WARN invalid (0-100): '$CPU_WARN'";  cfg_bad=1; }
is_pct "$MEM_WARN"  || { say ERROR CONFIG "MONITOR_MEM_WARN invalid (0-100): '$MEM_WARN'";  cfg_bad=1; }
is_pct "$DISK_WARN" || { say ERROR CONFIG "MONITOR_DISK_WARN invalid (0-100): '$DISK_WARN'"; cfg_bad=1; }
is_pos "$CPU_INTERVAL" || { say ERROR CONFIG "MONITOR_CPU_INTERVAL invalid (0<x<=10 sec): '$CPU_INTERVAL'"; cfg_bad=1; }
[ -n "$DISK_PATH" ] && [ -d "$DISK_PATH" ] || { say ERROR CONFIG "MONITOR_DISK_PATH not a directory: '$DISK_PATH'"; cfg_bad=1; }
[ "$cfg_bad" -eq 0 ] || finish
say INFO CONFIG "AGENT_HOME=$AGENT_HOME AGENT_PORT=$AGENT_PORT AGENT_UPLOAD_DIR=$AGENT_UPLOAD_DIR AGENT_LOG_DIR=$AGENT_LOG_DIR"
if [ -z "${AGENT_KEY_PATH:-}" ]; then
  say INFO CONFIG "AGENT_KEY_PATH is empty; not needed for monitoring, continuing"
else
  say INFO CONFIG "AGENT_KEY_PATH is set (value intentionally not printed or logged)"
fi

# ---------------------------------------------------------------- A. Agent process
# Identification is NOT guessed. Set AGENT_PROCESS_PATTERN (extended regex for pgrep -f)
# once the provided Agent's command line is known. Unset => PENDING (counts as not healthy).
PROC_OK=0; AGENT_PIDS=""
if [ -z "${AGENT_PROCESS_PATTERN:-}" ]; then
  say PENDING PROCESS "agent identification criteria not configured (AGENT_PROCESS_PATTERN unset); not assuming any python process is the Agent"
else
  pids=$(pgrep -f -- "$AGENT_PROCESS_PATTERN" 2>/dev/null); prc=$?
  if [ "$prc" -gt 1 ]; then
    say ERROR PROCESS "pgrep failed (rc=$prc) for pattern '$AGENT_PROCESS_PATTERN'"
  else
    for p in $pids; do [ "$p" = "$$" ] || [ "$p" = "$PPID" ] || AGENT_PIDS="$AGENT_PIDS $p"; done
    AGENT_PIDS="${AGENT_PIDS# }"
    if [ -n "$AGENT_PIDS" ]; then
      PROC_OK=1; say OK PROCESS "agent process matched pattern '$AGENT_PROCESS_PATTERN' pid=[$AGENT_PIDS]"
    else
      say FAIL PROCESS "no process matches pattern '$AGENT_PROCESS_PATTERN'"
    fi
  fi
fi

# ---------------------------------------------------------------- B. TCP LISTEN
# Real LISTEN sockets only (ss). Firewall allow rules (UFW 15034) are NOT considered, and an
# open port alone does not prove it is the Agent. Requirements for a healthy port check:
#   1. bind: a 0.0.0.0:PORT (IPv4 all-interfaces) listener exists.
#        - 127.x / [::1]            -> loopback only      : FAIL (not reachable from other hosts)
#        - specific non-wildcard IP -> not all-interfaces : FAIL
#        - [::] or '*' only         -> IPv4 reachability is NOT confirmed (depends on the
#          socket's IPV6_V6ONLY setting, which ss does not show); not treated as equal to
#          0.0.0.0 -> PENDING
#   2. owner (only when the Agent process was confirmed): the PID(s) holding the socket must
#      match the matched Agent PID(s).
#        - visible PID not in the Agent PIDs     -> FAIL (port held by someone else)
#        - PID not visible to this uid (ss -p shows only own / root-visible sockets)
#                                                -> PENDING (unconfirmed, never "OK")
SS_FILE="${MONITOR_SS_FILE:-}"   # test hook: file with 'ss -H -ltnp' formatted lines
if [ -n "$SS_FILE" ]; then ssout=$(cat "$SS_FILE" 2>&1); src=$?; else ssout=$(ss -H -ltnp 2>&1); src=$?; fi
if [ "$src" -ne 0 ]; then
  say ERROR PORT "ss failed (rc=$src): $ssout"
else
  lst=$(printf '%s\n' "$ssout" | awk -v p="$AGENT_PORT" '$4 ~ (":" p "$") {print}')
  if [ -z "$lst" ]; then
    say FAIL PORT "tcp/$AGENT_PORT not LISTEN"
  else
    # classify bind addresses (strip :PORT and %iface scope)
    v4all=0; v6any=0; loop=0; spec=0; addrs=""
    while IFS= read -r line; do
      la=$(printf '%s' "$line" | awk '{print $4}'); addrs="$addrs $la"
      h=${la%:*}; h=${h%%%*}
      case "$h" in
        0.0.0.0)          v4all=1;;
        "[::]"|"*")       v6any=1;;
        127.*|"[::1]")    loop=1;;
        *)                spec=1;;
      esac
    done <<EOF_LST
$lst
EOF_LST
    addrs=${addrs# }
    # owner PIDs
    vis_pids=""; invisible=0
    while IFS= read -r line; do
      lp=$(printf '%s' "$line" | grep -o 'pid=[0-9]*' | cut -d= -f2)
      if [ -z "$lp" ]; then invisible=1; else vis_pids="$vis_pids $lp"; fi
    done <<EOF_LST
$lst
EOF_LST
    vis_pids=$(printf '%s\n' $vis_pids | sort -un | paste -sd' ' -)

    bind_state=ok
    if [ "$v4all" -eq 1 ]; then bind_state=ok
    elif [ "$v6any" -eq 1 ]; then bind_state=v6only
    else bind_state=bad; fi

    if [ "$bind_state" = bad ]; then
      what="loopback only"; [ "$loop" -eq 0 ] && what="specific address only"
      say FAIL PORT "tcp/$AGENT_PORT LISTEN on [$addrs] but required 0.0.0.0:$AGENT_PORT binding is missing ($what)"
    elif [ "$bind_state" = v6only ]; then
      say PENDING PORT "tcp/$AGENT_PORT LISTEN on [$addrs] has no 0.0.0.0 binding; IPv6 wildcard alone does not confirm IPv4 reachability"
    else
      # bind OK; now ownership
      if [ "$PROC_OK" -ne 1 ]; then
        say OK PORT "tcp/$AGENT_PORT LISTEN on 0.0.0.0 [$addrs]; owner not evaluated (no confirmed agent process) - LISTEN alone does not prove it is the Agent"
      else
        other=""; for lp in $vis_pids; do hit=0; for ap in $AGENT_PIDS; do [ "$lp" = "$ap" ] && hit=1; done; [ "$hit" -eq 0 ] && other="$other $lp"; done
        other=${other# }
        if [ -n "$other" ]; then
          say FAIL PORT "tcp/$AGENT_PORT LISTEN on [$addrs] held by pid=[$other], not by matched agent pid=[$AGENT_PIDS]"
        elif [ "$invisible" -eq 1 ]; then
          say PENDING PORT "tcp/$AGENT_PORT LISTEN on 0.0.0.0 [$addrs] but owner PID not visible to uid=$EUID; cannot confirm it belongs to agent pid=[$AGENT_PIDS]"
        else
          say OK PORT "tcp/$AGENT_PORT LISTEN on 0.0.0.0 [$addrs], owner pid=[$vis_pids] matches agent pid=[$AGENT_PIDS]"
        fi
      fi
    fi
  fi
fi

# PID for the monitor.log record: the confirmed Agent PID. The PID that owns the LISTEN socket
# (when visible and part of the matched Agent PIDs) is preferred; otherwise the first (oldest) matched
# Agent PID. No Agent process => stays N/A (never invented).
if [ "$PROC_OK" -eq 1 ]; then
  REC_PID="${AGENT_PIDS%% *}"
  for lp in ${vis_pids:-}; do for ap in $AGENT_PIDS; do [ "$lp" = "$ap" ] && { REC_PID="$lp"; break 2; }; done; done
fi

# ---------------------------------------------------------------- C. Firewall (UFW)
# 'ufw status' needs root (ufw refuses non-root; /etc/ufw/*.rules are 0640 root and iptables is root-only).
# Least-privilege solution (/etc/sudoers.d/90-b4-agent-admin-ufw-status): the monitoring account may run
# EXACTLY `/usr/sbin/ufw status` via `sudo -n` (never prompts, so cron cannot hang). Results:
#   Status: active   -> OK        Status: inactive -> WARNING (does NOT change the exit code)
#   sudo/permission refused -> UNKNOWN    anything else (command missing, unexpected output, timeout) -> ERROR
# ufw.conf ENABLED is only a hint (it does not prove packets are being filtered).
hint="ufw.conf ENABLED=$(sed -n 's/^ENABLED=//p' /etc/ufw/ufw.conf 2>/dev/null | head -1)"
UFW_BIN=/usr/sbin/ufw
UFW_HOOK="${MONITOR_UFW_CMD:-}"   # test hook: stub command that prints 'ufw status' output (run directly)
TMO=""; command -v timeout >/dev/null 2>&1 && TMO="timeout 15"
ufw_run=""; ufw_how=""
if [ -n "$UFW_HOOK" ]; then
  command -v "$UFW_HOOK" >/dev/null 2>&1 && { ufw_run="$UFW_HOOK"; ufw_how=hook; }
elif [ -x "$UFW_BIN" ]; then
  if [ "$EUID" -eq 0 ]; then ufw_run="$UFW_BIN"; ufw_how=root
  elif command -v sudo >/dev/null 2>&1; then ufw_run="sudo -n $UFW_BIN"; ufw_how=sudo
  else ufw_how=nosudo; fi
fi
if [ "$ufw_how" = nosudo ]; then
  say UNKNOWN FIREWALL "cannot read ufw status as uid=$EUID: not root and sudo is not installed. hint only: $hint"
elif [ -z "$ufw_run" ]; then
  say WARNING FIREWALL "ufw command not found (no UFW firewall)"
else
  # shellcheck disable=SC2086
  uout=$($TMO $ufw_run status 2>&1 </dev/null); urc=$?
  first=$(printf '%s\n' "$uout" | head -1)
  if [ "$urc" -eq 0 ] && [ "${first#Status: }" = "active" ]; then
    say OK FIREWALL "ufw active (checked via $ufw_how)"
  elif [ "$urc" -eq 0 ] && [ "${first#Status: }" = "inactive" ]; then
    say WARNING FIREWALL "ufw inactive (checked via $ufw_how)"
  elif printf '%s' "$uout" | grep -qiE 'need to be root|permission denied|not permitted|a password is required|not allowed to|may not run sudo|no tty present|sudo:'; then
    say UNKNOWN FIREWALL "cannot read ufw status as uid=$EUID via $ufw_how (permission refused: ${first:0:80}). hint only: $hint"
  else
    say ERROR FIREWALL "ufw status failed (rc=$urc, via $ufw_how): ${first:0:100}"
  fi
fi

# ---------------------------------------------------------------- D. Resources
# CPU: two samples of the aggregate 'cpu' line in /proc/stat, CPU_INTERVAL seconds apart.
#      busy% = 100 * (dTotal - dIdle) / dTotal, total = user+nice+system+idle+iowait+irq+softirq+steal,
#      idle = idle+iowait.
STAT1="${MONITOR_PROC_STAT:-/proc/stat}"; STAT2="${MONITOR_PROC_STAT_2:-}"   # *_2: test hook
cpu_line() { awk '/^cpu /{t=0; for(i=2;i<=9;i++) t+=$i; print t, $5+$6; exit}' "$1" 2>/dev/null; }
s1=$(cpu_line "$STAT1")
if [ -n "$STAT2" ]; then s2=$(cpu_line "$STAT2"); else sleep "$CPU_INTERVAL"; s2=$(cpu_line "$STAT1"); fi
if [ -z "$s1" ] || [ -z "$s2" ]; then
  say ERROR CPU "cannot read cpu counters from $STAT1"
else
  cpu=$(awk -v a="$s1" -v b="$s2" 'BEGIN{split(a,x," "); split(b,y," "); dt=y[1]-x[1]; di=y[2]-x[2];
        if (dt<=0) {print "ERR"; exit} v=100*(dt-di)/dt; printf "%.6f %.1f", v, v}')
  if [ "$cpu" = "ERR" ]; then say ERROR CPU "no counter progress between samples (total delta <= 0)"
  else
    set -- $cpu; craw=$1; cpu=$2; REC_CPU=$cpu
    # compared UNROUNDED: 20.04% is > 20 (shown as 20.0% plus the raw value), exactly 20 is OK
    if gt "$craw" "$CPU_WARN"; then say WARNING CPU "usage=${cpu}% (raw ${craw}) > threshold ${CPU_WARN}%"
    else say OK CPU "usage=${cpu}% (threshold ${CPU_WARN}%)"; fi
  fi
fi

# MEM: (MemTotal - MemAvailable) / MemTotal from /proc/meminfo.
MEMINFO="${MONITOR_MEMINFO:-/proc/meminfo}"
mem=$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{ if (t>0 && a!="") printf "%.6f %.1f %d %d", 100*(t-a)/t, 100*(t-a)/t, t, a; else print "ERR"}' "$MEMINFO" 2>/dev/null)
if [ -z "$mem" ] || [ "$mem" = "ERR" ]; then
  say ERROR MEM "cannot read MemTotal/MemAvailable from $MEMINFO"
else
  set -- $mem; mraw=$1; mpct=$2; mtot=$3; mavail=$4; REC_MEM=$mpct
  if gt "$mraw" "$MEM_WARN"; then say WARNING MEM "usage=${mpct}% (raw ${mraw}) (total=${mtot}kB available=${mavail}kB) > threshold ${MEM_WARN}%"
  else say OK MEM "usage=${mpct}% (total=${mtot}kB available=${mavail}kB) (threshold ${MEM_WARN}%)"; fi
fi

# DISK: used / (used + avail) for DISK_PATH from 'df -Pk' (same basis as df's Use%, unrounded).
dsk=$(df -Pk "$DISK_PATH" 2>/dev/null | awk 'NR==2{u=$3; a=$4; if (u+a>0) printf "%.6f %.1f %s", 100*u/(u+a), 100*u/(u+a), $6; else print "ERR"}')
if [ -z "$dsk" ] || [ "$dsk" = "ERR" ]; then
  say ERROR DISK "df failed for $DISK_PATH"
else
  set -- $dsk; draw=$1; dpct=$2; dmnt=$3; REC_DISK=$dpct
  if gt "$draw" "$DISK_WARN"; then say WARNING DISK "usage=${dpct}% (raw ${draw}) path=$DISK_PATH mount=$dmnt > threshold ${DISK_WARN}%"
  else say OK DISK "usage=${dpct}% path=$DISK_PATH mount=$dmnt (threshold ${DISK_WARN}%)"; fi
fi

write_record
finish
