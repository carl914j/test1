"""Checks that the coin aim's earshot ring (coin_aim_draw in scr_stealth) tells the truth.

    python3 tools/coin_sim.py <room> [<room> ...] [--landings 200] [--range 160] [--radius 180]

--range / --radius replace COIN_RANGE / COIN_NOISE_RADIUS (the Rubber Coins perk of the Crew Kit,
scripts/scr_run: --range 200 --radius 240). The radius is what the ring and the rule use; the
range only changes the extra "tap throw" line (how far a tap really flies before the first wall).

A Python copy of stealth_wall_on_line (walls + shut doors), stealth_ray_length (the same 6-step
binary search) and the hearing rule of stealth_npc_would_hear (scr_stealth), with the numbers of
the COIN_ macros. The "Light sleepers" twist is left out (the ring is drawn for normal listeners).

For each room it picks random walkable landing points (where a feet box fits) and, for every
walkable grid point (8 px) within COIN_NOISE_RADIUS of one, compares:
  * the ring rule     - hears if dist < max(R / 2, ray length towards the point)   (what is drawn)
  * the listener rule - hears if dist < (a wall or shut door on the line ? R / 2 : R)  (the game)
They must agree on at least 98% of the points (exit code 1 otherwise); the few misses come from
the ray's binary search resolution (R / 64 = about 3 px) and points right at a wall's corner.
It also prints how many people (o_npc25) would hear a coin landing in the middle of the room,
and checks a small model of audio_tension (scr_audio): detect 0.7 -> target 0.98, reached to
90% in about 75 frames.
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from reach import RoomData, rect
from search_sim import World, people, NPC_W, NPC_H

COIN_RANGE = 160              # --range
COIN_NOISE_RADIUS = 180       # --radius
GRID = 8
MIN_AGREE = 0.98
TENSION_SMOOTH = 0.03


class Lines:
    """What blocks sound: o_wall25 rectangles and shut o_door25 rectangles (all doors start shut).
    collision_line in GameMaker tests the line against each instance's bounding box."""
    def __init__(self, R):
        rs = [rect(i) for i, pr in R.of('o_wall25')] + [rect(i) for i, pr in R.of('o_door25')]
        a = np.array(rs, float).reshape(-1, 4)
        self.x1, self.y1, self.x2, self.y2 = a[:, 0], a[:, 1], a[:, 2], a[:, 3]

    def blocked(self, ax, ay, bx, by):
        """stealth_wall_on_line for many segments at once (arrays) -> bool array.
        Liang-Barsky clipping of each segment against every rectangle."""
        ax, ay, bx, by = [np.asarray(v, float)[:, None] for v in (ax, ay, bx, by)]
        dx, dy = bx - ax, by - ay
        out = np.zeros(ax.shape[0], bool)
        with np.errstate(divide='ignore', invalid='ignore'):
            tx1 = (self.x1[None] - ax) / dx
            tx2 = (self.x2[None] - ax) / dx
            ty1 = (self.y1[None] - ay) / dy
            ty2 = (self.y2[None] - ay) / dy
        # A segment parallel to an axis: inside that slab or not at all
        inx = (ax >= self.x1[None]) & (ax <= self.x2[None])
        iny = (ay >= self.y1[None]) & (ay <= self.y2[None])
        lox = np.where(dx == 0, np.where(inx, -np.inf, np.inf), np.minimum(tx1, tx2))
        hix = np.where(dx == 0, np.where(inx, np.inf, -np.inf), np.maximum(tx1, tx2))
        loy = np.where(dy == 0, np.where(iny, -np.inf, np.inf), np.minimum(ty1, ty2))
        hiy = np.where(dy == 0, np.where(iny, np.inf, -np.inf), np.maximum(ty1, ty2))
        lo = np.maximum(np.maximum(lox, loy), 0)
        hi = np.minimum(np.minimum(hix, hiy), 1)
        out = np.any(lo <= hi, axis=1)
        return out

    def ray_length(self, x, y, ang, rng):
        """stealth_ray_length for many rays from (x, y): angles in degrees (GameMaker: y down)."""
        ang = np.asarray(ang, float)
        cx, sy = np.cos(np.radians(ang)), -np.sin(np.radians(ang))
        X = np.full(ang.shape, float(x))
        Y = np.full(ang.shape, float(y))
        hit = self.blocked(X, Y, x + cx * rng, y + sy * rng)
        lo = np.zeros(ang.shape)
        hi = np.full(ang.shape, float(rng))
        for _ in range(6):
            mid = (lo + hi) * 0.5
            b = self.blocked(X, Y, x + cx * mid, y + sy * mid)
            hi = np.where(b, mid, hi)
            lo = np.where(b, lo, mid)
        return np.where(hit, lo, float(rng))


def walkable_points(world):
    """Feet centres on an 8 px grid where a feet box fits (nothing solid, no shut door)."""
    pts = []
    for cy in range(NPC_H // 2, world.H - NPC_H // 2, GRID):
        for cx in range(NPC_W // 2, world.W - NPC_W // 2, GRID):
            if not world.ids_at(cx - NPC_W / 2, cy - NPC_H / 2):
                pts.append((cx, cy))
    return np.array(pts, float)


def hears(lines, lx, ly, px, py, R=None):
    """The listener rule (stealth_npc_would_hear) for listeners at (px, py)."""
    if R is None:
        R = COIN_NOISE_RADIUS
    d = np.hypot(px - lx, py - ly)
    wall = lines.blocked(np.full(len(px), lx), np.full(len(px), ly), px, py)
    return d < np.where(wall, R / 2, R)


def run(P, name, n_land, rng):
    world = World(P, name)
    lines = Lines(world.R)
    pts = walkable_points(world)
    R = COIN_NOISE_RADIUS
    agree = total = 0
    picks = rng.choice(len(pts), size=min(n_land, len(pts)), replace=False)
    for k in picks:
        lx, ly = pts[k]
        d = np.hypot(pts[:, 0] - lx, pts[:, 1] - ly)
        near = (d < R) & (d > 0)
        px, py, dn = pts[near, 0], pts[near, 1], d[near]
        if len(px) == 0:
            continue
        ang = np.degrees(np.arctan2(-(py - ly), px - lx))   # point_direction (y down)
        ray = lines.ray_length(lx, ly, ang, R)
        ring = dn < np.maximum(R / 2, ray)
        listener = hears(lines, lx, ly, px, py)
        agree += int(np.sum(ring == listener))
        total += len(px)
    share = agree / max(1, total)
    # A coin in the middle of the room (the nearest walkable point to it)
    mid = np.argmin(np.hypot(pts[:, 0] - world.W / 2, pts[:, 1] - world.H / 2))
    mx, my = pts[mid]
    folks = people(world.R)
    n_hear = 0
    if folks:
        fx = np.array([f[1] for f in folks])
        fy = np.array([f[2] for f in folks])
        n_hear = int(np.sum(hears(lines, mx, my, fx, fy)))
    # The same for every landing point: how many people hear a coin on average
    avg = 0.0
    if folks:
        cnt = [int(np.sum(hears(lines, pts[k][0], pts[k][1], fx, fy))) for k in picks]
        avg = float(np.mean(cnt))
    # Tap throws (player_coin_step): from random walkable points in 8 directions, as far as
    # COIN_RANGE goes, 8 px short of the first wall. A separate generator, so the ring numbers
    # above stay the same whatever --range is.
    trng = np.random.default_rng(5)
    froms = trng.choice(len(pts), size=min(100, len(pts)), replace=False)
    dists = []
    for k in froms:
        ray = lines.ray_length(pts[k][0], pts[k][1], np.arange(0, 360, 45), COIN_RANGE)
        dists.extend(np.maximum(0, ray - 8))
    tap = float(np.mean(dists)) if dists else 0.0
    ok = share >= MIN_AGREE
    print(f'== {name}: ring agrees with the hearing rule on {share * 100:.2f}% of {total} points '
          f'({len(picks)} landings) {"ok" if ok else "TOO LOW"}; '
          f'centre coin ({mx:.0f},{my:.0f}) is heard by {n_hear} of {len(folks)} people; '
          f'avg heard per landing {avg:.2f}; tap throw flies {tap:.0f} px on average (range {COIN_RANGE})')
    return ok


def tension_check():
    """A copy of audio_tension's smoothing: global.tension += (target - tension) * TENSION_SMOOTH."""
    detect = 0.7
    target = min(1.0, max(0.0, detect * 1.4))
    t, frames = 0.0, 0
    while t < 0.9 * target:
        t += (target - t) * TENSION_SMOOTH
        frames += 1
    ok = abs(target - 0.98) < 1e-9 and 70 <= frames <= 80
    print(f'== tension: detect {detect} -> target {target:.2f}, 90% of it after {frames} frames '
          f'{"ok" if ok else "UNEXPECTED"}')
    return ok


if __name__ == '__main__':
    args = sys.argv[1:]
    n = 200
    if '--landings' in args:
        k = args.index('--landings')
        n = int(args[k + 1])
        del args[k:k + 2]
    for flag in ('--range', '--radius'):
        if flag in args:
            k = args.index(flag)
            if flag == '--range':
                COIN_RANGE = int(args[k + 1])
            else:
                COIN_NOISE_RADIUS = int(args[k + 1])
            del args[k:k + 2]
    print(f'== COIN_RANGE {COIN_RANGE}, COIN_NOISE_RADIUS {COIN_NOISE_RADIUS}')
    P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    rng = np.random.default_rng(11)
    ok = all([run(P, r, n, rng) for r in args])
    ok = tension_check() and ok
    print('OK' if ok else 'PROBLEMS')
    sys.exit(0 if ok else 1)
