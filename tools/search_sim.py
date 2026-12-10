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

    python3 tools/search_sim.py <room> [<room> ...] --jumpy L      (L = 0..3, 1.0 nerves)

runs every search at nerve level L (jumpy_look_time / jumpy_view_extra / jumpy_glance_step in
scr_stealth): the longer look-around, and from JUMPY_GLANCE_LEVEL the glance back over the shoulder
half way home (JUMPY_GLANCE_TIME frames standing; the sim checks the feet never move during it).
The same 60 s limit and wall checks apply. The tables are copies; a static check compares them with
the GML, and checks every bark table (bark_line) has JUMPY_MAX + 1 lines of <= BARK_MAX_CHARS.

    python3 tools/search_sim.py <room> [<room> ...] --breath

pure timing checks of holding your breath (npc_listen_step / breath_step in scr_stealth), then per
wardrobe of each room (40+ random search spots per person, at the --jumpy level, default 0): of the
look-arounds that end in the wardrobe's room (its o_floor25), how many come over to listen to a
burglar hidden in it (npc_listen_try: within listen_dist, no wall or shut door on the line; then
the creep over, the listen and the walk home are simulated and wall-checked, and every listen must
start closer than NERVE_HIDE_DIST so it is a brush); and a noise right in front of the wardrobe:
how many of the people who would hear a coin there, and of searchers sent from anywhere in its
room, end up listening. Fails if the overall share is 0 (unreachable), above 50 % in the room or
10 % of all (search, wardrobe) pairs (not rare), or if a noise at the wardrobe brings under half.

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

# 1.0 nerves (end of scr_stealth.gml): copies of the GML tables, checked by nerves_static_check
JUMPY_LOOK = [3, 3.75, 4.5, 5]        # jumpy_look_time: seconds of looking around per level
JUMPY_VIEW = [10, 13, 16, 20]         # jumpy_view_extra: degrees wider cone (each side) per level
JUMPY_MAX, JUMPY_GLANCE_LEVEL, JUMPY_GLANCE_TIME = 3, 2, 30
BARK_MAX_CHARS = 28
BREATH_HOLD, BREATH_REFILL, BREATH_LEAK = 2.2, 1.5, 0.012
LISTEN_TIME, LISTEN_JUMPY, LISTEN_DIST, LISTEN_DIST_JUMPY = 1.6, 0.2, 240, 15
LISTEN_STAND, LISTEN_NEAR, LISTEN_CREEP_SPEED, LISTEN_CREEP_MAX = 28, 40, 1.2, 4
COIN_NOISE_RADIUS = 180   # scr_stealth: how far a coin landing is heard (halved through a wall)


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
        self.walls = np.zeros((self.H, self.W), bool)   # o_wall25 only (stealth_wall_on_line)
        for i, pr in R.of('o_wall25'):
            fill_id(self.walls, rect(i), True)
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

    def wall_on_line(self, x1, y1, x2, y2):
        """stealth_wall_on_line: an o_wall25 or a SHUT o_door25 on the line (1 px samples)."""
        n = max(1, int(math.ceil(math.hypot(x2 - x1, y2 - y1))))
        for k in range(n + 1):
            x = int(math.floor(x1 + (x2 - x1) * k / n))
            y = int(math.floor(y1 + (y2 - y1) * k / n))
            if not (0 <= x < self.W and 0 <= y < self.H):
                continue
            if self.walls[y, x]:
                return True
            d = int(self.solid[y, x])
            if d in self.doors and not self.doors[d]['open']:
                return True
        return False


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


def listen_dist(lvl):
    """listen_dist (scr_stealth): how far a searcher at nerve level lvl comes over to listen."""
    return LISTEN_DIST + LISTEN_DIST_JUMPY * lvl


def listen_starts(world, n, hx, hy, jumpy=0):
    """npc_listen_try (scr_stealth): the hidden burglar's box centre (hx, hy) closer than
    listen_dist(jumpy) to the searcher's, with no wall or shut door on the line (the same room)."""
    return (math.hypot(n.cx - hx, n.cy - hy) < listen_dist(jumpy)
            and not world.wall_on_line(n.cx, n.cy, hx, hy))


def search(world, cx, cy, tx, ty, jumpy=0, arrive=SEARCH_ARRIVE, info=None, hide=None):
    """One whole search from (cx, cy) to (tx, ty) and back at nerve level jumpy.
    Returns (result, frames, problem). info (a dict) gets 'look_end': where the feet centre was
    when the look-around ended (None if it never looked), and 'glances': frames spent glancing.
    arrive: SEARCH_ARRIVE, or SEARCH_ARRIVE + 20 when the spot is the hidden burglar's box.
    hide: (hx, hy), a burglar hidden there in a wardrobe the searcher did not see them climb
    into: at the end of the look npc_listen_try / npc_listen_step run (creep over, listen the
    full time - you hold your breath - and walk home). info then gets 'listen': None (no listen),
    'listened' or 'gave up' (stuck on the way further than LISTEN_NEAR), and 'listen_d': the
    distance to the burglar's box when the listening started."""
    n = Npc(world, cx, cy)
    trail = [(n.cx, n.cy)]
    phase, t, go_t, result = 'turn', int(SEARCH_REACT * FPS), 0, None
    look_time = JUMPY_LOOK[jumpy]
    glance_state, glance_t, trail_start_len, glance_frames = 0, 0, 0, 0
    if info is not None:
        info['look_end'] = None
        info['listen'] = None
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
            if left <= arrive:
                phase, t, result = 'look', 0, 'reached'
            elif n.stuck > SEARCH_STUCK_TIME * FPS or go_t > SEARCH_GO_MAX * FPS:
                if left < 48:
                    phase, t, result = 'look', 0, 'near'
                else:
                    phase, n.stuck, result = 'back', 0, 'gave up'
                    trail_start_len = len(trail)
        elif phase == 'look':
            t += 1
            if t >= look_time * FPS:
                if info is not None:
                    info['look_end'] = (n.cx, n.cy)
                if hide is not None and listen_starts(world, n, hide[0], hide[1], jumpy):
                    phase, t, n.stuck = 'creep', 0, 0          # npc_listen_try
                else:
                    phase, n.stuck = 'back', 0
                    trail_start_len = len(trail)      # stealth_search_back
        elif phase == 'creep':
            # npc_listen_step before listen_near: creeping over to the burglar's box
            t += 1
            left = n.walk(hide[0], hide[1], LISTEN_CREEP_SPEED)
            lx, ly = trail[-1]
            if math.hypot(lx - n.cx, ly - n.cy) >= SEARCH_TRAIL_STEP:
                trail.append((n.cx, n.cy))
            near = left <= LISTEN_STAND
            if not near and (n.stuck > SEARCH_STUCK_TIME * FPS or t > LISTEN_CREEP_MAX * FPS):
                near = left < LISTEN_NEAR
                if not near:
                    phase, n.stuck = 'back', 0
                    trail_start_len = len(trail)
                    if info is not None:
                        info['listen'] = 'gave up'
            if near:
                phase, t = 'listen', 0
                if info is not None:
                    info['listen_d'] = math.hypot(n.cx - hide[0], n.cy - hide[1])
        elif phase == 'listen':
            t += 1
            if t >= listen_frames(jumpy):      # held your breath: a shrug, and home
                phase, n.stuck = 'back', 0
                trail_start_len = len(trail)
                if info is not None:
                    info['listen'] = 'listened'
        elif phase == 'back':
            if not trail:
                d = math.hypot(n.cx - cx, n.cy - cy)
                if info is not None:
                    info['glances'] = glance_frames
                if d >= SEARCH_ARRIVE:
                    return result, frame, f'ended {d:.1f} px from home'
                return result, frame, None
            # jumpy_glance_step: half way home, a look over the shoulder; the feet stay put
            if glance_state == 0 and jumpy >= JUMPY_GLANCE_LEVEL and len(trail) * 2 <= trail_start_len:
                glance_state, glance_t = 1, JUMPY_GLANCE_TIME
            if glance_state == 1:
                fx, fy = n.x, n.y
                glance_t -= 1
                glance_frames += 1
                if glance_t <= 0:
                    glance_state = 2
                if (n.x, n.y) != (fx, fy):
                    return result, frame, 'the feet moved during the glance back'
                continue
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


def run(P, name, n_targets, rng, jumpy=0):
    world = World(P, name)
    probs, stats = [], {'reached': 0, 'near': 0, 'gave up': 0}
    longest, glanced = 0, 0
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
            info = {}
            result, frames, prob = search(world, cx, cy, tx, ty, jumpy, info=info)
            longest = max(longest, frames)
            if info.get('glances'):
                glanced += 1
            if result:
                stats[result] += 1
            if prob:
                probs.append(f'{kind} at ({cx:.0f},{cy:.0f}) -> ({tx:.0f},{ty:.0f}): {prob}')
    print(f'== {name}: {len(people(world.R))} people, searches reached {stats["reached"]}, '
          f'near {stats["near"]}, gave up {stats["gave up"]}'
          + (f'; jumpy {jumpy}: look {JUMPY_LOOK[jumpy]:g} s, cone +{JUMPY_VIEW[jumpy]} deg, '
             f'{glanced} glanced back, longest search {longest / FPS:.1f} s (limit 60)' if jumpy else ''))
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


# ============================================================== 1.0 nerves: static checks, --breath

def nerves_static_check(P):
    """The copied tables match the GML, and every bark table has JUMPY_MAX + 1 lines of at most
    BARK_MAX_CHARS characters. Returns a list of problems."""
    probs = []
    stealth = open(f'{P}/scripts/scr_stealth/scr_stealth.gml', encoding='utf-8').read()
    M = gml_macros(f'{P}/scripts/scr_stealth/scr_stealth.gml')
    for name, want in (('JUMPY_MAX', JUMPY_MAX), ('JUMPY_GLANCE_LEVEL', JUMPY_GLANCE_LEVEL),
                       ('JUMPY_GLANCE_TIME', JUMPY_GLANCE_TIME), ('BARK_MAX_CHARS', BARK_MAX_CHARS),
                       ('BREATH_HOLD', BREATH_HOLD), ('BREATH_REFILL', BREATH_REFILL),
                       ('BREATH_LEAK', BREATH_LEAK), ('LISTEN_TIME', LISTEN_TIME),
                       ('LISTEN_JUMPY', LISTEN_JUMPY), ('LISTEN_DIST', LISTEN_DIST),
                       ('LISTEN_DIST_JUMPY', LISTEN_DIST_JUMPY), ('LISTEN_STAND', LISTEN_STAND),
                       ('LISTEN_NEAR', LISTEN_NEAR), ('LISTEN_CREEP_SPEED', LISTEN_CREEP_SPEED),
                       ('LISTEN_CREEP_MAX', LISTEN_CREEP_MAX), ('COIN_NOISE_RADIUS', COIN_NOISE_RADIUS),
                       ('SEARCH_LOOK_TIME', JUMPY_LOOK[0]), ('SEARCH_VIEW_EXTRA', JUMPY_VIEW[0])):
        if M.get(name) != want:
            probs.append(f'{name} is {M.get(name)} in scr_stealth, the sim copies {want}')
    for fn, table in (('jumpy_look_time', JUMPY_LOOK), ('jumpy_view_extra', JUMPY_VIEW)):
        body = gml_function(stealth, fn)
        arr = re.search(r'\[([^\]]*)\]', body).group(1)
        vals = [M[v.strip()] if v.strip() in M else float(v) for v in arr.split(',')]
        if vals != [float(v) for v in table]:
            probs.append(f'{fn} is {vals} in scr_stealth, the sim copies {table}')
    body = re.sub(r'//.*', '', gml_function(stealth, 'bark_line'))
    tables = [t for t in re.findall(r'_lines\s*=\s*\[(.*?)\];', body) if t.strip()]   # not the empty start value
    if len(tables) < 5:
        probs.append(f'bark_line: {len(tables)} tables found, want 5 (start, end, sleeper end, lamp, listen)')
    n_lines = 0
    for tb in tables:
        lines = re.findall(r'"([^"]*)"', tb)
        n_lines += len(lines)
        if len(lines) != JUMPY_MAX + 1:
            probs.append(f'bark table {lines} has {len(lines)} levels, want {JUMPY_MAX + 1}')
        for ln in lines:
            if len(ln) > BARK_MAX_CHARS:
                probs.append(f'bark line "{ln}" has {len(ln)} characters (> {BARK_MAX_CHARS})')
    print(f'== nerves static check: tables match the GML, {len(tables)} bark tables, {n_lines} lines '
          f'(longest {max((len(x) for t in tables for x in re.findall(chr(34) + "([^" + chr(34) + "]*)" + chr(34), t)), default=0)}'
          f' <= {BARK_MAX_CHARS}):', 'OK' if not probs else 'see problems')
    return probs


def listen_frames(lvl):
    """npc_listen_step: frames until they give up (search_t >= (LISTEN_TIME + LISTEN_JUMPY * jumpy) * fps)."""
    return math.ceil(round((LISTEN_TIME + LISTEN_JUMPY * lvl) * FPS, 6))


def breath_listen(lvl, hold_from=None, hold_until=None, hold_s=BREATH_HOLD, trail=0):
    """One listen, frame by frame: the burglar holds Shift on frames [hold_from, hold_until)
    of the listen (None: never). Copies breath_step / breath_gasp / npc_listen_step.
    Holding only counts (drains, can gasp) while someone listens (breath_step: breath_hold =
    Shift && a listener). With trail > 0, after a shrug Shift stays held for trail more frames
    with nobody listening; a gasp then is 'gasp_after' (it would bring them straight back).
    Both orders of the player's and the person's Step are tried; returns the worse outcome:
    'shrug' (they walk away), 'check' (they open it), 'gasp_after'."""
    outcomes = []
    for player_first in (True, False):
        breath, heard, t, out = 1.0, 0.0, 0, None
        limit = listen_frames(lvl)
        gasp_after = False
        trail_left = trail
        for f in range(1, 10 * FPS):
            hold = hold_from is not None and hold_from <= f - 1 < (hold_until if hold_until is not None else 10 ** 9)
            if out == 'shrug':
                hold = True      # still holding Shift after they walked away

            def player():
                nonlocal breath, heard, gasp_after
                listening = out is None   # breath_step: holding needs a listener
                if hold and listening:
                    if breath <= 0:
                        breath = 0.35
                        heard = 1               # the gasp
                        if out == 'shrug':
                            gasp_after = True   # a gasp after they gave up: they hear it and come back
                    else:
                        breath = max(0, breath - 1 / (hold_s * FPS))
                else:
                    breath = min(1, breath + 1 / (BREATH_REFILL * FPS))
                    if listening:
                        heard += BREATH_LEAK

            def npc():
                nonlocal t, out
                if out is not None:
                    return
                t += 1
                if heard >= 1:
                    out = 'check'
                elif t >= limit:
                    out = 'shrug'
            if player_first:
                player()
                npc()
            else:
                npc()
                if out is None or out == 'shrug':
                    player()
            if out == 'check':
                break
            if out == 'shrug':
                if trail_left <= 0:
                    break
                trail_left -= 1
        outcomes.append('gasp_after' if gasp_after else out)
    for bad in ('check', 'gasp_after'):
        if bad in outcomes:
            return bad
    return outcomes[0]


def hide_spots(world):
    """(label, (cx, cy)) for every wardrobe / cabinet: the hidden burglar's feet-box centre,
    assumed right in front of (below) the middle of its foot box."""
    from reach import HIDE_KINDS
    out = []
    for i, pr in world.R.of('o_prop25'):
        key = pr.get('kind', 'sofa').strip().lower().replace(' ', '_')
        if key not in HIDE_KINDS or pr.get('no_hide', 'False') == 'True':
            continue
        x1, y1, x2, y2 = prop_foot(i, pr, world.R.cat)
        out.append((f'{key} at ({(x1 + x2) / 2:.0f},{y2:.0f})', ((x1 + x2) / 2, y2 + 1 + NPC_H / 2)))
    return out


def noise_starts(R, step=32):
    """Where people can be when a noise comes: talkers / sleepers at home, patrols every step px
    along their route (a closed loop, like stealth_patrol_step)."""
    out = []
    for i, pr in R.of('o_npc25'):
        x1, y1, x2, y2 = rect(i)
        kind = pr.get('kind', 'sleeper').strip().lower()
        if kind == 'patrol' and pr.get('route'):
            pts = [tuple(float(v) for v in p.split(',')[:2]) for p in pr['route'].split(';') if p.strip()]
            for k, (ax, ay) in enumerate(pts):
                bx, by = pts[(k + 1) % len(pts)]
                n = max(1, int(math.hypot(bx - ax, by - ay) // step))
                for j in range(n):
                    out.append((kind, ax + (bx - ax) * j / n, ay + (by - ay) * j / n))
        else:
            out.append((kind, (x1 + x2) / 2, y2 - 6))
    return out


def breath_checks(P, rooms, n_targets, rng, jumpy=0):
    probs = []
    print('== breath timing (npc_listen_step / breath_step)')
    hold_frames = round(BREATH_HOLD * FPS)
    for lvl in range(JUMPY_MAX + 1):
        lf = listen_frames(lvl)
        ok = lf <= hold_frames
        print(f'   jumpy {lvl}: listens {lf} frames ({lf / FPS:.2f} s) <= a full breath {hold_frames} frames:', 'ok' if ok else 'PROBLEM')
        if not ok:
            probs.append(f'jumpy {lvl}: the listen ({lf}) outlasts a full breath ({hold_frames})')
        r = breath_listen(lvl, hold_from=0)
        print(f'            holding from the first frame: {r}')
        if r != 'shrug':
            probs.append(f'jumpy {lvl}: holding from the first frame still gets the wardrobe opened')
        r = breath_listen(lvl, hold_from=0, trail=30)
        print(f'            holding from the first frame and 30 frames past the shrug: {r}')
        if r != 'shrug':
            probs.append(f'jumpy {lvl}: holding Shift on after the listener gave up gasps ({r})')
    need = math.ceil(1 / BREATH_LEAK)
    r = breath_listen(0)
    print(f'   never holding: {BREATH_LEAK} x {listen_frames(0)} = {BREATH_LEAK * listen_frames(0):.2f} heard'
          f' (full after {need} frames): {r}')
    if r != 'check' or BREATH_LEAK * listen_frames(0) < 1:
        probs.append('not holding at all over the shortest listen does not get the wardrobe opened')
    for late in (5, 10, 15):
        r = breath_listen(0, hold_from=late)
        print(f'   jumpy 0, holding from frame {late}: {r}')
        if r != 'shrug':
            probs.append(f'starting to hold {late} frames late at jumpy 0 gets the wardrobe opened')
    r = breath_listen(3, hold_from=0, hold_s=BREATH_HOLD - 2 / FPS)
    print(f'   a gasp (breath 2 frames short of the level-3 listen): {r}')
    if r != 'check':
        probs.append('a gasp does not lead to the check')
    r = breath_listen(1, hold_from=20, hold_until=40)
    print(f'   jumpy 1, holding frames 20-40 then breathing again: {r}')

    M = gml_macros(f'{P}/scripts/scr_score/scr_score.gml')
    hide_near = M.get('NERVE_HIDE_DIST', 56)
    if not LISTEN_NEAR < hide_near:
        probs.append(f'LISTEN_NEAR {LISTEN_NEAR} >= NERVE_HIDE_DIST {hide_near}: a listen would not be a brush')
    print(f'== listen share: searches whose look-around ends in the same room (o_floor25) as a hidden burglar,'
          f' who then come to listen (jumpy {jumpy}: box within {listen_dist(jumpy)} px, no wall or shut door between)')
    tot = dict(ends=0, inroom=0, listen_in=0, listen_all=0, noise_heard=0, noise_listen=0)
    for name in rooms:
        world = World(P, name)
        floors = [rect(i) for i, pr in world.R.of('o_floor25') if pr.get('style', '') != 'snow']

        def room_of(x, y):
            inside = [f for f in floors if f[0] <= x < f[2] and f[1] <= y < f[3]]
            return min(inside, key=lambda f: (f[2] - f[0]) * (f[3] - f[1])) if inside else None
        spots = hide_spots(world)
        ppl = people(world.R)
        runs = []       # (start, target, look_end, doors opened by then)
        for kind, cx, cy in ppl:
            tries, targets = 0, []
            while len(targets) < n_targets and tries < 4000:
                tries += 1
                a, r = rng.uniform(0, 2 * math.pi), rng.uniform(40, 300)
                tx, ty = cx + r * math.cos(a), cy + r * math.sin(a)
                if not world.ids_at(tx - NPC_W / 2, ty - NPC_H / 2):
                    targets.append((tx, ty))
            for tx, ty in targets:
                for d in world.doors.values():
                    d['open'] = False
                info = {}
                search(world, cx, cy, tx, ty, jumpy, info=info)
                if info.get('look_end'):
                    runs.append(((cx, cy), (tx, ty), info['look_end']))
        print(f'   {name}: {len(ppl)} people, {len(runs)} looks ended')
        for label, (hx, hy) in spots:
            home = room_of(hx, hy)
            inroom = listen_in = listen_all = gave_up = 0
            dmax = 0
            for (cx, cy), (tx, ty), (ex, ey) in runs:
                same = room_of(ex, ey) == home
                inroom += same
                if math.hypot(ex - hx, ey - hy) >= listen_dist(jumpy):
                    continue
                for d in world.doors.values():
                    d['open'] = False
                info = {}
                _, _, prob = search(world, cx, cy, tx, ty, jumpy, info=info, hide=(hx, hy))
                if prob:
                    probs.append(f'{name} {label}: listening searcher from ({cx:.0f},{cy:.0f}): {prob}')
                if info['listen'] is None:
                    continue
                listen_all += 1
                listen_in += same
                if info['listen'] == 'gave up':
                    gave_up += 1
                else:
                    dmax = max(dmax, info['listen_d'])
                    if info['listen_d'] >= hide_near:
                        probs.append(f'{name} {label}: listened {info["listen_d"]:.0f} px away (>= NERVE_HIDE_DIST)')
            # a coin landing right in front of the wardrobe: everyone who hears it comes to look
            heard = came = 0
            for kind, cx, cy in noise_starts(world.R):
                reach = COIN_NOISE_RADIUS * (0.5 if world.wall_on_line(hx, hy, cx, cy) else 1)
                if math.hypot(hx - cx, hy - cy) >= reach:
                    continue
                heard += 1
                for d in world.doors.values():
                    d['open'] = False
                info = {}
                _, _, prob = search(world, cx, cy, hx, hy, jumpy, arrive=SEARCH_ARRIVE + 20, info=info, hide=(hx, hy))
                if prob:
                    probs.append(f'{name} {label}: coin searcher from ({cx:.0f},{cy:.0f}): {prob}')
                came += info['listen'] == 'listened'
            # a noise right in front of the wardrobe (a footstep just before climbing in), heard by
            # someone standing anywhere in its room (every 32 px, within 300 px): do they listen?
            sent = sent_listen = 0
            if home is not None:
                for sy in range(int(home[1]) + 16, int(home[3]) - 8, 32):
                    for sx in range(int(home[0]) + 16, int(home[2]) - 8, 32):
                        if math.hypot(hx - sx, hy - sy) > 300 or world.ids_at(sx - NPC_W / 2, sy - NPC_H / 2):
                            continue
                        sent += 1
                        for d in world.doors.values():
                            d['open'] = False
                        info = {}
                        _, _, prob = search(world, sx, sy, hx, hy, jumpy, arrive=SEARCH_ARRIVE + 20, info=info, hide=(hx, hy))
                        if prob:
                            probs.append(f'{name} {label}: searcher from ({sx},{sy}) in its room: {prob}')
                        sent_listen += info['listen'] == 'listened'
            tot['ends'] += len(runs)
            tot['inroom'] += inroom
            tot['listen_in'] += listen_in
            tot['listen_all'] += listen_all
            tot['noise_heard'] += heard
            tot['noise_listen'] += came
            tot['room_sent'] = tot.get('room_sent', 0) + sent
            tot['room_listen'] = tot.get('room_listen', 0) + sent_listen
            share = 100 * listen_in / max(1, inroom)
            print(f'      {label}: {listen_in}/{inroom} looks in its room ({share:.0f} %) come to listen'
                  f' ({listen_all}/{len(runs)} of all, {gave_up} stuck on the way, closest listen spot <= {dmax:.0f} px);'
                  f' a coin right there: {came} of the {heard} who hear it listen'
                  f'; a noise there brings {sent_listen} of {sent} searchers from its room to listen')
    if tot['ends'] == 0 or tot['inroom'] == 0:
        probs.append('the listen share report is empty: no (search, wardrobe) pairs were simulated')
    share_in = 100 * tot['listen_in'] / max(1, tot['inroom'])
    share_all = 100 * tot['listen_all'] / max(1, tot['ends'])
    share_coin = 100 * tot['noise_listen'] / max(1, tot['noise_heard'])
    share_room = 100 * tot['room_listen'] / max(1, tot['room_sent'])
    print(f'   overall: {share_in:.1f} % of looks ending in the wardrobe\'s room come to listen'
          f' ({tot["listen_in"]}/{tot["inroom"]}); {share_all:.1f} % of all (search, wardrobe) pairs;'
          f' a coin at the wardrobe: {share_coin:.0f} % of those who hear it ({tot["noise_listen"]}/{tot["noise_heard"]});'
          f' a noise at the wardrobe: {share_room:.0f} % of searchers from its room ({tot["room_listen"]}/{tot["room_sent"]})')
    if tot['listen_in'] == 0 or tot['listen_all'] == 0:
        probs.append('the listen share is 0 %: Hold Your Breath can never happen')
    if share_in > 50 or share_all > 10:
        probs.append(f'the listen is not rare: {share_in:.1f} % in the room, {share_all:.1f} % of all pairs')
    if (tot['noise_heard'] and share_coin < 50) or share_room < 50:
        probs.append(f'a noise at the wardrobe brings only {share_coin:.0f} % of the coin\'s hearers /'
                     f' {share_room:.0f} % of searchers from its room to listen')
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
    jumpy = 0
    if '--jumpy' in args:
        k = args.index('--jumpy')
        jumpy = int(args[k + 1])
        del args[k:k + 2]
        if not 0 <= jumpy <= JUMPY_MAX:
            sys.exit(f'--jumpy must be 0..{JUMPY_MAX}')
    do_breath = False
    if '--breath' in args:
        do_breath = True
        args.remove('--breath')
    P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    rng = np.random.default_rng(7)
    ok = all([run(P, r, n, rng, jumpy) for r in args])
    nprobs = nerves_static_check(P)
    if do_breath:
        # No rooms named: still report every wardrobe of the 5 houses + test25 (never an empty pass)
        breath_rooms = args or ['h_cottage', 'h_bungalow', 'h_townhouse', 'h_apartment', 'h_mansion', 'test25']
        nprobs += breath_checks(P, breath_rooms, max(n, 40), np.random.default_rng(11), jumpy)
    for p in nprobs:
        print('   PROBLEM', p)
    ok = ok and not nprobs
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
