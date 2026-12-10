"""Out the door + big score (0.9): checks the getaway beat, the stamps, the loot tiers and the HUD
layout, without GameMaker.

    python3 tools/getaway_sim.py     # prints the tables, exit 1 if a check fails

A Python copy of heist_getaway_begin / getaway_step / getaway_stamp / heist_complete (scripts/scr_run),
score_timer_running and the BY A HAIR pay of house_rate (scripts/scr_score), stealth_paused
(scripts/scr_stealth) and loot_tier (scripts/scr_juice). The numbers are read from the GETAWAY_*,
BY_A_HAIR_CASH and LOOT_* macros in the GML, so the sim follows them.

It checks (exit code 1 if any fails):
  1 a touch of the exit on frame F calls heist_complete exactly once, on frame F + GETAWAY_TIME;
    global.time_frames does not move during the beat, so house_rate's time is the touch time,
    and nobody can bust you during the beat (stealth_paused),
  2 touching the exit again, or pressing R, during the beat never calls heist_complete twice
    (R: run_start clears the beat, heist_complete is never called),
  3 the stamp table for (seen, alarm, spare), with 1.49 s -> BY A HAIR (+BY_A_HAIR_CASH) and
    1.5 s -> ESCAPED (no cash),
  4 static: stealth_paused, score_timer_running, audio_music_wanted and audio_step read
    getaway_active; o_player's Step exits on getaway_active before the steal code; o_game's Step
    runs getaway_step before results_step and not during a hitstop,
  5 loot tiers: every o_item / o_safe in the houses' room files, how many are small / mid / big
    per house (the Diamonds, the gold coins and the cash stash must be big),
  5b the loot bar stamps in the Mansion: the Diamonds taken first or last both show BIG SCORE -
    GET OUT for its full 90 frames, then HOUSE CLEARED (one pickup can cross both shares),
  6 HUD overlap at 1920 x 1080: the loot panel, loot bar, WIN label, chips, OR slam ring, chip
    message, SPEEDY countdown and the new stamps (at their biggest, 1.6x) never overlap.
"""
import os, re, sys, math

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from results_sim import text_box   # text sizes from the game's font (or an estimate)

P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FPS = 60
PROBLEMS = []


def check(ok, text):
    if not ok:
        PROBLEMS.append(text)
        print('   FAIL:', text)


def read(rel):
    with open(os.path.join(P, rel), encoding='utf-8') as f:
        return f.read()


def macros():
    m = {}
    for rel in ('scripts/scr_run/scr_run.gml', 'scripts/scr_juice/scr_juice.gml'):
        for name, value in re.findall(r'#macro\s+(\w+)\s+([-\d.]+)', read(rel)):
            m[name] = float(value) if '.' in value else int(value)
    return m


M = macros()


# ============================================================== 1-3 the getaway beat

class Game:
    """The globals the beat touches, and one frame = o_player Step, then o_game Step (o_player
    makes o_game, so it is first in the instance order)."""

    def __init__(self):
        self.getaway_t = 0
        self.getaway_fresh = False
        self.banked_at_r = False
        self.spare = -1
        self.line = ''
        self.results = None
        self.time_frames = 0
        self.completes = []
        self.frame = 0
        self.alarm_on = False
        self.alarm_timer = 0.0
        self.seen = False
        self.busted = False
        self.start_time = 0
        self.frozen = 0          # hitstop frames left

    # scr_run
    def active(self):
        return self.getaway_t > 0

    def begin(self):
        if self.active() or self.results is not None:
            return
        self.getaway_t = M['GETAWAY_TIME']
        self.getaway_fresh = True
        self.spare = self.alarm_timer if self.alarm_on else -1
        self.line = stamp(self.seen, self.alarm_on, self.spare)[0]

    def step_beat(self):
        if not self.active():
            return
        if self.getaway_fresh:
            self.getaway_fresh = False
            return
        self.getaway_t -= 1
        if self.getaway_t <= 0:
            self.complete()

    def complete(self):
        self.getaway_t = 0
        if self.results is not None:
            return
        self.completes.append(self.frame)
        time = (self.time_frames - self.start_time) / FPS
        hair = M['BY_A_HAIR_CASH'] if 0 <= self.spare < M['GETAWAY_HAIR'] else 0
        self.results = {'time': time, 'spare': self.spare, 'hair_cash': hair}

    def run_start(self):     # R
        self.getaway_t = 0
        self.getaway_fresh = False
        self.results = None
        self.time_frames = 0

    # scr_score / scr_stealth
    def timer_running(self):
        return self.results is None and not self.active() and not self.busted

    def paused(self):
        return self.results is not None or self.active() or self.busted

    def tick(self, touch=False, press_r=False, watcher=False):
        """One frame. touch: the burglar stands on the exit. watcher: someone sees the burglar
        enough to bust them this frame (only possible when not paused)."""
        self.frame += 1
        # o_stealth25 End Step comes after, but the order does not matter for these checks
        if self.results is None and not self.active() and not self.paused() and touch:
            self.begin()
        if watcher and not self.paused():
            self.busted = True
        if self.alarm_on and not self.paused():
            self.alarm_timer -= 1 / FPS
        # o_game Step
        if self.timer_running():
            self.time_frames += 1
        if self.frozen <= 0:
            self.step_beat()
        else:
            self.frozen -= 1
        if press_r:
            # o_game Step's R handler: a beat still going is finished first (its loot banked)
            if self.active():
                self.complete()
            self.banked_at_r = self.results is not None
            self.run_start()


def stamp(seen, alarm, spare):
    if not alarm and not seen:
        return ('GHOSTED OUT', 'white')
    if not alarm:
        return ('CLEAN GETAWAY', 'green')
    secs = f'{math.floor(max(0, spare) * 10 + 1e-9) / 10:.1f}'
    if spare < M['GETAWAY_HAIR']:
        return (f'BY A HAIR  {secs} s', 'red')
    return (f'ESCAPED  {secs} s TO SPARE', 'red')


def beat_checks():
    print('== 1 the getaway beat')
    T = M['GETAWAY_TIME']
    for F in (1, 30, 600):
        g = Game()
        for _ in range(F - 1):
            g.tick()
        touch_time = g.time_frames
        g.tick(touch=True)          # frame F: the touch
        at_touch = g.time_frames
        for _ in range(T + 20):
            g.tick(touch=True, watcher=True)   # still on the exit, and someone "sees" them
        check(g.completes == [F + T], f'touch on frame {F}: heist_complete at {g.completes}, want [{F + T}]')
        check(g.time_frames == at_touch, f'touch on frame {F}: the timer moved during the beat ({at_touch} -> {g.time_frames})')
        check(abs(g.results['time'] - at_touch / FPS) < 1e-9, 'house_rate time is not the touch time')
        check(not g.busted, f'touch on frame {F}: busted during the beat')
        print(f'   touch frame {F:4d}: timer {touch_time} -> {at_touch} at the touch, {g.time_frames} at the results;'
              f' heist_complete on frame {g.completes}; busted {g.busted}')

    # a hitstop running when the beat starts does not eat frames of it
    g = Game()
    g.tick(touch=True)
    g.frozen = 4
    for _ in range(T + 10):
        g.tick()
    check(g.completes == [1 + T + 4], f'a 4-frame hitstop: heist_complete at {g.completes}, want [{1 + T + 4}]')

    print('== 2 a second touch / R during the beat')
    g = Game()
    g.tick(touch=True)
    for i in range(T + 30):
        g.tick(touch=(i % 3 == 0))
        if i == 10:
            g.begin()                # a direct second call (idempotent)
    check(len(g.completes) == 1, f'second touches: heist_complete {len(g.completes)} times')
    for r_at in (0, 1, 20, T - 1):
        g = Game()
        g.tick(touch=True)
        for i in range(T + 30):
            g.tick(press_r=(i == r_at))
        # R during the beat finishes the house first (heist_complete banks its loot), so
        # run_end never runs with the house unsold. On the last frame getaway_step already did.
        want = [2 + r_at]
        check(g.completes == want, f'R on beat frame {r_at}: heist_complete calls {g.completes}, want {want}')
        check(g.banked_at_r, f'R on beat frame {r_at}: the house was not banked before run_end')
        check(not g.active(), f'R on beat frame {r_at}: the beat is still going')
    print(f'   second touches and a direct second call: heist_complete once; R at beat frame 0/1/20/{T - 1}: once, on the R frame, before run_end')


def stamp_checks():
    print('== 3 the stamp table')
    cases = [
        (False, False, -1, 'GHOSTED OUT', 0),
        (True, False, -1, 'CLEAN GETAWAY', 0),
        (True, True, 0.1, 'BY A HAIR  0.1 s', M['BY_A_HAIR_CASH']),
        (False, True, 0.8, 'BY A HAIR  0.8 s', M['BY_A_HAIR_CASH']),
        (True, True, 1.49, 'BY A HAIR  1.4 s', M['BY_A_HAIR_CASH']),
        (True, True, 1.5, 'ESCAPED  1.5 s TO SPARE', 0),
        (True, True, 4.2, 'ESCAPED  4.2 s TO SPARE', 0),
        (True, True, 12.0, 'ESCAPED  12.0 s TO SPARE', 0),
    ]
    print('   seen  alarm  spare  stamp                       cash')
    for seen, alarm, spare, want, cash in cases:
        g = Game()
        g.seen, g.alarm_on, g.alarm_timer = seen, alarm, spare if alarm else 0
        g.tick(touch=True)
        # the alarm stands still from the touch on, so spare is the value at the touch
        for _ in range(M['GETAWAY_TIME'] + 2):
            g.tick()
        got = g.line
        check(got == want, f'stamp for {(seen, alarm, spare)}: "{got}", want "{want}"')
        check(g.results['hair_cash'] == cash, f'cash for {(seen, alarm, spare)}: {g.results["hair_cash"]}, want {cash}')
        print(f'   {str(seen):5s} {str(alarm):5s} {spare:6.2f}  {got:27s} {g.results["hair_cash"]}')
    print('   (the seconds are rounded down to one decimal: 1.49 s shows as "1.4 s")')


# ============================================================== 4 static checks

def function_body(src, name):
    m = re.search(r'function\s+' + name + r'\s*\([^)]*\)\s*\{', src)
    if not m:
        return ''
    depth, i = 1, m.end()
    while depth and i < len(src):
        depth += {'{': 1, '}': -1}.get(src[i], 0)
        i += 1
    return src[m.end():i]


def static_checks():
    print('== 4 static checks')
    stealth = read('scripts/scr_stealth/scr_stealth.gml')
    score = read('scripts/scr_score/scr_score.gml')
    audio = read('scripts/scr_audio/scr_audio.gml')
    for name, src in (('stealth_paused', stealth), ('score_timer_running', score),
                      ('audio_music_wanted', audio), ('audio_step', audio)):
        ok = 'getaway_active()' in function_body(src, name)
        check(ok, f'{name} does not read getaway_active')
        print(f'   {name}: reads getaway_active: {ok}')
    step = read('objects/o_player/Step_0.gml')
    i_exit = step.find('if (getaway_active()) exit;')
    i_steal = step.find('loot_pickup_fx(')
    i_coin = step.find('player_coin_step();')
    check(0 <= i_exit < i_coin < i_steal, 'o_player Step: the getaway exit is not before the coin / steal code')
    check('heist_getaway_begin();' in step and 'heist_complete();' not in step,
          'o_player Step: the exit must call heist_getaway_begin, not heist_complete')
    game = read('objects/o_game/Step_0.gml')
    i_get = game.find('if (!juice_frozen()) getaway_step();')
    i_res = game.find('results_step();')
    check(0 <= i_get < i_res, 'o_game Step: getaway_step (not in a hitstop) must come before results_step')
    run = read('scripts/scr_run/scr_run.gml')
    check('getaway_reset();' in function_body(run, 'run_start'), 'run_start does not clear the beat')
    check(function_body(run, 'heist_complete').strip().startswith('global.getaway_t = 0;'),
          'heist_complete does not clear getaway_t first')
    # R and Esc during the beat finish the house (bank its loot) before run_end
    i_r = game.find('keyboard_check_pressed(ord("R"))')
    i_esc = game.find('keyboard_check_pressed(vk_escape)')
    for label, start, end in (('R', i_r, i_esc), ('Esc', i_esc, len(game))):
        block = game[start:end]
        i_fin = block.find('if (getaway_active()) heist_complete();')
        i_end = block.find('run_end(')
        check(start >= 0 and 0 <= i_fin < i_end, f'o_game Step: {label} must finish a getaway beat before run_end')
    check('getaway_active()' not in function_body(run, 'run_boss_won'),
          'run_boss_won must not special-case the getaway beat (R/Esc finish the house first)')
    begin = function_body(run, 'heist_getaway_begin')
    i_guard = begin.find('if (!style25_active())')
    check(0 <= i_guard < begin.find('global.getaway_t = GETAWAY_TIME;'),
          'heist_getaway_begin: flat rooms must finish at once (style25_active guard)')
    print('   R / Esc finish a beat before run_end; run_boss_won has no beat case; flat rooms skip the beat')
    print(f'   o_player Step exits on getaway_active at char {i_exit}, coins at {i_coin}, steal at {i_steal}')


# ============================================================== 5 loot tiers

def room_loot(path):
    s = open(path, encoding='utf-8').read()
    out = []
    pat = (r'\{"\$GMRInstance".*?"objectId":\{"name":"(o_item|o_safe)".*?"properties":\[(.*?)\],'
           r'"resourceType":"GMRInstance"')
    for m in re.finditer(pat, s, re.S):
        props = dict(re.findall(r'"propertyId":\{"name":"(\w+)".*?"value":"(.*?)",\}', m.group(2)))
        if 'item_value' in props:
            out.append((m.group(1), props.get('item_name', '?'), float(props['item_value'])))
    return out


def tier(v):
    if v >= M['LOOT_TIER_BIG']:
        return 2
    if v >= M['LOOT_TIER_MID']:
        return 1
    return 0


def tier_checks():
    print(f'== 5 loot tiers (mid from ${M["LOOT_TIER_MID"]}, big from ${M["LOOT_TIER_BIG"]}; a twist can scale values)')
    print('   house         small  mid  big   big items')
    bigs = set()
    for room in ('h_cottage', 'h_bungalow', 'h_townhouse', 'h_apartment', 'h_mansion', 'test25'):
        items = room_loot(os.path.join(P, 'rooms', room, room + '.yy'))
        counts = [0, 0, 0]
        for _, _, v in items:
            counts[tier(v)] += 1
        big = [f'{n} ${int(v)}' + (' (safe)' if k == 'o_safe' else '') for k, n, v in items if tier(v) == 2]
        bigs.update(n for k, n, v in items if tier(v) == 2)
        check(len(items) > 0, f'{room}: no loot found')
        print(f'   {room:12s} {counts[0]:5d} {counts[1]:4d} {counts[2]:4d}   {", ".join(big)}')
    for name in ('Diamonds', 'Gold coins', 'Cash stash'):
        check(name in bigs, f'{name} is not a big item')


def bar_stamps(values, boss):
    """A port of the loot bar's stamp logic (o_stealth25 Draw GUI, the live-badges block): one
    pickup per value, 30 frames apart. Returns the stamps in the order they were shown, each
    with the frames it was on screen."""
    total = sum(values)
    half_share = M['BOSS_WIN_SHARE'] if boss else 0.5
    lb = {'half': False, 'full': False, 'stamp': '', 't': 0, 'pending': False}
    shown = []
    taken = 0

    def start(text, frames):
        lb['stamp'], lb['t'] = text, frames
        shown.append([text, 0])

    for v in values + [0] * 10:   # then 10 quiet gaps for the stamps to run out
        taken += v
        if not lb['half'] and taken >= half_share * total:
            lb['half'] = True
            if boss:
                start('BIG SCORE - GET OUT', 90)
        if not lb['full'] and taken >= total:
            lb['full'] = True
            if lb['stamp'] == 'BIG SCORE - GET OUT' and lb['t'] > 0:
                lb['pending'] = True
            else:
                start('HOUSE CLEARED', 60)
        for _ in range(30):
            if lb['t'] <= 0 and lb['pending']:
                lb['pending'] = False
                start('HOUSE CLEARED', 60)
            if lb['t'] > 0:
                shown[-1][1] += 1
                lb['t'] -= 1
    return shown


def bar_stamp_checks():
    print('== 5b loot bar stamps in the Mansion (BIG SCORE must not be cut by HOUSE CLEARED)')
    items = room_loot(os.path.join(P, 'rooms', 'h_mansion', 'h_mansion.yy'))
    vals = [v for _, _, v in items]
    dia = [v for _, n, v in items if n == 'Diamonds']
    check(len(dia) == 1, 'h_mansion: no single Diamonds item')
    if len(dia) != 1:
        return
    rest = [v for _, n, v in items if n != 'Diamonds']
    share_rest = sum(rest) / sum(vals)
    print(f'   everything but the Diamonds: {share_rest:.1%} of ${int(sum(vals))}')
    for label, order in (('Diamonds last', rest + dia), ('Diamonds first', dia + rest)):
        shown = bar_stamps(order, True)
        print(f'   {label:15s} ' + ', '.join(f'{t} ({f} f)' for t, f in shown))
        names = [t for t, _ in shown]
        check(names == ['BIG SCORE - GET OUT', 'HOUSE CLEARED'],
              f'Mansion {label}: stamps {names}, expected BIG SCORE then HOUSE CLEARED')
        check(all(f == (90 if t.startswith('BIG') else 60) for t, f in shown),
              f'Mansion {label}: a stamp was cut short: {shown}')
    shown = bar_stamps([100, 300, 600], False)
    check([t for t, _ in shown] == ['HOUSE CLEARED'], f'a normal house: stamps {shown}')
    # the code really queues HOUSE CLEARED behind a live BIG SCORE stamp
    hud = read('objects/o_stealth25/Draw_64.gml')
    hud = hud[hud.index('// --- Live badges'):]
    check(re.search(r'_lb\.stamp == "BIG SCORE - GET OUT" && _lb\.stamp_t > 0\)\s*\{\s*_lb\.pending = true', hud)
          is not None, 'o_stealth25: HOUSE CLEARED does not wait for a live BIG SCORE stamp')
    check('_lb.stamp_t <= 0 && _lb.pending' in hud, 'o_stealth25: a pending HOUSE CLEARED never starts')
    game = read('objects/o_game/Draw_64.gml')
    check(re.search(r'if \(getaway_active\(\)[^\n]*loot_bar[^\n]*\{\s*loot_stamp_draw', game) is not None,
          'o_game Draw GUI: the loot bar stamp is not kept up during the getaway')


# ============================================================== 6 HUD overlap

def overlap(a, b):
    return a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]


def circle_hits_rect(cx, cy, r, b):
    nx = min(max(cx, b[0]), b[2])
    ny = min(max(cy, b[1]), b[3])
    return (nx - cx) ** 2 + (ny - cy) ** 2 < r * r


def grow(b, d):
    return (b[0] - d, b[1] - d, b[2] + d, b[3] + d)


def hud_checks():
    print('== 6 HUD overlap (1920 x 1080, worst-case texts, stamps at 1.6x)')
    gw = 1920
    loot_x2 = 106 + text_box(0, 0, '$99,999', 46, 'l')[2] + 26
    toast_w = text_box(0, 0, 'SPEEDY lost: slower than par 3:20', 20, 'l')[2]
    stamp_px = 28 * 1.6
    rects = [
        ('loot panel', (24, 20, loot_x2, 92)),
        ('loot bar', (22, 102, 286, 118)),
        ('WIN label', text_box(24 + round(260 * 0.5) + 5, 111, 'WIN', 10, 'l')),
        ('loot text', text_box(24, 132, '$19,120 / $19,120', 18, 'l')),
        ('chips', (24, 146, 256, 186)),
        ('SPEEDY countdown', text_box(24 + 3 * 48 + 20, 198, '0:29', 14, 'c')),
        ('chip message', (24, 214, 24 + toast_w + 28, 248)),
        ('stamp HOUSE CLEARED', grow(text_box(24, 290, 'HOUSE CLEARED', stamp_px, 'l'), 2)),
        ('stamp BIG SCORE', grow(text_box(24, 290, 'BIG SCORE - GET OUT', stamp_px, 'l'), 2)),
        ('getaway stamp', grow(text_box(gw / 2, 300, 'ESCAPED  12.0 s TO SPARE', 40 * 1.6, 'c'), 2)),
        ('eye meter panel', (gw / 2 - 266, 24, gw / 2 + 190 + 8 + 118 * 2 + 8, 88)),
    ]
    never_together = {frozenset(('stamp HOUSE CLEARED', 'stamp BIG SCORE')),
                      frozenset(('WIN label', 'loot bar'))}   # the label is drawn inside the bar
    win, bar = rects[2][1], rects[1][1]
    check(bar[0] + 2 <= win[0] and win[2] <= bar[2] - 2 and bar[1] + 2 <= win[1] and win[3] <= bar[3] - 2,
          f'the WIN label is not inside the loot bar: {win}')
    for i in range(len(rects)):
        for j in range(i + 1, len(rects)):
            (na, a), (nb, b) = rects[i], rects[j]
            if frozenset((na, nb)) in never_together:
                continue
            check(not overlap(a, b), f'HUD "{na}" and "{nb}" overlap: {a} / {b}')
    # The OR chip slamming (1.6x) with its gold ring: a circle round (236, 166)
    ring_r = round(20 * 1.6) + 6 + 1
    for n, b in rects:
        if n in ('chips', 'loot bar'):
            continue   # the slam is drawn over its own chip row; the ring passes over the bar's end
        check(not circle_hits_rect(236, 166, ring_r, b), f'the OR slam ring hits "{n}"')
    for n, b in rects:
        check(0 <= b[0] and b[2] <= gw and 0 <= b[1] and b[3] <= 1080, f'"{n}" leaves the screen: {b}')
        print(f'   {n:20s} x {round(b[0]):4d}-{round(b[2]):4d}  y {round(b[1]):4d}-{round(b[3]):4d}')
    print(f'   OR slam ring         circle (236, 166) r {ring_r}')


if __name__ == '__main__':
    beat_checks()
    stamp_checks()
    static_checks()
    tier_checks()
    bar_stamp_checks()
    hud_checks()
    print('OK' if not PROBLEMS else f'PROBLEMS: {len(PROBLEMS)}')
    sys.exit(0 if not PROBLEMS else 1)
