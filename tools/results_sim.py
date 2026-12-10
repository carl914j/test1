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
  * the Run Finale (1.1, end_show_* in scr_score): the ESCAPED / BUSTED show's sound events are
    in frame order and each plays once, the steps come in order (rows, trail, TOTAL, notoriety tag
    and BANKED, the ching, NEW BEST), 4 houses at N3 with NEW BEST take at most 150 real frames,
    a skip on any frame lands on the end with the final numbers and plays only the final sound,
  * Run Finale layout: the taller ESCAPED panel (trail +70, BANKED +44) at 1-40 loot rows and the
    BUSTED panel (+60) stay 24 px inside 1080 and their lines never overlap (worst-case texts),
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


def intel_box(x, y):
    """results_draw_intel: '+2 INTEL  (3/3)' (24 px) and a 32 px pip strip, centred on x."""
    a = text_box(0, y, '+2 INTEL  (3/3)', 24, 'l')
    w = a[2] - a[0] + 12 + (3 * 8 + 2 * 4)
    return (x - w / 2, a[1], x + w / 2, a[3])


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
        # Case the Mansion (1.1): results_draw_intel, right column under the order: text + 12 px + 32 px pips
        ('intel', intel_box(rx, py1 + 676)),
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


# ============================================================== the Run Finale (1.1): end_show_* in scr_score

import math


class EndShow:
    """end_show_make + end_show_plan + end_show_step / end_show_skip. kind 'escaped' / 'busted'."""

    def __init__(self, kind, rows, ranks, fish=(), won=True, level=0, best=False, cash=4000, loot=5000):
        self.kind, self.rows, self.won, self.level, self.best = kind, rows, won, level, best
        self.cash, self.loot = cash, loot
        self.pay = (1 + 0.15 * level) if won else 0.25      # notoriety_pay (NOTORIETY_PAY 0.15)
        self.trail = [dict(rank=r, fish=(i in fish)) for i, r in enumerate(ranks)]
        self.bank = won and level > 0
        self.t, self.hold, self.ev, self.ev_i, self.final_played = 0, 0, [], 0, False
        self.frame, self.fired, self.confetti, self.skipped = 0, [], False, False
        self.plan()

    def row_start(self, j):
        every = M['END_ROW_EVERY']
        if self.rows > 1:
            every = min(M['END_ROW_EVERY'], M['END_ROW_SPAN'] / (self.rows - 1))
        return 1 + math.floor(j * every)

    def trail_start(self, j):
        return self.trail_t0 + j * self.trail_every

    def s_count(self):
        return sum(1 for e in self.trail if e['rank'] == 'S')

    def plan(self):
        busted = self.kind == 'busted'
        m = len(self.trail)
        self.trail_t0 = M['END_TRAIL_BUST'] if busted else M['END_TRAIL_FIRST']
        self.trail_every = M['END_TRAIL_EVERY']
        if m > 1:
            self.trail_every = min(M['END_TRAIL_EVERY'], M['END_TRAIL_SPAN'] // (m - 1))
        self.trail_end = self.trail_t0
        if m > 0:
            self.trail_end = self.trail_start(m - 1) + M['RESULTS_STAMP_TIME']
        add = lambda t, kind, pitch=1: self.ev.append((t, kind, pitch))
        if not busted:
            last = -1
            for j in range(self.rows):
                st = self.row_start(j)
                if st == last:
                    continue
                last = st
                add(st, 'tick', 0.9 + 0.4 * (j / (self.rows - 1) if self.rows > 1 else 0))
        for j, e in enumerate(self.trail):
            add(self.trail_start(j) + M['RESULTS_STAMP_TIME'],
                'stamp_s' if e['rank'] == 'S' else 'stamp_d' if e['rank'] == 'D' else 'stamp')
        if busted:
            self.keep_t0 = self.trail_end + M['END_GAP']
            self.keep_end = self.keep_t0 + M['END_KEEP_TIME']
            ticks = (M['END_KEEP_TIME'] - 1) // M['RESULTS_TICK_EVERY']
            for k in range(1, M['END_KEEP_TIME'], M['RESULTS_TICK_EVERY']):
                idx = (k - 1) // M['RESULTS_TICK_EVERY']
                add(self.keep_t0 + k, 'tick', M['END_KEEP_HIGH'] + (M['END_KEEP_LOW'] - M['END_KEEP_HIGH']) * idx / max(1, ticks))
            self.strike_end = self.keep_end + M['END_STRIKE_TIME']
            add(self.strike_end, 'final')
            self.done = self.strike_end + M['END_FADE_TIME']
            return
        self.total_t0 = self.trail_end + M['END_GAP']
        self.total_end = self.total_t0 + M['END_TOTAL_TIME']
        for k in range(1, M['END_TOTAL_TIME'], M['RESULTS_TICK_EVERY']):
            add(self.total_t0 + k, 'tick', tick_pitch(k))
        end = self.total_end
        if self.bank:
            self.tag_t0 = self.total_end + M['END_GAP']
            self.tag_land = self.tag_t0 + M['RESULTS_STAMP_TIME']
            self.bank_end = self.tag_land + M['END_BANK_TIME']
            add(self.tag_land, 'tag')
            end = self.bank_end
        add(end, 'final')
        self.final_t = end
        self.done = end + M['END_GAP']
        if self.best:
            self.best_t0 = end + M['END_GAP']
            self.best_land = self.best_t0 + M['RESULTS_SLAM_TIME']
            add(self.best_land, 'best')
            self.done = self.best_land + M['END_GAP']

    def fire(self, e):
        t, kind, pitch = e
        if kind == 'final':
            if self.final_played:
                return
            self.final_played = True
        if kind == 'best':
            self.hold = M['RESULTS_SLAM_HOLD']
            if self.s_count() >= 2:
                self.confetti = True
        self.fired.append((self.frame, kind, self.t, pitch))

    def step(self, pressed=False):
        self.frame += 1
        if self.hold > 0:
            self.hold -= 1
        else:
            self.t += 1
            while self.ev_i < len(self.ev) and self.ev[self.ev_i][0] <= self.t:
                self.fire(self.ev[self.ev_i])
                self.ev_i += 1
        if self.t < M['END_SHOW_MIN_WAIT'] or self.t >= self.done or not pressed:
            return
        # end_show_skip
        self.t, self.ev_i, self.hold, self.skipped = self.done, len(self.ev), 0, True
        if not self.final_played:
            self.final_played = True
            self.fired.append((self.frame, 'final(skip)', self.t, 1))
        if self.best and self.s_count() >= 2:
            self.confetti = True

    def shown(self):
        """What the numbers read at the clock t (end_show_draw_*)."""
        k = lambda t0, n: ease_out(min(1, max(0, (self.t - t0) / n)))
        if self.kind == 'busted':
            return dict(keep=round(self.cash + (round(self.cash * 0.25) - self.cash) * k(self.keep_t0, M['END_KEEP_TIME'])))
        out = dict(total=round(self.loot * k(self.total_t0, M['END_TOTAL_TIME'])) if self.t >= self.total_t0 else None)
        if self.bank:
            b = k(self.tag_land, M['END_BANK_TIME'])
            out['banked'] = round(self.cash + (round(self.cash * self.pay) - self.cash) * b) if self.t >= self.tag_land else None
        return out

    def run(self):
        while self.t < self.done:
            self.step()
        while self.hold > 0:
            self.step()
        return self.frame


def end_show_checks():
    print('== Run Finale (end_show: frames of the show clock, real frames with the NEW BEST hold)')
    cases = [
        ('escaped N3 4 houses NEW BEST, 8 rows', EndShow('escaped', 8, 'SASB', fish=(2,), level=3, best=True)),
        ('escaped N3 4 houses NEW BEST, 20 rows', EndShow('escaped', 20, 'SSAS', level=3, best=True)),
        ('escaped N3 5 houses NEW BEST, 12 rows', EndShow('escaped', 12, 'SABCS', level=3, best=True)),
        ('escaped N5 6 houses NEW BEST, 20 rows', EndShow('escaped', 20, 'SABCDS', level=5, best=True)),
        ('escaped N0 3 houses', EndShow('escaped', 5, 'ABS')),
        ('NO BIG SCORE N3 4 houses', EndShow('escaped', 6, 'BACD', won=False, level=3)),
        ('busted 3 houses', EndShow('busted', 4, 'SAD', cash=3000)),
        ('busted in the first house', EndShow('busted', 0, '', cash=0)),
    ]
    print(f'   {"case":42s} {"trail":>9s} {"total":>9s} {"tag/bank":>11s} {"best":>9s} {"done":>5s} {"real":>5s}')
    for name, sh in cases:
        real = EndShow.run(sh)
        b = lambda *v: '-'.join(str(x) for x in v)
        if sh.kind == 'busted':
            row = (b(sh.trail_t0, sh.trail_end), 'keep ' + b(sh.keep_t0, sh.keep_end), 'strike ' + str(sh.strike_end), '-')
        else:
            row = (b(sh.trail_t0, sh.trail_end), b(sh.total_t0, sh.total_end),
                   b(sh.tag_land, sh.bank_end) if sh.bank else '-', b(sh.best_t0, sh.best_land) if sh.best else '-')
        print(f'   {name:42s} {row[0]:>9s} {row[1]:>9s} {row[2]:>11s} {row[3]:>9s} {sh.done:5d} {real:5d}')
        # the events in order (end_show_events walks the list once)
        ts = [e[0] for e in sh.ev]
        check(ts == sorted(ts), f'{name}: sound events not in frame order')
        check(all(1 <= t <= sh.done for t in ts), f'{name}: an event outside 1..done')
        kinds = [k for _, k, _, _ in sh.fired]
        check(kinds.count('final') == 1, f'{name}: final sound played {kinds.count("final")} times')
        check(len(sh.fired) == len(sh.ev), f'{name}: {len(sh.fired)} of {len(sh.ev)} events played')
        if sh.kind == 'escaped':
            if sh.rows:
                check(sh.row_start(sh.rows - 1) <= 1 + M['END_ROW_SPAN'], f'{name}: the last row starts late')
                check(sh.row_start(sh.rows - 1) + M['END_ROW_SLIDE'] <= sh.trail_t0 + M['RESULTS_STAMP_TIME'],
                      f'{name}: the rows still slide when the first letter lands')
            check(sh.trail_end < sh.total_t0 < sh.total_end, f'{name}: trail / total out of order')
            if sh.bank:
                check(sh.total_end < sh.tag_t0 < sh.tag_land < sh.bank_end, f'{name}: tag / bank out of order')
            check(sh.final_t == (sh.bank_end if sh.bank else sh.total_end), f'{name}: the ching is not at the end of the count')
            if sh.best:
                check(sh.final_t < sh.best_t0 < sh.best_land < sh.done, f'{name}: NEW BEST not last')
                check(sh.confetti == (sh.s_count() >= 2), f'{name}: confetti {sh.confetti} with {sh.s_count()} S')
            v = sh.shown()
            check(v['total'] == sh.loot, f'{name}: TOTAL ends on {v["total"]}, not {sh.loot}')
            if sh.bank:
                check(v['banked'] == round(sh.cash * sh.pay), f'{name}: BANKED ends on {v["banked"]}')
            check(not sh.bank or sh.won, f'{name}: a notoriety step on a run that was not won')
        else:
            check(sh.trail_end < sh.keep_t0 < sh.keep_end < sh.strike_end < sh.done, f'{name}: busted steps out of order')
            check(sh.shown()['keep'] == round(sh.cash * 0.25), f'{name}: the money kept ends on {sh.shown()["keep"]}')
            pit = [p for _, k, _, p in sh.fired if k == 'tick']
            check(pit == sorted(pit, reverse=True) and abs(pit[0] - 1.2) < 1e-9 and abs(pit[-1] - 0.7) < 1e-9,
                  f'{name}: count-down ticks do not fall 1.2 -> 0.7')
        if name.startswith('escaped N3 4 houses'):
            check(real <= 150, f'{name}: the show takes {real} real frames (> 150)')
    print('   (frames of the clock; "real" adds the RESULTS_SLAM_HOLD hold when NEW BEST lands)')

    # Skips: a press on every real frame, for every case
    bad = 0
    for name, base in cases:
        args = dict(kind=base.kind, rows=base.rows, ranks=''.join(e['rank'] for e in base.trail),
                    won=base.won, level=base.level, best=base.best, cash=base.cash, loot=base.loot)
        total = EndShow(**args).run()
        for press in range(1, total + 2):
            q = EndShow(**args)
            while q.frame < press - 1:
                q.step()
            before = len(q.fired)
            q.step(pressed=True)
            if not q.skipped:
                if q.t >= M['END_SHOW_MIN_WAIT'] and q.t < q.done:
                    bad += 1
                    check(False, f'{name}: a press at real frame {press} (t {q.t}) did not skip')
                continue
            check(q.t == q.done, f'{name}: skip landed on t {q.t}, not {q.done}')
            after = len(q.fired)
            for _ in range(80):
                q.step()
            later = q.fired[after:]
            finals = [f for f in q.fired if f[1].startswith('final')]
            if later or len(finals) != 1:
                bad += 1
                check(False, f'{name}: skip at {press}: later sounds {later}, finals {len(finals)}')
            # the numbers land on their final values
            v = q.shown()
            if q.kind == 'escaped':
                check(v['total'] == q.loot and (not q.bank or v['banked'] == round(q.cash * q.pay)),
                      f'{name}: skip at {press} did not land on the final numbers {v}')
            else:
                check(v['keep'] == round(q.cash * 0.25), f'{name}: skip at {press}: keep {v}')
            if q.best and q.s_count() >= 2:
                check(q.confetti, f'{name}: skip at {press}: no confetti')
    print(f'   skips tried on every frame of every case: {"OK" if bad == 0 else str(bad) + " bad"}; '
          f'a press before t {M["END_SHOW_MIN_WAIT"]} is ignored (the key that closed the Mansion results)')


def escaped_layout(count, bank, gh=1080):
    """end_show_layout_escaped."""
    rows = max(1, count)
    row_h = min(56, 460 / rows)
    bank_h = 44 if bank else 0
    panel_h = 150 + rows * row_h + 300 + 70 + bank_h
    py1 = (gh - panel_h) / 2
    rows_end = py1 + 150 + rows * row_h
    sum_y = rows_end + 90
    return dict(row_h=row_h, panel_h=panel_h, py1=py1, rows_y=py1 + 150 + row_h / 2, rows_end=rows_end,
                trail_y=rows_end + 34, sum_y=sum_y, bank_y=sum_y + 92, stats_y=sum_y + 100 + bank_h,
                prompt_y=sum_y + 234 + bank_h)


def overlap_check(where, lines, box):
    for i in range(len(lines)):
        for j in range(i + 1, len(lines)):
            (na, a), (nb, b) = lines[i], lines[j]
            hit = a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]
            check(not hit, f'{where}: "{na}" and "{nb}" overlap')
    for n, b in lines:
        check(box[0] + 28 <= b[0] and b[2] <= box[2] - 28 and box[1] + 20 <= b[1] and b[3] <= box[3] - 20,
              f'{where}: "{n}" leaves the panel: {tuple(round(v) for v in b)}')


def end_layout_checks():
    print('== Run Finale layout (worst-case texts)')
    gw, gh = 1920, 1080
    cx = gw / 2
    for count in (1, 8, 9, 20, 40):
        for bank in (False, True):
            L = escaped_layout(count, bank)
            px1, px2 = cx - 430, cx + 430
            py1, py2 = L['py1'], L['py1'] + L['panel_h']
            check(py1 >= 24 and py2 <= gh - 24, f'ESCAPED {count} rows{" BANKED" if bank else ""}: panel {py1:.0f}-{py2:.0f} '
                  f'is not 24 px inside the screen')
            rows_h = max(1, count) * L['row_h']
            m = 7          # the most letters on a trail (6 houses + the Mansion)
            tx = cx - (m - 1) * 52 / 2
            lines = [
                ('title', text_box(cx, py1 + 78, 'YOU ESCAPED!', 84, 'c')),
                ('rows', (px1 + 60, L['rows_y'] - L['row_h'] / 2 + 3, px2 - 60, L['rows_y'] + rows_h - L['row_h'] / 2 - 3)),
                ('trail label', text_box(px1 + 60, L['trail_y'], 'TROPHY TRAIL', 20, 'l')),
                ('trail letters', (tx - 20, L['trail_y'] - 20, tx + (m - 1) * 52 + 20, L['trail_y'] + 20)),
                ('fish', (tx - 8, L['trail_y'] + 23, tx + 8, L['trail_y'] + 33)),
                ('intel', (lambda b: (px2 - 60 - (b[2] - b[0]), b[1], px2 - 60, b[3]))(text_box(0, L['trail_y'], 'INTEL x9', 20, 'l'))),
                ('TOTAL', text_box(px1 + 60, L['sum_y'] + 46, 'TOTAL', 34, 'l')),
                ('total figure', (lambda b: (px2 - 60 - (b[2] - b[0]), b[1], px2 - 60, b[3]))(text_box(0, L['sum_y'] + 46, '$99,999', 46, 'l'))),
                ('stats time', text_box(cx, L['stats_y'], 'Time  12:34.56      Best  12:34.56', 28, 'c')),
                ('stats rep', text_box(cx, L['stats_y'] + 40, 'Reputation  +99      Houses robbed  9', 26, 'c')),
                ('NEW BEST', text_box(cx - 200, L['stats_y'] + 76, 'NEW BEST!', 36, 'c')),
                ('unlock', text_box(cx, L['stats_y'] + 106, 'Notoriety 5 unlocked! Pick it on the planning board', 22, 'c')),
                ('prompt', text_box(cx, L['prompt_y'], 'Press R to play again   -   Esc to quit', 24, 'c')),
            ]
            if bank:
                lines.append(('tag', text_box(cx, L['bank_y'], '$99,999  x1.75 NOTORIETY', 26, 'c')))   # on the BANKED row
                lines.append(('BANKED', text_box(px1 + 60, L['bank_y'], 'BANKED', 28, 'l')))
                lines.append(('banked figure', (lambda b: (px2 - 60 - (b[2] - b[0]), b[1], px2 - 60, b[3]))(
                    text_box(0, L['bank_y'], '$174,998', 38, 'l'))))
            overlap_check(f'ESCAPED {count} rows{" BANKED" if bank else ""}', lines, (px1, py1, px2, py2))
            if count in (20, 40) and bank:
                print(f'   ESCAPED max rows + BANKED: panel {py1:.0f}-{py2:.0f} (margin {min(py1, gh - py2):.0f} px)')
    # BUSTED: the panel grew by 60 (bpy1 = gh/2 - 375)
    bpx1, bpx2, bpy1, bpy2 = cx - 500, cx + 500, gh / 2 - 375, gh / 2 + 375
    check(bpy1 >= 24 and bpy2 <= gh - 24, 'BUSTED panel is not 24 px inside the screen')
    m = 6
    tx = cx - (m - 1) * 52 / 2
    old = text_box(0, bpy1 + 458, '$99,999', 30, 'l')
    big = text_box(0, bpy1 + 456, '$99,999', 46, 'l')
    gx2 = bpx2 - 60 - (big[2] - big[0]) - 30
    lines = [
        ('title', text_box(cx, bpy1 + 84, 'BUSTED!', 96, 'c')),
        ('reason', text_box(cx, bpy1 + 160, 'A guard saw you in the light', 32, 'c')),
        ('trail letters', (tx - 20, bpy1 + 222 - 20, tx + (m - 1) * 52 + 20, bpy1 + 222 + 20)),
        ('fish', (tx - 8, bpy1 + 222 + 23, tx + 8, bpy1 + 222 + 33)),
        ('trail label', text_box(bpx1 + 60, bpy1 + 222, 'TROPHY TRAIL', 20, 'l')),
        ('debrief 1', text_box(cx, bpy1 + 274, 'They heard you breathing in the wardrobe.', 26, 'c')),
        ('debrief 2', text_box(cx, bpy1 + 312, 'Hide only when no cone is on you.', 24, 'c')),
        ('loot gone', text_box(cx, bpy1 + 376, 'The loot in your bag is gone.', 26, 'c')),
        ('keep label', text_box(bpx1 + 60, bpy1 + 456, 'YOU KEEP 25%', 30, 'l')),
        ('old number', (gx2 - (old[2] - old[0]) - 4, old[1], gx2 + 4, old[3])),
        ('keep figure', (bpx2 - 60 - (big[2] - big[0]), big[1], bpx2 - 60, big[3])),
        ('stats time', text_box(cx, bpy1 + 510, 'Time  12:34.56      Best  12:34.56', 28, 'c')),
        ('stats rep', text_box(cx, bpy1 + 550, 'Reputation  +99      Houses robbed  9', 26, 'c')),
        ('stats stamp', text_box(cx, bpy1 + 586, 'NOTORIETY 5', 26, 'c')),
        ('unlock text', text_box(cx, bpy1 + 620, 'Next: Better fence cut  1,200 / 2,000', 22, 'c')),
        ('unlock bar', (cx - 202, bpy1 + 639, cx + 202, bpy1 + 653)),
        ('prompt', text_box(cx, bpy1 + 700, 'R: plan the next heist   -   Esc to quit', 24, 'c')),
    ]
    overlap_check('BUSTED', lines, (bpx1, bpy1, bpx2, bpy2))
    print(f'   ESCAPED: 1-40 rows with and without BANKED fit; BUSTED panel {bpy1:.0f}-{bpy2:.0f}: '
          f'{"OK" if not any("BUSTED" in p or "ESCAPED" in p for p in PROBLEMS) else "PROBLEMS"}')


def end_show_pngs(folder):
    """Mock pictures of the ESCAPED and BUSTED shows at a few frames (rough fonts)."""
    try:
        from PIL import Image, ImageDraw, ImageFont
    except ImportError:
        print('   (no PIL: no pictures)')
        return
    os.makedirs(folder, exist_ok=True)
    fpath = os.path.join(P, 'datafiles', 'LilitaOne-Regular.ttf')
    font = lambda px: ImageFont.truetype(fpath, max(6, int(px)))
    rank_col = {'S': (255, 214, 74), 'A': (46, 204, 113), 'B': (90, 200, 255), 'C': (230, 230, 230), 'D': (150, 150, 160)}
    GOLD, RED, WHITE, GREEN = (255, 214, 74), (235, 64, 52), (232, 232, 234), (46, 204, 113)
    items = [('Watch', 300), ('Necklace', 450), ('Laptop', 600), ('Gold coins', 800), ('Tablet', 250), ('Diamonds', 2600)]
    sh = EndShow('escaped', len(items), 'SASB', fish=(2,), level=3, best=True, cash=4200, loot=5000)
    snaps = sorted(set([20, sh.trail_end, sh.total_end, sh.bank_end, sh.done]))
    real = EndShow('escaped', len(items), 'SASB', fish=(2,), level=3, best=True, cash=4200, loot=5000)
    for t in snaps:
        im = Image.new('RGB', (1920, 1080), (30, 28, 36))
        d = ImageDraw.Draw(im, 'RGBA')
        L = escaped_layout(len(items), True)
        px1, px2, py1 = 960 - 430, 960 + 430, L['py1']
        d.rounded_rectangle((px1, py1, px2, py1 + L['panel_h']), 6, fill=(7, 9, 10, 245), outline=(41, 43, 47), width=2)
        tx = lambda x, y, s, px, col, a='mm', al=255: d.text((x, y), s, font=font(px), fill=col + (al,), anchor=a)
        tx(960, py1 + 78, 'YOU ESCAPED!', 84, GREEN)
        y = L['rows_y']
        for j, (nm, v) in enumerate(items):
            st = sh.row_start(j)
            if t >= st:
                k = min(1, (t - st) / M['END_ROW_SLIDE'])
                dx = round(M['END_ROW_PX'] * (1 - ease_out(k)))
                tx(px1 + 124 + dx, y, nm, 30, WHITE, 'lm', int(255 * min(1, 2 * k)))
                tx(px2 - 60 + dx, y, '$%s' % format(v, ','), 30, GOLD, 'rm', int(255 * min(1, 2 * k)))
            y += L['row_h']
        tx(px1 + 60, L['trail_y'], 'TROPHY TRAIL', 20, WHITE, 'lm', 150)
        m = len(sh.trail)
        x = 960 - (m - 1) * 26
        for j, e in enumerate(sh.trail):
            st = sh.trail_start(j)
            if t >= st:
                kk = min(1, (t - st) / M['RESULTS_STAMP_TIME'])
                tx(x, L['trail_y'], e['rank'], 40 * (1.6 - 0.6 * kk * kk if kk < 1 else 1), rank_col[e['rank']])
                if e['fish'] and e['rank'] != 'D' and kk >= 1:
                    d.rectangle((x - 8, L['trail_y'] + 23, x + 8, L['trail_y'] + 33), fill=(255, 196, 64))
            x += 52
        d.line((px1 + 50, L['sum_y'], px2 - 50, L['sum_y']), fill=(80, 80, 90), width=2)
        tx(px1 + 60, L['sum_y'] + 46, 'TOTAL', 34, WHITE, 'lm', 180)
        sh.t = t
        v = sh.shown()
        if v['total'] is not None:
            tx(px2 - 60, L['sum_y'] + 46, '$%s' % format(v['total'], ','), 46, GOLD, 'rm')
        if t >= sh.tag_t0:
            kk = min(1, (t - sh.tag_t0) / M['RESULTS_STAMP_TIME'])
            tx(960, L['bank_y'], '$%s  x%.2f NOTORIETY' % (format(sh.cash, ','), sh.pay), 26 * (1.6 - 0.6 * kk * kk if kk < 1 else 1), RED)
        tx(px1 + 60, L['bank_y'], 'BANKED', 28, WHITE, 'lm', 180)
        if v.get('banked') is not None:
            tx(px2 - 60, L['bank_y'], '$%s' % format(v['banked'], ','), 38, GREEN, 'rm')
        tx(960, L['stats_y'], 'Time  9:41.20      Best  9:41.20', 28, WHITE)
        tx(960, L['stats_y'] + 40, 'Reputation  +17      Houses robbed  4', 26, WHITE, 'mm', 190)
        if t >= sh.best_t0:
            kk = min(1, (t - sh.best_t0) / M['RESULTS_SLAM_TIME'])
            tx(860, L['stats_y'] + 76, 'NEW BEST!', 32 * (3 - 2 * kk * kk), GOLD)
        tx(1090, L['stats_y'] + 76, 'NOTORIETY 3  x1.45 payout', 26, RED)
        if t >= sh.done:
            tx(960, L['prompt_y'], 'Press R to play again   -   Esc to quit', 24, WHITE, 'mm', 200)
        path = os.path.join(folder, f'finale_escaped_t{t:03d}.png')
        im.resize((960, 540)).save(path)
        print('   wrote', path)
    del real
    bs = EndShow('busted', 0, 'SAD', fish=(1,), cash=3000)
    for t in sorted(set([bs.trail_end, bs.keep_end, bs.strike_end, bs.done])):
        im = Image.new('RGB', (1920, 1080), (30, 28, 36))
        d = ImageDraw.Draw(im, 'RGBA')
        tx = lambda x, y, s, px, col, a='mm', al=255: d.text((x, y), s, font=font(px), fill=col + (al,), anchor=a)
        bpx1, bpx2, bpy1 = 460, 1460, 540 - 375
        d.rounded_rectangle((bpx1, bpy1, bpx2, bpy1 + 750), 6, fill=(7, 9, 10, 245), outline=(41, 43, 47), width=2)
        tx(960, bpy1 + 84, 'BUSTED!', 96, RED)
        tx(960, bpy1 + 160, 'A guard saw you in the light', 32, WHITE)
        tx(bpx1 + 60, bpy1 + 222, 'TROPHY TRAIL', 20, WHITE, 'lm', 150)
        x = 960 - (len(bs.trail) - 1) * 26
        for j, e in enumerate(bs.trail):
            if t >= bs.trail_start(j):
                tx(x, bpy1 + 222, e['rank'], 40, rank_col[e['rank']])
            x += 52
        fade = min(1, max(0, (t - bs.strike_end) / M['END_FADE_TIME']))
        if fade > 0:
            tx(960, bpy1 + 274, 'Awake people catch you on touch.', 26, WHITE, 'mm', int(230 * fade))
            tx(960, bpy1 + 312, 'Sleepers only wake up.', 24, GOLD, 'mm', int(230 * fade))
        tx(960, bpy1 + 376, 'The loot in your bag is gone.', 26, WHITE, 'mm', 180)
        tx(bpx1 + 60, bpy1 + 456, 'YOU KEEP 25%', 30, WHITE, 'lm', 180)
        bs.t = t
        tx(bpx2 - 60, bpy1 + 456, '$%s' % format(bs.shown()['keep'], ','), 46, GOLD, 'rm')
        big = d.textlength('$3,000', font=font(46))
        gx2 = bpx2 - 60 - big - 30
        tx(gx2, bpy1 + 458, '$3,000', 30, WHITE, 'rm', 128)
        if t >= bs.keep_end:
            gw_ = d.textlength('$3,000', font=font(30))
            sk = min(1, (t - bs.keep_end) / M['END_STRIKE_TIME'])
            d.rectangle((gx2 - gw_ - 4, bpy1 + 456, gx2 - gw_ - 4 + (gw_ + 8) * sk, bpy1 + 460), fill=RED)
        tx(960, bpy1 + 510, 'Time  4:12.08      Best  9:41.20', 28, WHITE)
        tx(960, bpy1 + 554, 'Reputation  +6      Houses robbed  3', 26, WHITE, 'mm', 190)
        if t >= bs.done:
            tx(960, bpy1 + 700, 'R: plan the next heist   -   Esc to quit', 24, WHITE, 'mm', 200)
        path = os.path.join(folder, f'finale_busted_t{t:03d}.png')
        im.resize((960, 540)).save(path)
        print('   wrote', path)


if __name__ == '__main__':
    args = sys.argv[1:]
    results_checks()
    layout_checks()
    juice_checks()
    end_show_checks()
    end_layout_checks()
    if '--png' in args:
        mock_pngs(args[args.index('--png') + 1])
        end_show_pngs(args[args.index('--png') + 1])
    print('OK' if not PROBLEMS else f'PROBLEMS: {len(PROBLEMS)}')
    sys.exit(0 if not PROBLEMS else 1)
