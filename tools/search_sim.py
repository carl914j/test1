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

    python3 tools/search_sim.py <room> [<room> ...] --timeline

also prints the guard TELLS of each room (0.7, scr_juice): per talker the arrow window
[look_every - TELL_TIME, look_every) and the glance window, per patrol point the arrow window
(the last PATROL_TELL_TIME s of its wait), per camera the blinking window before each turn. It
walks the routines frame by frame (copies of stealth_talker_step / stealth_patrol_step /
camera_sweep_angle and of npc_tell_dir / camera_turn_soon) and checks that every tell ends
exactly on the frame the glance / walk / turn starts, and (a static check of the GML) that the
tell code never writes view_target or any other variable of the person or camera.
"""
import sys, os, math, re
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


# ============================================================== --timeline: the guard tells

def gml_macros(path):
    out = {}
    for line in open(path, encoding='utf-8'):
        m = re.match(r'\s*#macro\s+(\w+)\s+(-?[\d.]+)\b', line)
        if m:
            out[m.group(1)] = float(m.group(2))
    return out


def gml_function(text, name):
    """The body of `function name(...) { ... }` in a GML script (braces counted)."""
    i = text.index('function ' + name + '(')
    j = text.index('{', i)
    depth = 0
    for k in range(j, len(text)):
        if text[k] == '{':
            depth += 1
        elif text[k] == '}':
            depth -= 1
            if depth == 0:
                return text[j:k + 1]
    raise ValueError(name)


def tell_code_is_read_only(P):
    """Static check: the tell functions only read. No assignment to anything but their own
    local variables (names starting with _), and view_target is never mentioned."""
    probs = []
    juice = open(f'{P}/scripts/scr_juice/scr_juice.gml', encoding='utf-8').read()
    security = open(f'{P}/scripts/scr_security/scr_security.gml', encoding='utf-8').read()
    stealth = open(f'{P}/scripts/scr_stealth/scr_stealth.gml', encoding='utf-8').read()
    bodies = {name: gml_function(juice, name) for name in ('npc_tell_dir', 'npc_tell_glyph')}
    # 0.8 guard thoughts: the ghost, the noise pin and the intent line only draw
    for name in ('npc_ghost_draw', 'npc_noise_pin_draw', 'npc_intent_draw'):
        bodies[name] = gml_function(juice, name)
    bodies['camera_turn_soon'] = gml_function(security, 'camera_turn_soon')
    marks = gml_function(stealth, 'stealth_npc_draw_marks')
    a = marks.index('_tell_dir != -1')
    bodies['stealth_npc_draw_marks (tell branch)'] = marks[a:marks.index('} else if', a)]
    for name, body in bodies.items():
        code = re.sub(r'//.*', '', body)
        if 'view_target' in code:
            probs.append(f'{name} mentions view_target')
        for m in re.finditer(r'(?<![=!<>])\b([A-Za-z_][\w.\[\]]*)\s*(\+=|-=|\*=|/=|=)(?!=)', code):
            target = m.group(1)
            if not target.startswith('_'):
                probs.append(f'{name} writes {target}')
    probs += ghost_lines_write_only_ghost(P)
    return probs


def ghost_lines_write_only_ghost(P):
    """Static check (0.8): the ghost lines in o_npc25 Step_0 (the "Lost sight" block and the
    ghost fade block) assign only ghost_* variables and locals (names starting with _).
    The search itself is started by the stealth_search_start call, which is not an assignment."""
    probs = []
    step = open(f'{P}/objects/o_npc25/Step_0.gml', encoding='utf-8').read()
    regions = []
    a = step.find('if (was_seeing && !seeing && stealth_npc_awake()) {')
    b = step.find('was_seeing = seeing;', a)
    if a < 0 or b < 0:
        return ['o_npc25 Step_0: the "Lost sight" ghost block was not found']
    regions.append(step[a:b])
    c = step.find('// --- The ghost stays')
    d = step.find('seen_pop = max(', c)
    if c < 0 or d < 0:
        return ['o_npc25 Step_0: the ghost fade block was not found']
    regions.append(step[c:d])
    for code in regions:
        code = re.sub(r'//.*', '', code)
        for m in re.finditer(r'(?<![=!<>])\b([A-Za-z_][\w.\[\]]*)\s*(\+=|-=|\*=|/=|=)(?!=)', code):
            target = m.group(1)
            if not (target.startswith('_') or target.startswith('ghost_')):
                probs.append(f'o_npc25 Step_0 ghost lines write {target}')
    return probs


def timeline(P, name, M):
    """Walks every talker, patrol and camera of the room for two whole cycles and checks the
    tell windows. Returns a list of problems."""
    R = RoomData(P, name)
    probs = []
    tell = round(M['TELL_TIME'] * FPS)
    ptell = round(M['PATROL_TELL_TIME'] * FPS)
    ctell = round(M['CAMERA_TELL_TIME'] * FPS)
    print(f'== {name}: tells (seconds)')
    for i, pr in R.of('o_npc25'):
        kind = pr.get('kind', 'sleeper').strip().lower()
        if kind == 'talker':
            le = float(pr.get('look_every', '4'))
            look, cycle = round(le * FPS), round((le + 2) * FPS)
            routine_t, prev_tell, tells, glances, shown = 0, False, [], [], 0
            for f in range(2 * cycle + 5):
                # stealth_talker_step
                routine_t += 1
                if routine_t >= cycle:
                    routine_t = 0
                glancing = routine_t >= look
                # npc_tell_dir (drawn after the step)
                showing = (not glancing) and routine_t >= round((le - M['TELL_TIME']) * FPS)
                if showing and not prev_tell:
                    tells.append(f)
                if showing:
                    shown += 1
                if prev_tell and not showing:
                    if not glancing:
                        probs.append(f'talker at frame {f}: the arrow ended without a glance')
                    glances.append(f)
                prev_tell = showing
            print(f'   talker  look_every {le:g}: arrow [{le - M["TELL_TIME"]:.2f}, {le:.2f}), glance [{le:.2f}, {le + 2:.2f}),'
                  f' arrow shown {len(tells)}x, {shown / max(1, len(tells)):g} frames each, each ending on the glance frame')
            if tells and shown != tell * len(tells):
                probs.append(f'talker look_every {le}: the arrow shows {shown / len(tells):g} frames, not {tell}')
            if look - tell < 0:
                probs.append(f'talker look_every {le} shorter than TELL_TIME')
        if kind == 'patrol' and pr.get('route'):
            pts = []
            for part in pr['route'].split(';'):
                nums = [v for v in part.split(',') if v.strip()]
                if len(nums) >= 2:
                    pts.append((float(nums[0]), float(nums[1]), round(float(nums[2]) * FPS) if len(nums) >= 3 else 0))
            if len(pts) < 2:
                continue
            x, y = pts[0][0], pts[0][1]
            wait_t, goal = pts[0][2], 1
            speed = 1.2
            prev_tell, ok_ends, total = False, 0, 0
            loop = sum(p[2] for p in pts) + sum(math.hypot(pts[k][0] - pts[k - 1][0], pts[k][1] - pts[k - 1][1]) / speed for k in range(len(pts)))
            for f in range(int(2 * loop) + 10):
                # stealth_patrol_step
                walking = False
                if wait_t > 0:
                    wait_t -= 1
                else:
                    gx, gy = pts[goal][0], pts[goal][1]
                    dx, dy = gx - x, gy - y
                    dist = math.hypot(dx, dy)
                    if dist <= speed:
                        x, y = gx, gy
                        wait_t = pts[goal][2]
                        goal = (goal + 1) % len(pts)
                    else:
                        x += dx / dist * speed
                        y += dy / dist * speed
                        walking = True
                # npc_tell_dir
                here = pts[(goal - 1) % len(pts)]
                showing = (not walking and math.hypot(x - here[0], y - here[1]) <= 1
                           and here[2] > 0 and wait_t < ptell)
                if prev_tell and not showing:
                    total += 1
                    if walking:
                        ok_ends += 1
                    else:
                        probs.append(f'patrol at frame {f}: the arrow ended {wait_t} frames before walking on')
                prev_tell = showing
            waits = ', '.join(f'{p[2] / FPS:g}' for p in pts)
            print(f'   patrol  waits [{waits}] s: arrow in the last {min(M["PATROL_TELL_TIME"], 99):g} s of each wait;'
                  f' {ok_ends}/{total} arrows ended on the first walking frame')
    for i, pr in R.of('o_camera25'):
        sweep = max(1, round(float(pr.get('sweep_time', '4')) * FPS))
        wait = max(0, round(float(pr.get('wait', '1')) * FPS))
        clock = round(max(0, float(pr.get('offset', '0'))) * FPS)
        period = 2 * (sweep + wait)
        prev_tell, ends = False, 0

        def moving(c):
            t = c % period
            return wait <= t < wait + sweep or t >= 2 * wait + sweep

        for f in range(2 * period + 5):
            clock += 1
            t = clock % period
            soon = False
            if wait > ctell:
                t2 = t - (wait + sweep)
                soon = (wait - ctell <= t < wait) or (wait - ctell <= t2 < wait)
            if prev_tell and not soon:
                ends += 1
                if not moving(clock):
                    probs.append(f'camera at clock {clock}: the blink ended before the turn')
            prev_tell = soon
        if wait > ctell:
            print(f'   camera  wait {wait / FPS:g} s, sweep {sweep / FPS:g} s: edges blink in the last'
                  f' {M["CAMERA_TELL_TIME"]:g} s of each wait, {ends} blinks ended on the first turning frame')
        else:
            print(f'   camera  wait {wait / FPS:g} s: too short for a blink (<= {M["CAMERA_TELL_TIME"]:g} s)')
    return probs


if __name__ == '__main__':
    args = sys.argv[1:]
    n = 12
    show_timeline = False
    if '--timeline' in args:
        show_timeline = True
        args.remove('--timeline')
    if '--targets' in args:
        k = args.index('--targets')
        n = int(args[k + 1])
        del args[k:k + 2]
    P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    rng = np.random.default_rng(7)
    ok = all([run(P, r, n, rng) for r in args])
    if show_timeline:
        M = gml_macros(f'{P}/scripts/scr_juice/scr_juice.gml')
        probs = tell_code_is_read_only(P)
        for r in args:
            probs += timeline(P, r, M)
        print('== tell + guard-thought code is read-only (no view_target, no writes; ghost lines write only ghost_*):', 'OK' if not probs else 'see problems')
        for p in probs:
            print('   PROBLEM', p)
        ok = ok and not probs
    print('OK' if ok else 'PROBLEMS')
    sys.exit(0 if ok else 1)
