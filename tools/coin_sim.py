"""Checks that the coin aim's earshot ring (coin_aim_draw in scr_stealth) tells the truth.

    python3 tools/coin_sim.py <room> [<room> ...] [--landings 200] [--range 160] [--radius 180] [--knock]

--radius 110 checks the knuckle knock's ring (KNOCK_RADIUS, knock_aim_draw): the same ring code
(stealth_earshot_ring_draw) and the same rule. The knock is awake-only, which does not change the
ring (it only drops sleepers from the listeners). --knock also counts, for every walkable point
next to a wall face (feet box within 8 px), how many AWAKE people a knock there would call, and
checks that sleepers lying down are never counted.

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


KNOCK_RADIUS = 110           # scr_stealth
KNOCK_NEAR = 8               # --knock: feet boxes this close to a wall face count as "at a wall"


def near_wall_points(lines, pts):
    """The walkable points whose feet box (NPC_W x NPC_H, the burglar's is the same 22 x 12) is
    within KNOCK_NEAR px of a wall or shut door rectangle: where the burglar can stand and knock."""
    hx, hy = NPC_W / 2, NPC_H / 2
    px, py = pts[:, 0][:, None], pts[:, 1][:, None]
    gx = np.maximum(0, np.maximum(lines.x1[None] - (px + hx), (px - hx) - lines.x2[None]))
    gy = np.maximum(0, np.maximum(lines.y1[None] - (py + hy), (py - hy) - lines.y2[None]))
    near = np.any((gx <= KNOCK_NEAR) & (gy <= KNOCK_NEAR), axis=1)
    return pts[near]


def knock_hears(lines, kx, ky, folks, light=False):
    """stealth_npc_would_hear(kx, ky, KNOCK_RADIUS, false, noone, true) for every person, in the
    GML order: half the reach through a wall or shut door, then 0 for a sleeper lying down
    (awake_only), then x1.5 for a sleeper on a "light" house. At the start of a house every sleeper
    lies down. Returns (hear, would_hear_raw, awake): would_hear_raw is the same rule without the
    awake-only zero, so the caller can show how many sleepers that zero removed."""
    fx = np.array([f[1] for f in folks], float)
    fy = np.array([f[2] for f in folks], float)
    awake = np.array([f[0] != 'sleeper' for f in folks])
    sleeper = ~awake
    d = np.hypot(fx - kx, fy - ky)
    wall = lines.blocked(np.full(len(fx), kx), np.full(len(fx), ky), fx, fy)
    light_mul = np.where(sleeper & light, 1.5, 1.0)
    raw_reach = np.where(wall, KNOCK_RADIUS / 2, KNOCK_RADIUS)
    would_hear_raw = d < raw_reach * light_mul
    reach = np.where(awake, raw_reach, 0.0)   # _awake_only: a sleeper lying down gets 0 ...
    reach = reach * light_mul                  # ... before the light-sleeper x1.5, so it stays 0
    return d < reach, would_hear_raw, awake


def awake_positions(R):
    """Where the awake people can be: a talker where it stands, a patrol anywhere on its route
    (sampled every 8 px along the straight lines between its points). One array per person."""
    out = []
    for i, pr in R.of('o_npc25'):
        kind = pr.get('kind', 'sleeper').strip().lower()
        if kind == 'sleeper':
            continue
        x1, y1, x2, y2 = rect(i)
        spots = [((x1 + x2) / 2, y2 - 6)]
        if kind == 'patrol' and pr.get('route'):
            pts = [tuple(float(v) for v in p.split(',')[:2]) for p in pr['route'].split(';') if p.strip()]
            spots = []
            for a, b in zip(pts, pts[1:] + pts[:1]):
                n = max(1, int(math.hypot(b[0] - a[0], b[1] - a[1]) // 8))
                spots += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
        out.append(np.array(spots, float))
    return out


def knock_check(P, name):
    """--knock: for every walkable point next to a wall face, how many awake people a knock
    there calls over (the knock rule). Sleepers lying down must never be counted."""
    world = World(P, name)
    lines = Lines(world.R)
    pts = near_wall_points(lines, walkable_points(world))
    folks = people(world.R)
    if not folks or len(pts) == 0:
        print(f'== {name}: knock - no people or no wall spots')
        return True
    counts, sleeper_hits, sleeper_removed, any_hit = [], 0, 0, 0
    for kx, ky in pts:
        # Count with the light-sleeper twist on too, the case where the x1.5 could undo the zero.
        for light in (False, True):
            h, raw, awake = knock_hears(lines, kx, ky, folks, light)
            sleeper_hits += int(np.sum(h & ~awake))
            if light:
                sleeper_removed += int(np.sum(raw & ~awake))
        h, raw, awake = knock_hears(lines, kx, ky, folks)
        counts.append(int(np.sum(h)))
        any_hit += int(np.sum(h) > 0)
    # Patrols walk: from how many wall spots would a knock reach someone at SOME point of their round?
    roam = awake_positions(world.R)
    some = 0
    for kx, ky in pts:
        hit = False
        for sp in roam:
            d = np.hypot(sp[:, 0] - kx, sp[:, 1] - ky)
            wall = lines.blocked(np.full(len(sp), kx), np.full(len(sp), ky), sp[:, 0], sp[:, 1])
            if np.any(d < np.where(wall, KNOCK_RADIUS / 2, KNOCK_RADIUS)):
                hit = True
                break
        some += int(hit)
    ok = sleeper_hits == 0
    n_awake = sum(1 for f in folks if f[0] != 'sleeper')
    print(f'== {name}: knock at {len(pts)} wall spots calls {np.mean(counts):.2f} awake people on average '
          f'(max {max(counts)}, {n_awake} awake of {len(folks)}); reaches someone from {any_hit * 100 / len(pts):.0f}% '
          f'of the spots ({some * 100 / len(pts):.0f}% at some point of the patrols\' rounds); '
          f'sleepers counted {sleeper_hits} {"ok" if ok else "WRONG"} '
          f'({sleeper_removed} sleeper hearings at a light house removed by the awake-only rule)')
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
    knock = '--knock' in args
    if knock:
        args.remove('--knock')
    print(f'== COIN_RANGE {COIN_RANGE}, COIN_NOISE_RADIUS {COIN_NOISE_RADIUS}')
    P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    rng = np.random.default_rng(11)
    ok = all([run(P, r, n, rng) for r in args])
    ok = tension_check() and ok
    if knock:
        print(f'== knuckle knock: KNOCK_RADIUS {KNOCK_RADIUS} (half through a wall), awake people only')
        ok = all([knock_check(P, r) for r in args]) and ok
    print('OK' if ok else 'PROBLEMS')
    sys.exit(0 if ok else 1)
