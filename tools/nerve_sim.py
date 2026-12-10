"""Simulates the 0.8 close calls (nerve_step / nerve_close_call in scripts/scr_score) without GameMaker.

    python3 tools/nerve_sim.py          # prints the cases, exit 1 if a check fails

A Python copy of the two close-call rules, frame by frame:
  * SHAKE-OFF: the eye meter (global.detect) reaches NERVE_SHAKE_HI -> armed; armed and back down
    to NERVE_SHAKE_LO -> one close call, disarmed. The alarm disarms it (nerve_step returns early).
    While 'hunted' (you hide and a searcher's search_wardrobe is your wardrobe: a bust is coming)
    it does not pay; the latch stays armed and pays once the hunt ends, if the meter is still low.
  * BRUSH (hidden): a searcher ('look' / 'check' / 'listen') near your wardrobe, unless its
    search_wardrobe is your own wardrobe (it saw you climb in: a bust is coming, not a close call).
    1.0 nerves: a look that becomes a 'listen' (npc_listen_step in scr_stealth) stays one brush and
    pays once when the listener walks away; a gasp sets search_wardrobe to your wardrobe ('check'),
    so it pays nothing (and the breath code never calls nerve_close_call itself).
  * BRUSH: a person within reach (the distance and wall rules are reduced to a yes/no per frame
    here) is remembered (global.house.brush_near) and pays when the two PART, if that person still
    does not see you (and, hidden, is not hunting your own wardrobe); a bust while close (a touch
    grab) pays nothing, since nerve_step returns once busted. Once per NERVE_COOLDOWN frames per
    person; a house pays at most NERVE_MAX, and past the cap there is no feedback either.
  * SLIP (0.9, nerve_slip): breaking line of sight in the HEY! slip window is a close call through
    the same count and cap (its popup shows even past the cap). It disarms the shake-off latch and
    holds it (global.house.nerve_slip_hold) until the meter is back at NERVE_SHAKE_LO or climbs past
    SLIP_RESUME, so the drain from SLIP_RESUME never pays the same escape twice.
The macros are read from scr_score.gml, so the sim follows them.

It also checks statically that nerve_step never writes to a person: inside its with (o_npc25)
block only local variables (declared with var in nerve_step) may be assigned, and no
variable_instance_set / self. / id. / other. writes appear.

The eye-meter traces are linear ramps between the given points, at the drain speed of
STEALTH_DRAIN on the way down (scr_stealth) and a typical see rate on the way up.
"""
import os, re, sys

P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PROBLEMS = []


def check(ok, text):
    print(('   ok      ' if ok else '   PROBLEM ') + text)
    if not ok:
        PROBLEMS.append(text)


def macros(path):
    out = {}
    for line in open(os.path.join(P, path), encoding='utf-8'):
        m = re.match(r'\s*#macro\s+(\w+)\s+(-?[\d.]+)\b', line)
        if m:
            v = float(m.group(2))
            out[m.group(1)] = int(v) if v == int(v) else v
    return out


M = macros('scripts/scr_score/scr_score.gml')
M.update({k: v for k, v in macros('scripts/scr_stealth/scr_stealth.gml').items() if k.startswith('STEALTH_')})
DRAIN = M.get('STEALTH_DRAIN', 0.004)
RISE = 0.02          # eye meter per frame while someone sees you (a typical close-ish look)


class House:
    """global.house's close-call fields and nerve_step's rules."""

    def __init__(self):
        self.nerve, self.armed, self.brush, self.calls, self.frame = 0, False, {}, 0, 0
        self.near = {}                        # global.house.brush_near
        self.busted = False
        self.hold = False                     # global.house.nerve_slip_hold (set by nerve_slip)

    def slip(self):
        """nerve_slip (0.9, the HEY! slip window): a close call through the same count and cap,
        and the shake-off latch disarmed and held while the meter drains from SLIP_RESUME."""
        self.armed = False
        self.hold = True
        if self.nerve < M['NERVE_MAX']:
            self.nerve += 1
        self.calls += 1                       # the SLIPPED! popup shows even past the cap

    def close_call(self):
        if self.nerve >= M['NERVE_MAX']:
            return                            # capped: no pay and no feedback
        self.nerve += 1
        self.calls += 1                       # feedback (popup, exhale ...)

    def step(self, detect, alarm=False, near=(), hunted=False, seen=(), own=(), busted=False):
        """One End Step: detect = global.detect after the meter moved, near = ids close (and
        unseeing) now, seen = ids that see the burglar now, own = searchers hunting the burglar's
        own wardrobe now, busted = global.busted (a touch grab) from this frame on."""
        self.frame += 1
        if alarm:
            self.armed = False
            return
        if busted or self.busted:
            self.busted = True
            return
        for who in set(near) | set(self.near):
            if who in near:
                self.near[who] = True
            elif self.near.get(who):
                self.near[who] = False
                if who in seen or who in own:
                    continue                  # parted, but seen / a bust coming: no close call
                last = self.brush.get(who, -100000)
                if self.frame - last >= M['NERVE_COOLDOWN']:
                    self.brush[who] = self.frame
                    self.close_call()
        hold = self.hold
        if hold and (detect <= M['NERVE_SHAKE_LO'] or detect > M['SLIP_RESUME']):
            self.hold = hold = False
        if detect >= M['NERVE_SHAKE_HI'] and not hold:
            self.armed = True
        if self.armed and detect <= M['NERVE_SHAKE_LO'] and not hunted:
            self.armed = False
            self.close_call()


def trace(points, alarm_from=None):
    """The eye meter frame by frame through the given values; alarm from that frame on."""
    out = []
    v = points[0]
    for target in points[1:]:
        while abs(v - target) > 1e-9:
            if target > v:
                v = min(target, v + RISE)
            else:
                v = max(target, v - DRAIN)
            out.append(round(v, 6))
    out += [v] * 30
    return [(d, alarm_from is not None and i >= alarm_from) for i, d in enumerate(out)]


def run_meter(points, alarm_at=None):
    h = House()
    t = trace(points)
    alarm_from = None
    if alarm_at is not None:
        alarm_from = int(len(t) * alarm_at)
    for i, (d, _) in enumerate(t):
        h.step(d, alarm=(alarm_from is not None and i >= alarm_from))
    return h


def run_hunted(points, hunt_extra=None):
    """An eye-meter trace while hidden and hunted from the start. hunt_extra None: the hunt lasts
    the whole trace (it ends in a bust, which nerve_step never sees). Else the searcher gives up
    hunt_extra frames after the meter has finished draining, and the meter stays where it is."""
    h = House()
    t = trace(points)
    if hunt_extra is not None:
        t += [t[-1]] * (hunt_extra + 30)
    n_drain = len(t) - 30 - (0 if hunt_extra is None else hunt_extra + 30)
    for i, (d, _) in enumerate(t):
        hunted = hunt_extra is None or i < n_drain + hunt_extra
        h.step(d, hunted=hunted)
    return h


def run_brush(passes):
    """passes: list of (frame, who) brushes; every other frame nobody is near."""
    h = House()
    by_frame = {}
    for f, who in passes:
        by_frame.setdefault(f, []).append(who)
    for f in range(1, max(by_frame) + 60):
        h.step(0.0, near=by_frame.get(f, ()))
    return h


def run_frames(frames):
    """frames: list of dicts of step() keyword arguments (near / seen / own / busted), one per frame."""
    h = House()
    for kw in frames:
        h.step(0.0, **kw)
    return h


def hidden_close(search, search_wardrobe, hide_prop, d):
    """nerve_step's hidden BRUSH rule: a searcher near your wardrobe, unless it is the wardrobe
    they saw you climb into (that search ends in a bust, never a close call)."""
    return search in ('look', 'check', 'listen') and search_wardrobe != hide_prop and d < M['NERVE_HIDE_DIST']


def run_hidden(frames, hide_prop='W1'):
    """frames: list of (search, search_wardrobe, distance) per frame for one searcher 'S'."""
    return run_hidden_many([[('S',) + f for f in frames]], hide_prop)


def run_hidden_many(tracks, hide_prop='W1', tail=30):
    """tracks: one list per searcher of (who, search, search_wardrobe, distance) per frame
    (shorter tracks are padded with 'not searching, far away')."""
    h = House()
    n = max(len(t) for t in tracks) + tail
    for f in range(n):
        near, own = [], []
        for t in tracks:
            who = t[0][0]
            _, search, wardrobe, d = t[f] if f < len(t) else (who, '', 'noone', 999)
            if hidden_close(search, wardrobe, hide_prop, d):
                near.append(who)
            if wardrobe == hide_prop:
                own.append(who)
        h.step(0.0, near=tuple(near), own=tuple(own))
    return h


def static_check():
    """nerve_step's with (o_npc25) block may only assign nerve_step's own local variables."""
    g = open(os.path.join(P, 'scripts/scr_score/scr_score.gml'), encoding='utf-8').read()
    start = g.index('function nerve_step(')
    end = g.index('\nfunction ', start + 10)
    body = g[start:end]
    body_nc = re.sub(r'//[^\n]*', '', body)
    locals_ = set(re.findall(r'\bvar\s+(\w+)', body_nc))
    blocks = []
    for m in re.finditer(r'with\s*\(\s*o_npc25\s*\)\s*\{', body_nc):
        depth, k = 1, m.end()
        while depth and k < len(body_nc):
            depth += {'{': 1, '}': -1}.get(body_nc[k], 0)
            k += 1
        blocks.append(body_nc[m.end():k - 1])
    check(len(blocks) >= 1, 'nerve_step has a with (o_npc25) block to check')
    bad = []
    for b in blocks:
        for m in re.finditer(r'([A-Za-z_][\w.\[\]@" ]*?)\s*(\+\+|--|[+\-*/]?=)(?!=)', b):
            lhs, op = m.group(1).strip(), m.group(2)
            start_ch = b[max(0, m.start(2) - 1)]
            if op == '=' and start_ch in '!<>=':
                continue
            lhs = re.sub(r'^var\s+', '', lhs)
            if lhs not in locals_:
                bad.append(lhs + ' ' + op)
        for word in ('variable_instance_set', 'self.', 'id.', 'other.'):
            if word in b:
                bad.append(word)
    check(not bad, 'nerve_step writes nothing on o_npc25 (assignments inside with: locals only)'
          + ('' if not bad else ': ' + ', '.join(bad)))
    check(re.search(r'search_wardrobe\s*!=\s*_hide_prop', body_nc) is not None,
          'nerve_step skips a searcher whose search_wardrobe is the burglar\'s wardrobe')
    check(re.search(r'search\s*==\s*"listen"', body_nc) is not None,
          'nerve_step counts a listener ("listen") as a hidden brush')
    stealth = open(os.path.join(P, 'scripts/scr_stealth/scr_stealth.gml'), encoding='utf-8').read()
    k = stealth.find('// ============================================================== nerves:')
    check(k >= 0 and 'nerve_close_call' not in re.sub(r'//[^\n]*', '', stealth[k:]),
          'the nerves code (breath, listening) never calls nerve_close_call itself')
    check(re.search(r'NERVE_SHAKE_LO\s*&&\s*!_hunted', body_nc) is not None,
          'nerve_step holds the shake-off payout while a searcher hunts the burglar\'s wardrobe')


def main():
    print('macros: ' + ', '.join(f'{k} {v}' for k, v in M.items() if k.startswith('NERVE_'))
          + f'; STEALTH_DRAIN {DRAIN}')
    print('== shake-off (eye meter traces)')
    cases = [
        ('0 -> 0.75 -> 0.05', [0, 0.75, 0.05], None, 1),
        ('0 -> 0.65 -> 0', [0, 0.65, 0], None, 0),
        ('0.8 -> 0.5 -> 0.8 -> 0.05', [0.8, 0.5, 0.8, 0.05], None, 1),
        ('0 -> 0.75 -> 0.05, alarm half way', [0, 0.75, 0.05], 0.5, 0),
        ('0 -> 0.9 -> 0.05 -> 0.9 -> 0.05', [0, 0.9, 0.05, 0.9, 0.05], None, 2),
        ('0 -> 0.7 -> 0.1 (exactly the limits)', [0, 0.7, 0.1], None, 1),
        ('0 -> 0.75 -> 0.15 (never low enough)', [0, 0.75, 0.15], None, 0),
    ]
    for name, pts, alarm, want in cases:
        h = run_meter(pts, alarm)
        check(h.nerve == want, f'{name}: {h.nerve} close call(s), want {want}')
    print('== shake-off while a searcher hunts your wardrobe')
    h = run_hunted([0, 0.75, 0.05])
    check(h.nerve == 0, f'0 -> 0.75 -> 0.05 while hunted the whole time: {h.nerve}, want 0')
    check(h.armed, '... and the latch stays armed while hunted')
    h = run_hunted([0, 0.75, 0.05], hunt_extra=60)
    check(h.nerve == 1, f'the same, the hunt ends 60 frames after the drain: {h.nerve}, want 1')
    print('== the HEY! slip (nerve_slip)')
    h = House()
    for d, _ in trace([0, 0.95]):
        h.step(d)
    h.slip()                                   # the window closes with a slip: meter at SLIP_RESUME
    for d, _ in trace([M['SLIP_RESUME'], 0.05]):
        h.step(d)
    check(h.nerve == 1, f'meter 0 -> 0.95, slip, drain {M["SLIP_RESUME"]} -> 0.05: {h.nerve} close call(s), want 1')
    h = House()
    h.nerve = M['NERVE_MAX']
    h.slip()
    check(h.nerve == M['NERVE_MAX'] and h.calls == 1,
          f'a slip past the cap: still {h.nerve} paid, but the SLIPPED! popup shows ({h.calls})')
    print('== brushes')
    fps = 60
    h = run_brush([(10, 'A'), (10 + 80, 'A'), (10 + 200, 'A')])       # 3 passes inside 4 s
    check(h.nerve == 1, f'the same person passing 3 times inside 4 s: {h.nerve}, want 1')
    h = run_brush([(10, 'A'), (10 + M['NERVE_COOLDOWN'], 'A')])
    check(h.nerve == 2, f'the same person again after exactly NERVE_COOLDOWN: {h.nerve}, want 2')
    h = run_brush([(10 + 30 * k, 'P%d' % k) for k in range(6)])
    check(h.nerve == M['NERVE_MAX'], f'6 different people: {h.nerve}, want the cap {M["NERVE_MAX"]}')
    check(h.calls == M['NERVE_MAX'], f'... and only the {M["NERVE_MAX"]} paid ones give feedback: {h.calls}')
    h = run_brush([(10, 'A'), (10, 'B')])
    check(h.nerve == 2, f'two people in the same frame: {h.nerve}, want 2')
    print('== brushes pay when the two part')
    h = run_frames([{'near': ('A',)}] * (20 * fps))
    check(h.nerve == 0, f'standing next to an unseeing person for 20 s: {h.nerve}, want 0')
    h = run_frames([{'near': ('A',)}] * (20 * fps) + [{}])
    check(h.nerve == 1, f'... then stepping away unseen: {h.nerve}, want 1')
    h = run_frames([{'near': ('A',)}] * 12 + [{'busted': True}] + [{}] * 60)
    check(h.nerve == 0 and h.calls == 0, f'closing in then a touch grab (busted): {h.nerve} paid, '
          f'{h.calls} feedback, want 0 and 0')
    h = run_frames([{'near': ('A',)}] * 30 + [{'seen': ('A',)}] * 10 + [{}] * 30)
    check(h.nerve == 0, f'close, then they turn and see you, then you part: {h.nerve}, want 0')
    h = run_frames([{'near': ('S',)}] * 30 + [{'own': ('S',)}] * 10 + [{}] * 30)
    check(h.nerve == 0, f'hidden: a near searcher turns to hunt your own wardrobe: {h.nerve}, want 0')
    print('== hidden in a wardrobe (W1)')
    look = [('look', 'noone', 40)] * 60 + [('check', 'noone', 40)] * 60
    h = run_hidden(look)
    check(h.nerve == 1, f'a searcher checking another spot 40 px away: {h.nerve}, want 1')
    own = [('look', 'W1', 30)] * 60 + [('check', 'W1', 30)] * 60
    h = run_hidden(own)
    check(h.nerve == 0, f'a searcher who saw you climb into W1 (bust coming): {h.nerve}, want 0')
    other = [('look', 'W2', 40)] * 60
    h = run_hidden(other)
    check(h.nerve == 1, f'a searcher opening another wardrobe W2 nearby: {h.nerve}, want 1')
    far = [('look', 'noone', M['NERVE_HIDE_DIST'] + 4)] * 60
    h = run_hidden(far)
    check(h.nerve == 0, f'a searcher just outside NERVE_HIDE_DIST: {h.nerve}, want 0')
    print('== hidden: someone listens for your breath (1.0 nerves)')
    listen = [('look', 'noone', 40)] * 180 + [('listen', 'noone', 40)] * 96 + [('back', 'noone', 40)] * 20 \
        + [('back', 'noone', 80)] * 60
    h = run_hidden(listen)
    check(h.nerve == 1, f'look -> listen -> back (you held your breath): {h.nerve} close call(s), want exactly 1')
    gasp = [('look', 'noone', 40)] * 180 + [('listen', 'noone', 40)] * 50 + [('check', 'W1', 40)] * 30
    h = run_hidden(gasp)
    check(h.nerve == 0, f'look -> listen -> gasp -> check of your wardrobe: {h.nerve}, want 0')
    breathe = [('look', 'noone', 40)] * 180 + [('listen', 'noone', 40)] * 84 + [('check', 'W1', 40)] * 30
    h = run_hidden(breathe)
    check(h.nerve == 0, f'look -> listen -> you breathe, they open it: {h.nerve}, want 0')
    # Two searchers, each coming twice (look -> listen -> back, then again), the second visit
    # well inside NERVE_COOLDOWN: each pays at most once.
    visit = [('look', 'noone', 40)] * 60 + [('listen', 'noone', 40)] * 96 + [('back', 'noone', 90)] * 10
    gap = [('', 'noone', 999)] * 20
    a = [('A',) + v for v in visit + gap + visit]
    b = [('B',) + v for v in gap + visit + gap + visit]
    h = run_hidden_many([a, b])
    check(len(a) < M['NERVE_COOLDOWN'] + len(visit), 'the two visits of A fall inside one NERVE_COOLDOWN')
    check(h.nerve == 2, f'two searchers, each listening twice inside NERVE_COOLDOWN: {h.nerve}, want 2 (one each)')
    pause = [('', 'noone', 999)] * M['NERVE_COOLDOWN']
    h = run_hidden_many([[('A',) + v for v in visit + pause + visit]])
    check(h.nerve == 2, f'one searcher listening twice, NERVE_COOLDOWN apart: {h.nerve}, want 2')
    print(f'   pay: {M["NERVE_MAX"]} x ${M["NERVE_CASH"]} = ${M["NERVE_MAX"] * M["NERVE_CASH"]} at most per house; '
          f'a person can brush again after {M["NERVE_COOLDOWN"] / fps:.1f} s')
    print('== static check')
    static_check()
    print('OK' if not PROBLEMS else f'PROBLEMS: {len(PROBLEMS)}')
    sys.exit(0 if not PROBLEMS else 1)


if __name__ == '__main__':
    main()
