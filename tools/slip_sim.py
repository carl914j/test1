"""Simulates the HEY! slip window (slip_step and friends in scripts/scr_score) without GameMaker.

    python3 tools/slip_sim.py           # prints the cases, exit 1 if a check fails

A Python copy of o_stealth25's End Step from the eye meter on, frame by frame:
  1. the eye meter moves (fills by the quickest watcher's see rate, drains by STEALTH_DRAIN);
  2. slip_step: a full meter opens the slip window (once per house, a PERSON filled it, no
     camera on you, no alarm) or busts; an open window keeps the meter at 1, counts frames out
     of every sight line (SLIP_CLEAR in a row = SLIPPED!: meter to SLIP_RESUME, a sight search
     by the frozen watcher, nerve_slip) and busts when it runs out;
  3. nerve_step's SHAKE-OFF latch (NERVE_SHAKE_HI / NERVE_SHAKE_LO) with the slip hold
     (global.house.nerve_slip_hold): a slip disarms the latch, and the meter left at SLIP_RESUME
     must not arm it again, or the drain would pay the same escape twice.
Each case is a scripted per-frame sight table: who sees the burglar on that frame ('P' a person,
'C' a camera, 'H' hidden in a wardrobe the frozen watcher saw them climb into, 'B' hidden in a
wardrobe a second, not frozen person saw them climb into - both still count as in sight
(slip_hide_was_seen checks every person's search_wardrobe) - 'h' hidden, nobody saw it, and ''
nobody).
The macros (SLIP_*, NERVE_*, HEART_*, STEALTH_DRAIN) are read from the GML, so the sim follows them.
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
M.update({k: v for k, v in macros('scripts/scr_audio/scr_audio.gml').items() if k.startswith('HEART_')})
M.update({k: v for k, v in macros('scripts/scr_stealth/scr_stealth.gml').items() if k.startswith('STEALTH_')})
M.update({k: v for k, v in macros('scripts/scr_run/scr_run.gml').items() if k.startswith('PERK_SNEAK')})
for need in ('SLIP_WINDOW', 'SLIP_WINDOW_GENTLE', 'SLIP_CLEAR', 'SLIP_RESUME', 'NERVE_SHAKE_HI',
             'NERVE_SHAKE_LO', 'NERVE_MAX', 'HEART_FAST', 'HEART_GAIN_MAX', 'STEALTH_DRAIN'):
    if need not in M:
        print('PROBLEM: macro %s not found in the GML' % need)
        sys.exit(1)
DRAIN = M['STEALTH_DRAIN']
RISE = 0.02          # eye meter per frame while a person sees you (a close-ish look)
FPS = 60
WALK = 3             # o_player move_speed in 2.5D rooms (style25 player setup), px per frame
SNEAK_SHARE = 0.5    # perk_sneak_speed without Soft Soles (PERK_SNEAK_SPEED with it)


class House:
    """global.house + the slip globals, and the rules of slip_step / nerve_slip / nerve_step."""

    def __init__(self, gentle=False, hold_rule=True):
        self.hide_rule = 'any'
        self.detect = 0.0
        self.slip_used = False
        self.slip_t = 0
        self.slip_clear = 0
        self.slip_who = None
        self.gentle = gentle
        self.hold_rule = hold_rule       # False: the shake-off latch without the slip hold (to show why it is there)
        self.busted_at = None            # frame of the bust (frame 0 = the frame the meter filled)
        self.slipped_at = None
        self.window = None               # the window length that opened
        self.searches = []               # (who, kind) sight searches started by a slip
        self.nerve = 0                   # close calls counted (house_rate pays them)
        self.armed = False
        self.hold = False
        self.heart = []                  # (interval, gain) forced by audio_heartbeat in the window
        self.frame = None                # frames since the meter filled (None: not yet)
        self.picking = False             # an o_lockpick panel is up (slip_start closes it)

    # ---- nerve_slip / nerve_close_call / nerve_step (shake-off only)
    def nerve_slip(self):
        self.armed = False
        self.hold = True
        if self.nerve < M['NERVE_MAX']:
            self.nerve += 1

    def nerve_step(self, alarm):
        if alarm:
            self.armed = False
            return
        if self.busted_at is not None:
            return
        hold = self.hold and self.hold_rule
        if hold and (self.detect <= M['NERVE_SHAKE_LO'] or self.detect > M['SLIP_RESUME']):
            self.hold = False
            hold = False
        if self.detect >= M['NERVE_SHAKE_HI'] and not hold:
            self.armed = True
        if self.armed and self.detect <= M['NERVE_SHAKE_LO']:
            self.armed = False
            if self.nerve < M['NERVE_MAX']:
                self.nerve += 1

    # ---- slip_step
    def slip_step(self, person, camera, alarm, hid_watched=False, hid_other=False):
        if self.slip_t > 0:
            self.detect = 1
            # slip_hide_was_seen: ANY person who saw the climb-in (hide_rule 'watcher' is the old,
            # wrong rule that only asked the frozen watcher)
            hid_seen = hid_watched or (hid_other and self.hide_rule == 'any')
            if person or camera or hid_seen:
                self.slip_clear = 0
            else:
                self.slip_clear += 1
            if self.slip_clear >= M['SLIP_CLEAR']:
                self.detect = M['SLIP_RESUME']
                self.slip_t = 0
                self.slip_clear = 0
                self.searches.append((self.slip_who, 'sight'))
                self.slip_who = None
                self.slipped_at = self.frame
                self.nerve_slip()
                return
            self.slip_t -= 1
            if self.slip_t <= 0:
                self.slip_t = 0
                self.busted_at = self.frame
            return
        if self.detect < 1:
            return
        # bust_watch.who: the quickest watcher; cameras and people here see at the same rate, and a
        # camera that sees you blocks the slip anyway
        can = (not self.slip_used) and not alarm and person and not camera
        if can:
            self.slip_used = True
            self.slip_t = M['SLIP_WINDOW_GENTLE'] if self.gentle else M['SLIP_WINDOW']
            self.window = self.slip_t
            self.slip_clear = 0
            self.slip_who = 'watcher'
            self.detect = 1
            self.picking = False         # with (o_lockpick) instance_destroy(): free to move at once
        else:
            self.busted_at = self.frame

    def heartbeat(self):
        """audio_heartbeat's forced beat while the window is open: (interval, gain)."""
        if self.slip_t > 0:
            k = 1
        else:
            k = max(0.0, min(1.0, (self.detect - M['HEART_START']) / 0.4))
        return (round(M['HEART_SLOW'] + (M['HEART_FAST'] - M['HEART_SLOW']) * k),
                M['HEART_GAIN_MIN'] + (M['HEART_GAIN_MAX'] - M['HEART_GAIN_MIN']) * k)

    def step(self, person=False, camera=False, alarm=False, hid_watched=False, hid_other=False):
        if self.busted_at is not None:
            return
        if self.frame is not None:
            self.frame += 1
        gain = RISE if (person or camera) else 0
        if gain > 0:
            self.detect = min(1, self.detect + gain)
        else:
            self.detect = max(0, self.detect - DRAIN)
        if self.detect >= 1 and self.frame is None:
            self.frame = 0       # frame 0: the frame the meter filled
        self.slip_step(person, camera, alarm, hid_watched, hid_other)
        if self.slip_t > 0:
            self.heart.append(self.heartbeat())
        self.nerve_step(alarm)


def fill(h, person=True, camera=False, alarm=False):
    """Seen until the meter fills (frame 0)."""
    n = 0
    while h.frame is None and h.busted_at is None and n < 1000:
        h.step(person=person, camera=camera, alarm=alarm)
        n += 1


def run(table, **kw):
    """table: per frame after the fill, 'P' (a person sees you), 'C' (a camera), 'PC' or '' (nobody)."""
    gentle = kw.pop('gentle', False)
    hold_rule = kw.pop('hold_rule', True)
    hide_rule = kw.pop('hide_rule', 'any')
    picking = kw.pop('picking', False)
    h = House(gentle=gentle, hold_rule=hold_rule)
    h.hide_rule = hide_rule
    h.picking = picking
    fill(h, **kw)
    for cell in table:
        h.step(person='P' in cell, camera='C' in cell, alarm=kw.get('alarm', False), hid_watched='H' in cell, hid_other='B' in cell)
    return h


def seen(n):
    return ['P'] * n


def unseen(n):
    return [''] * n


def drain_frames():
    return int((M['SLIP_RESUME'] - M['NERVE_SHAKE_LO']) / DRAIN) + 30


def main():
    W = M['SLIP_WINDOW']
    print('macros: ' + ', '.join('%s %s' % (k, v) for k, v in M.items() if k.startswith('SLIP_'))
          + '; NERVE_SHAKE_HI %s, NERVE_SHAKE_LO %s; STEALTH_DRAIN %s' % (
              M['NERVE_SHAKE_HI'], M['NERVE_SHAKE_LO'], DRAIN))

    print('== a person fills the meter')
    h = run(seen(19) + unseen(6) + unseen(10))
    check(h.slipped_at == 25 and h.busted_at is None,
          'out of sight for 6 frames from frame 20: slipped on frame %s, busted %s' % (h.slipped_at, h.busted_at))
    # the detect right after the slip (frames after it drain by STEALTH_DRAIN)
    h2 = run(seen(19) + unseen(6))
    check(abs(h2.detect - M['SLIP_RESUME']) < 1e-9, '... the eye meter is %.3f right after (want %s)'
          % (h2.detect, M['SLIP_RESUME']))
    check(h.searches == [('watcher', 'sight')], '... the watcher starts a sight search: %s' % h.searches)
    check(h.nerve == 1, '... and it is one close call: %d' % h.nerve)
    check(all(b == (M['HEART_FAST'], M['HEART_GAIN_MAX']) for b in h2.heart) and h2.heart,
          '... the heart races in the window: every beat %s frames apart at gain %s' % (
              M['HEART_FAST'], M['HEART_GAIN_MAX']))

    h = run(seen(W + 10))
    check(h.busted_at == W, 'seen for the whole window: busted on frame %s (want %d)' % (h.busted_at, W))
    h = run(seen(10) + unseen(M['SLIP_CLEAR'] - 1) + seen(W))
    check(h.busted_at == W and h.slipped_at is None,
          'out of sight only %d frames: busted on frame %s' % (M['SLIP_CLEAR'] - 1, h.busted_at))
    last = W - M['SLIP_CLEAR'] + 1
    h = run(seen(last - 1) + unseen(M['SLIP_CLEAR']))
    check(h.slipped_at == W and h.busted_at is None,
          'the latest escape: out of sight from frame %d slips on frame %s' % (last, h.slipped_at))
    h = run(seen(last) + unseen(M['SLIP_CLEAR']))
    check(h.busted_at == W, '... one frame later (from frame %d) is BUSTED on frame %s' % (last + 1, h.busted_at))

    h = run(seen(10) + unseen(M['SLIP_CLEAR']), picking=True)
    check(not h.picking and h.slipped_at == 10 + M['SLIP_CLEAR'],
          'picking a lock when the window opens: the panel closes at once, so you can walk off (slipped on frame %s)'
          % h.slipped_at)
    h = run(seen(10) + [''] * 3 + ['h'] * 10)
    check(h.slipped_at == 16, 'climbing into a wardrobe nobody saw counts as out of sight: slipped on frame %s'
          % h.slipped_at)

    print('== no slip')
    h = run(seen(10) + ['H'] * W)
    check(h.busted_at == W and h.slipped_at is None and h.nerve == 0,
          'climbing into a wardrobe while the frozen watcher looks: no slip, busted on frame %s (want %d), '
          '%d close calls' % (h.busted_at, W, h.nerve))
    h = run(seen(10) + ['B'] * W)
    check(h.busted_at == W and h.slipped_at is None and h.nerve == 0,
          'climbing into a wardrobe while a second (not frozen) person looks: no slip, busted on frame %s '
          '(want %d), %d close calls' % (h.busted_at, W, h.nerve))
    h = run(seen(10) + ['B'] * W, hide_rule='watcher')
    check(h.slipped_at is not None,
          '... (asking only the frozen watcher would have shown SLIPPED! on frame %s, then a hiding bust)'
          % h.slipped_at)
    h = run(seen(10), person=False, camera=True)
    check(h.busted_at == 0, 'a camera fills the meter: busted on frame %s (want 0, no window)' % h.busted_at)
    h = run(seen(10), person=True, camera=True)
    check(h.busted_at == 0, 'a person fills it with a camera on you too: busted on frame %s' % h.busted_at)
    h = run(seen(10), alarm=True)
    check(h.busted_at == 0, 'the alarm rings: busted on frame %s' % h.busted_at)
    h = run(seen(19) + unseen(6) + unseen(5))
    h.frame = None
    fill(h)
    check(h.busted_at == 0 and h.slip_used, 'a second full meter in the same house: busted on frame %s'
          % h.busted_at)
    h = run(['C'] * 10 + unseen(5) + ['C'] * W)
    check(h.busted_at == W, 'a camera turns onto you inside the window: it counts as sight (busted on '
          'frame %s)' % h.busted_at)

    print('== gentle first nights')
    G = M['SLIP_WINDOW_GENTLE']
    h = run(seen(G + 10), gentle=True)
    check(h.window == G and h.busted_at == G, 'gentle run: a %s-frame window, busted on frame %s' % (h.window, h.busted_at))

    print('== the close call is paid once')
    h = run(seen(19) + unseen(6) + unseen(drain_frames()))
    check(h.detect <= M['NERVE_SHAKE_LO'] and h.nerve == 1,
          'slip, then the meter drains to %.2f (past NERVE_SHAKE_LO): %d close call(s), want 1' % (h.detect, h.nerve))
    h = run(seen(19) + unseen(6) + unseen(drain_frames()), hold_rule=False)
    check(h.nerve == 2, 'without the slip hold the same drain would pay a second one: %d' % h.nerve)
    h = run(seen(19) + unseen(6) + seen(3) + unseen(drain_frames()))
    check(h.nerve == 2 and h.busted_at is None,
          'slip, a second look (meter climbs past %s but stays below 1) then a drain: %d close calls, want 2'
          % (M['SLIP_RESUME'], h.nerve))
    print('      (that second look re-arms the latch, so its drain is a new shake-off: the slip itself '
          'pays once)')

    print('== how far you get in the window')
    for name, frames in (('normal', W), ('gentle', G)):
        clear = frames - M['SLIP_CLEAR'] + 1     # frames to get out of sight; the last SLIP_CLEAR are spent unseen
        print('   %s window %d frames (%.2f s): walking %.0f px (%.0f px before you must be out of sight), '
              'sneaking %.0f px (%.0f px with Soft Soles)' % (
                  name, frames, frames / FPS, WALK * frames, WALK * clear,
                  WALK * SNEAK_SHARE * frames, WALK * M.get('PERK_SNEAK_SPEED', 0.6) * frames))
    check(abs(WALK * W - 108) < 1, 'walking covers ~108 px in the normal window: %d px' % (WALK * W))

    print('OK' if not PROBLEMS else 'PROBLEMS: %d' % len(PROBLEMS))
    sys.exit(0 if not PROBLEMS else 1)


if __name__ == '__main__':
    main()
