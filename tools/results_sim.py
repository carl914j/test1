"""Simulates the 0.7 results panel sequence and the impact juice, frame by frame (no GameMaker).

    python3 tools/results_sim.py            # prints the tables, exit 1 if a check fails
    python3 tools/results_sim.py --png DIR  # also draws mock PNGs of the panel (needs PIL)

A Python copy of results_step / results_events / results_skip / results_phase / results_pop_time
(scripts/scr_score) and of juice_hit / juice_step / juice_frozen (scripts/scr_juice). The numbers
are read from the RESULTS_*, JUICE_*, AUDIO_* and S25 macros in the GML, so the sim follows them.

It checks (exit code 1 if any fails):
  * the tally ends before the first badge starts; each stamp lands before the next one starts;
    the last stamp lands before the rank slam starts,
  * the whole sequence (with the hold) takes at most 132 real frames (2.2 s),
  * a skip at any frame >= RESULTS_MIN_WAIT lands on ALL_SHOWN, replays no tick or stamp, plays
    the slam at most once, and a second press closes the panel,
  * every tally tick pitch is within 0.9 .. 1.3,
  * layout (0.8, 0.9, 1.0): the right-column lines (+REP 500, bonus 550, bane 596 - or the Big Fish's
    "Big fish bonus +$9,999  +6 REP" in its place - Fence Order 636),
    the close-calls line (648) and the getaway's "Spare 0.8 s  +$40 by a hair" line (680, 0.9)
    in the left column and the "Press E" prompt (py2 - 50 = py1 + 710) never overlap, at their real sizes (24-36 px) with the longest texts, and stay in the panel,
  * juice: for each impact event the trauma is 0 within 45 frames, every camera offset is a
    whole number of art pixels (S25), the distance gain at 0 / 120 / 410 / 700 px matches
    AUDIO_NEAR / AUDIO_FAR / AUDIO_FAR_GAIN, a far hit (gain < JUICE_FREEZE_MIN_GAIN) never
    freezes, and a near hit freezes for exactly its number of frames.
"""
import os, re, sys, random

P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FPS = 60
PROBLEMS = []


def check(ok, text):
    if not ok:
        PROBLEMS.append(text)
        print('   PROBLEM', text)


def macros(*files):
    """#macro NAME number -> {NAME: number} from the given scripts (numbers only)."""
    out = {}
    for f in files:
        for line in open(os.path.join(P, f), encoding='utf-8'):
            m = re.match(r'\s*#macro\s+(\w+)\s+(-?[\d.]+)\b', line)
            if m:
                v = float(m.group(2))
                out[m.group(1)] = int(v) if v == int(v) else v
    return out


M = macros('scripts/scr_score/scr_score.gml', 'scripts/scr_juice/scr_juice.gml',
           'scripts/scr_audio/scr_audio.gml', 'scripts/scr_style25/scr_style25.gml')


# ============================================================== the results panel

def pop_time(i):
    return M['RESULTS_POP_FIRST'] + i * M['RESULTS_POP_EVERY']


def slam_time():
    return pop_time(4)


def impact_time():
    return slam_time() + M['RESULTS_SLAM_TIME']


def all_shown():
    return impact_time() + M['RESULTS_COUNT_TIME'] + 1


def ease_out(k):
    return 1 - (1 - k) ** 3


def phase(t):
    """results_phase: (step, k)."""
    if t < M['RESULTS_POP_FIRST']:
        return 'tally', min(1, t / M['RESULTS_TALLY_TIME'])
    if t < slam_time():
        return 'badges', (t - M['RESULTS_POP_FIRST']) / (slam_time() - M['RESULTS_POP_FIRST'])
    if t < impact_time():
        return 'slam', (t - slam_time()) / M['RESULTS_SLAM_TIME']
    if t < all_shown():
        return 'count', min(1, (t - impact_time()) / M['RESULTS_COUNT_TIME'])
    return 'done', 1


def tick_pitch(t):
    last = (M['RESULTS_TALLY_TIME'] - 2) // M['RESULTS_TICK_EVERY']
    index = (t - 1) // M['RESULTS_TICK_EVERY']
    return M['RESULTS_TICK_LOW'] + (M['RESULTS_TICK_HIGH'] - M['RESULTS_TICK_LOW']) * index / last


class Panel:
    """results_step: one call per real frame. Sounds are logged as (real frame, name, t)."""

    def __init__(self, got, rank, in_par):
        self.got, self.rank, self.in_par = got, rank, in_par
        self.t, self.hold, self.done = 0, 0, False
        self.slam_played = self.confetti = self.skipped = False
        self.sounds, self.frame = [], 0

    def events(self):
        t = self.t
        if 1 <= t < M['RESULTS_TALLY_TIME'] and (t - 1) % M['RESULTS_TICK_EVERY'] == 0:
            self.sounds.append((self.frame, 'tick', t, tick_pitch(t)))
        if t == M['RESULTS_TALLY_TIME'] and self.in_par:
            self.sounds.append((self.frame, 'tick_par', t, M['RESULTS_TICK_PAR']))
        for i in range(4):
            if t == pop_time(i) + M['RESULTS_STAMP_TIME']:
                self.sounds.append((self.frame, 'stamp_good' if self.got[i] else 'stamp_bad', t, None))
        if t == impact_time():
            self.hold = M['RESULTS_SLAM_HOLD']
            self.slam_played = True
            self.sounds.append((self.frame, 'rank_slam', t, None))
            if self.rank == 'S':
                self.confetti = True
                self.sounds.append((self.frame, 'rank_s', t, None))
            if self.rank == 'D':
                self.sounds.append((self.frame, 'rank_d', t, None))

    def step(self, pressed=False):
        if self.done:
            return
        self.frame += 1
        if self.hold > 0:
            self.hold -= 1
        else:
            self.t += 1
            self.events()
        if self.t < M['RESULTS_MIN_WAIT'] or not pressed:
            return
        if self.t < all_shown():
            self.t, self.hold, self.skipped = all_shown(), 0, True
            if not self.slam_played:
                self.slam_played = True
                self.sounds.append((self.frame, 'rank_slam(skip)', self.t, None))
            if self.rank == 'S':
                self.confetti = True
            return
        self.done = True


def results_checks():
    print('== results panel (panel clock t / real frame)')
    p = Panel([True, False, True, True], 'A', True)
    real_at = {}
    while p.t < all_shown():
        p.step()
        real_at.setdefault(p.t, p.frame)
    rows = [('tally', 0, M['RESULTS_TALLY_TIME'])]
    for i in range(4):
        rows.append((f'stamp {i + 1}', pop_time(i), pop_time(i) + M['RESULTS_STAMP_TIME']))
    rows.append(('slam', slam_time(), impact_time()))
    rows.append(('hold', impact_time(), impact_time()))
    rows.append(('count', impact_time(), impact_time() + M['RESULTS_COUNT_TIME']))
    rows.append(('ALL_SHOWN', all_shown(), all_shown()))
    print(f'   {"part":10s} {"t from":>6s} {"t to":>5s} {"real from":>9s} {"real to":>8s}')
    for name, a, b in rows:
        ra = real_at.get(a, 0)
        rb = real_at.get(b, 0)
        if name == 'hold':
            ra, rb = real_at[a], real_at[a] + M['RESULTS_SLAM_HOLD']
        print(f'   {name:10s} {a:6d} {b:5d} {ra:9d} {rb:8d}')
    total = p.frame
    print(f'   whole sequence: {total} real frames = {total / FPS:.2f} s '
          f'(slam start {slam_time()}, impact {impact_time()}, ALL_SHOWN {all_shown()})')
    print('   sounds:', ', '.join(f'{n}@{f}' for f, n, t, _ in p.sounds))

    check(M['RESULTS_TALLY_TIME'] <= pop_time(0), 'the tally ends after the first badge starts')
    for i in range(3):
        check(pop_time(i) + M['RESULTS_STAMP_TIME'] < pop_time(i + 1), f'stamp {i + 1} lands after stamp {i + 2} starts')
    check(pop_time(3) + M['RESULTS_STAMP_TIME'] < slam_time(), 'the last stamp lands after the slam starts')
    check(total <= 132, f'the sequence takes {total} real frames (> 132 = 2.2 s)')
    check(total == all_shown() + M['RESULTS_SLAM_HOLD'], 'real frames != ALL_SHOWN + hold')
    ticks = [s for s in p.sounds if s[1] == 'tick']
    check(len(ticks) == 12, f'{len(ticks)} tally ticks (12 expected)')
    for s in ticks:
        check(0.9 - 1e-9 <= s[3] <= 1.3 + 1e-9, f'tick pitch {s[3]:.3f} at t {s[2]} outside 0.9..1.3')
    check(abs(ticks[0][3] - 0.9) < 1e-9 and abs(ticks[-1][3] - 1.3) < 1e-9, 'ticks do not span 0.9 .. 1.3')
    check(all(s[2] < M['RESULTS_TALLY_TIME'] for s in ticks), 'a tick after the tally')
    # the phases cover the clock in order
    order = ['tally', 'badges', 'slam', 'count', 'done']
    last = 0
    for t in range(0, all_shown() + 2):
        st, k = phase(t)
        check(order.index(st) >= last, f'phase goes back at t {t}')
        check(0 <= k <= 1, f'phase k {k} at t {t}')
        last = order.index(st)
    check(phase(impact_time() - 1)[0] == 'slam' and phase(impact_time())[0] == 'count', 'slam/count boundary')

    # Skips: press on every real frame from MIN_WAIT on, for every rank
    bad = 0
    for rank, got in (('S', [True] * 4), ('A', [True, True, True, False]), ('D', [False] * 4)):
        for press_frame in range(1, total + 1):
            q = Panel(got, rank, True)
            while q.frame < press_frame - 1:
                q.step()
            q.step(pressed=True)
            after_press = len(q.sounds)   # what the press frame's own clock step played is not a replay
            if q.t < M['RESULTS_MIN_WAIT'] and not q.skipped:
                continue   # too early: ignored
            if q.frame >= total and not q.skipped:
                continue   # already everything shown: that press closes (checked below)
            if not q.skipped or q.t != all_shown():
                bad += 1
                check(False, f'{rank}: a press at real frame {press_frame} did not land on ALL_SHOWN')
                continue
            # Frames after the skip: run on and make sure no tick or stamp plays again
            for _ in range(60):
                q.step()
            later = q.sounds[after_press:]
            replays = [s for s in later if s[1] in ('tick', 'tick_par', 'stamp_good', 'stamp_bad')]
            keys = [(s[1], s[2]) for s in q.sounds]
            replays += [k for k in keys if keys.count(k) > 1]
            slams = [s for s in q.sounds if s[1].startswith('rank_slam')]
            if replays or len(slams) != 1 or (rank == 'S' and not q.confetti):
                bad += 1
                check(False, f'{rank}: skip at frame {press_frame}: replays {replays}, slams {len(slams)}')
            q.step(pressed=True)
            if not q.done:
                bad += 1
                check(False, f'{rank}: second press after a skip at {press_frame} did not close')
    print(f'   skips tried on every frame for S / A / D: {"OK" if bad == 0 else str(bad) + " bad"}')
    # Pressing before MIN_WAIT never does anything
    q = Panel([True] * 4, 'S', True)
    for _ in range(M['RESULTS_MIN_WAIT'] - 1):
        q.step(pressed=True)
    check(not q.skipped and not q.done, 'a press before RESULTS_MIN_WAIT counted')
    # No press: closes with the first press after ALL_SHOWN
    q = Panel([True] * 4, 'B', False)
    while q.frame < total:
        q.step()
    q.step(pressed=True)
    check(q.done and not q.skipped, 'a press at ALL_SHOWN did not close the panel')


# ============================================================== layout of the results lines (0.8)

def text_box(x, y, s, px, anchor):
    """(x1, y1, x2, y2) of text s at size px drawn with halign anchor ('l' / 'c') and valign
    middle at (x, y). Widths from the game's font when PIL has it, else ~0.6 px per letter."""
    w = None
    try:
        from PIL import ImageFont
        f = os.path.join(P, 'datafiles', 'LilitaOne-Regular.ttf')
        if os.path.exists(f):
            w = ImageFont.truetype(f, int(px)).getlength(s)
    except ImportError:
        pass
    if w is None:
        w = 0.6 * px * len(s)
    x1 = x - w / 2 if anchor == 'c' else x
    return (x1, y - px / 2, x1 + w, y + px / 2)


def layout_checks():
    print('== results lines layout (worst-case texts)')
    gw, gh = 1920, 1080
    px1, px2 = gw / 2 - 520, gw / 2 + 520
    py1, py2 = gh / 2 - 380, gh / 2 + 380
    cx, rx, lx = gw / 2, px2 - 210, px1 + 60
    lines = [
        ('+REP', text_box(rx, py1 + 500, '+6 REP', 36, 'c')),
        ('bonus', text_box(rx, py1 + 550, 'Bonus +$1,234', 30, 'c')),
        ('bane', text_box(rx, py1 + 596, 'Bane bonus +$1,234  +1 REP', 24, 'c')),
        # the Big Fish (1.0) says this on the bane line instead (bane_rep + big_rep): worst case
        ('big fish', text_box(rx, py1 + 596, 'Big fish bonus +$9,999  +6 REP', 24, 'c')),
        ('order', text_box(rx, py1 + 636, 'Order filled +$800  +1 REP', 24, 'c')),
        ('order missed', text_box(rx, py1 + 636, 'Order missed: Gold coins', 24, 'c')),
        ('nerve', text_box(lx, py1 + 648, 'Nerve x4 +$100', 24, 'l')),
        ('spare', text_box(lx, py1 + 680, 'Spare 1.4 s  +$40 by a hair', 22, 'l')),
        ('badge 4 mark', (lx + 24 - 22 * 1.6, py1 + 586 - 22 * 1.6, lx + 24 + 22 * 1.6, py1 + 586 + 22 * 1.6)),
        ('badge 4 why', text_box(lx + 66, py1 + 310 + 3 * 92 + 20, 'Out in 1:58, par 2:00, half the loot', 22, 'l')),
        ('press', text_box(cx, py2 - 50, 'Press E, Space or Enter to continue', 26, 'c')),
    ]
    check(py2 - 50 == py1 + 710, 'the Press E prompt is not at py1 + 710')
    for i in range(len(lines)):
        for j in range(i + 1, len(lines)):
            (na, a), (nb, b) = lines[i], lines[j]
            if {na, nb} in ({'order', 'order missed'}, {'bane', 'big fish'}):
                continue                    # never both
            hit = a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]
            check(not hit, f'results lines "{na}" and "{nb}" overlap')
    for n, b in lines:
        check(px1 + 28 <= b[0] and b[2] <= px2 - 28 and py1 + 28 <= b[1] and b[3] <= py2 - 28,
              f'"{n}" leaves the panel: {tuple(round(v) for v in b)}')
    print('   ' + ', '.join(f'{n} y {round(b[1])}-{round(b[3])} x {round(b[0])}-{round(b[2])}' for n, b in lines))


# ============================================================== the impact juice

def distance_gain(d):
    part = min(1, max(0, (d - M['AUDIO_NEAR']) / (M['AUDIO_FAR'] - M['AUDIO_NEAR'])))
    return 1 + (M['AUDIO_FAR_GAIN'] - 1) * part


class Juice:
    def __init__(self, setting=1.0):
        self.trauma, self.freeze, self.fresh = 0.0, 0, False
        self.flash_a, self.flash_t, self.setting = 0.0, 0, setting
        self.shake = 0   # o_world25.shake (the old input)

    def hit(self, trauma, dist, freeze=0, flash=0):
        g = distance_gain(dist)
        self.trauma = min(1, self.trauma + trauma * g * self.setting)
        if freeze > 0 and g >= M['JUICE_FREEZE_MIN_GAIN'] and freeze > self.freeze:
            self.freeze, self.fresh = freeze, True
        if flash > 0:
            now = self.flash_a * self.flash_t / M['JUICE_FLASH_TIME']
            self.flash_a = max(flash, now)
            self.flash_t = M['JUICE_FLASH_TIME']

    def step(self, rng):
        if self.shake > 0:
            self.hit(min(1, self.shake / M['JUICE_SHAKE_MAX']), 0)
            self.shake = 0
        size = round(M['JUICE_SHAKE_MAX'] * self.trauma * self.trauma / M['S25']) * M['S25']
        ox, oy = size * rng.choice((-1, 1)), size * rng.choice((-1, 1))
        self.trauma = max(0, self.trauma - M['JUICE_DECAY'])
        if self.fresh:
            self.fresh = False
        else:
            self.freeze = max(0, self.freeze - 1)
        self.flash_t = max(0, self.flash_t - 1)
        return ox, oy

    def frozen(self):
        return self.freeze > 0


EVENTS = [   # name, trauma, freeze, flash (the numbers at the call sites)
    ('door kick', 0.7, 4, 0),
    ('alarm start', 0.5, 0, 0.3),
    ('fuse cut', 0.35, 3, 0.5),
    ('safe opened', 0.25, 0, 0.15),
    ('lock opened', 0.12, 0, 0),
    ('first "!"', 0.3, 5, 0),
    ('BUSTED', 1.0, 0, 0.5),
    ('old shake = 6', None, 0, 0),
]


def juice_checks():
    print('== impact juice')
    for d, want in ((0, 1.0), (M['AUDIO_NEAR'], 1.0), (410, 1 + (M['AUDIO_FAR_GAIN'] - 1) * (410 - M['AUDIO_NEAR']) / (M['AUDIO_FAR'] - M['AUDIO_NEAR'])),
                    (M['AUDIO_FAR'], M['AUDIO_FAR_GAIN'])):
        g = distance_gain(d)
        print(f'   gain at {d:4d} px = {g:.3f}')
        check(abs(g - want) < 1e-9, f'gain at {d} px is {g}, expected {want}')
    rng = random.Random(5)
    print(f'   {"event":14s} {"dist":>4s} {"gain":>5s} {"trauma":>6s} {"peak px":>7s} {"frames":>6s} {"frozen":>6s} {"flash":>5s}')
    for name, trauma, freeze, flash in EVENTS:
        for d in (0, 120, 410, 700):
            j = Juice()
            if trauma is None:
                j.shake = 6
                if d:
                    continue
            else:
                j.hit(trauma, d, freeze, flash)
            start = j.trauma
            peak, frames, frozen_steps = 0, 0, 0
            # the frame of the hit: its End Step (juice_step) runs first; Steps of later frames check frozen()
            ox, oy = j.step(rng)
            start = max(start, j.trauma + M['JUICE_DECAY'] if trauma is None else start)
            for f in range(1, 200):
                for v in (ox, oy):
                    check(v % M['S25'] == 0, f'{name}: offset {v} is not whole art pixels')
                peak = max(peak, abs(ox), abs(oy))
                if j.trauma <= 0 and ox == 0 and oy == 0:
                    break
                frames += 1
                if j.frozen():
                    frozen_steps += 1
                ox, oy = j.step(rng)
            check(frames <= 45, f'{name} at {d} px: shake lasts {frames} frames (> 45)')
            g = distance_gain(d)
            if freeze and g < M['JUICE_FREEZE_MIN_GAIN']:
                check(frozen_steps == 0, f'{name} at {d} px froze although the gain is {g:.2f}')
            if freeze and g >= M['JUICE_FREEZE_MIN_GAIN']:
                check(frozen_steps == freeze, f'{name} at {d} px froze {frozen_steps} frames, not {freeze}')
            print(f'   {name:14s} {d:4d} {g:5.2f} {start:6.2f} {peak:7d} {frames:6d} {frozen_steps:6d} {flash:5.2f}')
    # screen_shake 0 in the save file: no shake at all
    j = Juice(setting=0)
    j.hit(1.0, 0, 4, 0.5)
    check(j.trauma == 0, 'screen_shake 0 still shakes')
    # a weaker flash never cuts a stronger one short
    j = Juice()
    j.hit(0, 0, 0, 0.5)
    j.step(rng)
    j.hit(0, 0, 0, 0.15)
    check(j.flash_a >= 0.15 and abs(j.flash_a - 0.5 * (M['JUICE_FLASH_TIME'] - 1) / M['JUICE_FLASH_TIME']) < 1e-9,
          'a weak flash replaced a stronger one')


# ============================================================== mock pictures

def mock_pngs(folder):
    try:
        from PIL import Image, ImageDraw, ImageFont
    except ImportError:
        print('   (no PIL: no pictures)')
        return
    os.makedirs(folder, exist_ok=True)

    def font(px):
        for f in ('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',):
            if os.path.exists(f):
                return ImageFont.truetype(f, max(6, int(px)))
        return ImageFont.load_default()

    got = [True, False, True, True]
    names = ['GHOST', 'SILENT', 'CLEAN', 'SPEEDY']
    for t in (20, 60, 104, 120):
        im = Image.new('RGB', (1920, 1080), (40, 38, 50))
        d = ImageDraw.Draw(im, 'RGBA')
        d.rectangle((0, 0, 1920, 1080), fill=(0, 0, 0, 153))
        cx, py1 = 960, 540 - 380
        px1, px2, py2 = cx - 520, cx + 520, 540 + 380
        d.rounded_rectangle((px1, py1, px2, py2), 6, fill=(7, 9, 10, 245), outline=(41, 43, 47), width=2)

        def text(x, y, s, px, col, anchor='mm'):
            d.text((x, y), s, font=font(px * 0.8), fill=col, anchor=anchor)
        text(cx, py1 + 70, 'HOUSE CLEARED', 64, (46, 204, 113))
        text(cx, py1 + 118, 'The Townhouse', 26, (200, 200, 200))
        k = ease_out(min(1, t / M['RESULTS_TALLY_TIME']))
        lx, vx = px1 + 60, px1 + 620
        tcol = (46, 204, 113) if t >= M['RESULTS_TALLY_TIME'] else (232, 232, 234)
        text(lx, py1 + 160, 'TIME', 28, (160, 160, 160), 'lm')
        text(lx, py1 + 210, 'LOOT', 28, (160, 160, 160), 'lm')
        sec = 97.4 * k
        text(vx, py1 + 160, f'{int(sec // 60)}:{sec % 60:05.2f}   par 2:00', 30, tcol, 'rm')
        text(vx, py1 + 210, f'${round(2450 * k):,} / $3,100', 30, (255, 214, 74), 'rm')
        for i in range(4):
            s0 = pop_time(i)
            if t < s0:
                continue
            kk = min(1, (t - s0) / M['RESULTS_STAMP_TIME'])
            sc = 1 if kk >= 1 else 1.6 - 0.6 * kk * kk
            slide = 0 if got[i] else round(M['RESULTS_CROSS_SLIDE'] * (1 - ease_out(kk)))
            by = py1 + 310 + i * 92
            r = 22 * sc
            col = (46, 204, 113) if got[i] else (235, 64, 52)
            d.ellipse((lx + 24 + slide - r, by - r, lx + 24 + slide + r, by + r), fill=col)
            text(lx + 66, by - 14, names[i], 32 * sc, (232, 232, 234) if got[i] else (150, 150, 160), 'lm')
        rx = px2 - 210
        if t >= slam_time():
            kk = min(1, max(0, (t - slam_time()) / M['RESULTS_SLAM_TIME']))
            text(rx, py1 + 170, 'RANK', 30, (160, 160, 160))
            text(rx, py1 + 340, 'A', 230 * (3 - 2 * kk * kk), (46, 204, 113))
        if t >= impact_time():
            kk = ease_out(min(1, (t - impact_time()) / M['RESULTS_COUNT_TIME']))
            text(rx, py1 + 500, f'+{round(3 * kk)} REP', 36, (232, 232, 234))
            text(rx, py1 + 550, f'Bonus +${round(245 * kk)}', 30, (255, 214, 74))
            # results_draw_bane, results_draw_order (right column) and results_draw_nerve (left)
            parts = [('Bane', 24, (235, 64, 52)), (f' bonus +${round(312 * kk)}', 24, (255, 214, 74)),
                     (f'  +{round(1 * kk)} REP', 24, (232, 232, 234))]
            fparts = [('Order', 24, (255, 214, 74)), (f' filled +${round(450 * kk)}', 24, (232, 232, 234)),
                      (f'  +{round(1 * kk)} REP', 24, (232, 232, 234))]
            for y, row in ((py1 + 596, parts), (py1 + 636, fparts)):
                widths = [d.textlength(sx, font=font(px * 0.8)) for sx, px, _ in row]
                x = rx - sum(widths) / 2
                for (sx, px, col), w in zip(row, widths):
                    text(x, y, sx, px, col, 'lm')
                    x += w
            n1 = 'Nerve x3'
            text(lx, py1 + 648, n1, 24, (232, 232, 234), 'lm')
            text(lx + d.textlength(n1, font=font(24 * 0.8)), py1 + 648, f' +${round(75 * kk)}', 24, (255, 214, 74), 'lm')
            s1 = 'Spare 0.8 s'
            text(lx, py1 + 680, s1, 22, (235, 64, 52), 'lm')
            text(lx + d.textlength(s1, font=font(22 * 0.8)), py1 + 680, f'  +${round(40 * kk)} by a hair', 22, (255, 214, 74), 'lm')
        if t == impact_time():
            d.rectangle((0, 0, 1920, 1080), fill=(255, 255, 255, int(255 * M['RESULTS_FLASH_ALPHA'])))
        if t >= all_shown():
            text(cx, py2 - 50, 'Press E, Space or Enter to continue', 26, (170, 170, 170))
        path = os.path.join(folder, f'results_t{t:03d}.png')
        im.resize((960, 540)).save(path)
        print('   wrote', path)


if __name__ == '__main__':
    args = sys.argv[1:]
    results_checks()
    layout_checks()
    juice_checks()
    if '--png' in args:
        mock_pngs(args[args.index('--png') + 1])
    print('OK' if not PROBLEMS else f'PROBLEMS: {len(PROBLEMS)}')
    sys.exit(0 if not PROBLEMS else 1)
