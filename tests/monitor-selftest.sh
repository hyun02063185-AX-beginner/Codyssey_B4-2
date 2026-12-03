#!/bin/bash
# monitor-selftest.sh - verify monitor.sh watch / run-agent.sh / check-env.sh with SAFE synthetic
# processes only (fake-agent.py and a renamed copy of sleep). The provided agent-leak-app is never run.
# Results are tool tests, NOT evidence for the B4-2 fault experiments.
#
# usage (in the guest): sudo bash monitor-selftest.sh
# Records: /var/lib/agent-lab/selftest/<timestamp>/ (separate from real experiments)
set -u
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin
[ "$EUID" -eq 0 ] || { echo "run as root (sudo)"; exit 2; }
BIN=/opt/agent-app/bin; MON=$BIN/monitor.sh; RUN=$BIN/run-agent.sh; CHK=$BIN/check-env.sh
FAKE=/opt/agent-lab/tests/fake-agent.py
ROOT=/var/lib/agent-lab/selftest/$(date +%Y%m%dT%H%M%S); mkdir -p "$ROOT"
TMP=$(mktemp -d /tmp/b42-selftest.XXXXXX); chmod 0755 "$TMP"
LEARNER=${SUDO_USER:-}; [ -n "$LEARNER" ] && [ "$LEARNER" != root ] || LEARNER=""
RUID=$(id -u agent-runner)
SETS=(--set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=50 --set MULTI_THREAD_ENABLE=true)
N=0; FAILS=0
ok()  { N=$((N+1)); printf 'ok %d - %s\n' "$N" "$1"; }
nok() { N=$((N+1)); FAILS=$((FAILS+1)); printf 'not ok %d - %s :: %s\n' "$N" "$1" "$2"; }
expect_rc() { # desc want got
  if [ "$3" -eq "$2" ]; then ok "$1 (exit $3)"; else nok "$1" "exit $3, want $2"; fi; }
check() { # desc command...
  local d=$1; shift; if "$@"; then ok "$d"; else nok "$d" "check failed: $*"; fi; }
csvmax() { awk -F, -v c="$2" 'NR>1 && $c!="" {if($c+0>m)m=$c+0} END{print m+0}' "$1"; }
col() { head -1 "$1" | tr ',' '\n' | grep -nx "$2" | cut -d: -f1; }
meta() { sed -n "s/^$2=//p" "$1/run.txt" | tail -1; }
latest() { ls -1d "$ROOT"/exp/*-"$1" 2>/dev/null | tail -1; }
cleanup() { pkill -f "$TMP/b42-unique-sleep" 2>/dev/null; pkill -f "$FAKE" 2>/dev/null; rm -rf "$TMP"; }
trap cleanup EXIT
cp /usr/bin/sleep "$TMP/b42-unique-sleep"; chmod 0755 "$TMP/b42-unique-sleep"
printf '# selftest %s  records %s\n' "$(date -Is)" "$ROOT"

# ---------------------------------------------------------------- 1. argument errors
"$MON" watch >/dev/null 2>&1;                          expect_rc "watch without target -> usage error" 2 $?
"$MON" watch --pid abc >/dev/null 2>&1;                expect_rc "watch --pid abc -> usage error" 2 $?
"$MON" watch --pid 1 --exe /bin/sh >/dev/null 2>&1;    expect_rc "watch --pid and --exe together -> usage error" 2 $?
"$MON" watch --pid 1 --interval 0.1 --out "$TMP/x" >/dev/null 2>&1; expect_rc "watch --interval 0.1 -> usage error" 2 $?
"$MON" watch --pid 1 --bogus >/dev/null 2>&1;          expect_rc "watch unknown option -> usage error" 2 $?
"$MON" health extra >/dev/null 2>&1;                   expect_rc "health with extra argument -> usage error" 2 $?
"$MON" nosuchmode >/dev/null 2>&1;                     expect_rc "unknown mode -> usage error" 2 $?
NOPID=$(( $(cat /proc/sys/kernel/pid_max) - 7 )); while [ -e /proc/$NOPID ]; do NOPID=$((NOPID-1)); done
"$MON" watch --pid "$NOPID" --out "$TMP/nopid" >/dev/null 2>&1; expect_rc "watch non-existent PID $NOPID -> target error" 1 $?
check "no output dir left for the non-existent PID" test ! -e "$TMP/nopid"
"$MON" watch --exe "$TMP/does-not-exist" >/dev/null 2>&1; expect_rc "watch --exe with no such process -> target error" 1 $?

# ---------------------------------------------------------------- 2. identification and PID reuse guard
"$TMP/b42-unique-sleep" 30 & S1=$!
"$TMP/b42-unique-sleep" 30 & S2=$!
sleep 0.3
"$MON" watch --exe "$TMP/b42-unique-sleep" >/dev/null 2>&1; expect_rc "--exe matching 2 processes -> ambiguous, refused" 1 $?
kill "$S2"; wait "$S2" 2>/dev/null
"$MON" watch --exe "$TMP/b42-unique-sleep" --duration 1 --out "$TMP/exe1" >/dev/null 2>&1; expect_rc "--exe single match -> watched" 0 $?
check "--exe identified the right PID ($S1)" grep -q "WATCH_START pid=$S1 .*identified_by=exe-match:exe" "$TMP/exe1/events.log"
T1=$(awk '{print $22}' /proc/$S1/stat)
"$MON" watch --pid "$S1" --start-ticks $((T1+1)) --out "$TMP/reuse" >/dev/null 2>&1; expect_rc "--start-ticks mismatch (PID reuse) -> refused" 1 $?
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
  check "non-root sees no socket owner (listen_owner na/unknown, never yes)" bash -c "! awk -F, 'NR>1 && \$21==\"yes\"' '$TMP/nonroot/proc.csv' | grep -q ."
  check "non-root watch detected the end (TARGET_GONE)" grep -q TARGET_GONE "$TMP/nonroot/events.log"
  wait "$S3" 2>/dev/null
fi

# ---------------------------------------------------------------- 3. preflight and approval gate
"$RUN" --name pre1 --exp-root "$ROOT/exp" --set MEMORY_LIMIT=600 --set CPU_MAX_OCCUPY=50 --set MULTI_THREAD_ENABLE=true -- "$FAKE" >"$TMP/pre1" 2>&1
expect_rc "MEMORY_LIMIT=600 -> preflight refused" 65 $?
check "preflight message names MEMORY_LIMIT range" grep -q "MEMORY_LIMIT=600 out of range 50-512" "$TMP/pre1"
"$RUN" --name pre2 --exp-root "$ROOT/exp" --set MEMORY_LIMIT=128 --set CPU_MAX_OCCUPY=9 --set MULTI_THREAD_ENABLE=yes -- "$FAKE" >"$TMP/pre2" 2>&1
expect_rc "CPU_MAX_OCCUPY=9, MULTI_THREAD_ENABLE=yes -> preflight refused" 65 $?
check "both value errors reported" bash -c "grep -q 'CPU_MAX_OCCUPY=9 out of range' '$TMP/pre2' && grep -q \"MULTI_THREAD_ENABLE='yes'\" '$TMP/pre2'"
"$RUN" --name pre3 --exp-root "$ROOT/exp" -- "$FAKE" >"$TMP/pre3" 2>&1
expect_rc "experiment values missing -> preflight refused" 65 $?
check "no experiment dir created by refused runs" bash -c "! ls -d '$ROOT'/exp/*-pre[123] 2>/dev/null | grep -q ."
"$RUN" --name x -- relative/cmd >/dev/null 2>&1;       expect_rc "relative command path -> usage error" 64 $?
"$RUN" --name 'bad name' -- "$FAKE" >/dev/null 2>&1;    expect_rc "bad --name -> usage error" 64 $?
before=$(ls -l --time-style=full-iso /var/log/agent-app)
"$RUN" --name gate --exp-root "$ROOT/exp" "${SETS[@]}" -- /opt/agent-app/agent-leak-app >"$TMP/gate" 2>&1
expect_rc "provided app without --approved-app-run -> refused" 66 $?
check "provided app was not started (no process)" bash -c "! pgrep -f '^/opt/agent-app/agent-leak-app' >/dev/null"
check "app log dir unchanged by the refused run" test "$before" = "$(ls -l --time-style=full-iso /var/log/agent-app)"
check "no experiment dir for the refused app run" bash -c "! ls -d '$ROOT'/exp/*-gate 2>/dev/null | grep -q ."

# ---------------------------------------------------------------- 4. full synthetic run (CPU, RSS, threads, port, exit code)
"$RUN" --name load --exp-root "$ROOT/exp" --interval 0.5 "${SETS[@]}" -- "$FAKE" \
  --listen 15034 --cpu-sec 4 --mem-mib 96 --mem-step 16 --lock-sec 4 --threads 3 --hold-sec 1 --exit-code 3 >"$TMP/load" 2>&1
expect_rc "wrapper returns the command's exit code" 3 $?
E=$(latest load); P=$E/proc.csv; T=$E/threads.csv
check "experiment dir has proc.csv threads.csv events.log run.txt" test -s "$P" -a -s "$T" -a -s "$E/events.log" -a -s "$E/run.txt"
check "run.txt exit_kind=exit exit_code=3 stop_reason=self" test "$(meta "$E" exit_kind)/$(meta "$E" exit_code)/$(meta "$E" stop_reason)" = "exit/3/self"
PID=$(meta "$E" pid)
check "all proc.csv rows are the recorded PID $PID (>= 10 rows)" bash -c "! awk -F, 'NR>1 && \$4!=$PID' '$P' | grep -q . && test \$(awk -F, 'NR>1' '$P' | wc -l) -ge 10"
check "command ran as agent-runner (uid $RUID) with the validated env" bash -c "grep -q 'uid=$RUID env MEMORY_LIMIT=128 CPU_MAX_OCCUPY=50 MULTI_THREAD_ENABLE=true' '$E/app.stdout.log'"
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
wch=$(awk -F, 'NR>1 && $8!=""{print $8}' "$T" | sort | uniq -c | sort -rn | head -3 | paste -sd';' -)
check "threads.csv wchan collected (top: ${wch:-none})" test -n "$wch"
check "LISTEN on 15034 seen with owner=target (root watcher)" bash -c "awk -F, 'NR>1 && \$19==15034 && \$20==\"yes\" && \$21==\"yes\"' '$P' | grep -q ."
check "LISTEN=no recorded before/after the listener existed is never 'error'" bash -c "! awk -F, 'NR>1 && \$20==\"error\"' '$P' | grep -q ."
check "events.log: WATCH_START, TARGET_GONE|TARGET_EXITED, WATCH_END" bash -c "grep -q WATCH_START '$E/events.log' && grep -Eq 'TARGET_(GONE|EXITED)' '$E/events.log' && grep -q 'WATCH_END .*reason=target_' '$E/events.log'"
mono=$(awk -F, 'NR>2 && $2<=p{bad++} NR>1{p=$2} END{print bad+0}' "$P")
check "epoch_ms strictly increasing in proc.csv (violations $mono)" test "$mono" -eq 0
med=$(awk -F, 'NR>2{print $2-p} NR>1{p=$2}' "$P" | sort -n | awk '{a[NR]=$1} END{print a[int((NR+1)/2)]}')
check "median sample interval ${med} ms for --interval 0.5 (400-700)" test "$med" -ge 400 -a "$med" -le 700
ls_ms=$(sed -n 's/.*last_seen_ms=\([0-9]*\).*/\1/p' "$E/events.log" | head -1)
fm_ms=$(sed -n 's/.*first_missing_ms=\([0-9]*\).*/\1/p' "$E/events.log" | head -1)
end_ms=$(meta "$E" end_epoch_ms)
if [ -n "$ls_ms" ] && [ -n "$fm_ms" ]; then
  check "disappearance window last_seen <= first_missing ($ls_ms .. $fm_ms), wrapper end $end_ms inside window+1s" \
    bash -c "[ $ls_ms -le $fm_ms ] && [ $end_ms -ge $ls_ms ] && [ $end_ms -le $(( fm_ms + 1000 )) ]"
else
  check "zombie path recorded exit time instead" grep -q TARGET_EXITED "$E/events.log"
fi
check "port 15034 free after the run" bash -c "[ -z \"\$(ss -H -ltn 'sport = :15034')\" ]"

# ---------------------------------------------------------------- 5. stop paths (max runtime, operator stop)
"$RUN" --name maxrt --exp-root "$ROOT/exp" --max-runtime 2 "${SETS[@]}" -- "$FAKE" --hold-sec 30 >"$TMP/maxrt" 2>&1
expect_rc "--max-runtime 2 stops the command (128+15)" 143 $?
E=$(latest maxrt)
check "run.txt signal=TERM stop_reason=max_runtime" test "$(meta "$E" signal)/$(meta "$E" stop_reason)" = "TERM/max_runtime"
d=$(meta "$E" duration_ms); check "duration about 2 s ($d ms)" test "$d" -ge 1800 -a "$d" -le 4000
env --default-signal=INT "$RUN" --name opstop --exp-root "$ROOT/exp" "${SETS[@]}" -- "$FAKE" --hold-sec 30 >"$TMP/opstop" 2>&1 & W=$!
sleep 2; kill -INT "$W"; wait "$W"; rc=$?
expect_rc "Ctrl-C (SIGINT) on the wrapper -> command stopped by SIGTERM" 143 "$rc"
E=$(latest opstop)
check "run.txt stop_reason=operator_SIGINT" test "$(meta "$E" stop_reason)" = operator_SIGINT
check "watcher saw the end after the operator stop" grep -q 'WATCH_END .*reason=target_' "$E/events.log"

# ---------------------------------------------------------------- 6. check-env error cases (temporary env files)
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
"$CHK" --paths-only --set MEMORY_LIMIT=abc >"$TMP/c5" 2>&1; expect_rc "MEMORY_LIMIT=abc -> error" 1 $?
"$CHK" --paths-only --set MEMORY_LIMIT=050 >"$TMP/c6" 2>&1; expect_rc "MEMORY_LIMIT=050 (leading zero) -> error" 1 $?
"$CHK" --set MEMORY_LIMIT=50 --set CPU_MAX_OCCUPY=100 --set MULTI_THREAD_ENABLE=false >"$TMP/c7" 2>&1; expect_rc "boundary values 50/100/false -> OK" 0 $?
"$CHK" --set MEMORY_LIMIT=512 --set CPU_MAX_OCCUPY=10 --set MULTI_THREAD_ENABLE=true >"$TMP/c8" 2>&1; expect_rc "boundary values 512/10/true -> OK" 0 $?
"$CHK" --paths-only --as nobody >"$TMP/c9" 2>&1; expect_rc "--as nobody (no access to key/upload/log) -> error" 1 $?
check "  nobody cannot read secret.key" grep -q "nobody cannot read secret.key" "$TMP/c9"
"$CHK" --set FOO=1 >/dev/null 2>&1; expect_rc "--set of a non-experiment key -> usage error" 2 $?
if [ -n "$LEARNER" ]; then
  setpriv --reuid "$LEARNER" --regid "$LEARNER" --init-groups "$CHK" --paths-only >"$TMP/c10" 2>&1
  expect_rc "non-root check-env: key dir not accessible -> warning, not a false error" 0 $?
  check "  non-root check-env reports the key as not inspectable" grep -q "WARN.*cannot inspect secret.key" "$TMP/c10"
fi
check "check-env output never contains the key content" bash -c "! grep -rqF -f /opt/agent-app/api_keys/secret.key '$TMP' '$ROOT'"

# ---------------------------------------------------------------- 7. health mode (B4-1 behaviour) still works
MONITOR_LOG_FILE="$TMP/health.log" "$MON" >"$TMP/health.out" 2>&1; expect_rc "health check without the app -> UNHEALTHY" 1 $?
check "health record keeps the official one-line format" grep -Eq '^\[[0-9-]{10} [0-9:]{8}\] PID:N/A CPU:[0-9.]+% MEM:[0-9.]+% DISK_USED:[0-9.]+%$' "$TMP/health.log"
check "health check did not touch /var/log/agent-app/monitor.log" test ! -e /var/log/agent-app/monitor.log

# ---------------------------------------------------------------- 8. cleanup
cleanup; trap - EXIT
check "no synthetic test process left" bash -c "! pgrep -f '[b]42-unique-sleep|[f]ake-agent[.]py' >/dev/null"   # [x] keeps pgrep from matching this bash -c
check "temporary dir removed" test ! -e "$TMP"
check "port 15034 free" bash -c "[ -z \"\$(ss -H -ltn 'sport = :15034')\" ]"
chmod -R a+rX "$ROOT"
printf '# result: %d checks, %d failed. records: %s\n' "$N" "$FAILS" "$ROOT"
[ "$FAILS" -eq 0 ]
