"""The final seconds of the alarm (1.0): checks the countdown beats, the tick pitches, the siren
ramp and where the big slamming digit goes on the HUD, without GameMaker.

    python3 tools/alarm_sim.py     # prints the tables, exit 1 if a check fails

A frame-by-frame Python copy of security_alarm_step + security_alarm_beat (scripts/scr_security)
and of the siren pitch in audio_step (scripts/scr_audio). The numbers are read from the ALARM_*
macros in the GML, so the sim follows them. Doubles in Python are GML's doubles, so the float
steps (1 / 60 per frame) and ceil() behave the same.

It checks (exit code 1 if any fails):
  1 for alarms of 10, 6, 12, 5.5, 5, 4 and 3 s at 60 fps, with and without hitstop gaps (End Step skipped
    while juice_frozen): every whole second 5..1 the alarm reaches is ONE beat, in order, never a
    beat at 0; before the first beat the previous whole second counts as ALARM_FINAL + 1, so a
    5 s alarm beats 5..1 (5 on its first step) and a 3 s one 3..1;
    the bust frame is the same as without the beat code;
  2 the tick pitch rises 1.0 (beat 5) .. 1.6 (beat 1); the last beat shakes harder;
  3 the siren pitch is 1 until ALARM_SIREN_RAMP s are left, then rises in a straight line to
    ALARM_SIREN_PITCH at 0, and is set back to 1 once the siren stops;
  4 the digit at its biggest (ALARM_DIGIT_PX x 1.6, centred ALARM_DIGIT_DY below the alarm panel)
    overlaps none of the HUD rectangles of tools/getaway_sim.py's HUD check (copied below), the
    alarm panel or the SNEAKING panel. The getaway stamp is never on screen with it: o_stealth25's
    Draw GUI exits on stealth_paused, which is true during the getaway beat (checked in the GML);
  5 static: the GML has the beat code, the pitch ramp, the heartbeat force and pulse.
"""
import os, re, sys, math

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from results_sim import text_box   # text sizes from the game's font (or an estimate)

P = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FPS = 60
PROBLEMS = []


def check(ok, text):
    if not ok:
        PROBLEMS.append(text)
        print('   FAIL ' + text)


def read(rel):
    return open(os.path.join(P, rel)).read()


SEC = read('scripts/scr_security/scr_security.gml')
AUD = read('scripts/scr_audio/scr_audio.gml')


def macro(name, src=SEC):
    m = re.search(r'#macro\s+' + name + r'\s+([\d.]+)', src)
    assert m, f'macro {name} not found'
    return float(m.group(1))


ALARM_FINAL = macro('ALARM_FINAL')
ALARM_SIREN_RAMP = macro('ALARM_SIREN_RAMP')
ALARM_SIREN_PITCH = macro('ALARM_SIREN_PITCH')
ALARM_DIGIT_PX = macro('ALARM_DIGIT_PX')
ALARM_DIGIT_DY = macro('ALARM_DIGIT_DY')
ALARM_DIGIT_SLAM = macro('ALARM_DIGIT_SLAM')
ALARM_BEAT_SHAKE = macro('ALARM_BEAT_SHAKE')
ALARM_LAST_SHAKE = macro('ALARM_LAST_SHAKE')


def lerp(a, b, t):
    return a + (b - a) * t


def run(length, frozen=lambda f: False, beats_on=True):
    """security_alarm_start + security_alarm_step every End Step (skipped while frozen).
    Returns (bust frame, [(frame, beat, tick pitch, shake, timer)], siren pitch per frame)."""
    timer = length          # security_alarm_start: global.alarm_timer = security_alarm_time()
    beat, beat_t = 0, 999
    beats, siren = [], []
    f = 0
    while True:
        f += 1
        if f > 100 * FPS:
            return None, beats, siren
        if frozen(f):        # o_stealth25 End Step: if (juice_frozen()) exit;
            if siren:
                siren.append(siren[-1])   # audio_step still runs: the timer did not move
            continue
        was = ALARM_FINAL + 1 if beat == 0 else math.ceil(timer)
        timer -= 1 / FPS
        now = math.ceil(timer)
        beat_t += 1
        if beats_on and now < was and 1 <= now <= ALARM_FINAL:
            beat, beat_t = now, 0
            k = (ALARM_FINAL - now) / (ALARM_FINAL - 1)
            beats.append((f, now, lerp(1.0, 1.6, k), ALARM_LAST_SHAKE if now == 1 else ALARM_BEAT_SHAKE, timer))
        if timer <= 0:
            return f, beats, siren   # stealth_bust: the siren stops (audio_step's else branch)
        # audio_step (o_game Step, next frame, but with this timer): the siren's pitch
        ramp = min(1, max(0, (ALARM_SIREN_RAMP - timer) / ALARM_SIREN_RAMP))
        siren.append((timer, lerp(1, ALARM_SIREN_PITCH, ramp)))


def beat_checks():
    print('== 1-3 beats, tick pitches, siren ramp (60 fps)')
    gaps = {
        'no hitstop': lambda f: False,
        'hitstops': lambda f: (f % 47) < 4 or 300 <= f < 312,   # 4-frame stops every 47 frames, one long one
    }
    for length in (10, 6, 12, 5.5, 5.0, 4.0, 3):
        for gname, frozen in gaps.items():
            bust, beats, siren = run(length, frozen)
            bust0, beats0, _ = run(length, frozen, beats_on=False)
            check(bust == bust0 and beats0 == [], f'{length} s, {gname}: the bust frame moved ({bust} vs {bust0})')
            want = list(range(min(int(ALARM_FINAL), math.ceil(length - 1 / FPS)), 0, -1))
            got = [b[1] for b in beats]
            check(got == want, f'{length} s, {gname}: beats {got}, expected {want}')
            check(all(b[1] >= 1 for b in beats), f'{length} s, {gname}: a beat at 0')
            for fr, n, pitch, shake, t in beats:
                # the beat comes on the frame the whole seconds left drop to n: n - 1 < t <= n
                check(n - 1 < t <= n + 1e-9, f'{length} s: beat {n} at {t:.4f} s left')
                check(abs(pitch - lerp(1.0, 1.6, (ALARM_FINAL - n) / (ALARM_FINAL - 1))) < 1e-9, f'beat {n}: pitch {pitch}')
            pitches = [b[2] for b in beats]
            check(pitches == sorted(pitches), f'{length} s: tick pitches do not rise: {pitches}')
            if beats:
                check(beats[-1][3] == ALARM_LAST_SHAKE and all(b[3] == ALARM_BEAT_SHAKE for b in beats[:-1]),
                      f'{length} s: shakes {[b[3] for b in beats]}')
            # siren: 1 while ALARM_SIREN_RAMP s or more are left, then linear up to ALARM_SIREN_PITCH at 0
            for t, sp in siren:
                want_p = 1.0 if t >= ALARM_SIREN_RAMP else 1 + (ALARM_SIREN_PITCH - 1) * (ALARM_SIREN_RAMP - t) / ALARM_SIREN_RAMP
                if abs(sp - want_p) > 1e-9:
                    check(False, f'{length} s: siren pitch {sp:.4f} at {t:.3f} s left, expected {want_p:.4f}')
                    break
            pitches_s = [sp for t, sp in siren]
            check(pitches_s and pitches_s[-1] > ALARM_SIREN_PITCH - 0.01 and max(pitches_s) <= ALARM_SIREN_PITCH + 1e-9,
                  f'{length} s: the siren does not end near {ALARM_SIREN_PITCH}')
            check(all(b >= a - 1e-12 for a, b in zip(pitches_s, pitches_s[1:])), f'{length} s: the siren pitch goes down')
            # stopped (busted / escaped / getaway): audio_step's else branch sets it back to 1
            # (a static check in part 5: the GML copy has no state to simulate)
            print(f'   {length:4g} s  {gname:10s}  bust frame {bust:4d}  beats '
                  + ', '.join(f'{n}@{fr}(x{p:.2f})' for fr, n, p, s, tt in beats)
                  + f'   siren {siren[0][1]:.2f} -> {siren[-1][1]:.3f}, then 1 (stopped)')
    # The straight line: at 1.5 s left the siren is half way
    ramp_half = lerp(1, ALARM_SIREN_PITCH, min(1, max(0, (ALARM_SIREN_RAMP - ALARM_SIREN_RAMP / 2) / ALARM_SIREN_RAMP)))
    check(abs(ramp_half - (1 + ALARM_SIREN_PITCH) / 2) < 1e-9, 'the siren ramp is not linear')


def overlap(a, b):
    return a[0] < b[2] and b[0] < a[2] and a[1] < b[3] and b[1] < a[3]


def grow(b, d):
    return (b[0] - d, b[1] - d, b[2] + d, b[3] + d)


def hud_checks():
    print('== 4 HUD: the slamming digit (1920 x 1080, at its biggest)')
    gw = 1920
    cx = gw / 2
    # --- copied from tools/getaway_sim.py hud_checks (keep in step with it)
    loot_x2 = 106 + text_box(0, 0, '$99,999', 46, 'l')[2] + 26
    toast_w = text_box(0, 0, 'SPEEDY lost: slower than par 3:20', 20, 'l')[2]
    stamp_px = 28 * 1.6
    rects = [
        ('loot panel', (24, 20, loot_x2, 92)),
        ('loot bar', (22, 102, 286, 118)),
        ('WIN label', text_box(24 + round(260 * 0.5) + 5, 111, 'WIN', 10, 'l')),
        ('loot text', text_box(24, 132, '$19,120 / $19,120', 18, 'l')),
        ('chips', (24, 146, 256, 186)),
        ('SPEEDY countdown', text_box(24 + 3 * 48 + 20, 198, '0:29', 14, 'c')),
        ('chip message', (24, 214, 24 + toast_w + 28, 248)),
        ('stamp HOUSE CLEARED', grow(text_box(24, 290, 'HOUSE CLEARED', stamp_px, 'l'), 2)),
        ('stamp BIG SCORE', grow(text_box(24, 290, 'BIG SCORE - GET OUT', stamp_px, 'l'), 2)),
        ('getaway stamp', grow(text_box(gw / 2, 300, 'ESCAPED  12.0 s TO SPARE', 40 * 1.6, 'c'), 2)),
        ('eye meter panel', (gw / 2 - 266, 24, gw / 2 + 190 + 8 + 118 * 2 + 8, 88)),
    ]
    # --- o_stealth25 Draw GUI: the alarm panel at _below = 96, then SNEAKING at 96 + 72
    panel_y = 96
    rects.append(('alarm panel', (cx - 150, panel_y, cx + 150, panel_y + 64)))
    rects.append(('SNEAKING panel', (cx - 86, panel_y + 72, cx + 86, panel_y + 72 + 36)))
    never_together = {'getaway stamp'}   # Draw GUI exits during the getaway beat (checked below)
    worst = None
    for n in range(1, int(ALARM_FINAL) + 1):
        d = text_box(cx, panel_y + ALARM_DIGIT_DY, str(n), ALARM_DIGIT_PX * 1.6, 'c')
        off = max(1, ALARM_DIGIT_PX * 1.6 * 0.07)   # ui_text_shadow's drop shadow
        d = (d[0], d[1], d[2] + off, d[3] + off)
        worst = d if worst is None else (min(worst[0], d[0]), min(worst[1], d[1]), max(worst[2], d[2]), max(worst[3], d[3]))
    for name, b in rects:
        if name in never_together:
            continue
        check(not overlap(worst, b), f'the alarm digit {tuple(round(v) for v in worst)} overlaps "{name}" {tuple(round(v) for v in b)}')
    check(0 <= worst[1] and worst[3] <= 1080, 'the alarm digit leaves the screen')
    print(f'   digit (1.6x, with shadow)  x {round(worst[0])}-{round(worst[2])}  y {round(worst[1])}-{round(worst[3])}')
    # the getaway stamp: never at the same time
    draw = read('objects/o_stealth25/Draw_64.gml')
    first = [ln for ln in draw.splitlines() if ln.strip() and not ln.strip().startswith('//')][0]
    check(first.strip() == 'if (stealth_paused()) exit;', f'o_stealth25 Draw GUI does not start with the stealth_paused exit: {first!r}')
    st = read('scripts/scr_stealth/scr_stealth.gml')
    sp = st[st.index('function stealth_paused'):]
    sp = sp[:sp.index('\n}')]
    check('if (getaway_active()) return true;' in sp, 'stealth_paused is not true during the getaway beat')
    print('   the getaway stamp never shows with it: Draw GUI exits on stealth_paused (getaway_active)')


def static_checks():
    print('== 5 static checks (GML)')
    step = SEC[SEC.index('function security_alarm_step'):]
    step = step[:step.index('\n}')]
    check('var _was = (global.alarm_beat == 0) ? ALARM_FINAL + 1 : ceil(global.alarm_timer);' in step and 'var _now = ceil(global.alarm_timer);' in step,
          'security_alarm_step: no _was / _now')
    check(step.index('var _was =') < step.index('global.alarm_timer -= 1') < step.index('_now = ceil'),
          'security_alarm_step: _was / _now not round the subtraction')
    check('if (_now < _was && _now >= 1 && _now <= ALARM_FINAL) security_alarm_beat(_now);' in step,
          'security_alarm_step: the beat test changed (the sim copies it)')
    beat = SEC[SEC.index('function security_alarm_beat'):]
    beat = beat[:beat.index('\n}')]
    check('lerp(1.0, 1.6, _k)' in beat and '(ALARM_FINAL - _now) / (ALARM_FINAL - 1)' in beat, 'security_alarm_beat: tick pitch changed')
    start = SEC[SEC.index('function security_alarm_start'):]
    start = start[:start.index('\n}')]
    check('global.alarm_beat = 0;' in start and 'global.alarm_beat_t = 999;' in start, 'security_alarm_start does not reset the beat')
    a_step = AUD[AUD.index('function audio_step'):]
    check('audio_sound_pitch(_siren.inst, lerp(1, ALARM_SIREN_PITCH, _ramp));' in a_step
          and 'clamp((ALARM_SIREN_RAMP - global.alarm_timer) / ALARM_SIREN_RAMP, 0, 1)' in a_step,
          'audio_step: the siren ramp changed (the sim copies it)')
    check('if (_siren_on) audio_sound_pitch(_siren.inst, 1);' in a_step, 'audio_step: the siren pitch is not reset when it stops')
    hb = AUD[AUD.index('function audio_heartbeat'):AUD.index('function audio_step')]
    check('global.heart_pulse = max(0, global.heart_pulse - 1);' in hb, 'audio_heartbeat: heart_pulse does not count down')
    check(hb.count('global.heart_pulse = HEART_PULSE;') == 2, 'audio_heartbeat: not every played beat sets heart_pulse')
    check('_k = max(_k, _force);' in hb and 'variable_global_get("breath_heart")' in hb, 'audio_heartbeat: no force (alarm / breath_heart)')
    check(hb.index('global.heart_pulse = max(0') < hb.index('if (!audio_tension_allowed())'),
          'audio_heartbeat: heart_pulse must count down before the early return')
    print('   ok' if not PROBLEMS else '   (see above)')


if __name__ == '__main__':
    beat_checks()
    hud_checks()
    static_checks()
    print('OK' if not PROBLEMS else f'PROBLEMS: {len(PROBLEMS)}')
    sys.exit(0 if not PROBLEMS else 1)
