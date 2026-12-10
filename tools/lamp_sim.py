"""Lights Out (0.9): which lamps the burglar can switch off, who notices, and who relights them.

    python3 tools/lamp_sim.py [<room> ...]

With no room, the six houses: test25 h_cottage h_bungalow h_townhouse h_apartment h_mansion.

For every switchable lamp (lamp_switchable in scr_security: an o_prop25 / o_decor25 floor lamp,
table lamp or wall sconce whose light is electric and does not flicker) it prints:
  * its kind, the middle of its pool of light (x, y) and the floor point in front of it
    (lamp_seen_x / lamp_seen_y: the pool, never above the front edge of the lamp's foot box or
    of the furniture it stands on, and pushed down out of any wall or furniture foot) -
    the point people look at, walk to and relight from,
  * how many walkable floor cells (8 px feet grid, tools/light_bands.py) change light band when
    only this lamp is off,
  * the people who would notice it dark (npc_notice_step in scr_stealth): talkers from their
    spot facing `facing` (and their glance direction `look_dir`), patrols from every route point
    facing the way they arrive and the way they leave, and every 16 px along each leg of the
    route facing the way they walk (the first such view is used for the search). A sleeper only notices once woken, so
    sleepers are not listed. The lamp must be within STEALTH_VIEW_RANGE, inside the cone
    (STEALTH_VIEW_HALF, nothing extra: they are not searching) and the line to the floor point
    must not be blocked (lamp_line_blocked: walls, furniture feet, safes; every door open; the
    lamp's own furniture, furniture the floor point lies on and anything the eye stands in do
    not count; a wall (o_wall25) always counts),
  * for each noticer a whole "lamp" search to the pool, frame by frame, with the walker of
    tools/search_sim.py (copies of stealth_npc_walk / stealth_npc_blocked; doors start shut):
    "relight" when they end up within LAMP_RELIGHT_REACH of the floor point with no wall or shut
    door between (npc_relight_step: they wait LAMP_RELIGHT_WAIT frames, switch it on and look
    around), "free darkness" when they give up on the way, stop too far from it or behind a wall.
Exit code 1 if a lamp's floor point lies inside a wall (o_wall25), if any noticer's search overlaps a wall / furniture / shut door or does not get
home within 60 s (the same rules as search_sim.py), or if a static check of the GML fails:
  * lamp_toggle checks lamp_switchable (which needs mains and no flicker) before it touches a
    light, and lamp_relight only switches on a lamp that is off,
  * npc_notice_step returns at once during the alarm (global.alarm_on).
Ends with a summary per house: lamps, noticed by someone, relightable.
Needs numpy.
"""
import sys, os, math, re
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from reach import RoomData, rect, prop_foot, safe_rect, gm_round, S25
from search_sim import (World, Npc, gml_macros, gml_function, FPS, NPC_W, NPC_H, SEARCH_SPEED,
                        SEARCH_BACK_SPEED, SEARCH_REACT, SEARCH_LOOK_TIME, SEARCH_STUCK_TIME,
                        SEARCH_GO_MAX, SEARCH_ARRIVE, SEARCH_TRAIL_STEP)
from light_bands import room_lamps, walkable, light_map, band_of

ROOMS = ['test25', 'h_cottage', 'h_bungalow', 'h_townhouse', 'h_apartment', 'h_mansion']
DIRS = {'right': 0, 'up': 90, 'left': 180, 'down': 270}   # stealth_dir_angle


def point_direction(x1, y1, x2, y2):
    """GameMaker's point_direction: degrees, 0 = right, 90 = up (y grows downwards)."""
    return math.degrees(math.atan2(-(y2 - y1), x2 - x1)) % 360


def angle_difference(a, b):
    return (a - b + 180) % 360 - 180


def seg_hits_rect(x1, y1, x2, y2, r):
    """Does the segment touch the rectangle (Liang-Barsky)? Like collision_line with bboxes."""
    rx1, ry1, rx2, ry2 = r
    dx, dy = x2 - x1, y2 - y1
    t0, t1 = 0.0, 1.0
    for p, q in ((-dx, x1 - rx1), (dx, rx2 - x1), (-dy, y1 - ry1), (dy, ry2 - y1)):
        if p == 0:
            if q < 0:
                return False
        else:
            t = q / p
            if p < 0:
                t0 = max(t0, t)
            else:
                t1 = min(t1, t)
            if t0 > t1:
                return False
    return True


def inside(x, y, r):
    return r[0] <= x <= r[2] and r[1] <= y <= r[3]


def blockers(R):
    """Every o_wall the sight line can hit (doors open, so no doors): (rect, placed rect, is a
    wall)."""
    out = []
    for i, pr in R.of('o_wall25'):
        out.append((rect(i), None, True))
    for i, pr in R.of('o_prop25'):
        out.append((prop_foot(i, pr, R.cat), rect(i), False))
    for i, pr in R.of('o_safe'):
        out.append((safe_rect(i), None, False))
    for i, pr in R.of('o_stash25'):
        out.append((rect(i), None, False))
    return out


def prop_arts(R):
    """(art rect, foot rect) of every o_prop25 (style25_prop_create: art centred on the placed
    rect, standing on its bottom edge rounded to an art pixel)."""
    out = []
    for i, pr in R.of('o_prop25'):
        x1, y1, x2, y2 = rect(i)
        key = pr.get('kind', 'sofa').strip().lower().replace(' ', '_')
        w, h, foot = R.cat.get(key, R.cat['table'])
        ax = gm_round((x1 + x2) / 2 / S25) * S25
        ay = gm_round(y2 / S25) * S25
        art_x1 = ax - (w // 2) * S25
        out.append(((art_x1, ay - h * S25, art_x1 + w * S25, ay), prop_foot(i, pr, R.cat), (x1, y1, x2, y2)))
    return out


def seen_point(lx, ly, placed, walls, arts):
    """lamp_seen_x / lamp_seen_y (scr_security): the pool, but never above the front edge of the
    lamp's foot box (style25_prop_create puts its bottom at the placed rect's bottom, rounded to
    an art pixel) or of the o_prop25 whose art holds the lamp's foot (a nightstand), then pushed
    down past every wall / furniture foot it still lies in (at most 4)."""
    foot_y2 = gm_round(placed[3] / S25) * S25
    ly = max(ly, foot_y2 + 1)
    for art, foot, pl in arts:   # the furniture a table lamp stands on: in front of it
        if pl != placed and inside(lx, foot_y2, art):
            ly = max(ly, foot[3] + 1)
    for _ in range(4):
        hit = [r for r, _p, _w in walls if inside(lx, ly, r)]
        if not hit:
            break
        ly = hit[0][3] + 1
    return lx, ly


def lamp_line_blocked(walls, ex, ey, lx, ly, own):
    """lamp_line_blocked (scr_security) to the floor point (lx, ly): own = the placed rect of the
    lamp's own o_prop25. A wall is never skipped at the lamp's end."""
    for r, placed, is_wall in walls:
        if own is not None and placed == own:
            continue
        if inside(ex, ey, r) or (not is_wall and inside(lx, ly, r)):
            continue
        if seg_hits_rect(ex, ey, lx, ly, r):
            return True
    return False


def wall_on_line(world_walls, world, x1, y1, x2, y2):
    """stealth_wall_on_line: an o_wall25 or a shut door between the two points."""
    for r in world_walls:
        if seg_hits_rect(x1, y1, x2, y2, r):
            return True
    for d in world.doors.values():
        if not d['open'] and seg_hits_rect(x1, y1, x2, y2, d['rect']):
            return True
    return False


def watchers(R):
    """(label, kind, home x, home y, [(eye x, eye y, facing degrees), ...]) for every talker and
    patrol (o_npc25 Create: feet 22 x 12 at the block's bottom middle)."""
    out = []
    for n, (i, pr) in enumerate(R.of('o_npc25')):
        kind = pr.get('kind', 'sleeper').strip().lower()
        x1, y1, x2, y2 = rect(i)
        cx, cy = (x1 + x2) / 2, y2 - 6
        label = f'{kind}#{n}'
        if kind == 'talker':
            views = [(cx, cy, DIRS.get(pr.get('facing', 'down').strip().lower(), 270))]
            ld = pr.get('look_dir', '').strip().lower()
            if ld in DIRS:
                views.append((cx, cy, DIRS[ld]))
            out.append((label, kind, cx, cy, views))
        elif kind == 'patrol' and pr.get('route'):
            pts = []
            for part in pr['route'].split(';'):
                nums = [v for v in part.split(',') if v.strip()]
                if len(nums) >= 2:
                    pts.append((float(nums[0]), float(nums[1])))
            views = []
            for k, (px, py) in enumerate(pts):
                if len(pts) < 2:
                    break
                prev = pts[k - 1]
                nxt = pts[(k + 1) % len(pts)]
                if (prev[0], prev[1]) != (px, py):
                    views.append((px, py, point_direction(prev[0], prev[1], px, py)))   # arriving
                if (nxt[0], nxt[1]) != (px, py):
                    leave = point_direction(px, py, nxt[0], nxt[1])
                    views.append((px, py, leave))     # leaving
                    # and every 16 px along the way to the next point, facing the way they walk
                    seg = math.hypot(nxt[0] - px, nxt[1] - py)
                    for k2 in range(1, int(seg // 16)):
                        f = k2 * 16 / seg
                        views.append((px + (nxt[0] - px) * f, py + (nxt[1] - py) * f, leave))
            out.append((label, kind, pts[0][0], pts[0][1], views))
    return out


def lamp_search(world, wall_rects, sx, sy, home_x, home_y, tx, ty, reach, wait):
    """One "lamp" search from (sx, sy) to the floor point (tx, ty) and back to (sx, sy), like
    stealth_search_step with npc_relight_step. Returns (outcome, frames, problem)."""
    for d in world.doors.values():
        d['open'] = False   # every search starts with the doors shut
    n = Npc(world, sx, sy)
    trail = [(n.cx, n.cy)]
    phase, t, go_t, outcome, relight_t = 'turn', int(SEARCH_REACT * FPS), 0, 'gave up', 0
    for frame in range(60 * FPS):
        bad = world.ids_at(n.x, n.y) - n.ignore
        if bad:
            kinds = sorted({world.things.get(b, 'edge') for b in bad})
            return outcome, frame, f'feet box inside {kinds} at ({n.cx:.0f},{n.cy:.0f})'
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
            arrived = left <= SEARCH_ARRIVE
            if not arrived and (n.stuck > SEARCH_STUCK_TIME * FPS or go_t > SEARCH_GO_MAX * FPS):
                if left < 48:
                    arrived = True
                else:
                    phase, n.stuck, outcome = 'back', 0, 'gave up'
            if arrived:
                phase, t, relight_t = 'look', 0, 0
                d = math.hypot(n.cx - tx, n.cy - ty)
                if d > reach:
                    outcome = f'too far ({d:.0f} px)'
                elif wall_on_line(wall_rects, world, n.cx, n.cy, tx, ty):
                    outcome = f'behind a wall ({d:.0f} px)'
                else:
                    outcome = 'relight'
        elif phase == 'look':
            if outcome == 'relight' and relight_t < wait:
                relight_t += 1
                continue
            t += 1
            if t >= SEARCH_LOOK_TIME * FPS:
                phase, n.stuck = 'back', 0
        elif phase == 'back':
            if not trail:
                d = math.hypot(n.cx - sx, n.cy - sy)
                if d >= SEARCH_ARRIVE:
                    return outcome, frame, f'ended {d:.1f} px from home'
                return outcome, frame, None
            bx, by = trail[-1]
            away = n.walk(bx, by, SEARCH_BACK_SPEED)
            if away <= SEARCH_BACK_SPEED or n.stuck > SEARCH_STUCK_TIME * FPS:
                trail.pop()
                n.stuck = 0
    return outcome, 60 * FPS, 'did not get home within 60 s'


def static_checks(P):
    probs = []
    sec = open(f'{P}/scripts/scr_security/scr_security.gml', encoding='utf-8').read()
    st = open(f'{P}/scripts/scr_stealth/scr_stealth.gml', encoding='utf-8').read()
    strip = lambda b: re.sub(r'//.*', '', b)
    sw = strip(gml_function(sec, 'lamp_switchable'))
    if '.mains' not in sw or '.flicker' not in sw:
        probs.append('lamp_switchable does not check mains and flicker')
    tg = strip(gml_function(sec, 'lamp_toggle'))
    a = tg.find('lamp_switchable(_prop)')
    b = min([k for k in (tg.find('intensity'), tg.find('power_now'), tg.find('lamp_switch_on('), tg.find('with (')) if k >= 0] or [len(tg)])
    if a < 0 or a > b or 'return' not in tg[a:b]:
        probs.append('lamp_toggle touches a light before checking lamp_switchable')
    rl = strip(gml_function(sec, 'lamp_relight'))
    if '.lamp_off' not in rl.split('lamp_switch_on(')[0]:
        probs.append('lamp_relight does not check lamp_off before switching on')
    ns = strip(gml_function(st, 'npc_notice_step'))
    first = ns.strip('{ \n\t').split(';')[0]
    if 'global.alarm_on' not in first or 'return' not in first:
        probs.append('npc_notice_step does not return at once on global.alarm_on')
    return probs


def run(P, name, M):
    R = RoomData(P, name)
    world = World(P, name)
    walls = blockers(R)
    wall_rects = [r for r, placed, is_wall in walls if is_wall]
    arts = prop_arts(R)
    lamps = room_lamps(R, P)
    xs, ys, _ = walkable(R)
    base, _ = light_map(R, P, xs, ys)
    base_band = band_of(base)
    people = watchers(R)
    rng_v, half = M['STEALTH_VIEW_RANGE'], M['STEALTH_VIEW_HALF']
    reach, wait = M['LAMP_RELIGHT_REACH'], int(M['LAMP_RELIGHT_WAIT'])
    print(f'== {name}: {len(lamps)} switchable lamps, {len(people)} talkers / patrols '
          f'(range {rng_v:g} px, cone +-{half:g} deg, relight within {reach:g} px after {wait} frames)')
    probs, noticed, relit = [], 0, 0
    for kind, px, py, rad, strength, placed, obj in lamps:
        off, _ = light_map(R, P, xs, ys, skip=(px, py))
        changed = int((band_of(off) != base_band).sum())
        own = placed if obj == 'o_prop25' else None
        lx, ly = seen_point(px, py, placed, walls, arts)
        if any(inside(lx, ly, r) for r in wall_rects):
            probs.append(f'{name}: {kind} ({px:.0f},{py:.0f}): its floor point ({lx:.0f},{ly:.0f}) lies inside a wall')
        seen_by = []
        for label, pkind, hx, hy, views in people:
            for ex, ey, face in views:
                d = math.hypot(lx - ex, ly - ey)
                if d > rng_v:
                    continue
                if abs(angle_difference(face, point_direction(ex, ey, lx, ly))) > half:
                    continue
                if lamp_line_blocked(walls, ex, ey, lx, ly, own):
                    continue
                seen_by.append((label, ex, ey, face, d))
                break   # one view per person is enough
        print(f'   {kind:11s} pool ({px:.0f},{py:.0f}) floor ({lx:.0f},{ly:.0f})  {changed:4d} floor cells '
              f'change band; noticed by {len(seen_by)}')
        any_relight = False
        for label, ex, ey, face, d in seen_by:
            outcome, frames, prob = lamp_search(world, wall_rects, ex, ey, ex, ey, lx, ly, reach, wait)
            if outcome == 'relight':
                any_relight = True
                text = 'relight'
            else:
                text = f'free darkness ({outcome})'
            print(f'      {label:10s} from ({ex:.0f},{ey:.0f}) facing {face:5.1f}, {d:5.1f} px: {text}, '
                  f'home after {frames / FPS:4.1f} s')
            if prob:
                probs.append(f'{name}: {label} -> lamp ({lx:.0f},{ly:.0f}): {prob}')
        noticed += bool(seen_by)
        relit += any_relight
    print(f'   summary {name}: lamps {len(lamps)}, noticed by someone {noticed}, relightable {relit}')
    return probs, (len(lamps), noticed, relit)


def main():
    P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    rooms = sys.argv[1:] or ROOMS
    M = gml_macros(f'{P}/scripts/scr_stealth/scr_stealth.gml')
    M.update(gml_macros(f'{P}/scripts/scr_security/scr_security.gml'))
    probs, summary = [], {}
    for name in rooms:
        p, s = run(P, name, M)
        probs += p
        summary[name] = s
    print()
    print(f'{"house":12s} {"lamps":>5s} {"noticed":>8s} {"relightable":>12s}')
    for name, (n, s, r) in summary.items():
        flag = '' if r > 0 else '   <- no lamp that is both noticed and relit'
        print(f'{name:12s} {n:5d} {s:8d} {r:12d}{flag}')
    sp = static_checks(P)
    print('== static: lamp_toggle only switches lamp_switchable lights (mains, no flicker); '
          'npc_notice_step returns on global.alarm_on:', 'OK' if not sp else 'see problems')
    probs += sp
    for p in probs:
        print('   PROBLEM', p)
    print('OK' if not probs else 'PROBLEMS')
    sys.exit(0 if not probs else 1)


if __name__ == '__main__':
    main()
