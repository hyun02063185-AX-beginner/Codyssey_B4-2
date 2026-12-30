#!/usr/bin/env python3
"""thresholds.py - 자원 임계 실험의 증거 추출과 집계 (Mac, 표준 라이브러리만 사용).

  export OUT_DIR   run-thresholds.sh의 OUT_DIR/driver.tsv에 적힌 실행을 게스트에서 읽어 (읽기 전용)
                   docs/evidence/resource-thresholds/<이름>.txt 로 저장한다. 이미 있는 파일은 건드리지 않는다.
  summary          저장된 증거만 읽어 summary.tsv, cycles.tsv, flushes.tsv 를 다시 만든다.
  charts           저장된 증거로 docs/experiments/img/*.svg 를 다시 만든다.
앱 로그는 여러 실행이 한 파일에 이어지므로, 실행 직전 크기(app-logdir-before.txt) 이후만 그 실행의 로그로 쓴다.
"""
import csv, io, re, subprocess, sys
from datetime import datetime
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
EV = REPO / 'docs/evidence/resource-thresholds'
IMG = REPO / 'docs/experiments/img'
GUEST = r'''
import sys, pathlib
e = pathlib.Path("/var/lib/agent-lab/experiments") / sys.argv[1]
def sec(t, s): print("=== " + t); print(s.rstrip("\n"))
sec("run.txt", "\n".join(l for l in (e/"run.txt").read_text().splitlines() if not l.startswith("invoked_by=")))
off = 0
for l in (e/"app-logdir-before.txt").read_text().splitlines():
    if l.startswith("agent_app.log "): off = int(l.split()[1])
raw = (e/"app-logs/agent_app.log").read_bytes()
assert len(raw) > off, "no new log"
sec("agent_app.log (offset %d, this run only)" % off, raw[off:].decode("utf-8", "replace"))
sec("app.stdout.log", (e/"app.stdout.log").read_text(errors="replace"))
sec("app.stderr.log", (e/"app.stderr.log").read_text(errors="replace"))
keep = ["ts","elapsed_s","state","proc_cpu_pct","sys_cpu_pct","rss_kib","vmsize_kib","threads","mem_avail_kib","listen"]
for t, p in (("worker/proc.csv", e/"worker/proc.csv"), ("parent proc.csv", e/"proc.csv")):
    rows = [l.split(",") for l in p.read_text().splitlines()]
    idx = [rows[0].index(k) for k in keep]
    sec(t + " (selected columns)", "\n".join(",".join(r[i] for i in idx) for r in rows))
'''


def export(out):
    EV.mkdir(parents=True, exist_ok=True)
    for line in (Path(out) / 'driver.tsv').read_text().splitlines():
        name, mem, cpu, d, before, after, loop, none = line.split('\t')
        dst = EV / f'{name}.txt'
        if dst.exists():
            continue
        r = subprocess.run(['orbctl', 'run', '-m', 'b4-2-lab', 'sudo', '-n', 'python3', '-I', '-', d], input=GUEST.encode(),
                           stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        if r.returncode or not r.stdout.startswith(b'=== run.txt'):
            sys.exit(f'{name}: export failed rc={r.returncode}\n{r.stderr.decode()[-800:]}')
        head = f'=== driver\noom_kill_before={before}\noom_kill_after={after}\nmac_port_loopback_samples={loop}\nmac_port_none_samples={none}\n'
        dst.write_text(head + r.stdout.decode())
        print('exported', name)


def dt(s):
    return datetime.strptime(s, '%Y-%m-%d %H:%M:%S,%f')


def iso(s):
    return datetime.strptime(s[:23], '%Y-%m-%dT%H:%M:%S.%f')


class Run:
    def __init__(self, path):
        sec, cur = {}, None
        for l in path.read_text().split('\n'):
            if l.startswith('=== '):
                cur = sec.setdefault(l[4:].split(' (')[0], [])
            else:
                cur.append(l)
        self.m = dict(l.split('=', 1) for l in sec['driver'] + sec['run.txt'] if '=' in l)
        self.name = self.m['name']
        self.mem, self.cpu = int(self.m['env_MEMORY_LIMIT']), int(self.m['env_CPU_MAX_OCCUPY'])
        t0 = self.t0 = iso(self.m['start_ts'])
        self.log = []
        for l in sec['agent_app.log']:
            g = re.match(r'(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d,\d{3}) \[(\w+)\] (.*)', l)
            if g:
                self.log.append(((dt(g[1]) - t0).total_seconds(), g[2], g[3]))
        # 다른 실행의 로그가 섞이지 않았는지: 모든 줄이 시작~종료 사이에 있어야 한다
        self.dur = int(self.m['duration_ms']) / 1000
        assert self.log and all(-0.5 <= t <= self.dur + 1.5 for t, _, _ in self.log), f'{self.name}: log outside run'
        assert sum('Agent listening' in x for _, _, x in self.log) == 1, f'{self.name}: not one boot'
        self.w = []
        for r in csv.DictReader(io.StringIO('\n'.join(sec['worker/proc.csv']))):
            if r['state'] == 'Z' or not r['rss_kib']:
                continue
            self.w.append(((iso(r['ts']) - t0).total_seconds(), float(r['proc_cpu_pct'] or 'nan'),
                           int(r['rss_kib']) / 1024, float(r['sys_cpu_pct'] or 'nan')))
        self.load = [(t, float(x.split(': ')[1].rstrip('%'))) for t, _, x in self.log if 'Current Load:' in x]
        self.heap = [(t, int(x.split(': ')[1][:-2])) for t, _, x in self.log if 'Current Heap:' in x]
        self.peak = self.grab(r'Peak reached \(([\d.]+)%\)')
        self.cool = self.grab(r'Cooldown complete \(([\d.]+)%\)')
        self.viol = self.grab(r'CPU Threshold Violated! \(([\d.]+)%\)')
        self.guard = self.grab(r'\[MemoryGuard\] Memory limit exceeded \((\d+)MB')
        self.reach = self.grab(r'Memory Usage Reached Limit \((\d+)MB\)')
        self.flush = [t for t, _, x in self.log if 'Memory Cache Flushed' in x]
        self.scen = 'Healthy' if any('Healthy System' in x for _, _, x in self.log) else (
            'Memory' if self.heap and not self.load else 'CPU' if self.load and not self.heap else '?')

    def grab(self, rx):
        out = []
        for t, _, x in self.log:
            g = re.search(rx, x)
            if g:
                out.append((t, float(g[1])))
        return out

    @property
    def ended_by(self):
        if self.m['stop_reason'] == 'max_runtime':
            return 'wrapper_time_limit'
        if self.m['wrapper_sent'] != 'none':
            return 'wrapper_other'
        return 'app_MemoryGuard' if self.guard else 'app_CpuThreshold' if self.viol else 'unknown'

    def flushes(self):
        """정리 한 번마다: 직전 Heap·RSS, 직후 Heap·RSS (RSS는 전후 가장 가까운 1초 표본, 직후는 3초 안 최소)"""
        out = []
        for i, (t, mb) in enumerate(self.reach):
            f = next((x for x in self.flush if x >= t), None)
            rb = [r for s, _, r, _ in self.w if s <= t]
            ra = [r for s, _, r, _ in self.w if f is not None and f < s <= f + 3]
            hn = next(((s, h) for s, h in self.heap if s > t), None)
            out.append((i + 1, t, mb, f, rb[-1] if rb else None, min(ra) if ra else None, hn))
        return out


def runs():
    return sorted((Run(p) for p in EV.glob('th-*.txt')), key=lambda r: r.name)


def f(x, n=2):
    return '-' if x is None or x != x else f'{x:.{n}f}'


def summary():
    rs = runs()
    H = ('name mem_limit cpu_max scenario max_load_pct n_peak first_peak_s first_peak_pct n_cooldown_done first_done_s '
         'done_pct violated violated_s violated_pct worker_cpu_max_pct worker_cpu_mean_pct sys_cpu_max_pct ru_cpu_s '
         'max_heap_mb worker_rss_max_mib ru_maxrss_mib memoryguard guard_heap_mb n_reached n_flushed ended_by signal survival_s '
         'oom_kill observation').split()
    rows = []
    for r in rs:
        c = [x[1] for x in r.w if x[1] == x[1]]
        s = [x[3] for x in r.w if x[3] == x[3]]
        first = lambda a, i, n=2: f(a[0][i], n) if a else '-'
        rows.append([r.name, r.mem, r.cpu, r.scen, f(max((v for _, v in r.load), default=None)), len(r.peak), first(r.peak, 0),
                     first(r.peak, 1), len(r.cool), first(r.cool, 0), first(r.cool, 1), 'yes' if r.viol else 'no',
                     first(r.viol, 0), first(r.viol, 1), f(max(c)), f(sum(c) / len(c)), f(max(s)),
                     f(float(r.m['ru_utime_s']) + float(r.m['ru_stime_s'])), max((h for _, h in r.heap), default='-'),
                     f(max(x[2] for x in r.w), 1), f(int(r.m['ru_maxrss_kib']) / 1024, 1), 'yes' if r.guard else 'no', first(r.guard, 1, 0), len(r.reach), len(r.flush),
                     r.ended_by, r.m.get('signal', '-'), f(r.dur), f"{r.m['oom_kill_before']}->{r.m['oom_kill_after']}",
                     r.m['worker_observation']])
    write('summary.tsv', H, rows)
    cyc = []
    for r in rs:
        up = r.load[0][0] if r.load else None
        for i, (t, v) in enumerate(r.peak):
            c = next((x for x in r.cool if x[0] > t), None)
            cyc.append([r.name, r.cpu, i + 1, f(up), f(t), f(v), f(t - up), f(c[0]) if c else '-', f(c[1]) if c else '-',
                        f(c[0] - t) if c else '-'])
            up = c[0] if c else None
    write('cycles.tsv', 'name cpu_max cycle rise_start_s peak_s peak_pct rise_s done_s done_pct cooldown_s'.split(), cyc)
    fl = [[r.name, r.mem, n, f(t), f(mb, 0), f(t2, 3), f((t2 - t) * 1000, 0) if t2 else '-', f(rb, 1), f(ra, 1),
           hn[1] if hn else '-', f(hn[0]) if hn else '-'] for r in rs for n, t, mb, t2, rb, ra, hn in r.flushes()]
    write('flushes.tsv', 'name mem_limit n reached_s heap_before_mb flushed_s gap_ms rss_before_mib rss_after_mib next_heap_mb next_heap_s'.split(), fl)
    w = [H] + [[str(c) for c in r] for r in rows]
    for r in w:
        print('\t'.join(r))


def write(name, head, rows):
    (EV / name).write_text('\n'.join('\t'.join(str(c) for c in r) for r in [head] + rows) + '\n')


if __name__ == '__main__':
    a = sys.argv[1:]
    if a[:1] == ['export'] and len(a) == 2:
        export(a[1])
    elif a == ['summary']:
        summary()
    elif a == ['charts']:
        from threshold_charts import charts
        charts(runs(), IMG)
    else:
        sys.exit(__doc__)
