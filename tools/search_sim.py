"""Simulates the 0.5 SEARCH behaviour of the people (o_npc25) in a 2.5D room, step by step.

    python3 tools/search_sim.py <room> [<room> ...] [--targets 12] [--png out.png]

A Python copy of stealth_search_step / stealth_npc_walk / stealth_npc_blocked (scr_stealth),
with the numbers of the SEARCH_ macros. For every person in the room it sends them to look at
a number of spots (noises) around them - points the burglar could stand on, within 300 px -
and walks the whole search frame by frame: turn, go (sliding along walls, opening UNLOCKED doors,
stopped by locked ones), look around, walk back along the breadcrumbs.

It checks (exit code 1 if any fails):
  * the feet box never overlaps a wall, furniture, a safe or a shut door (the start spot's own
    furniture - a sleeper's bed - excepted, like search_ignore),
  * every search ends back home within 60 s (talkers/sleepers: on their spot, patrols: back on
    the route point where they left it),
and prints how many spots were reached vs given up on (walls in the way are fine: they give up).
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from reach import RoomData, rect, prop_foot, safe_rect, fill

FPS = 60
SEARCH_SPEED, SEARCH_BACK_SPEED = 1.6, 1.2
SEARCH_REACT, SEARCH_LOOK_TIME, SEARCH_STUCK_TIME, SEARCH_GO_MAX = 0.5, 3, 1, 10
SEARCH_ARRIVE, SEARCH_TRAIL_STEP = 6, 12
NPC_W, NPC_H = 22, 12


class World:
    def __init__(self, P, name):
        R = self.R = RoomData(P, name)
        self.W, self.H = int(R.W), int(R.H)
        self.solid = np.zeros((self.H, self.W), np.int32)   # id of what is there (0 = free)
        self.things = {}                                     # id -> kind
        k = 1
        for obj in ('o_wall25', 'o_prop25', 'o_safe', 'o_stash25'):
            for i, pr in R.of(obj):
                if obj == 'o_prop25':
                    r = prop_foot(i, pr, R.cat)
                elif obj == 'o_safe':
                    r = safe_rect(i)
                else:
                    r = rect(i)
                fill_id(self.solid, r, k)
                self.things[k] = obj
                k += 1
        self.doors = {}
        for i, pr in R.of('o_door25'):
            r = rect(i)
            fill_id(self.solid, r, k)
            self.things[k] = 'door'
            self.doors[k] = dict(rect=r, locked=pr.get('locked', 'False') == 'True', open=False)
            k += 1

    def ids_at(self, x1, y1):
        """Ids under a feet box whose top-left is (x1, y1) (GameMaker: bbox pixels it covers)."""
        X1, Y1 = int(math.floor(x1 + 0.5)), int(math.floor(y1 + 0.5))
        if X1 < 0 or Y1 < 0 or X1 + NPC_W > self.W or Y1 + NPC_H > self.H:
            return {-1}
        sub = self.solid[Y1:Y1 + NPC_H, X1:X1 + NPC_W]
        ids = set(np.unique(sub).tolist()) - {0}
        return {d for d in ids if not (d in self.doors and self.doors[d]['open'])}

    def open_door(self, d):
        self.doors[d]['open'] = True


def fill_id(m, r, v):
    x1, y1, x2, y2 = [int(round(c)) for c in r]
    m[max(0, y1):max(0, y2), max(0, x1):max(0, x2)] = v


class Npc:
    """Feet box top-left (x, y); centre = (x + 11, y + 6)."""
    def __init__(self, world, cx, cy):
        self.w = world
        self.x, self.y = cx - NPC_W / 2, cy - NPC_H / 2
        self.ignore = world.ids_at(self.x, self.y)   # search_ignore (stealth_npc_touching)
        self.stuck = 0

    @property
    def cx(self):
        return self.x + NPC_W / 2

    @property
    def cy(self):
        return self.y + NPC_H / 2

    def blocked(self, nx, ny):
        return bool(self.w.ids_at(nx, ny) - self.ignore)

    def open_doors(self, mx, my):
        L = math.hypot(mx, my)
        if L <= 0:
            return
        for d in self.w.ids_at(self.x + mx / L * 12, self.y + my / L * 12):
            if d in self.w.doors and not self.w.doors[d]['locked']:
                self.w.open_door(d)

    def walk(self, tx, ty, speed):
        dx, dy = tx - self.cx, ty - self.cy
        dist = math.hypot(dx, dy)
        if dist < 0.01:
            return 0
        step = min(speed, dist)
        mx, my = dx / dist * step, dy / dist * step
        self.open_doors(mx, my)
        ox, oy = self.x, self.y
        if not self.blocked(self.x + mx, self.y):
            self.x += mx
        if not self.blocked(self.x, self.y + my):
            self.y += my
        self.stuck = self.stuck + 1 if math.hypot(self.x - ox, self.y - oy) < step * 0.3 else 0
        return dist


def search(world, cx, cy, tx, ty):
    """One whole search from (cx, cy) to (tx, ty) and back. Returns (result, frames, problem)."""
    n = Npc(world, cx, cy)
    trail = [(n.cx, n.cy)]
    phase, t, go_t, result = 'turn', int(SEARCH_REACT * FPS), 0, None
    for frame in range(60 * FPS):
        bad = world.ids_at(n.x, n.y) - n.ignore
        if bad:
            kinds = sorted({world.things.get(b, 'edge') for b in bad})
            return result, frame, f'feet box inside {kinds} at ({n.cx:.0f},{n.cy:.0f})'
        if phase == 'turn':
            t -= 1
            if t <= 0:
                phase = 'go'
        elif phase == 'go':
            go_t += 1
            left = n.walk(tx, ty, SEARCH_SPEED)
            lx, ly = trail[-1]
            if math.hypot(lx - n.cx, ly - n.cy) >= SEARCH_TRAIL_STEP:
                trail.append((n.cx, n.cy))
            if left <= SEARCH_ARRIVE:
                phase, t, result = 'look', 0, 'reached'
            elif n.stuck > SEARCH_STUCK_TIME * FPS or go_t > SEARCH_GO_MAX * FPS:
                if left < 48:
                    phase, t, result = 'look', 0, 'near'
                else:
                    phase, n.stuck, result = 'back', 0, 'gave up'
        elif phase == 'look':
            t += 1
            if t >= SEARCH_LOOK_TIME * FPS:
                phase, n.stuck = 'back', 0
        elif phase == 'back':
            if not trail:
                d = math.hypot(n.cx - cx, n.cy - cy)
                if d >= SEARCH_ARRIVE:
                    return result, frame, f'ended {d:.1f} px from home'
                return result, frame, None
            bx, by = trail[-1]
            away = n.walk(bx, by, SEARCH_BACK_SPEED)
            if away <= SEARCH_BACK_SPEED or n.stuck > SEARCH_STUCK_TIME * FPS:
                trail.pop()
                n.stuck = 0
    return result, 60 * FPS, 'did not get home within 60 s'


def people(R):
    out = []
    for i, pr in R.of('o_npc25'):
        x1, y1, x2, y2 = rect(i)
        kind = pr.get('kind', 'sleeper').strip().lower()
        cx, cy = (x1 + x2) / 2, y2 - 6   # o_npc25 Create: feet 22 x 12 at the block's bottom middle
        if kind == 'patrol' and pr.get('route'):
            pts = [p.split(',') for p in pr['route'].split(';') if p.strip()]
            cx, cy = float(pts[0][0]), float(pts[0][1])
        out.append((kind, cx, cy))
    return out


def run(P, name, n_targets, rng):
    world = World(P, name)
    probs, stats = [], {'reached': 0, 'near': 0, 'gave up': 0}
    for kind, cx, cy in people(world.R):
        # Spots around them where a free feet box fits (where the burglar or a coin could be).
        tries, targets = 0, []
        while len(targets) < n_targets and tries < 2000:
            tries += 1
            a, r = rng.uniform(0, 2 * math.pi), rng.uniform(40, 300)
            tx, ty = cx + r * math.cos(a), cy + r * math.sin(a)
            if not world.ids_at(tx - NPC_W / 2, ty - NPC_H / 2):
                targets.append((tx, ty))
        for tx, ty in targets:
            for d in world.doors.values():
                d['open'] = False   # every search starts with the doors shut
            result, frames, prob = search(world, cx, cy, tx, ty)
            if result:
                stats[result] += 1
            if prob:
                probs.append(f'{kind} at ({cx:.0f},{cy:.0f}) -> ({tx:.0f},{ty:.0f}): {prob}')
    print(f'== {name}: {len(people(world.R))} people, searches reached {stats["reached"]}, '
          f'near {stats["near"]}, gave up {stats["gave up"]}')
    for p in probs:
        print('   PROBLEM', p)
    return not probs


if __name__ == '__main__':
    args = sys.argv[1:]
    n = 12
    if '--targets' in args:
        k = args.index('--targets')
        n = int(args[k + 1])
        del args[k:k + 2]
    P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    rng = np.random.default_rng(7)
    ok = all([run(P, r, n, rng) for r in args])
    print('OK' if ok else 'PROBLEMS')
    sys.exit(0 if ok else 1)
