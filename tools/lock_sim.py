"""Simulates the lockpick (objects/o_lockpick Step) without GameMaker: the 0.9 "tumblers".

    python3 tools/lock_sim.py           # prints the tables, exit 1 if a check fails

A Python copy of o_lockpick's Step, frame by frame: the needle sweeps the bar at spd per frame
(bouncing at the ends); a press inside the green zone sets a pin, PERFECT when it is in the middle
LOCK_PERFECT_SHARE of the zone (spd *= LOCK_SPEEDUP_PERFECT), else good (spd *= LOCK_SPEEDUP).
For the base zone (0.18) and the widest one (LOCK_ZONE_MAX + Wide Pick) it prints, for each pin
of 1- to 4-pin locks, how many frames the needle spends in the PERFECT band and in the whole
zone, on the all-perfect and on the all-good speed curve.
Checks (exit 1 otherwise):
  * the PERFECT band is at least 2 frames wide at every pin of a 4-pin lock on the all-perfect curve;
  * the all-good curve is today's: spd = 0.012 x 1.2^n after n pins;
  * the scripted presses come out as the kind they aim for (perfect / good) in the port.
The macros (LOCK_*, PERK_ZONE_EXTRA) and the starting speed are read from the GML.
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


M = macros('scripts/scr_hideout/scr_hideout.gml')
M.update({k: v for k, v in macros('scripts/scr_run/scr_run.gml').items() if k == 'PERK_ZONE_EXTRA'})
for need in ('LOCK_ZONE_MAX', 'LOCK_PERFECT_SHARE', 'LOCK_SPEEDUP', 'LOCK_SPEEDUP_PERFECT', 'PERK_ZONE_EXTRA'):
    if need not in M:
        print('PROBLEM: macro %s not found in the GML' % need)
        sys.exit(1)
create = open(os.path.join(P, 'objects/o_lockpick/Create_0.gml'), encoding='utf-8').read()
m = re.search(r'^spd\s*=\s*([\d.]+)\s*;', create, re.M)
SPD0 = float(m.group(1)) if m else None
if SPD0 is None:
    print('PROBLEM: no "spd = ..." in o_lockpick Create')
    sys.exit(1)
TODAY_SPD0, TODAY_UP = 0.012, 1.2      # the 0.8 lockpick: spd 0.012 x 1.2 per pin


class Lockpick:
    """o_lockpick's fields and its Step (the needle and a press of E)."""

    def __init__(self, zone_w, pins):
        self.zone_w, self.pins = zone_w, pins
        self.pin, self.needle, self.dir, self.spd = 0, 0.0, 1, SPD0
        self.zone_x = 0.05
        self.kinds, self.spds = [], [SPD0]
        self.perfect_count = 0
        self.open = False

    def move(self):
        self.needle += self.spd * self.dir
        if self.needle > 1:
            self.needle, self.dir = 1, -1
        if self.needle < 0:
            self.needle, self.dir = 0, 1

    def press(self):
        if self.zone_x <= self.needle <= self.zone_x + self.zone_w:
            mid = self.zone_x + self.zone_w * 0.5
            perfect = abs(self.needle - mid) <= self.zone_w * M['LOCK_PERFECT_SHARE'] * 0.5
            self.kinds.append('perfect' if perfect else 'good')
            self.pin += 1
            if perfect:
                self.spd *= M['LOCK_SPEEDUP_PERFECT']
                self.perfect_count += 1
            else:
                self.spd *= M['LOCK_SPEEDUP']
            self.spds.append(self.spd)
            # the next zone: random in GML; here a fixed spot in the middle of the bar
            self.zone_x = 0.5 - self.zone_w / 2
            if self.pin >= self.pins:
                self.open = True
            return True
        return False


def play(zone_w, pins, aim):
    """Press when the needle (moving right) first reaches the aim spot of the zone: 'perfect' =
    the zone's middle, 'good' = just inside the zone's right edge, outside the PERFECT band."""
    lp = Lockpick(zone_w, pins)
    for _ in range(100000):
        if lp.open:
            break
        lp.move()
        z1, z2 = lp.zone_x, lp.zone_x + lp.zone_w
        mid = (z1 + z2) / 2
        if aim == 'perfect':
            hit = lp.dir == 1 and lp.needle >= mid - lp.spd / 2
        else:
            hit = lp.dir == 1 and lp.needle >= z2 - lp.spd and lp.needle <= z2
        if hit:
            lp.press()
            lp.needle, lp.dir = 0.0, 1      # start the next pin's sweep from the left
    return lp


def main():
    base = 0.18
    widest = M['LOCK_ZONE_MAX'] + M['PERK_ZONE_EXTRA']
    share = M['LOCK_PERFECT_SHARE']
    print('macros: ' + ', '.join('%s %s' % (k, v) for k, v in M.items() if k.startswith('LOCK_'))
          + '; PERK_ZONE_EXTRA %s; start spd %s' % (M['PERK_ZONE_EXTRA'], SPD0))
    check(SPD0 == TODAY_SPD0 and M['LOCK_SPEEDUP'] == TODAY_UP,
          'all-good curve is today\'s: start %s x %s per pin' % (SPD0, M['LOCK_SPEEDUP']))

    for name, zw in (('base zone 0.18', base), ('widest zone %.2f (LOCK_ZONE_MAX + Wide Pick)' % widest, widest)):
        band = zw * share
        print('== %s: PERFECT band %.4f of the bar' % (name, band))
        for pins in range(1, 5):
            row_p, row_g = [], []
            for n in range(pins):
                sp = SPD0 * M['LOCK_SPEEDUP_PERFECT'] ** n
                sg = SPD0 * M['LOCK_SPEEDUP'] ** n
                row_p.append('%.1f/%.1f' % (band / sp, zw / sp))
                row_g.append('%.1f/%.1f' % (band / sg, zw / sg))
            print('   %d pin(s)  all-perfect  band/zone frames per pin: %s' % (pins, '  '.join(row_p)))
            print('             all-good     band/zone frames per pin: %s' % '  '.join(row_g))
        narrowest = min(band / (SPD0 * M['LOCK_SPEEDUP_PERFECT'] ** n) for n in range(4))
        check(narrowest >= 2, '%s: the PERFECT band is %.2f frames at its narrowest (pin 4 of 4, '
              'all-perfect; want >= 2)' % (name, narrowest))

    print('== the port, played')
    for zw in (base, widest):
        lp = play(zw, 4, 'good')
        want = [TODAY_SPD0 * TODAY_UP ** n for n in range(5)]
        check(lp.kinds == ['good'] * 4, 'zone %.2f, pressing at the zone\'s edge: %s' % (zw, lp.kinds))
        check(all(abs(a - b) < 1e-12 for a, b in zip(lp.spds, want)),
              '... the speed curve is today\'s 0.012 x 1.2^n: %s' % ', '.join('%.4f' % v for v in lp.spds))
        lp = play(zw, 4, 'perfect')
        check(lp.kinds == ['perfect'] * 4 and lp.perfect_count == 4,
              'zone %.2f, pressing at the zone\'s middle: %s -> FLAWLESS' % (zw, lp.kinds))
        print('      speeds: %s' % ', '.join('%.4f' % v for v in lp.spds))

    print('OK' if not PROBLEMS else 'PROBLEMS: %d' % len(PROBLEMS))
    sys.exit(0 if not PROBLEMS else 1)


if __name__ == '__main__':
    main()
