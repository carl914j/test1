"""Cover Shadows check (1.1): do the drawn vision cones tell the truth about the sight rule?

    python3 tools/cone_sim.py [<room> ...] [--grid 8] [--quiet]
    (default rooms: h_cottage h_bungalow h_townhouse h_apartment h_mansion)

The sight rule (stealth_sees_player / camera_sees_player in the GML): the burglar's box centre is
seen when it is within range, inside the cone (half width), and stealth_line_blocked(eye, point)
is false - a line that touches no o_wall child (o_wall25 walls, o_door25 doors, o_prop25
furniture by its foot box, o_safe, o_stash25), skipping anything the eye stands inside.

The drawn cone (stealth_cone_draw) is a fan of rays from the eye. This tool ports both versions:
  old - 16 evenly spread rays, each stopped only by walls and shut doors (stealth_wall_on_line),
        6 halvings: cones were painted across sofas that really block sight.
  new - COVER_RAYS (24) evenly spread rays plus 2 rays COVER_EDGE_GAP (0.4) degrees either side
        of every furniture shadow edge inside the cone (stealth_prop_edge_angles), then gap
        fillers: a ray half way between two neighbours whose lengths differ by more than
        COVER_FILL_GAP (16) px (a wall's or door's end between them), COVER_FILL_ROUNDS (3) times
        over; all extras together at most COVER_EXTRA_MAX = 24 per cone. Each ray is stopped by
        the full sight rule, 7 halvings.
For every person (o_npc25, where they stand / a patrol on its first route point facing the
second) and every camera (at angle_a and at angle_b), the sight rule is sampled on a --grid px
grid. Mismatch % = samples where "inside the drawn fan" and "visible" disagree, over the samples
that are either (so 0% = the cone is exactly the sight area). Target for new: < 2%.
The grid is offset by 3.5 px from whole multiples of 8, so samples never sit exactly on a wall's face.
Ray counts (base + extra) per cone are printed as a cost proxy, with the collision line tests the
cone makes each frame (counted: a clear ray costs 1, a stopped one 1 + 6 or 7 halvings, and a
people's ray cut short by furniture 1 + 6 more for the shadow lip), old -> new.
Then the COVER rule (stealth_cover_at) is tested at hand-picked spots (e.g. behind the cottage
sofa while the patrol walks down towards it = COVER).

All doors are taken as shut (as at the start of a house). Exit code 1 when any single new cone
is CONE_FAIL (2)% or more off, or a COVER case fails.
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from reach import RoomData, rect, prop_foot, safe_rect

P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VIEW_RANGE, VIEW_HALF = 300, 35          # STEALTH_VIEW_RANGE, STEALTH_VIEW_HALF (scr_stealth)
CAMERA_HALF = 28                          # CAMERA_VIEW_HALF (scr_security)
COVER_RAYS, COVER_EXTRA_MAX, COVER_EDGE_GAP = 24, 24, 0.4
COVER_LIP_ALPHA, COVER_LIP_LEN = 0.08, 12
COVER_FILL_GAP, COVER_FILL_ROUNDS = 16, 3
OLD_RAYS = 16
CONE_FAIL = 2     # a single cone this far off (or more) fails the check: the target is < 2% for every cone


def closed(r):
    """A half-open room rectangle (x1, y1, x2, y2) as GameMaker's inclusive bbox."""
    return (r[0], r[1], r[2] - 1, r[3] - 1)


def angle_difference(a, b):
    """GameMaker's angle_difference(a, b): a - b in -180 .. 180."""
    return ((a - b + 540.0) % 360.0) - 180.0


def lengthdir(L, ang):
    return L * math.cos(math.radians(ang)), -L * math.sin(math.radians(ang))


class Geo:
    """The blockers of one room, as GameMaker sees them for sight."""

    def __init__(self, name):
        R = RoomData(P, name)
        self.R, self.name = R, name
        walls = [closed(rect(i)) for i, pr in R.of('o_wall25')]
        doors = [closed(rect(i)) for i, pr in R.of('o_door25')]
        props = [closed(prop_foot(i, pr, R.cat)) for i, pr in R.of('o_prop25')]
        props += [closed(safe_rect(i)) for i, pr in R.of('o_safe')]
        props += [closed(rect(i)) for i, pr in R.of('o_stash25')]
        self.walls = np.array(walls + doors, float).reshape(-1, 4)        # stealth_wall_on_line
        self.props = np.array(props, float).reshape(-1, 4)                # furniture and safes
        self.all = np.vstack([self.walls, self.props])                    # stealth_line_blocked

    # --- segment vs many rectangles (Liang-Barsky), vectorised over the rectangles
    @staticmethod
    def seg_hits(x1, y1, x2, y2, rects):
        if len(rects) == 0:
            return np.zeros(0, bool)
        dx, dy = x2 - x1, y2 - y1
        t0 = np.zeros(len(rects))
        t1 = np.ones(len(rects))
        ok = np.ones(len(rects), bool)
        for p, q in ((-dx, x1 - rects[:, 0]), (dx, rects[:, 2] - x1), (-dy, y1 - rects[:, 1]), (dy, rects[:, 3] - y1)):
            if p == 0:
                ok &= q >= 0
            else:
                r = q / p
                if p < 0:
                    t0 = np.maximum(t0, r)
                else:
                    t1 = np.minimum(t1, r)
        return ok & (t0 <= t1)

    tests = 0   # collision line tests made (counted, as the cost of a cone)

    def wall_on_line(self, x1, y1, x2, y2):
        Geo.tests += 1
        return bool(self.seg_hits(x1, y1, x2, y2, self.walls).any())

    def line_blocked(self, x1, y1, x2, y2):
        Geo.tests += 1
        A = self.all
        hit = self.seg_hits(x1, y1, x2, y2, A)
        inside = (x1 >= A[:, 0]) & (x1 <= A[:, 2]) & (y1 >= A[:, 1]) & (y1 <= A[:, 3])
        return bool((hit & ~inside).any())

    def ray_length(self, x, y, d, rng, props):
        """stealth_ray_length: full line first, then 6 (walls only) or 7 (props) halvings."""
        test = self.line_blocked if props else self.wall_on_line
        ex, ey = lengthdir(rng, d)
        if not test(x, y, x + ex, y + ey):
            return rng
        lo, hi = 0.0, float(rng)
        for _ in range(7 if props else 6):
            mid = (lo + hi) * 0.5
            mx, my = lengthdir(mid, d)
            if test(x, y, x + mx, y + my):
                hi = mid
            else:
                lo = mid
        return lo

    def prop_edge_angles(self, x, y, d, rng, half):
        """stealth_prop_edge_angles: 2 rays either side of each furniture shadow edge in the cone."""
        out = []
        B = self.props
        if len(B) == 0:
            return out
        near = (B[:, 2] >= x - rng) & (B[:, 0] <= x + rng) & (B[:, 3] >= y - rng) & (B[:, 1] <= y + rng)
        idx = [k for k in np.nonzero(near)[0]]
        # collision_rectangle_list(..., ordered = true): nearest first (by the box, near enough)
        idx.sort(key=lambda k: math.hypot(x - min(max(x, B[k, 0]), B[k, 2]), y - min(max(y, B[k, 1]), B[k, 3])))
        for k in idx:
            if len(out) >= COVER_EXTRA_MAX:
                break
            l, t, r, b = B[k]
            if l <= x <= r and t <= y <= b:
                continue
            if math.hypot(x - min(max(x, l), r), y - min(max(y, t), b)) > rng:
                continue
            rel = [angle_difference(math.degrees(math.atan2(-(cy - y), cx - x)), d) for cx, cy in ((l, t), (r, t), (l, b), (r, b))]
            for side in (min(rel), max(rel)):
                if abs(side) > half:
                    continue
                out.append(min(max(side - COVER_EDGE_GAP, -half), half))
                out.append(min(max(side + COVER_EDGE_GAP, -half), half))
        return out[:COVER_EXTRA_MAX]

    def cone(self, x, y, d, rng, half, new=True, lip=True):
        """The drawn fan: (relative angles, lengths, cut-by-furniture flags, extra ray count)."""
        if new:
            angs = [-half + 2 * half * i / COVER_RAYS for i in range(COVER_RAYS + 1)]
            extra = self.prop_edge_angles(x, y, d, rng, half)
            angs = sorted(angs + extra)
        else:
            angs = [-half + 2 * half * i / OLD_RAYS for i in range(OLD_RAYS + 1)]
            extra = []
        lens = [self.ray_length(x, y, d + a, rng, new) for a in angs]
        if new:
            # gap fillers: a ray half way between two neighbours more than COVER_FILL_GAP px apart,
            # COVER_FILL_ROUNDS times over, from what is left of the COVER_EXTRA_MAX budget
            budget = COVER_EXTRA_MAX - len(extra)
            for _ in range(COVER_FILL_ROUNDS):
                if budget <= 0:
                    break
                na, nl = [angs[0]], [lens[0]]
                for i in range(len(angs) - 1):
                    if budget > 0 and abs(lens[i] - lens[i + 1]) > COVER_FILL_GAP and angs[i + 1] - angs[i] > 0.05:
                        m = (angs[i] + angs[i + 1]) * 0.5
                        na.append(m)
                        nl.append(self.ray_length(x, y, d + m, rng, True))
                        budget -= 1
                    na.append(angs[i + 1])
                    nl.append(lens[i + 1])
                angs, lens = na, nl
            extra = angs[:len(angs) - COVER_RAYS - 1]   # every extra ray (edges + fillers), for the count
        cut = []
        for a, L in zip(angs, lens):
            c = False
            if new and lip and L < rng - 4:
                c = L < self.ray_length(x, y, d + a, rng, False) - 4
            cut.append(c)
        return angs, lens, cut, len(extra)

    def visible(self, x, y, d, rng, half, px, py):
        """The sight rule for one point (stealth_sees_player without the burglar's hiding)."""
        if math.hypot(px - x, py - y) > rng:
            return False
        if abs(angle_difference(math.degrees(math.atan2(-(py - y), px - x)), d)) > half:
            return False
        return not self.line_blocked(x, y, px, py)

    def cover_at(self, eyes, px, py):
        """stealth_cover_at: in range and cone of an eye, no wall between, but furniture blocks.
        Never while another eye sees the spot (someone is filling the eye meter: not covered)."""
        for (x, y, d, rng, half) in eyes:
            if self.visible(x, y, d, rng, half, px, py):
                return False
        for (x, y, d, rng, half) in eyes:
            if (math.hypot(px - x, py - y) <= rng
                    and abs(angle_difference(math.degrees(math.atan2(-(py - y), px - x)), d)) <= half
                    and not self.wall_on_line(x, y, px, py) and self.line_blocked(x, y, px, py)):
                return True
        return False


def in_fan(x, y, d, angs, lens, px, py):
    """Is each point (px, py arrays) inside the triangle fan (eye + ray ends)?"""
    rel = ((np.degrees(np.arctan2(-(py - y), px - x)) - d + 540.0) % 360.0) - 180.0
    A = np.array(angs)
    k = np.searchsorted(A, rel, side='right') - 1
    ok = (k >= 0) & (k < len(A) - 1)
    k = np.clip(k, 0, len(A) - 2)
    a1, a2 = A[k], A[k + 1]
    L = np.array(lens)
    x1 = x + L[k] * np.cos(np.radians(d + a1)); y1 = y - L[k] * np.sin(np.radians(d + a1))
    x2 = x + L[k + 1] * np.cos(np.radians(d + a2)); y2 = y - L[k + 1] * np.sin(np.radians(d + a2))
    # inside the triangle (eye, p1, p2): on the eye's side of the line p1 - p2
    cross_pt = (x2 - x1) * (py - y1) - (y2 - y1) * (px - x1)
    cross_eye = (x2 - x1) * (y - y1) - (y2 - y1) * (x - x1)
    return ok & (cross_pt * cross_eye >= 0)


def watchers(G):
    """Every person and camera of the room: (label, x, y, dir, range, half, lip)."""
    out = []
    for i, pr in G.R.of('o_npc25'):
        x1, y1, x2, y2 = rect(i)
        kind = pr.get('kind', 'sleeper').strip().lower()
        fx, fy = (x1 + x2) / 2, y2 - 6                          # box_cx, box_cy of the 22 x 12 feet
        ang = {'up': 90, 'left': 180, 'right': 0}.get(pr.get('facing', 'down').strip().lower(), 270)
        pts = [q.split(',') for q in pr.get('route', '').split(';') if q.count(',') >= 1]
        if kind == 'patrol' and len(pts) >= 2:
            fx, fy = float(pts[0][0]), float(pts[0][1]) - 6
            ang = math.degrees(math.atan2(-(float(pts[1][1]) - float(pts[0][1])), float(pts[1][0]) - float(pts[0][0])))
        out.append((f'{kind}@{int(fx)},{int(fy)}', fx, fy, ang % 360, VIEW_RANGE, VIEW_HALF, True))
    for i, pr in G.R.of('o_camera25'):
        x1, y1, x2, y2 = rect(i)
        ex, ey = (x1 + x2) / 2, y2 + 2                          # eye_x, eye_y (o_camera25 Create)
        rng = float(pr.get('range', 320))
        for end in ('angle_a', 'angle_b'):
            a = float(pr.get(end, 200 if end == 'angle_a' else 340))
            out.append((f'camera@{int(ex)},{int(ey)} {end}={a:g}', ex, ey, a, rng, CAMERA_HALF, False))
    return out


def mismatch(G, x, y, d, rng, half, angs, lens, grid):
    # The grid is offset by 3.5 px: walls and furniture sit on whole multiples of 2 / 8 px, and a
    # sample exactly on the line of a wall's face is a grazing, measure-zero case (the burglar's
    # box centre moves in fractions of a pixel), which would only count rows of sliver samples.
    xs = np.arange(math.floor((x - rng) / grid) * grid + 3.5, x + rng + 1, grid)
    ys = np.arange(math.floor((y - rng) / grid) * grid + 3.5, y + rng + 1, grid)
    PX, PY = np.meshgrid(xs, ys)
    PX, PY = PX.ravel().astype(float), PY.ravel().astype(float)
    keep = (np.hypot(PX - x, PY - y) <= rng) & (PX >= 0) & (PY >= 0) & (PX < G.R.W) & (PY < G.R.H)
    PX, PY = PX[keep], PY[keep]
    inside = in_fan(x, y, d, angs, lens, PX, PY)
    vis = np.array([G.visible(x, y, d, rng, half, a, b) for a, b in zip(PX, PY)], bool)
    union = (inside | vis).sum()
    bad = (inside != vis).sum()
    return 100.0 * bad / max(1, union), int(union)


# Hand-picked COVER cases: (room, eye x, y, dir, spot x, y, expected, what); a list of
# (x, y, dir) in place of the eye's x means several watchers at once (y and dir then unused).
COVER_CASES = [
    ('h_cottage', 440, 594, 270, 440, 790, True, 'behind the sofa, the patrol walking down at y 600'),
    ('h_cottage', [(440, 594, 270), (600, 800, 176)], 0, 0, 440, 790, False,
     'behind the sofa from the patrol, but a second watcher beside it sees you (no COVER)'),
    ('h_cottage', 440, 594, 270, 500, 650, False, 'in the open in front of the sofa (seen, not cover)'),
    ('h_cottage', 440, 594, 270, 440, 1000, False, 'behind the sofa but past 300 px (out of range)'),
    ('h_cottage', 440, 314, 270, 300, 420, False, 'beside the table, outside the cone'),
    ('h_cottage', 440, 594, 270, 440, 500, False, 'behind the patrol (outside the cone)'),
]


def main():
    args = [a for a in sys.argv[1:]]
    grid = 8
    if '--grid' in args:
        grid = int(args[args.index('--grid') + 1])
        del args[args.index('--grid'):args.index('--grid') + 2]
    quiet = '--quiet' in args
    rooms = [a for a in args if not a.startswith('--')] or ['h_cottage', 'h_bungalow', 'h_townhouse', 'h_apartment', 'h_mansion']
    fails = 0
    over = 0
    all_new = []
    tot_rays = 0
    for name in rooms:
        G = Geo(name)
        print(f'== {name}: {len(G.walls)} walls+doors, {len(G.props)} furniture/safes')
        worst_new = 0.0
        sum_old = sum_new = 0.0
        n = 0
        room_calls = 0
        room_old = 0
        for label, x, y, d, rng, half, lip in watchers(G):
            Geo.tests = 0
            o_angs, o_lens, _, _ = G.cone(x, y, d, rng, half, new=False)
            old_calls = Geo.tests
            Geo.tests = 0
            n_angs, n_lens, cut, extra = G.cone(x, y, d, rng, half, new=True, lip=lip)
            calls = Geo.tests   # collision line tests this cone costs per frame (old: old_calls)
            m_old, u = mismatch(G, x, y, d, rng, half, o_angs, o_lens, grid)
            m_new, _ = mismatch(G, x, y, d, rng, half, n_angs, n_lens, grid)
            rays = len(n_angs)
            room_calls += calls
            room_old += old_calls
            tot_rays += rays
            worst_new = max(worst_new, m_new)
            sum_old += m_old; sum_new += m_new; n += 1
            flag = '' if m_new < 2 else '   <-- over the 2% target'
            if m_new >= CONE_FAIL:
                flag = f'   <-- FAIL (over {CONE_FAIL}%)'
            if not quiet or m_new >= 2:
                print(f'  {label:34s} old {m_old:5.1f}%  new {m_new:5.1f}%   rays {COVER_RAYS + 1}+{extra} = {rays:2d}'
                      f'  lip rays {sum(1 for c in cut if c):2d}  line tests {old_calls:3d} -> {calls:3d}  ({u} samples){flag}')
            if m_new >= 2:
                over += 1
            if m_new >= CONE_FAIL:
                fails += 1
        if n:
            print(f'  mean mismatch old {sum_old / n:.1f}%  new {sum_new / n:.1f}%  worst new {worst_new:.1f}%'
                  f'   line tests per frame with every cone on screen: {room_old} -> {room_calls}')
            all_new.append(sum_new / n)
    if all_new and max(all_new) >= 2:
        print(f'FAIL: a room\'s mean mismatch is {max(all_new):.1f}% (target < 2%)')
        fails += 1
    print(f'cones over the 2% target: {over}')
    print('== COVER rule (stealth_cover_at)')
    for room, x, y, d, px, py, want, what in COVER_CASES:
        if room not in rooms:
            continue
        G = Geo(room)
        eyes = [(x, y, d)] if not isinstance(x, list) else x
        got = G.cover_at([(ex, ey, ed, VIEW_RANGE, VIEW_HALF) for ex, ey, ed in eyes], px, py)
        if isinstance(x, list):
            x, y, d = x[0]
        ok = got == want
        fails += 0 if ok else 1
        print(f'  {"ok  " if ok else "FAIL"} {room} eye ({x},{y}) dir {d} spot ({px},{py}): COVER={got} (want {want}) - {what}')
    print('cone_sim: ' + ('OK' if fails == 0 else f'{fails} problem(s)'))
    sys.exit(1 if fails else 0)


if __name__ == '__main__':
    main()
