#!/usr/bin/python3 -I
"""supervise.py - start ONE command as the run user, watch it, and record exactly how it ended.

Deploy path: /opt/agent-app/bin/supervise.py (root:root 0755). Started only by run-agent.sh (exec, as root)
after the preflight, the command allow-list and the experiment directory are done. Not for direct use.

Why Python and not bash: bash `wait` returns 143 both for exit(143) and for death by SIGTERM (137 for
exit(137) and SIGKILL), and cannot tell an exec failure from an exit(126/127) of the command. For the OOM /
Watchdog analysis these must be told apart, so the end is read with wait4() (WIFEXITED / WIFSIGNALED).

Order of work:
  1. signal handlers (INT, TERM, HUP) are installed BEFORE the fork; a signal only sets a flag and wakes
     the main loop (set_wakeup_fd), so a stop request is never lost and never kills the wrapper itself.
  2. no_new_privs is set; the command is started by subprocess.Popen with the run user's uid/gid/groups,
     in its own process group (the terminal's Ctrl-C reaches only this wrapper), cwd AGENT_HOME, stdin
     /dev/null, a clean environment. Popen reports a failed exec through a close-on-exec pipe: then nothing
     ran, exec_error is recorded and the exit code is 70.
  3. a pidfd is opened for the child (still unreaped, so it is this child): every signal is sent through
     the pidfd, and the pidfd tells when the child ended (no PID-reuse window).
  4. monitor.sh watch --pid PID --start-ticks T is started (own process group).
  5. stop request (operator signal or --max-runtime): SIGTERM, and SIGKILL 10 s later if still alive.
  6. wait4() -> exit_kind=exit + exit_code, or exit_kind=signal + signal (+ core_dumped), ru_maxrss.
  7. the watcher gets interval + 5 s to see the end by itself, then SIGTERM, then SIGKILL; its result is
     recorded separately (observation=complete|incomplete) and never changes the command's status.
  8. app log directory listing + copy of the regular files (symlinks and special files are skipped).
exit: the command's exit code, or 128+signal when it was killed by a signal; 70 when it could not start.
"""
import argparse, ctypes, errno, os, pwd, select, signal, stat, subprocess, sys, time

KILL_AFTER_S = 10        # SIGTERM -> SIGKILL escalation delay
WATCH_GRACE_S = 5        # watcher gets interval + this to finish by itself after the command ended
PR_SET_NO_NEW_PRIVS = 38

PENDING = []             # signals received (handled in the main loop, never inside the handler)
CHILD = None             # the started command until it is reaped (killed and reaped on any unexpected error)


def on_signal(num, _frame):
    PENDING.append(num)


def stamp():
    """-> (epoch_ms, local ISO-8601 with ms and UTC offset), same format as monitor.sh."""
    ms = time.time_ns() // 1_000_000
    lt = time.localtime(ms // 1000)
    return ms, time.strftime('%Y-%m-%dT%H:%M:%S', lt) + f'.{ms % 1000:03d}' + time.strftime('%z', lt)


def clean(v):
    """one line, printable only (run.txt is KEY=VALUE per line)."""
    return ''.join(c if c.isprintable() else '?' for c in str(v))[:300]


class Meta:
    """run.txt writer. A write failure (e.g. full disk) is counted and reported, never raised: recording must
    not stop the wrapper from signalling or reaping the command."""
    def __init__(self, path):
        self.path = path; self.errors = 0

    def __call__(self, key, value):
        try:
            with open(self.path, 'a') as f:  # one append per line: a crash keeps what was written so far
                f.write(f'{key}={clean(value)}\n')
        except OSError as ex:
            self.errors += 1
            if self.errors == 1:
                say(f'WARNING cannot write run.txt ({ex.strerror}); the run continues, records are incomplete')


def say(msg):
    try:                                       # a closed terminal must not abort the recording
        print(f'[run-agent] {stamp()[1]} {msg}', flush=True)
    except OSError:
        pass


def sig_name(n):
    try:
        return signal.Signals(n).name[3:]
    except ValueError:
        return str(n)


def start_ticks(pid):
    with open(f'/proc/{pid}/stat', 'rb') as f:
        s = f.read()
    return int(s[s.rindex(b') ') + 2:].split()[19])


def snapshot(log_dir, out_path):
    """name size mtime of the regular files in log_dir (same as the bash snapshot before the run)."""
    rows = []
    try:
        with os.scandir(log_dir) as it:
            for e in it:
                if e.is_file(follow_symlinks=False):
                    st = e.stat(follow_symlinks=False)
                    t = time.strftime('%Y-%m-%dT%H:%M:%S', time.localtime(st.st_mtime))
                    rows.append(f'{e.name} {st.st_size} {t}.{st.st_mtime_ns % 1_000_000_000:09d}')
    except OSError as ex:
        rows.append(f'# cannot list {log_dir}: {ex.strerror}')
    with open(out_path, 'x', errors='backslashreplace') as f:   # any byte in a Linux file name is written safely
        f.write(''.join(r + '\n' for r in sorted(rows)))
    return [r for r in rows if not r.startswith('#')]


def has_acl(fd):
    """True when the file has an access ACL, or when that cannot be determined (then stay restrictive)."""
    try:
        return 'system.posix_acl_access' in os.listxattr(fd)
    except OSError as ex:
        return ex.errno not in (errno.ENOTSUP, errno.EOPNOTSUPP)


def drop_acl(fd):
    """remove an ACL the new file may have inherited from the experiment directory; False if that failed."""
    try:
        os.removexattr(fd, 'system.posix_acl_access')
    except OSError as ex:
        return ex.errno in (errno.ENODATA, errno.ENOTSUP, errno.EOPNOTSUPP)
    return True


def write_all(fd, data):
    """os.write may write less than asked (e.g. the disk fills up): loop, so a short write is never a silent cut."""
    view = memoryview(data)
    while view:
        view = view[os.write(fd, view):]


def copy_logs(log_dir, dst_dir):
    """copy regular files only, never following a symlink (the log dir is writable by the run user).
    The copy directory stays root 0700 while copying; afterwards it gets the source directory's owner and mode,
    unless the source dir has an ACL or an inherited ACL cannot be removed (then it stays root 0700), so a file
    that the source directory protects stays protected. Each copy keeps the source owner and mode; a source with an
    ACL (which is not copied) gets root 0600 instead, never wider. A copy that fails part way is deleted and
    counted as failed. -> (copied, failed)"""
    n = failed = 0
    dfd = os.open(log_dir, os.O_RDONLY | os.O_DIRECTORY)
    try:
        dst_ = os.fstat(dfd); dir_acl = has_acl(dfd)
    finally:
        os.close(dfd)
    os.mkdir(dst_dir, 0o700)                    # root-owned and private until every copy is done
    with os.scandir(log_dir) as it:
        for e in it:
            if not e.is_file(follow_symlinks=False):
                continue
            try:
                src = os.open(e.path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
            except OSError:
                failed += 1
                continue
            path = os.path.join(dst_dir, e.name)
            created = False
            try:
                st = os.fstat(src)
                if not stat.S_ISREG(st.st_mode):  # replaced between the listing and the open
                    continue
                acl = has_acl(src)
                dst = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
                created = True
                try:
                    while chunk := os.read(src, 1 << 20):
                        write_all(dst, chunk)
                    if acl or not drop_acl(dst):
                        os.fchown(dst, 0, 0); os.fchmod(dst, 0o600)
                    else:                                  # keep owner and mode: no permission widening
                        os.fchown(dst, st.st_uid, st.st_gid); os.fchmod(dst, st.st_mode & 0o777)
                    os.utime(dst, ns=(st.st_atime_ns, st.st_mtime_ns))
                finally:
                    os.close(dst)
                n += 1
            except OSError:
                failed += 1
                if created:                              # never leave a partial copy that looks complete
                    try:
                        os.unlink(path)
                    except OSError:
                        pass
            finally:
                os.close(src)
    dfd = os.open(dst_dir, os.O_RDONLY | os.O_DIRECTORY)
    try:
        if not dir_acl and drop_acl(dfd):
            os.fchown(dfd, dst_.st_uid, dst_.st_gid); os.fchmod(dfd, dst_.st_mode & 0o777)
    finally:
        os.close(dfd)
    return n, failed


def main():
    ap = argparse.ArgumentParser(prog='supervise.py')
    ap.add_argument('--exp', required=True)
    ap.add_argument('--user', required=True)
    ap.add_argument('--cwd', required=True)
    ap.add_argument('--interval', required=True)
    ap.add_argument('--max-runtime', type=int, required=True)
    ap.add_argument('--port', required=True)
    ap.add_argument('--log-dir', required=True)
    ap.add_argument('--monitor', required=True)
    ap.add_argument('--env', action='append', default=[])
    ap.add_argument('cmd', nargs='+')
    a = ap.parse_args()
    if os.geteuid() != 0:
        sys.exit('supervise.py: must run as root (via run-agent.sh)')
    meta = Meta(os.path.join(a.exp, 'run.txt'))

    # 1. signals first: from here on an operator signal is a stop request, never the wrapper's death
    rfd, wfd = os.pipe()
    os.set_blocking(rfd, False); os.set_blocking(wfd, False)
    signal.set_wakeup_fd(wfd, warn_on_full_buffer=False)
    for s in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(s, on_signal)

    # 2. start the command
    libc = ctypes.CDLL(None, use_errno=True)
    if libc.prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0) != 0:
        meta('exec_error', 'prctl(PR_SET_NO_NEW_PRIVS) failed'); return 70
    pw = pwd.getpwnam(a.user)
    env = {'PATH': '/usr/bin:/bin', 'LANG': 'C.UTF-8', 'HOME': pw.pw_dir, 'USER': a.user, 'LOGNAME': a.user}
    for kv in a.env:
        k, _, v = kv.partition('=')
        env[k] = v
    out = open(os.path.join(a.exp, 'app.stdout.log'), 'xb')
    err = open(os.path.join(a.exp, 'app.stderr.log'), 'xb')
    start_ms, start_ts = stamp(); t0 = time.monotonic()
    meta('start_ts', start_ts); meta('start_epoch_ms', start_ms)
    try:
        child = subprocess.Popen(a.cmd, stdin=subprocess.DEVNULL, stdout=out, stderr=err, cwd=a.cwd, env=env,
                                 user=pw.pw_uid, group=pw.pw_gid,
                                 extra_groups=os.getgrouplist(a.user, pw.pw_gid),
                                 process_group=0, close_fds=True, restore_signals=True)
    except OSError as ex:
        code = errno.errorcode.get(ex.errno, str(ex.errno))
        meta('started', 'no'); meta('exec_error', f'{code} ({ex.strerror})')
        meta('exit_kind', 'not_started'); meta('observation', 'none')
        say(f'command could not be started: {code} ({ex.strerror}); nothing ran -> {a.exp}')
        return 70
    finally:
        out.close(); err.close()
    global CHILD
    CHILD = child
    pid = child.pid
    pidfd = os.pidfd_open(pid)                 # child is unreaped, so this pidfd is that exact process
    ticks = start_ticks(pid)                   # readable even if it already exited (zombie until wait4)
    meta('started', 'yes'); meta('pid', pid); meta('start_ticks', ticks); meta('pgid', pid)
    say(f'started pid={pid} as {a.user} -> {a.exp}')

    # 4. watcher
    wpid = wfd_pidfd = None
    try:
        wlog = open(os.path.join(a.exp, 'watch.stdout.log'), 'xb')
        watcher = subprocess.Popen([a.monitor, 'watch', '--pid', str(pid), '--start-ticks', str(ticks),
                                    '--out', a.exp, '--interval', a.interval, '--port', a.port],
                                   stdin=subprocess.DEVNULL, stdout=wlog, stderr=subprocess.STDOUT,
                                   process_group=0, close_fds=True)
        wlog.close()
        wpid = watcher.pid; wfd_pidfd = os.pidfd_open(wpid)
        meta('watch_pid', wpid)
    except OSError as ex:
        watcher = None
        meta('watch_start_error', ex.strerror)
        say(f'WARNING monitor.sh watch could not start ({ex.strerror}); the run continues without observation')

    # 5. wait for the end, handling stop requests
    poller = select.poll()
    poller.register(pidfd, select.POLLIN); poller.register(rfd, select.POLLIN)
    if wfd_pidfd is not None:
        poller.register(wfd_pidfd, select.POLLIN)
    stop_reason = None; term_at = None; sent = []; watch_early = False
    maxrt_at = t0 + a.max_runtime if a.max_runtime > 0 else None

    def send(sig):
        try:
            signal.pidfd_send_signal(pidfd, sig)
            sent.append(sig_name(sig))
        except ProcessLookupError:
            pass                               # already ended

    def request_stop(reason):                  # signal first, record afterwards
        nonlocal stop_reason, term_at
        if stop_reason is not None:
            return
        stop_reason = reason
        send(signal.SIGTERM); term_at = time.monotonic()
        meta('stop_requested_ts', stamp()[1]); meta('stop_reason', reason)
        say(f'stop ({reason}): SIGTERM -> pid {pid}')

    def ended():                               # has the command already exited? (pidfd readable)
        return bool(select.select([pidfd], [], [], 0)[0])

    while True:
        now = time.monotonic(); waits = []
        if maxrt_at is not None and stop_reason is None:
            waits.append(maxrt_at - now)
        if term_at is not None and 'KILL' not in sent:
            waits.append(term_at + KILL_AFTER_S - now)
        timeout = max(0, int(min(waits) * 1000) + 1) if waits else None
        ready = {fd for fd, _ in poller.poll(timeout)}
        try:
            while os.read(rfd, 64):
                pass
        except BlockingIOError:
            pass
        if pidfd in ready or ended():          # an exit that is already there wins over a timer or a signal
            break
        while PENDING:
            request_stop('operator_' + sig_name(PENDING.pop(0)))
        now = time.monotonic()
        if maxrt_at is not None and now >= maxrt_at:
            request_stop('max_runtime')
        if term_at is not None and 'KILL' not in sent and now >= term_at + KILL_AFTER_S:
            send(signal.SIGKILL)
            meta('kill_escalated_ts', stamp()[1])
            say(f'pid {pid} still alive {KILL_AFTER_S} s after SIGTERM: SIGKILL')
        if wfd_pidfd is not None and wfd_pidfd in ready and not watch_early:
            watch_early = True; poller.unregister(wfd_pidfd)
            meta('watch_ended_early_ts', stamp()[1])
            say('WARNING monitor.sh watch ended while the command is still running (observation incomplete)')

    # 6. exact end status
    end_ms, end_ts = stamp(); dur_ms = int((time.monotonic() - t0) * 1000)
    _, status, ru = os.wait4(pid, 0)
    child.returncode = status                  # reaped here; keep Popen from waiting again
    os.close(pidfd)
    if stop_reason is None:
        stop_reason = 'none'; meta('stop_reason', 'none')
    meta('end_ts', end_ts); meta('end_epoch_ms', end_ms); meta('duration_ms', dur_ms)
    meta('wrapper_sent', ','.join(sent) or 'none')
    if os.WIFSIGNALED(status):
        n = os.WTERMSIG(status); rc = 128 + n
        meta('exit_kind', 'signal'); meta('signal', sig_name(n)); meta('signal_num', n)
        meta('core_dumped', 'yes' if os.WCOREDUMP(status) else 'no')
        how = f'signal={sig_name(n)}'
    else:
        rc = os.WEXITSTATUS(status)
        meta('exit_kind', 'exit'); meta('exit_code', rc)
        how = f'exit_code={rc}'
    meta('exit_status', rc)
    meta('ru_maxrss_kib', ru.ru_maxrss)
    meta('ru_utime_s', f'{ru.ru_utime:.2f}'); meta('ru_stime_s', f'{ru.ru_stime:.2f}')

    # 7. watcher result (separate from the command's status); the command ran, so no watcher = incomplete
    observation = 'incomplete'
    if watcher is not None:
        stopped = 'no'
        grace = float(a.interval) + WATCH_GRACE_S
        for sig, wait_s in ((None, grace), (signal.SIGTERM, WATCH_GRACE_S), (signal.SIGKILL, WATCH_GRACE_S)):
            if sig is not None:
                stopped = sig_name(sig)
                try:
                    signal.pidfd_send_signal(wfd_pidfd, sig)
                except ProcessLookupError:
                    pass
            end = time.monotonic() + wait_s
            while watcher.poll() is None and time.monotonic() < end:
                if PENDING:                    # operator insists: stop waiting for the watcher
                    PENDING.clear(); break
                select.select([wfd_pidfd], [], [], max(0, min(0.2, end - time.monotonic())))
            if watcher.poll() is not None:
                break
        wrc = watcher.wait()
        os.close(wfd_pidfd)
        meta('watch_exit', wrc if wrc >= 0 else f'signal:{sig_name(-wrc)}')
        meta('watch_stopped_by_wrapper', stopped)
        reason = ''
        try:
            with open(os.path.join(a.exp, 'events.log')) as f:
                for line in f:
                    if ' WATCH_END ' in line:
                        reason = line.split('reason=', 1)[1].split()[0]
        except (OSError, IndexError):
            pass
        meta('watch_end_reason', reason or 'none')
        live = 0                               # samples taken while the command was alive (state not Z)
        try:
            with open(os.path.join(a.exp, 'proc.csv')) as f:
                next(f, None)
                live = sum(1 for line in f if len(line.split(',')) > 5 and line.split(',')[5] != 'Z')
        except OSError:
            pass
        meta('watch_live_samples', live)
        complete = (wrc == 0 and not watch_early and stopped == 'no' and live > 0
                    and reason in ('target_gone', 'target_exited_zombie'))
        observation = 'complete' if complete else 'incomplete'
    meta('observation', observation)

    # 8. app logs (a failure here is recorded; it never replaces the command's status)
    try:
        after = snapshot(a.log_dir, os.path.join(a.exp, 'app-logdir-after.txt'))
        if after:
            copied, failed = copy_logs(a.log_dir, os.path.join(a.exp, 'app-logs'))
            meta('app_logs_copied', copied)
            if failed:
                meta('app_logs_failed', failed)
                say(f'WARNING {failed} app log file(s) could not be copied (partial copies removed)')
    except Exception as ex:                    # never let the log stage replace the command's status
        meta('app_logs_error', f'{type(ex).__name__}: {ex}')
        say(f'WARNING app log snapshot/copy failed: {type(ex).__name__}: {ex}')
    if meta.errors:
        say(f'WARNING {meta.errors} run.txt write(s) failed: the record is incomplete')

    say(f'ended pid={pid} {how} status={rc} stop={stop_reason} duration_ms={dur_ms} observation={observation}')
    if observation != 'complete':
        say('WARNING observation is incomplete: see watch_* in run.txt and watch.stdout.log')
    say(f'records: {a.exp}')
    return rc


if __name__ == '__main__':
    try:
        sys.exit(main())
    except BaseException:
        if CHILD is not None and CHILD.returncode is None:   # never leave a started command behind
            try:
                os.kill(CHILD.pid, signal.SIGKILL)               # unreaped child: the PID is still ours
                os.waitpid(CHILD.pid, 0)
            except OSError:
                pass
            say(f'ERROR wrapper failed; command pid {CHILD.pid} was killed (SIGKILL)')
        raise
