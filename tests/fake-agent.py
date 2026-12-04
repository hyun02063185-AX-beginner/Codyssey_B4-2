#!/usr/bin/python3 -I
"""fake-agent.py - SAFE, FINITE synthetic load used ONLY to test the B4-2 monitoring tools.

It is NOT the provided agent-leak-app and its output is never evidence for the B4-2 fault
experiments. Hard caps: total runtime <= 120 s, memory <= 256 MiB, threads <= 8, no network
except an optional listener bound to 127.0.0.1 only.

Phases run in order, each optional:
  --cpu-sec N      one thread busy-loops for N seconds
  --mem-mib N      grow a buffer by --mem-step MiB per second up to N MiB (pages are touched)
  --lock-sec N     --threads K workers wait on a lock held by the main thread for N seconds
                   (log output pauses meanwhile: a harmless stand-in for "PID alive, log stopped")
  --hold-sec N     then idle N seconds
  --exit-code C    finally exit with C (0-255), e.g. 143 / 137 to imitate a signal status by a plain exit
  --ignore-term    ignore SIGTERM (to test the wrapper's SIGKILL escalation)
  --odd-comm       give one waiter thread a kernel name with ',', '"' and a TAB (CSV sanitising test)
Logs one timestamped line per second to stdout.
"""
import argparse, os, signal, sys, threading, time, socket

MAX_RUNTIME, MAX_MEM_MIB, MAX_THREADS = 120, 256, 8
T0 = time.monotonic()


def log(msg):
    t = time.time()
    try:
        print(time.strftime("%Y-%m-%dT%H:%M:%S", time.localtime(t)) + f".{int(t*1000)%1000:03d} [fake-agent pid={os.getpid()}] {msg}", flush=True)
    except OSError:          # e.g. full disk: keep running (the wrapper tests need a live process), stop logging
        sys.stdout = open(os.devnull, "w")


def guard():
    if time.monotonic() - T0 > MAX_RUNTIME:
        log("runtime cap reached; exiting 99")
        sys.exit(99)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--cpu-sec", type=float, default=0)
    ap.add_argument("--mem-mib", type=int, default=0)
    ap.add_argument("--mem-step", type=int, default=16)
    ap.add_argument("--lock-sec", type=float, default=0)
    ap.add_argument("--threads", type=int, default=3)
    ap.add_argument("--hold-sec", type=float, default=0)
    ap.add_argument("--listen", type=int, default=0, help="bind 127.0.0.1:PORT while running")
    ap.add_argument("--exit-code", type=int, default=0)
    ap.add_argument("--ignore-term", action="store_true")
    ap.add_argument("--odd-comm", action="store_true")
    ap.add_argument("--child-sec", type=float, default=0,
                    help="fork one child that sleeps this long, like the provided app's worker (not waited for)")
    a = ap.parse_args()
    if not (0 <= a.mem_mib <= MAX_MEM_MIB and 1 <= a.mem_step <= 64 and 1 <= a.threads <= MAX_THREADS
            and 0 <= a.exit_code <= 255 and a.cpu_sec + a.lock_sec + a.hold_sec + a.mem_mib / a.mem_step <= MAX_RUNTIME
            and 0 <= a.child_sec <= MAX_RUNTIME):
        ap.error("argument outside the safety caps")
    if a.ignore_term:
        signal.signal(signal.SIGTERM, signal.SIG_IGN)
        log("SIGTERM is ignored")
    sock = None
    if a.listen:
        sock = socket.socket(); sock.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        sock.bind(("127.0.0.1", a.listen)); sock.listen(1)
        log(f"listening on 127.0.0.1:{a.listen}")
    log(f"start uid={os.getuid()} env MEMORY_LIMIT={os.environ.get('MEMORY_LIMIT')} "
        f"CPU_MAX_OCCUPY={os.environ.get('CPU_MAX_OCCUPY')} MULTI_THREAD_ENABLE={os.environ.get('MULTI_THREAD_ENABLE')}")

    if a.child_sec:
        child = os.fork()
        if child == 0:                     # the child: sleep, then leave without running the parent's phases
            log(f"child sleeping {a.child_sec}s")
            time.sleep(a.child_sec)
            log("child exit 0")
            os._exit(0)
        log(f"forked child pid={child} (not waited for)")

    if a.cpu_sec:
        log(f"cpu phase {a.cpu_sec}s")
        end = time.monotonic() + a.cpu_sec; nxt = time.monotonic() + 1; x = 0
        while time.monotonic() < end:
            x += 1
            if time.monotonic() >= nxt:
                log("cpu tick"); nxt += 1; guard()

    buf = []
    if a.mem_mib:
        log(f"mem phase up to {a.mem_mib} MiB, {a.mem_step} MiB/s")
        while len(buf) * a.mem_step < a.mem_mib:
            b = bytearray(a.mem_step * 1024 * 1024)
            for i in range(0, len(b), 4096):
                b[i] = 1
            buf.append(b)
            log(f"mem allocated {len(buf) * a.mem_step} MiB"); time.sleep(1); guard()

    if a.lock_sec:
        lock = threading.Lock(); lock.acquire()
        def worker(n):
            if a.odd_comm and n == 0:
                with open(f"/proc/self/task/{threading.get_native_id()}/comm", "w") as f:
                    f.write('w,"\t1')
            with lock:
                pass
        ts = [threading.Thread(target=worker, args=(i,), name=f"waiter{i}") for i in range(a.threads)]
        for t in ts:
            t.start()
        log(f"lock phase: {a.threads} threads wait on a lock for {a.lock_sec}s (no log lines meanwhile)")
        time.sleep(a.lock_sec)
        lock.release()
        for t in ts:
            t.join()
        log("lock released, threads joined")

    if a.hold_sec:
        end = time.monotonic() + a.hold_sec
        while time.monotonic() < end:
            time.sleep(min(1, end - time.monotonic())); log("hold tick"); guard()

    del buf
    if sock:
        sock.close()
    log(f"exit {a.exit_code}")
    sys.exit(a.exit_code)


if __name__ == "__main__":
    main()
