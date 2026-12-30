"""threshold_charts.py - thresholds.py charts 가 쓰는 정적 SVG 그리기 (표준 라이브러리만)."""
BLUE, ORANGE, INK, SUB, GRID, BG = '#257de0', '#f47230', '#191919', '#666666', '#e4e4e4', '#ffffff'
FONT = "font-family=\"-apple-system,'Apple SD Gothic Neo','Malgun Gothic','Noto Sans KR',sans-serif\""


def esc(s):
    return str(s).replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')


class Svg:
    def __init__(self, w, h, title, sub):
        self.w, self.h, self.o = w, h, []
        self.text(24, 30, title, 17, INK, weight=600)
        self.text(24, 52, sub, 13, SUB)

    def text(self, x, y, s, size=12, fill=SUB, anchor='start', weight=400):
        self.o.append(f'<text x="{x:.1f}" y="{y:.1f}" font-size="{size}" fill="{fill}" text-anchor="{anchor}" font-weight="{weight}" stroke="{BG}" stroke-width="3" paint-order="stroke">{esc(s)}</text>')

    def line(self, x1, y1, x2, y2, c=GRID, w=1, dash=''):
        d = f' stroke-dasharray="{dash}"' if dash else ''
        self.o.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="{c}" stroke-width="{w}"{d}/>')

    def path(self, pts, c, w=2):
        self.o.append('<polyline fill="none" stroke-linejoin="round" stroke-linecap="round" stroke="%s" stroke-width="%s" points="%s"/>'
                      % (c, w, ' '.join(f'{x:.1f},{y:.1f}' for x, y in pts)))

    def dot(self, x, y, c, r=4.5):
        self.o.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{r}" fill="{c}" stroke="{BG}" stroke-width="2"/>')

    def column(self, x, y, w, base, c):
        r = min(4, max(0, base - y))
        self.o.append(f'<path fill="{c}" d="M{x:.1f},{base:.1f}V{y + r:.1f}q0,{-r:.1f} {r:.1f},{-r:.1f}h{w - 2 * r:.1f}q{r:.1f},0 {r:.1f},{r:.1f}V{base:.1f}z"/>')

    def key(self, x, y, items):
        for c, s in items:
            self.o.append(f'<rect x="{x}" y="{y - 9}" width="12" height="10" rx="2" fill="{c}"/>')
            self.text(x + 18, y, s, 12, INK)
            x += 34 + sum(12 if ord(ch) > 0x2000 else 6.8 for ch in s)

    def save(self, path, desc):
        path.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {self.w} {self.h}" width="{self.w}" height="{self.h}" role="img" {FONT}>'
                        f'<title>{esc(desc)}</title><rect width="100%" height="100%" fill="{BG}"/>' + '\n'.join(self.o) + '</svg>\n')


def yaxis(s, x0, x1, y, ticks, unit=''):
    for t in ticks:
        s.line(x0, y(t), x1, y(t))
        s.text(x0 - 8, y(t) + 4, f'{t}{unit}', 12, SUB, 'end')


OUT = {'app_MemoryGuard': '종료', 'app_CpuThreshold': '종료', 'wrapper_time_limit': '생존'}


def outcome(rs):
    k = [OUT.get(r.ended_by, '?') for r in rs]
    return k[0] if len(set(k)) == 1 else '/'.join(k)


def grouped(path, title, sub, groups, series, ymax, step, unit, xname, ref=None, desc=''):
    """groups: [(label, outcome, survival text, v1, v2)]"""
    n = len(groups); x0, x1, top, base = 64, 960, 104, 344
    s = Svg(984, 440, title, sub)
    s.key(64, 80, [(BLUE, series[0]), (ORANGE, series[1])])
    y = lambda v: base - (base - top) * v / ymax
    yaxis(s, x0, x1, y, range(0, ymax + 1, step), unit)
    if ref:
        s.line(x0, y(ref[0]), x1, y(ref[0]), SUB, 1.5, '6 4'); s.text(x0 + 6, y(ref[0]) - 6, ref[1], 12, SUB)
    band = (x1 - x0) / n; bw = min(20, band * 0.34)
    for i, (lab, out, surv, a, b) in enumerate(groups):
        c = x0 + band * (i + .5)
        s.column(c - bw - 1, y(a), bw, base, BLUE); s.column(c + 1, y(b), bw, base, ORANGE)
        s.text(c - bw / 2 - 1, y(a) - 5, f'{a:.0f}', 11, INK, 'middle')
        s.text(c + bw / 2 + 1, y(b) - 5, f'{b:.0f}', 11, INK, 'middle')
        s.text(c, base + 20, lab, 13, INK, 'middle', 600)
        s.text(c, base + 40, ('■ ' if '종료' in out else '○ ') + out, 12, INK, 'middle')
        s.text(c, base + 57, surv, 11, SUB, 'middle')
    s.text((x0 + x1) / 2, base + 82, xname, 12, SUB, 'middle')
    s.save(path, desc or title)


def trace(path, title, sub, panels, ymax, step, unit, key, desc=''):
    """panels: [(panel title, [(points, color)], [(x, y, note)], ref)]"""
    ph, top0 = 170, 116
    s = Svg(984, top0 + len(panels) * (ph + 52) + 10, title, sub)
    s.key(64, 80, key)
    x0, x1 = 64, 950
    for i, (pt, lines, notes, ref) in enumerate(panels):
        top = top0 + i * (ph + 52); base = top + ph
        y = lambda v: base - ph * v / ymax
        x = lambda t: x0 + (x1 - x0) * t / 155
        s.text(x0, top - 8, pt, 13, INK, weight=600)
        yaxis(s, x0, x1, y, range(0, ymax + 1, step), unit)
        for t in range(0, 151, 30):
            s.text(x(t), base + 17, f'{t}초', 11, SUB, 'middle')
        if ref:
            s.line(x0, y(ref[0]), x1, y(ref[0]), SUB, 1.5, '6 4'); s.text(x1, y(ref[0]) - 6, ref[1], 12, SUB, 'end')
        for pts, c in lines:
            s.path([(x(t), y(v)) for t, v in pts], c)
        for t, v, note, dx, dy, anchor in notes:
            s.dot(x(t), y(v), BLUE); s.text(x(t) + dx, y(v) + dy, note, 12, INK, anchor)
    s.save(path, desc or title)


def group_by(rs, key):
    d = {}
    for r in rs:
        d.setdefault(key(r), []).append(r)
    return sorted(d.items())


def heap_segments(r):
    """정리 순간부터 다음 Heap 로그까지는 앱이 값을 남기지 않으므로 선을 잇지 않는다"""
    cuts = [t for t, _ in r.reach] + [float('inf')]
    out, lo = [], -1.0
    for c in cuts:
        out.append([(t, v) for t, v in r.heap if lo < t <= c]); lo = c
    return [x for x in out if x]


def surv(rs):
    a = [r.dur for r in rs]
    return f'{min(a):.0f}초' if round(min(a)) == round(max(a)) else f'{min(a):.0f}~{max(a):.0f}초'


def charts(rs, img):
    img.mkdir(parents=True, exist_ok=True)
    cpu = [r for r in rs if r.name.startswith('th-cpu')]
    mem = [r for r in rs if r.name.startswith('th-mem')]
    g = [(f'{k}%', outcome(v), surv(v), max(l for r in v for _, l in r.load), max(c for r in v for _, c, _, _ in r.w if c == c))
         for k, v in group_by(cpu, lambda r: r.cpu)]
    grouped(img / 'cpu-by-setting.svg', '앱이 말하는 부하만큼 Linux가 잰 CPU는 오르지 않는다',
            '설정값별 최대값 (MEMORY_LIMIT=512, 스레드 false). 반복한 조건은 전체 실행의 최대값', g,
            ('앱 Current Load 최대', 'Linux worker CPU 최대 (100% = 코어 1개)'), 60, 10, '%', 'CPU_MAX_OCCUPY 설정값', (50, '앱 배너의 권장 기준 50%'))
    g = [(f'{k}', outcome(v), surv(v), max(h for r in v for _, h in r.heap), max(x[2] for r in v for x in r.w))
         for k, v in group_by(mem, lambda r: r.mem) if all(r.heap for r in v)]
    grouped(img / 'mem-by-limit.svg', 'MEMORY_LIMIT 설정값별 최대 메모리와 종료 여부',
            'CPU_MAX_OCCUPY=30, 스레드 false. 반복한 조건은 전체 실행의 최대값', g,
            ('앱 Heap 최대 (MB)', 'Linux worker RSS 최대 (MiB, 1초 표본)'), 600, 100, '', 'MEMORY_LIMIT 설정값 (MB)')
    pick = lambda n: next((r for r in rs if r.name == n), None)
    P = []
    for n in ('th-cpu-030-r1', 'th-cpu-050-r1', 'th-cpu-100-r1'):
        r = pick(n)
        if r:
            t, v = r.viol[0] if r.viol else r.peak[0]
            pts = sorted(r.load + r.peak + r.cool + r.viol)
            P.append((f'CPU_MAX_OCCUPY={r.cpu}', [(pts, BLUE), ([(a, c) for a, c, _, _ in r.w if c == c], ORANGE)],
                      [(t, v, f'{"위반 후 앱 종료" if r.viol else "첫 cooldown 시작"} ({t:.0f}초, {v:.0f}%)', 9, -8, 'start')], None))
    if P:
        trace(img / 'cpu-traces.svg', '부하가 상한에 닿은 뒤: 식히고 반복하거나, 앱이 스스로 끝난다', '실행 시작부터의 시간, 각 조건 1회차', P, 80, 20, '%',
              [(BLUE, '앱 Current Load'), (ORANGE, 'Linux worker CPU')])
    P = []
    for n in ('th-mem-256-r1', 'th-mem-257-r1', 'th-mem-512-r1'):
        r = pick(n)
        if r:
            t, v = r.guard[0] if r.guard else r.reach[0] if r.reach else r.heap[-1]
            note = 'MemoryGuard 종료' if r.guard else '첫 메모리 정리' if r.reach else '마지막 Heap'
            P.append((f'MEMORY_LIMIT={r.mem}', [(seg, BLUE) for seg in heap_segments(r)] + [([(a, m) for a, _, m, _ in r.w], ORANGE)],
                      [(t, v, f'{note} ({t:.0f}초, {v:.0f}MB)', 9, -8, 'start')], None))
    if P:
        trace(img / 'mem-traces.svg', '한도에 닿은 뒤: 앱이 끝나거나, 비우고 다시 쌓는다', '실행 시작부터의 시간, 각 조건 1회차. 정리 직후에는 Heap 로그가 없어 선을 끊었다', P, 600, 200, '',
              [(BLUE, '앱 Heap (MB)'), (ORANGE, 'Linux worker RSS (MiB)')])
