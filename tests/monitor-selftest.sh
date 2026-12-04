#!/bin/bash
# monitor-selftest.sh - verify monitor.sh watch / run-agent.sh / supervise.py / check-env.sh with SAFE
# synthetic processes only (fake-agent.py, a renamed copy of sleep, exec-fail-fixture). The provided
# agent-leak-app is never run. Results are tool tests, NOT evidence for the B4-2 fault experiments.
#
# usage (in the guest): sudo bash monitor-selftest.sh
# Records: /var/lib/agent-lab/selftest/<timestamp>/ (separate from real experiments)
set -u
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin
[ "$EUID" -eq 0 ] || { echo "run as root (sudo)"; exit 2; }
BIN=/opt/agent-app/bin; MON=$BIN/monitor.sh; RUN=$BIN/run-agent.sh; CHK=$BIN/check-env.sh
TESTS=/opt/agent-lab/tests; FAKE=$TESTS/fake-agent.py; APPBIN=/opt/agent-app/agent-leak-app
LOGD=/var/log/agent-app
ROOT=/var/lib/agent-lab/selftest/$(date +%Y%m%dT%H%M%S); mkdir -p "$ROOT"
TMP=$(mktemp -d /tmp/b42-selftest.XXXXXX); chmod 0755 "$TMP"
LEARNER=${SUDO_USER:-}; [ -n "$LEARNER" ] && [ "$LEARNER" != root ] || LEARNER=""
RUID=$(id -u agent-runner); RGID=$(id -g agent-runner)
SETS=(--set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=50 --set MULTI_THREAD_ENABLE=true)
N=0; FAILS=0
ok()  { N=$((N+1)); printf 'ok %d - %s\n' "$N" "$1"; }
nok() { N=$((N+1)); FAILS=$((FAILS+1)); printf 'not ok %d - %s :: %s\n' "$N" "$1" "$2"; }
expect_rc() { # desc want got
  if [ "$3" -eq "$2" ]; then ok "$1 (exit $3)"; else nok "$1" "exit $3, want $2"; fi; }
check() { # desc command...
  local d=$1; shift; if "$@"; then ok "$d"; else nok "$d" "check failed: $*"; fi; }
# negative checks pass only on a real "no match" (exit 1), never on an error (exit 2, missing file, ...)
absent()  { "$@" >/dev/null 2>&1; [ $? -eq 1 ]; }                       # grep -q / pgrep found nothing
no_rows() { [ -r "$1" ] && local o && o=$(awk -F, "$2" "$1") && [ -z "$o" ]; }  # file readable, awk prints nothing
no_glob() { ! compgen -G "$1" >/dev/null; }                                # no path matches
port_free() { local o; o=$(ss -H -ltn 'sport = :15034') && [ -z "$o" ]; }  # ss must succeed AND show nothing
# Gate cases that name the provided app also use --user nobody and --max-runtime 1: if the gate ever failed
# open, the preflight (nobody cannot read the key) would still refuse (65) before anything starts.
NOAPP=(--user nobody --max-runtime 1)
csvmax() { awk -F, -v c="$2" 'NR>1 && $c!="" {if($c+0>m)m=$c+0} END{print m+0}' "$1"; }
col() { head -1 "$1" | tr ',' '\n' | grep -nx "$2" | cut -d: -f1; }
meta() { sed -n "s/^$2=//p" "$1/run.txt" | tail -1; }
latest() { ls -1d "$ROOT"/exp/*-"$1" 2>/dev/null | tail -1; }
wait_pid() { # NAME -> PID of the running command (from run.txt), up to 10 s
  local i e p; for i in $(seq 1 100); do e=$(latest "$1"); p=$([ -n "$e" ] && meta "$e" pid); [ -n "$p" ] && { echo "$p"; return 0; }; sleep 0.1; done; return 1; }
LOGD_EMPTY=0; [ -z "$(ls -A "$LOGD")" ] && LOGD_EMPTY=1
ODDNAME="b42-selftest-"$'\xff'".log"   # a valid Linux file name that is not UTF-8
COPYTOOL=""                            # set only when this run created it (cleanup removes only that)
cleanup() {
  pkill -f "$TMP/b42-unique-sleep" 2>/dev/null; pkill -f "$FAKE" 2>/dev/null
  [ -n "$COPYTOOL" ] && rm -f -- "$COPYTOOL"
  mountpoint -q "$TMP/full" 2>/dev/null && umount "$TMP/full"
  mountpoint -q "$TMP/full2" 2>/dev/null && umount "$TMP/full2"
  [ "$LOGD_EMPTY" -eq 1 ] && rm -f "$LOGD/b42-selftest-marker.log" "$LOGD/b42-selftest-link" "$LOGD/$ODDNAME"
  rm -rf "$TMP"
}
trap cleanup EXIT
cp /usr/bin/sleep "$TMP/b42-unique-sleep"; chmod 0755 "$TMP/b42-unique-sleep"
printf '# selftest %s  records %s\n' "$(date -Is)" "$ROOT"
printf '# tools %s\n' "$(cd $BIN && sha256sum monitor.sh run-agent.sh check-env.sh supervise.py | awk '{printf "%s%s:%s", (NR>1?" ":""), $2, substr($1,1,12)}')"

# ---------------------------------------------------------------- 1. argument errors
"$MON" watch >/dev/null 2>&1;                          expect_rc "watch without target -> usage error" 2 $?
"$MON" watch --pid abc >/dev/null 2>&1;                expect_rc "watch --pid abc -> usage error" 2 $?
"$MON" watch --pid 1 --exe /bin/sh >/dev/null 2>&1;    expect_rc "watch --pid and --exe together -> usage error" 2 $?
"$MON" watch --pid 1 --interval 0.1 --out "$TMP/x" >/dev/null 2>&1; expect_rc "watch --interval 0.1 -> usage error" 2 $?
"$MON" watch --pid 1 --interval 0.255 --out "$TMP/x" >/dev/null 2>&1; expect_rc "watch --interval with 3 decimals -> usage error" 2 $?
"$MON" watch --pid 1 --bogus >/dev/null 2>&1;          expect_rc "watch unknown option -> usage error" 2 $?
"$MON" health extra >/dev/null 2>&1;                   expect_rc "health with extra argument -> usage error" 2 $?
"$MON" nosuchmode >/dev/null 2>&1;                     expect_rc "unknown mode -> usage error" 2 $?
NOPID=$(( $(cat /proc/sys/kernel/pid_max) - 7 )); while [ -e /proc/$NOPID ]; do NOPID=$((NOPID-1)); done
"$MON" watch --pid "$NOPID" --out "$TMP/nopid" >/dev/null 2>&1; expect_rc "watch non-existent PID $NOPID -> target error" 1 $?
check "no output dir left for the non-existent PID" test ! -e "$TMP/nopid"
"$MON" watch --exe "$TMP/does-not-exist" >/dev/null 2>&1; expect_rc "watch --exe with no such process -> target error" 1 $?

# ---------------------------------------------------------------- 2. identification and PID reuse guard (at start)
"$TMP/b42-unique-sleep" 30 & S1=$!
"$TMP/b42-unique-sleep" 30 & S2=$!
sleep 0.3
"$MON" watch --exe "$TMP/b42-unique-sleep" >/dev/null 2>&1; expect_rc "--exe matching 2 processes -> ambiguous, refused" 1 $?
kill "$S2"; wait "$S2" 2>/dev/null
"$MON" watch --exe "$TMP/b42-unique-sleep" --duration 1 --out "$TMP/exe1" >/dev/null 2>&1; expect_rc "--exe single match -> watched" 0 $?
check "--exe identified the right PID ($S1)" grep -q "WATCH_START pid=$S1 .*identified_by=exe-match:exe" "$TMP/exe1/events.log"
T1=$(awk '{print $22}' /proc/$S1/stat)
"$MON" watch --pid "$S1" --start-ticks $((T1+1)) --out "$TMP/reuse" >/dev/null 2>&1; expect_rc "--start-ticks mismatch at start (PID reuse) -> refused" 1 $?
check "no output dir left after PID reuse refusal" test ! -e "$TMP/reuse"
"$MON" watch --pid "$S1" --start-ticks "$T1" --duration 1 --out "$TMP/exe1" >/dev/null 2>&1; expect_rc "existing output dir is not overwritten" 2 $?
kill "$S1"; wait "$S1" 2>/dev/null
if [ -n "$LEARNER" ]; then
  setpriv --reuid agent-runner --regid agent-runner --init-groups "$TMP/b42-unique-sleep" 4 & S3=$!
  sleep 0.3
  install -d -o "$LEARNER" -m 0755 "$TMP/nonroot"   # output dir the non-root user may write
  setpriv --reuid "$LEARNER" --regid "$LEARNER" --init-groups "$MON" watch --exe "$TMP/b42-unique-sleep" --interval 0.5 --out "$TMP/nonroot" >/dev/null 2>&1
  expect_rc "non-root watch of another user's process (until it ends)" 0 $?
  check "non-root identification fell back to argv[0]" grep -q "identified_by=exe-match:argv0" "$TMP/nonroot/events.log"
  check "non-root watch wrote sample rows" test "$(awk -F, 'NR>1' "$TMP/nonroot/proc.csv" | wc -l)" -ge 2
  check "non-root sees no socket owner (listen_owner na/unknown, never yes)" no_rows "$TMP/nonroot/proc.csv" 'NR>1 && $21=="yes"'
  check "non-root watch detected the end (TARGET_GONE)" grep -q TARGET_GONE "$TMP/nonroot/events.log"
  wait "$S3" 2>/dev/null
fi

# ---------------------------------------------------------------- 3. write errors are reported (exit 2), not hidden
mkdir "$TMP/full" && mount -t tmpfs -o size=8k,mode=0755 tmpfs "$TMP/full"
"$TMP/b42-unique-sleep" 5 & S4=$!
"$MON" watch --pid "$S4" --duration 2 --interval 0.2 --out "$TMP/full/w" >"$TMP/full.out" 2>&1
expect_rc "watch into a full filesystem -> exit 2 (records incomplete)" 2 $?
check "  WRITE_ERROR and write_errors=1 reported on stdout" bash -c "grep -q WRITE_ERROR '$TMP/full.out' && grep -q 'WATCH_END .*write_errors=1' '$TMP/full.out'"
kill "$S4" 2>/dev/null; wait "$S4" 2>/dev/null; umount "$TMP/full"

# ---------------------------------------------------------------- 4. preflight, allow-list and approval gate
"$RUN" --name pre1 --exp-root "$ROOT/exp" --set MEMORY_LIMIT=600 --set CPU_MAX_OCCUPY=50 --set MULTI_THREAD_ENABLE=true -- "$FAKE" >"$TMP/pre1" 2>&1
expect_rc "MEMORY_LIMIT=600 -> preflight refused" 65 $?
check "preflight message names MEMORY_LIMIT range" grep -q "MEMORY_LIMIT=600 out of range 50-512" "$TMP/pre1"
"$RUN" --name pre2 --exp-root "$ROOT/exp" --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=9 --set MULTI_THREAD_ENABLE=yes -- "$FAKE" >"$TMP/pre2" 2>&1
expect_rc "CPU_MAX_OCCUPY=9, MULTI_THREAD_ENABLE=yes -> preflight refused" 65 $?
check "both value errors reported" bash -c "grep -q 'CPU_MAX_OCCUPY=9 out of range' '$TMP/pre2' && grep -q \"MULTI_THREAD_ENABLE='yes'\" '$TMP/pre2'"
"$RUN" --name pre3 --exp-root "$ROOT/exp" -- "$FAKE" >"$TMP/pre3" 2>&1
expect_rc "experiment values missing -> refused" 65 $?
"$RUN" --name pre4 --exp-root "$ROOT/exp" --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=50 -- "$FAKE" >"$TMP/pre4" 2>&1
expect_rc "one experiment value missing (only 2 of 3 --set) -> refused" 65 $?
"$RUN" --name pre5 --exp-root "$ROOT/exp" "${SETS[@]}" --set MEMORY_LIMIT=64 -- "$FAKE" >/dev/null 2>&1
expect_rc "the same --set key twice -> usage error" 64 $?
"$RUN" --name pre6 --exp-root "$ROOT/exp" --interval 0.1 "${SETS[@]}" -- "$FAKE" >/dev/null 2>&1
expect_rc "--interval 0.1 is refused before anything starts" 64 $?
check "no experiment dir created by refused runs" no_glob "$ROOT/exp/*-pre[0-9]"
check "no synthetic process started by refused runs" absent pgrep -f '[f]ake-agent[.]py'
"$RUN" --name x -- relative/cmd >/dev/null 2>&1;       expect_rc "relative command path -> usage error" 64 $?
"$RUN" --name $'bad\033[31mname' "${SETS[@]}" -- "$FAKE" >"$TMP/badname" 2>&1; expect_rc "bad --name -> usage error" 64 $?
check "  error message has no control characters (value sanitised)" absent grep -q $'\033' "$TMP/badname"
before=$(ls -l --time-style=full-iso "$LOGD")
"$RUN" --name gate --exp-root "$ROOT/exp" "${NOAPP[@]}" "${SETS[@]}" -- "$APPBIN" >"$TMP/gate" 2>&1
expect_rc "provided app without --approved-app-run -> refused" 66 $?
ln -s "$APPBIN" "$TMP/app-link"
"$RUN" --name gate2 --exp-root "$ROOT/exp" "${NOAPP[@]}" "${SETS[@]}" -- "$TMP/app-link" >/dev/null 2>&1
expect_rc "provided app through a symlink without approval -> refused" 66 $?
"$RUN" --name gate3 --exp-root "$ROOT/exp" "${SETS[@]}" -- /usr/bin/sleep 1 >"$TMP/gate3" 2>&1
expect_rc "command outside $TESTS without approval (/usr/bin/sleep) -> refused" 66 $?
"$RUN" --name gate4 --exp-root "$ROOT/exp" "${NOAPP[@]}" "${SETS[@]}" -- /usr/bin/env "$APPBIN" >/dev/null 2>&1
expect_rc "provided app wrapped in /usr/bin/env -> refused" 66 $?
"$RUN" --name gate5 --exp-root "$ROOT/exp" --approved-app-run "${SETS[@]}" -- "$FAKE" >"$TMP/gate5" 2>&1
expect_rc "--approved-app-run with a command other than the app -> refused" 66 $?
check "  message says approval allows only the provided app" grep -q "allows only the provided app" "$TMP/gate5"
COPYTOOL=$(mktemp "$TESTS/b42-selftest-copy.XXXXXX") && cp "$FAKE" "$COPYTOOL" && chmod 0755 "$COPYTOOL"
"$RUN" --name gate6 --exp-root "$ROOT/exp" "${SETS[@]}" -- "$COPYTOOL" >/dev/null 2>&1
expect_rc "root-owned copy in $TESTS that is not a deployed tool -> refused" 66 $?
rm -f -- "$COPYTOOL"; COPYTOOL=""
check "provided app was not started (no process)" absent pgrep -f '^/opt/agent-app/agent-leak-app'
check "app log dir unchanged by the refused runs" test "$before" = "$(ls -l --time-style=full-iso "$LOGD")"
check "no experiment dir for the refused gate runs" no_glob "$ROOT/exp/*-gate*"
{ grep -v '^AGENT_PORT=' /etc/default/agent-app; echo AGENT_PORT=15035; } >"$TMP/env-badport"
env B42_ENV_FILE="$TMP/env-badport" B42_CHECK_ENV=/bin/true B42_MONITOR=/bin/true \
  "$RUN" --name envovr --exp-root "$ROOT/exp" "${SETS[@]}" -- "$FAKE" --exit-code 0 >/dev/null 2>&1
expect_rc "B42_* environment overrides are ignored (fixed tool and env paths)" 0 $?
E=$(latest envovr)
check "  real env file and real watcher were used" bash -c "grep -q 'env file /etc/default/agent-app' '$E/preflight.txt' && grep -q WATCH_START '$E/events.log'"

# ---------------------------------------------------------------- 5. full synthetic run (CPU, RSS, threads, port, exit code)
[ "$LOGD_EMPTY" -eq 1 ] && ( sleep 2; setpriv --reuid agent-runner --regid agent-runner --init-groups bash -c \
  "umask 027; echo marker >'$LOGD/b42-selftest-marker.log'; ln -s /etc/shadow '$LOGD/b42-selftest-link'; : >'$LOGD/$ODDNAME'" ) &
"$RUN" --name load --exp-root "$ROOT/exp" --interval 0.5 "${SETS[@]}" -- "$FAKE" \
  --listen 15034 --cpu-sec 4 --mem-mib 96 --mem-step 16 --lock-sec 4 --threads 3 --odd-comm --hold-sec 1 --exit-code 3 >"$TMP/load" 2>&1
expect_rc "wrapper returns the command's exit code" 3 $?
wait
E=$(latest load); P=$E/proc.csv; T=$E/threads.csv
check "experiment dir has proc.csv threads.csv events.log run.txt" test -s "$P" -a -s "$T" -a -s "$E/events.log" -a -s "$E/run.txt"
check "run.txt exit_kind=exit exit_code=3 stop_reason=none wrapper_sent=none" \
  test "$(meta "$E" exit_kind)/$(meta "$E" exit_code)/$(meta "$E" stop_reason)/$(meta "$E" wrapper_sent)" = "exit/3/none/none"
check "run.txt observation=complete (watch_exit=0, ended by itself)" \
  test "$(meta "$E" observation)/$(meta "$E" watch_exit)/$(meta "$E" watch_stopped_by_wrapper)" = "complete/0/no"
rss=$(meta "$E" ru_maxrss_kib); check "run.txt ru_maxrss_kib from wait4 >= 98304 KiB for the 96 MiB phase ($rss)" test "${rss:-0}" -ge 98304
check "run.txt keeps the full command line and all 4 tool hashes (no truncation)" \
  bash -c "[[ '$(meta "$E" command)' == *'--hold-sec 1 --exit-code 3' ]] && [[ '$(meta "$E" tools_sha256)' == *supervise.py:* ]]"
PID=$(meta "$E" pid)
check "all proc.csv rows are the recorded PID $PID" no_rows "$P" "NR>1 && \$4!=$PID"
check "proc.csv has >= 10 rows" test "$(awk -F, 'NR>1' "$P" | wc -l)" -ge 10
check "command ran as agent-runner (uid $RUID) with the validated env" grep -q "uid=$RUID env MEMORY_LIMIT=128 CPU_MAX_OCCUPY=50 MULTI_THREAD_ENABLE=true" "$E/app.stdout.log"
c=$(col "$P" proc_cpu_pct); cmax=$(csvmax "$P" "$c")
check "proc_cpu_pct reached >= 80 during the CPU phase (max $cmax; 100 = one core)" awk -v v="$cmax" 'BEGIN{exit !(v>=80)}'
s=$(col "$P" sys_cpu_pct); smax=$(csvmax "$P" "$s"); nc=$(getconf _NPROCESSORS_ONLN)
check "sys_cpu_pct stays on the whole-machine scale (max $smax <= 100, ncpu $nc)" awk -v v="$smax" 'BEGIN{exit !(v<=100 && v>0)}'
r=$(col "$P" rss_kib); rmin=$(awk -F, -v c="$r" 'NR==2{print $c}' "$P"); rmax=$(csvmax "$P" "$r")
check "rss_kib rose by >= 90000 KiB during the 96 MiB phase ($rmin -> $rmax)" awk -v a="$rmin" -v b="$rmax" 'BEGIN{exit !(b-a>=90000)}'
th=$(col "$P" threads); tmax=$(csvmax "$P" "$th")
check "threads column shows the extra waiting threads (max $tmax >= 4)" test "$tmax" -ge 4
ntid=$(awk -F, 'NR>1{print $4}' "$T" | sort -u | wc -l)
check "threads.csv recorded >= 4 distinct TIDs ($ntid)" test "$ntid" -ge 4
check "threads.csv has per-thread state and cpu_pct" bash -c "awk -F, 'NR>1 && \$6!=\"\" && \$7!=\"\"' '$T' | grep -q ."
check "threads.csv: the first row of every TID has an empty cpu_pct (no history from another thread)" \
  no_rows "$T" 'NR>1 && !seen[$4]++ && $7!=""'
check "threads.csv: every row has exactly 8 fields (comm with , \" TAB sanitised)" no_rows "$T" 'NF!=8'
check "threads.csv: odd thread name stored as w___1" grep -q ',w___1,' "$T"
wch=$(awk -F, 'NR>1 && $8!=""{print $8}' "$T" | sort | uniq -c | sort -rn | head -3 | paste -sd';' -)
check "threads.csv wchan collected (top: ${wch:-none})" test -n "$wch"
check "LISTEN on 15034 seen with owner=target (root watcher)" bash -c "awk -F, 'NR>1 && \$19==15034 && \$20==\"yes\" && \$21==\"yes\"' '$P' | grep -q ."
check "listen column is never 'error'" no_rows "$P" 'NR>1 && $20=="error"'
check "events.log: WATCH_START, TARGET_GONE|TARGET_EXITED, WATCH_END" bash -c "grep -q WATCH_START '$E/events.log' && grep -Eq 'TARGET_(GONE|EXITED)' '$E/events.log' && grep -q 'WATCH_END .*reason=target_' '$E/events.log'"
mono=$(awk -F, 'NR>2 && $2<=p{bad++} NR>1{p=$2} END{print bad+0}' "$P")
check "epoch_ms strictly increasing in proc.csv (violations $mono)" test "$mono" -eq 0
check "elapsed_s never decreases" no_rows "$P" 'NR>2 && $3<p {print} NR>1{p=$3}'
drift=$(awk -F, 'NR==2{e0=$2; s0=$3} NR>1{d=($2-e0)/1000-($3-s0); if(d<0)d=-d; if(d>m)m=d} END{printf "%.3f", m}' "$P")
check "elapsed_s (monotonic) and epoch_ms (wall) agree within 0.1 s (max drift $drift s)" awk -v v="$drift" 'BEGIN{exit !(v<=0.1)}'
check "no CLOCK_ADJUST in a normal run" absent grep -q CLOCK_ADJUST "$E/events.log"
med=$(awk -F, 'NR>2{print $2-p} NR>1{p=$2}' "$P" | sort -n | awk '{a[NR]=$1} END{print a[int((NR+1)/2)]}')
check "median sample interval ${med} ms for --interval 0.5 (400-700)" test "$med" -ge 400 -a "$med" -le 700
ls_ms=$(sed -n 's/.*last_seen_ms=\([0-9]*\).*/\1/p' "$E/events.log" | head -1)
fm_ms=$(sed -n 's/.*first_missing_ms=\([0-9]*\).*/\1/p' "$E/events.log" | head -1)
end_ms=$(meta "$E" end_epoch_ms)
# The wrapper (pidfd) and the watcher (sampling) observe the end independently: the wrapper end must lie after
# the last live sample and no later than one interval (500 ms) after the first sample that saw it gone/zombie.
lv_ms=$(awk -F, 'NR>1 && $6!="Z"{m=$2} END{print m+0}' "$P")
[ -z "$fm_ms" ] && fm_ms=$(awk -F, 'NR>1 && $6=="Z"{print $2; exit}' "$P")
check "wrapper end $end_ms between last live sample $lv_ms and first missing/zombie ${fm_ms:-none} + 500 ms" \
  bash -c "[ -n '$fm_ms' ] && [ $lv_ms -gt 0 ] && [ $lv_ms -le $end_ms ] && [ $end_ms -le $(( ${fm_ms:-0} + 500 )) ]"
check "port 15034 free after the run" port_free
if [ "$LOGD_EMPTY" -eq 1 ]; then
  check "app log copy dir has the source dir's owner and mode ($(stat -c '%U %a' "$LOGD"))" \
    test "$(stat -c '%U %a' "$E/app-logs" 2>/dev/null)" = "$(stat -c '%U %a' "$LOGD")"
  check "app log copy: regular file copied with its owner and mode (agent-runner 640)" \
    test "$(stat -c '%U %a' "$E/app-logs/b42-selftest-marker.log" 2>/dev/null)" = "agent-runner 640"
  check "app log copy: symlink in the log dir was NOT followed or copied" test ! -e "$E/app-logs/b42-selftest-link" -a ! -L "$E/app-logs/b42-selftest-link"
  check "app log copy: a non-UTF-8 file name is listed (escaped) and copied without error" \
    bash -c "grep -qF 'b42-selftest-\\udcff.log' '$E/app-logdir-after.txt' && [ -e '$E/app-logs/$ODDNAME' ] && [ \"\$(grep -c '^app_logs_error=' '$E/run.txt')\" = 0 ]"
  rm -f "$LOGD/b42-selftest-marker.log" "$LOGD/b42-selftest-link" "$LOGD/$ODDNAME"
  check "app log dir empty again after the copy test" test -z "$(ls -A "$LOGD")"
fi

# ---------------------------------------------------------------- 6. end status: exit code vs signal (wait4)
"$RUN" --name vol143 --exp-root "$ROOT/exp" "${SETS[@]}" -- "$FAKE" --exit-code 143 >/dev/null 2>&1
expect_rc "voluntary exit(143): wrapper status 143" 143 $?
E=$(latest vol143)
check "  run.txt exit_kind=exit exit_code=143 (NOT a SIGTERM), wrapper_sent=none" \
  test "$(meta "$E" exit_kind)/$(meta "$E" exit_code)/$(meta "$E" signal)/$(meta "$E" wrapper_sent)" = "exit/143//none"
"$RUN" --name maxrt --exp-root "$ROOT/exp" --max-runtime 2 "${SETS[@]}" -- "$FAKE" --hold-sec 30 >/dev/null 2>&1
expect_rc "--max-runtime 2 stops the command by SIGTERM (status 128+15)" 143 $?
E=$(latest maxrt)
check "  run.txt exit_kind=signal signal=TERM stop_reason=max_runtime wrapper_sent=TERM" \
  test "$(meta "$E" exit_kind)/$(meta "$E" signal)/$(meta "$E" stop_reason)/$(meta "$E" wrapper_sent)" = "signal/TERM/max_runtime/TERM"
d=$(meta "$E" duration_ms); check "  duration about 2 s ($d ms)" test "$d" -ge 1800 -a "$d" -le 4000
"$RUN" --name vol137 --exp-root "$ROOT/exp" "${SETS[@]}" -- "$FAKE" --exit-code 137 >/dev/null 2>&1
expect_rc "voluntary exit(137): wrapper status 137" 137 $?
E=$(latest vol137)
check "  run.txt exit_kind=exit exit_code=137 (NOT a SIGKILL)" test "$(meta "$E" exit_kind)/$(meta "$E" exit_code)" = "exit/137"
check "  no child process -> no worker record (worker_observation=none)" \
  test "$(meta "$E" worker_observation)/$(meta "$E" worker_pid)" = "none/"
"$RUN" --name child --exp-root "$ROOT/exp" "${SETS[@]}" -- "$FAKE" --child-sec 2 --hold-sec 4 >/dev/null 2>&1
expect_rc "command with a worker child (like the provided app): status 0" 0 $?
E=$(latest child); W=$(meta "$E" worker_pid)
check "  worker child found and watched: worker_pid=$W, worker/ records complete, not left running" \
  test -n "$W" -a "$(meta "$E" worker_observation)/$(meta "$E" worker_left_running)" = "complete/no"
check "  worker/events.log watched that PID and saw it end (gone, or zombie: the synthetic parent does not reap it)" \
  bash -c "grep -q 'WATCH_START pid=$W ' '$E/worker/events.log' && grep -qE 'TARGET_(GONE|EXITED) pid=$W ' '$E/worker/events.log'"
"$RUN" --name childleft --exp-root "$ROOT/exp" "${SETS[@]}" -- "$FAKE" --child-sec 60 --hold-sec 1 >"$TMP/childleft" 2>&1
expect_rc "worker child outlives the command: wrapper still returns the command's status 0" 0 $?
E=$(latest childleft)
check "  run.txt worker_left_running=yes_killed and a warning" bash -c "[ '$(meta "$E" worker_left_running)' = yes_killed ] && grep -q 'was still running after the command ended' '$TMP/childleft'"
check "  no synthetic process left running" absent pgrep -f '[f]ake-agent[.]py'
"$RUN" --name esc --exp-root "$ROOT/exp" --max-runtime 1 "${SETS[@]}" -- "$FAKE" --ignore-term --hold-sec 30 >"$TMP/esc" 2>&1
expect_rc "SIGTERM ignored -> SIGKILL 10 s later (status 128+9)" 137 $?
E=$(latest esc)
check "  run.txt signal=KILL wrapper_sent=TERM,KILL kill_escalated_ts set" \
  bash -c "[ '$(meta "$E" exit_kind)/$(meta "$E" signal)/$(meta "$E" wrapper_sent)' = signal/KILL/TERM,KILL ] && [ -n '$(meta "$E" kill_escalated_ts)' ]"
d=$(meta "$E" duration_ms); check "  escalation after 1 s + 10 s ($d ms, 10500-14000)" test "$d" -ge 10500 -a "$d" -le 14000
"$RUN" --name extkill --exp-root "$ROOT/exp" "${SETS[@]}" -- "$FAKE" --hold-sec 30 >/dev/null 2>&1 & W=$!
XP=$(wait_pid extkill); sleep 0.5
st=/proc/$XP/status
check "least privilege of the running command: uid/gid agent-runner, no extra groups, NoNewPrivs 1, no capabilities" \
  bash -c "grep -Eq '^Uid:\s+$RUID\s+$RUID\s+$RUID\s+$RUID$' $st && grep -Eq '^Gid:\s+$RGID\s+$RGID\s+$RGID\s+$RGID$' $st \
    && grep -Eq '^Groups:\s+$RGID\s*$' $st && grep -q '^NoNewPrivs:\s*1' $st && grep -q '^CapEff:\s*0000000000000000' $st \
    && grep -q '^CapPrm:\s*0000000000000000' $st"
check "command runs in its own process group (pgid = pid, not the wrapper's)" test "$(ps -o pgid= -p "$XP" | tr -d ' ')" = "$XP"
check "command has a clean environment (only PATH LANG HOME USER LOGNAME + 8 official variables)" \
  test "$(tr '\0' '\n' </proc/$XP/environ | cut -d= -f1 | sort | paste -sd' ')" = \
       "AGENT_HOME AGENT_KEY_PATH AGENT_LOG_DIR AGENT_PORT AGENT_UPLOAD_DIR CPU_MAX_OCCUPY HOME LANG LOGNAME MEMORY_LIMIT MULTI_THREAD_ENABLE PATH USER"
kill -KILL "$XP"; wait "$W"; rc=$?
expect_rc "external SIGKILL (like the kernel OOM killer): status 128+9" 137 "$rc"
E=$(latest extkill)
check "  run.txt signal=KILL stop_reason=none wrapper_sent=none (not sent by the wrapper)" \
  test "$(meta "$E" exit_kind)/$(meta "$E" signal)/$(meta "$E" stop_reason)/$(meta "$E" wrapper_sent)" = "signal/KILL/none/none"
"$RUN" --name execfail --exp-root "$ROOT/exp" "${SETS[@]}" -- "$TESTS/exec-fail-fixture" >"$TMP/execfail" 2>&1
expect_rc "exec failure (missing interpreter) -> wrapper error, nothing ran" 70 $?
E=$(latest execfail)
check "  run.txt started=no exec_error=ENOENT exit_kind=not_started (not an exit code 126/127)" \
  bash -c "[ '$(meta "$E" started)/$(meta "$E" exit_kind)' = no/not_started ] && grep -q '^exec_error=ENOENT' '$E/run.txt' && [ \"\$(grep -c '^exit_code=' '$E/run.txt')\" = 0 ]"
env --default-signal=INT "$RUN" --name opstop --exp-root "$ROOT/exp" "${SETS[@]}" -- "$FAKE" --hold-sec 30 >/dev/null 2>&1 & W=$!
wait_pid opstop >/dev/null; sleep 1; kill -INT "$W"; wait "$W"; rc=$?
expect_rc "Ctrl-C (SIGINT) on the wrapper -> command stopped by SIGTERM" 143 "$rc"
E=$(latest opstop)
check "  run.txt stop_reason=operator_INT signal=TERM" test "$(meta "$E" stop_reason)/$(meta "$E" signal)" = operator_INT/TERM
check "  watcher saw the end after the operator stop" grep -q 'WATCH_END .*reason=target_' "$E/events.log"
"$RUN" --name opterm --exp-root "$ROOT/exp" "${SETS[@]}" -- "$FAKE" --hold-sec 30 >/dev/null 2>&1 & W=$!
wait_pid opterm >/dev/null; sleep 1; kill -TERM "$W"; wait "$W"; rc=$?
expect_rc "SIGTERM on the wrapper -> recorded, command stopped by SIGTERM" 143 "$rc"
check "  run.txt stop_reason=operator_TERM" test "$(meta "$(latest opterm)" stop_reason)" = operator_TERM

# ---------------------------------------------------------------- 7. observation failure is recorded separately
"$RUN" --name wkill --exp-root "$ROOT/exp" "${SETS[@]}" -- "$FAKE" --hold-sec 5 --exit-code 0 >"$TMP/wkill" 2>&1 & W=$!
XP=$(wait_pid wkill); sleep 1.5
pkill -KILL -f "monitor.sh watch --pid $XP "
wait "$W"; rc=$?
expect_rc "watcher killed mid-run: wrapper still returns the command's own status" 0 "$rc"
E=$(latest wkill)
check "  run.txt exit_code=0 and observation=incomplete, watch_exit=signal:KILL, watch_ended_early_ts set" \
  bash -c "[ '$(meta "$E" exit_code)/$(meta "$E" observation)/$(meta "$E" watch_exit)' = 0/incomplete/signal:KILL ] && [ -n '$(meta "$E" watch_ended_early_ts)' ]"
check "  operator warned about the incomplete observation" grep -q 'WARNING observation is incomplete' "$TMP/wkill"
"$RUN" --name slowwatch --exp-root "$ROOT/exp" --interval 12 "${SETS[@]}" -- "$FAKE" --hold-sec 1 >/dev/null 2>&1
expect_rc "--interval 12 with a 1 s command" 0 $?
E=$(latest slowwatch)
check "  watcher had interval+5 s and finished by itself (observation=complete, not stopped by the wrapper)" \
  test "$(meta "$E" observation)/$(meta "$E" watch_stopped_by_wrapper)/$(meta "$E" watch_end_reason)" = complete/no/target_gone

mkdir "$TMP/full2" && mount -t tmpfs -o size=4k,mode=0755 tmpfs "$TMP/full2"
"$RUN" --name fullexp --exp-root "$TMP/full2" --max-runtime 1 "${SETS[@]}" -- "$FAKE" --hold-sec 30 >"$TMP/fullexp" 2>&1
expect_rc "experiment dir on a full filesystem: the stop (SIGTERM) still happens" 143 $?
check "  run.txt write failure reported, record marked incomplete" bash -c "grep -q 'cannot write run.txt' '$TMP/fullexp' && grep -q 'record is incomplete' '$TMP/fullexp'"
check "  no command left running" absent pgrep -f '[f]ake-agent[.]py'
umount "$TMP/full2"

# ---------------------------------------------------------------- 8. check-env error cases (temporary env files)
mkenv() { install -m 0644 -o root -g root /dev/null "$TMP/env"; cat >"$TMP/env"; }
grep -v '^AGENT_PORT=' /etc/default/agent-app | { cat; echo AGENT_PORT=15035; } | mkenv
"$CHK" --env-file "$TMP/env" --paths-only >"$TMP/c1" 2>&1; expect_rc "AGENT_PORT=15035 -> error" 1 $?
check "  message names the official port" grep -q "AGENT_PORT='15035' but the official value is '15034'" "$TMP/c1"
grep -v '^AGENT_HOME=' /etc/default/agent-app | mkenv
"$CHK" --env-file "$TMP/env" --paths-only >"$TMP/c2" 2>&1; expect_rc "AGENT_HOME missing -> error" 1 $?
{ cat /etc/default/agent-app; echo 'export X=1'; } | mkenv
"$CHK" --env-file "$TMP/env" --paths-only >"$TMP/c3" 2>&1; expect_rc "malformed line (export) -> error" 1 $?
cat /etc/default/agent-app | mkenv; chmod 0666 "$TMP/env"
"$CHK" --env-file "$TMP/env" --paths-only >"$TMP/c4" 2>&1; expect_rc "group/other-writable env file -> error" 1 $?
{ cat /etc/default/agent-app; echo MEMORY_LIMIT=128; } | mkenv
"$CHK" --env-file "$TMP/env" --paths-only >"$TMP/c4b" 2>&1; expect_rc "experiment value inside the env file -> error" 1 $?
check "  message says to give it per run with --set" grep -q "MEMORY_LIMIT must not be in the env file" "$TMP/c4b"
"$CHK" --paths-only --set MEMORY_LIMIT=abc >"$TMP/c5" 2>&1; expect_rc "MEMORY_LIMIT=abc -> error" 1 $?
"$CHK" --paths-only --set MEMORY_LIMIT=050 >"$TMP/c6" 2>&1; expect_rc "MEMORY_LIMIT=050 (leading zero) -> error" 1 $?
"$CHK" --paths-only --set MEMORY_LIMIT=$'1\0332' >"$TMP/c6b" 2>&1; expect_rc "MEMORY_LIMIT with an escape byte -> error" 1 $?
check "  the escape byte is not echoed (value sanitised)" absent grep -q $'\033' "$TMP/c6b"
"$CHK" --set MEMORY_LIMIT=50 --set CPU_MAX_OCCUPY=100 --set MULTI_THREAD_ENABLE=false >"$TMP/c7" 2>&1; expect_rc "boundary values 50/100/false -> OK" 0 $?
"$CHK" --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=10 --set MULTI_THREAD_ENABLE=true >"$TMP/c8" 2>&1; expect_rc "boundary values 512/10/true -> OK" 0 $?
"$CHK" --paths-only --as agent-runner >"$TMP/c8b" 2>&1; expect_rc "--as agent-runner (deployed layout) -> OK" 0 $?
check "  key is root:agent-runner 0640, run user has nologin and no extra groups" \
  bash -c "grep -q 'secret.key present (root:agent-runner 640' '$TMP/c8b' && grep -q 'run user shell /usr/sbin/nologin' '$TMP/c8b'"
"$CHK" --paths-only --as nobody >"$TMP/c9" 2>&1; expect_rc "--as nobody (no access to key/upload/log) -> error" 1 $?
check "  nobody cannot read secret.key" grep -q "nobody cannot read secret.key" "$TMP/c9"
check "  key group must be the run user's group" grep -q "secret.key group must be the run user's group" "$TMP/c9"
"$CHK" --set FOO=1 >/dev/null 2>&1; expect_rc "--set of a non-experiment key -> usage error" 2 $?
if [ -n "$LEARNER" ]; then
  "$CHK" --paths-only --as "$LEARNER" >"$TMP/c9b" 2>&1; expect_rc "--as a login user with extra groups -> error" 1 $?
  check "  login shell and supplementary groups reported" bash -c "grep -q 'has a login shell' '$TMP/c9b' && grep -q 'has supplementary groups' '$TMP/c9b'"
  setpriv --reuid "$LEARNER" --regid "$LEARNER" --init-groups "$CHK" --paths-only >"$TMP/c10" 2>&1
  expect_rc "non-root check-env: key dir not accessible -> warning, not a false error" 0 $?
  check "  non-root check-env reports the key as not inspectable" grep -q "WARN.*cannot inspect secret.key" "$TMP/c10"
fi
check "no output or record contains the key content" absent grep -rqF -f /opt/agent-app/api_keys/secret.key "$TMP" "$ROOT"

# ---------------------------------------------------------------- 9. health mode (B4-1 behaviour) still works
MONITOR_LOG_FILE="$TMP/health.log" "$MON" >"$TMP/health.out" 2>&1; expect_rc "health check without the app -> UNHEALTHY" 1 $?
check "health record keeps the official one-line format" grep -Eq '^\[[0-9-]{10} [0-9:]{8}\] PID:N/A CPU:[0-9.]+% MEM:[0-9.]+% DISK_USED:[0-9.]+%$' "$TMP/health.log"
check "health check did not touch $LOGD/monitor.log" test ! -e "$LOGD/monitor.log"

# ---------------------------------------------------------------- 10. cleanup
cleanup; trap - EXIT
check "no synthetic test process left" absent pgrep -f '[b]42-unique-sleep|[f]ake-agent[.]py|[m]onitor.sh watch'   # [x]: no self-match
check "temporary dir removed" test ! -e "$TMP"
check "port 15034 free" port_free
printf '# result: %d checks, %d failed. records: %s\n' "$N" "$FAILS" "$ROOT"
[ "$FAILS" -eq 0 ]
