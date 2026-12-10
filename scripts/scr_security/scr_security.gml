/// scr_security - security cameras, laser beams, the alarm, the fuse box and lamp switches (2.5D rooms only).
///
/// How it plays:
///   - A camera (o_camera25) hangs on a wall and sweeps back and forth between two angles at a
///     fixed rhythm. Its blue cone works like a person's eyes: walls and furniture block it, and
///     while it sees the burglar it fills the same eye meter (full = BUSTED). Darkness helps less
///     against a camera than against a person, and sneaking does not help at all.
///   - A laser (o_laser25) is a red beam between two small posts on the floor. Some blink on and
///     off. Touching a beam that is on sets off the ALARM.
///   - ALARM: everyone in the house wakes up and hunts the burglar, and the police arrive in
///     ALARM_TIME seconds. Reach the exit before that and you still get away (but the house
///     counts as "alarm raised": global.run_alarm). Kicking a door in while a camera watches
///     also sets the alarm off.
///   - The fuse box (o_fusebox25) hangs on a wall. Hold E for FUSE_HOLD_TIME seconds next to it
///     to cut the power: every camera and laser in the house switches off for good, and every
///     lamp goes out (the house gets darker). People who are awake nearby hear the click
///     (sleepers sleep through it).
///   - Lamp switches (0.9): E next to an electric lamp switches it off (or on). Someone awake
///     who sees the dark lamp comes over and switches it back on (see "lamp switches" below).
///
/// Globals (reset per house by o_world25, and for a new run by game_reset):
///   global.alarm_on       - true while the alarm is ringing
///   global.alarm_timer - seconds left before the police arrive
///   global.run_alarm   - true if the alarm went off in this house (for the house's rating)
///   global.alarm_beat  - the final-seconds digit slammed last (5..1; 0 = none yet), set on a beat
///   global.alarm_beat_t - frames since that beat (999 = long ago)
///
/// The final seconds (1.0): from ALARM_FINAL seconds left every whole second is a BEAT - a big
/// red digit slams under the timer, a tick rises in pitch, the screen jolts (harder on the last).
/// Meanwhile the siren climbs in pitch (audio_step, scr_audio), the screen edge pulses red in
/// step with a racing heartbeat (audio_heartbeat sets global.heart_pulse) - and the getaway beat
/// cuts all of it to silence.
///
/// Angles in GameMaker: 0 = right, 90 = up, 180 = left, 270 = down.

#macro ALARM_TIME        10     // seconds from the alarm to the police arriving
#macro CAMERA_VIEW_HALF  28     // half the width of a camera's cone, in degrees
#macro FUSE_HOLD_TIME    2      // seconds of holding E to cut the power
#macro FUSE_NOISE_RADIUS 200    // how far the click of the fuse box can be heard (room pixels)
#macro LASER_WARN_TIME   0.3    // seconds of flickering before a blinking laser turns on
#macro CAMERA_BLUE       make_color_rgb(90, 200, 255)
#macro LASER_RED         make_color_rgb(255, 40, 40)
// The final seconds (1.0): the alarm's last ALARM_FINAL seconds count down with beats.
#macro ALARM_FINAL       5      // seconds left: from here every whole second is a BEAT (5, 4, 3, 2, 1)
#macro ALARM_SIREN_RAMP  3      // seconds left: from here the siren's pitch climbs (audio_step, scr_audio)
#macro ALARM_SIREN_PITCH 1.18   // the siren's pitch at 0 s left
#macro ALARM_DIGIT_PX    60     // the big slamming digit's size (HUD px)
#macro ALARM_DIGIT_DY    164    // its centre, HUD px below the top of the alarm panel (under the SNEAKING slot)
#macro ALARM_DIGIT_SLAM  6      // frames the digit takes to slam from 1.6x down to 1x
#macro ALARM_DIGIT_FADE  50     // frames after the slam over which the digit fades to half
#macro ALARM_BEAT_SHAKE  0.08   // screen shake (juice_hit trauma) on beats 5..2
#macro ALARM_LAST_SHAKE  0.2    // ... and on the last one (1)
#macro ALARM_EDGE_BAND   16     // HUD px: each of the 4 red bands on every screen edge


// ============================================================== the alarm

/// Sets the alarm off (does nothing if it is already ringing or the run is over).
/// Everyone in the house wakes up and turns towards the burglar, and the countdown starts.
function security_alarm_start() {
    if (stealth_paused()) return;
    if (global.alarm_on) return;
    global.alarm_on = true;
    global.alarm_timer = security_alarm_time();
    global.run_alarm = true;   // this house had an alarm (phase D: the rating)
    global.alarm_beat = 0;     // no final-seconds digit yet
    global.alarm_beat_t = 999;

    // Where the burglar is
    var _px = 0;
    var _py = 0;
    with (o_player) {
        _px = box_cx();
        _py = box_cy();
    }

    // Every person in the house hears it at full volume and goes to look where the burglar is:
    // sleepers get up, the others turn round and search there (their "?" is full).
    with (o_npc25) stealth_npc_hear(_px, _py, 1);

    // A big sound ring and a jolt of the screen, so the player feels it.
    with (o_stealth25) array_push(rings, { x: _px, y: _py, radius: 360, t: 0 });
    juice_hit(0.5, _px, _py, 0, 0.3, LASER_RED);   // a jolt and a red flash (scr_juice)
}

/// Run by o_stealth25 every End Step: counts the alarm down. At 0 the police arrive: BUSTED.
/// While it rings, everyone keeps looking at the burglar (see security_alarm_keep_watching).
/// The final seconds: when the whole seconds left (rounded up) drop to 5, 4, 3, 2 or 1 it is a
/// beat (security_alarm_beat) - once per second, never at 0. Before the first beat the previous
/// whole second counts as above ALARM_FINAL, so an alarm of exactly 5 s (or shorter) beats on its
/// first step (5 s: 5..1; 3 s: 3..1). (Not run during a hitstop: o_stealth25 End Step.)
function security_alarm_step() {
    if (!global.alarm_on) return;
    security_alarm_keep_watching();
    var _was = (global.alarm_beat == 0) ? ALARM_FINAL + 1 : ceil(global.alarm_timer);
    global.alarm_timer -= 1 / game_get_speed(gamespeed_fps);
    var _now = ceil(global.alarm_timer);
    global.alarm_beat_t += 1;
    if (_now < _was && _now >= 1 && _now <= ALARM_FINAL) security_alarm_beat(_now);
    if (global.alarm_timer <= 0) {
        global.alarm_timer = 0;
        stealth_bust("The police arrived", "police");
    }
}

/// One beat of the final seconds, _now (5..1) whole seconds left: the digit slams
/// (security_draw_alarm_timer), a tick plays - higher every second, 1.0 at 5 up to 1.6 at 1 -
/// and the screen jolts at the burglar (juice_hit, scr_juice), harder on the last second.
function security_alarm_beat(_now) {
    global.alarm_beat = _now;
    global.alarm_beat_t = 0;
    var _k = (ALARM_FINAL - _now) / (ALARM_FINAL - 1);
    sfx(snd_tally_tick, undefined, undefined, 0.9, lerp(1.0, 1.6, _k));
    var _px = 0;
    var _py = 0;
    with (o_player) {
        _px = box_cx();
        _py = box_cy();
    }
    var _shake = ALARM_BEAT_SHAKE;
    if (_now == 1) _shake = ALARM_LAST_SHAKE;
    juice_hit(_shake, _px, _py);
}

/// Run every step while the alarm rings: everyone in the house hunts the burglar.
/// Sleepers still lying down get up; sleepers who are up stay up with their eyes open
/// (quiet_t stays 0). Everyone who is up and not already on their way to look (searching
/// "", or walking back) starts a new search towards where the burglar is NOW
/// (stealth_search_start in scr_stealth), so after looking around they head for you again.
/// While the burglar hides in a wardrobe nobody is re-sent towards them (they lost track).
/// Uses o_npc25's kind, state, heard, heard_x, heard_y, quiet_t, search.
function security_alarm_keep_watching() {
    if (!instance_exists(o_player)) return;
    var _px = 0;
    var _py = 0;
    with (o_player) {
        _px = box_cx();
        _py = box_cy();
    }
    var _hidden = stealth_player_hidden();
    with (o_npc25) {
        if (kind == "sleeper") {
            if (state == "awake") {
                quiet_t = 0;
            } else if (state == "sleep") {
                heard = 1;
                heard_x = _px;
                heard_y = _py;
            }
        }
        // Not while the burglar hides in a wardrobe: then nobody knows where they are, and the
        // ongoing searches simply end (walk back) - so climbing out later is not an instant bust.
        if (stealth_npc_awake() && !_hidden && (search == "" || search == "back")) stealth_search_start(_px, _py);
    }
}

/// Run by o_stealth25 in Draw GUI, before the eye meter: a red flashing glow round the
/// edges of the screen while the alarm rings.
/// The final seconds (ALARM_FINAL s left and less): 4 red bands, ALARM_EDGE_BAND px each, on every
/// edge (the outermost strongest) that pulse with the heartbeat: full for 8 frames after each
/// beat (global.heart_pulse, set by audio_heartbeat in scr_audio), 0.4 in between.
function security_draw_alarm_tint() {
    if (!global.alarm_on) return;
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _flash = 0.5 + 0.5 * sin(current_time / 120);   // about 1.3 flashes per second
    draw_sprite_stretched_ext(spr_vignette, 0, 0, 0, _gw, _gh, STEALTH_RED, 0.35 + 0.35 * _flash);
    draw_box(0, 0, _gw, _gh, STEALTH_RED, 0.04 + 0.06 * _flash);
    if (global.alarm_timer > ALARM_FINAL) return;
    var _pulse = 0.4;
    if (variable_global_exists("heart_pulse") && global.heart_pulse > 0) _pulse = 1;
    var _alphas = [0.4, 0.3, 0.2, 0.12];   // from the screen edge inwards
    for (var _i = 0; _i < 4; _i++) {
        var _in = _i * ALARM_EDGE_BAND;          // how far in this band starts
        var _out = _in + ALARM_EDGE_BAND;        // and ends
        var _al = _alphas[_i] * _pulse;
        // band _i is the ring between inset _in and inset _out: top/bottom are inset by _in on x
        // so they never overlap the left/right bands of the outer rings (no bright corner notches)
        draw_box(_in, _in, _gw - _in, _out, STEALTH_RED, _al);                 // top
        draw_box(_in, _gh - _out, _gw - _in, _gh - _in, STEALTH_RED, _al);     // bottom
        draw_box(_in, _out, _out, _gh - _out, STEALTH_RED, _al);       // left (between the top and bottom bands)
        draw_box(_gw - _out, _out, _gw - _in, _gh - _out, STEALTH_RED, _al);   // right
    }
}

/// Run by o_stealth25 in Draw GUI: "ALARM  9.4" in flashing red, centred at _cx, its panel
/// starting at _y (HUD pixels). _a fades it in with the room.
function security_draw_alarm_timer(_cx, _y, _a) {
    if (!global.alarm_on) return;
    var _flash = 0.5 + 0.5 * sin(current_time / 120);
    var _secs = max(0, global.alarm_timer);
    var _text = "ALARM  " + string_format(_secs, 1, 1);   // one decimal: "ALARM  9.4"
    draw_panel(_cx - 150, _y, _cx + 150, _y + 64, 18, HUD_DARK, 0.85 * _a);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    var _col = merge_colour(STEALTH_RED, c_white, 0.35 * _flash);
    ui_text(_cx, _y + 33, _text, 40, _col, (0.7 + 0.3 * _flash) * _a);
    // The final seconds: the digit of the last beat slams in (1.6x -> 1x over ALARM_DIGIT_SLAM
    // frames, like a results stamp) and then fades to half over ALARM_DIGIT_FADE frames.
    // Its centre is ALARM_DIGIT_DY below the panel, under the SNEAKING panel's slot, so the two
    // never overlap (tools/alarm_sim.py checks the HUD rectangles).
    if (global.alarm_beat > 0 && global.alarm_timer <= ALARM_FINAL) {
        var _k = min(1, global.alarm_beat_t / ALARM_DIGIT_SLAM);
        var _scale = 1.6 - 0.6 * _k * _k;
        var _fade = lerp(1, 0.5, clamp((global.alarm_beat_t - ALARM_DIGIT_SLAM) / ALARM_DIGIT_FADE, 0, 1));
        ui_text_shadow(_cx, _y + ALARM_DIGIT_DY, string(global.alarm_beat), ALARM_DIGIT_PX * _scale, STEALTH_RED, _fade * _a);
    }
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}


// ============================================================== wall-mounted things

/// Run by o_camera25 and o_fusebox25 at the start of their Draw: they hang on a wall, so they
/// turn see-through together with that wall while the burglar stands behind it.
/// Sets `fade` (1 = solid, 0.45 = see-through) to the wall's own fade. The wall is looked up
/// once (my_wall, wall_looked). With no wall under it, it works it out itself from the
/// rectangle it draws in (_x1, _y1, _x2 down to the foot of its block), like style25_wall_draw.
function security_follow_wall_fade(_x1, _y1, _x2) {
    if (!wall_looked) {
        wall_looked = true;
        my_wall = instance_position(box_cx(), box_y2() - 1, o_wall25);
    }
    if (my_wall != noone && instance_exists(my_wall)) {
        fade = my_wall.fade;   // the wall draws before us (it sorts just behind), so this is up to date
        return;
    }
    var _target = style25_hides_player(_x1, _y1, _x2, box_y2(), box_y2()) ? 0.45 : 1;
    fade += (_target - fade) * 0.2;
}


// ============================================================== cameras (o_camera25)

/// Run by an o_camera25 every step: where it looks now. It waits at angle_a, turns to
/// angle_b in sweep_time seconds, waits there, turns back, and so on - always the same rhythm.
/// The turn eases in and out, so the camera slows down at both ends.
function camera_sweep_angle() {
    var _fps = game_get_speed(gamespeed_fps);
    var _sweep = max(1, round(sweep_time * _fps));   // frames for one turn
    var _wait = max(0, round(wait * _fps));          // frames paused at each end
    var _t = clock mod (2 * (_sweep + _wait));

    var _f = 0;   // 0 = looking at angle_a, 1 = looking at angle_b
    if (_t < _wait) {
        _f = 0;
    } else if (_t < _wait + _sweep) {
        _f = (_t - _wait) / _sweep;
    } else if (_t < 2 * _wait + _sweep) {
        _f = 1;
    } else {
        _f = 1 - (_t - 2 * _wait - _sweep) / _sweep;
    }
    _f = _f * _f * (3 - 2 * _f);   // ease in and out
    // Straight from angle_a to angle_b (not the short way round), so the designer decides
    // which way it turns: 200 -> 340 sweeps through 270 (down the screen).
    return angle_a + (angle_b - angle_a) * _f;
}

/// Run by an o_camera25: is it about to turn? True in the last CAMERA_TELL_TIME seconds of its
/// wait at either end (the same clock as camera_sweep_angle), so its cone's edges can blink as
/// a warning (security_draw_cones). Never for a camera that waits CAMERA_TELL_TIME or less.
/// Only reads the clock: it changes nothing about where the camera looks.
function camera_turn_soon() {
    var _fps = game_get_speed(gamespeed_fps);
    var _sweep = max(1, round(sweep_time * _fps));   // frames for one turn
    var _wait = max(0, round(wait * _fps));          // frames paused at each end
    var _tell = round(CAMERA_TELL_TIME * _fps);      // frames of warning
    if (_wait <= _tell) return false;
    var _t = clock mod (2 * (_sweep + _wait));
    if (_t >= _wait - _tell && _t < _wait) return true;                      // waiting at angle_a
    var _t2 = _t - (_wait + _sweep);
    if (_t2 >= _wait - _tell && _t2 < _wait) return true;                    // waiting at angle_b
    return false;
}

/// Can the camera (eye at eye_x, eye_y, looking towards view_dir) see the burglar?
/// Returns -1 if not, otherwise how close the burglar is: 0 at the far end, 1 right in front.
/// Same rules as people (stealth_line_blocked), but with the camera's own range and cone.
function camera_sees_player() {
    if (!instance_exists(o_player)) return -1;
    if (stealth_player_hidden()) return -1;   // hiding in a wardrobe (scr_stealth)
    var _px = eye_x;
    var _py = eye_y;
    with (o_player) {
        _px = box_cx();
        _py = box_cy();
    }
    var _dist = point_distance(eye_x, eye_y, _px, _py);
    if (_dist > range) return -1;
    if (abs(angle_difference(point_direction(eye_x, eye_y, _px, _py), view_dir)) > CAMERA_VIEW_HALF) return -1;
    if (stealth_line_blocked(eye_x, eye_y, _px, _py)) return -1;
    return 1 - _dist / range;
}

/// How much a camera fills the eye meter per step. _close is 0..1 from camera_sees_player.
/// Like stealth_see_rate, but darkness only slows it down to 60% and sneaking does not help.
function camera_see_rate(_close) {
    var _rate = 0.005 + 0.025 * _close;
    var _px = 0;
    var _py = 0;
    with (o_player) {
        _px = box_cx();
        _py = box_cy();
    }
    _rate *= 0.6 + 0.4 * style25_light_at(_px, _py);
    if (house_mod_is("trigger")) _rate *= TWIST_TRIGGER_SEE;   // "Hair trigger" twist (scr_map)
    return _rate;
}

/// Does any working camera see the burglar right now? (Kicking a door in front of one = alarm.)
function security_camera_sees_player() {
    var _seen = false;
    with (o_camera25) {
        if (seeing) _seen = true;
    }
    return _seen;
}

/// Run by o_stealth25 in its Draw event (after the night lighting): the cones of the cameras
/// that still have power, drawn additively like a beam of light (stealth_cone_draw).
/// Cool blue while sweeping, red while they see the burglar (ART_DIRECTION.md 3.6).
/// The edges blink just before the camera turns (camera_turn_soon, scr_juice tells).
function security_draw_cones() {
    with (o_camera25) {
        if (!disabled) {
            // About to turn (camera_turn_soon): the cone's edges blink, twice as bright for
            // 4 frames, normal for 4 (on the camera's own clock).
            var _edge = 1;
            if (camera_turn_soon() && (clock div 4) mod 2 == 0) _edge = 2;
            if (seeing) {
                stealth_cone_draw(eye_x, eye_y, view_dir, STEALTH_RED, 0.20, 0.04, 0.55 * _edge, range, CAMERA_VIEW_HALF);
            } else {
                stealth_cone_draw(eye_x, eye_y, view_dir, CAMERA_BLUE, 0.08, 0.02, 0.30 * _edge, range, CAMERA_VIEW_HALF);
            }
        }
    }
}

/// Run by o_camera25 in its Draw event: a small grey camera hanging on the wall's face.
/// The lens moves left and right with where it looks. 1 art pixel = S25 room pixels.
function camera_draw() {
    var _e = S25;
    var _ox = round(box_cx() / S25) * S25;   // middle of the camera
    var _oy = cam_top;                       // top of the camera body
    var _outline = make_color_rgb(28, 28, 34);
    var _light = make_color_rgb(178, 182, 192);
    var _mid = make_color_rgb(132, 136, 148);
    var _dark = make_color_rgb(86, 90, 102);
    security_follow_wall_fade(_ox - 5 * _e, _oy - 4 * _e, _ox + 5 * _e);

    // The bracket that holds it on the wall
    draw_box(_ox - 2 * _e, _oy - 4 * _e, _ox + 2 * _e, _oy - 3 * _e, _dark, fade);
    draw_box(_ox - _e, _oy - 3 * _e, _ox + _e, _oy, _outline, fade);

    // The body: light top, darker front, outline
    draw_box(_ox - 5 * _e, _oy, _ox + 5 * _e, _oy + 7 * _e, _outline, fade);
    draw_box(_ox - 4 * _e, _oy + _e, _ox + 4 * _e, _oy + 3 * _e, _light, fade);
    draw_box(_ox - 4 * _e, _oy + 3 * _e, _ox + 4 * _e, _oy + 6 * _e, _mid, fade);

    // The lens: slides towards the side the camera looks at
    var _lx = _ox + round(lengthdir_x(2, view_dir)) * _e;
    draw_box(_lx - 2 * _e, _oy + 3 * _e, _lx + 2 * _e, _oy + 7 * _e, _outline, fade);
    draw_box(_lx - _e, _oy + 4 * _e, _lx + _e, _oy + 6 * _e, make_color_rgb(40, 70, 110), fade);
    draw_box(_lx - _e, _oy + 4 * _e, _lx, _oy + 5 * _e, make_color_rgb(150, 200, 255), fade);   // glint
}

/// Run by o_camera25 in Draw End (after the night lighting, so it glows in the dark):
/// the red LED. It blinks slowly while sweeping, fast while it sees the burglar, and is off
/// once the power is cut.
function camera_draw_led() {
    if (disabled) return;
    var _on = ((current_time div 500) mod 2 == 0);
    if (seeing) _on = ((current_time div 100) mod 2 == 0);
    if (!_on) return;
    var _e = S25;
    var _x = round(box_cx() / S25) * S25 + 3 * _e;
    var _y = cam_top + _e;
    draw_box(_x, _y, _x + _e, _y + _e, LASER_RED, fade);   // fade: see-through with its wall
    gpu_set_blendmode(bm_add);
    draw_sprite_ext(spr_glow, 0, _x + _e * 0.5, _y + _e * 0.5, 14 / 96, 14 / 96, 0, LASER_RED, 0.6 * fade);
    gpu_set_blendmode(bm_normal);
}


// ============================================================== lasers (o_laser25)

/// Run by an o_laser25: where it is in its blink cycle of _period frames (0 .. _period - 1).
/// The extra "+ _period ... mod" keeps it positive when offset is negative.
function laser_cycle_frame(_period) {
    var _shift = round(offset * game_get_speed(gamespeed_fps));
    return (((clock + _shift) mod _period) + _period) mod _period;
}

/// Run by an o_laser25 every step: is the beam on right now?
/// A blinking laser is on for on_time seconds, then off for off_time seconds, shifted by
/// `offset` seconds (so several lasers can make a rhythm). A laser that does not blink is always on.
function laser_is_on() {
    if (disabled) return false;
    if (!blink) return true;
    var _fps = game_get_speed(gamespeed_fps);
    var _on = max(1, round(on_time * _fps));
    var _off = max(1, round(off_time * _fps));
    var _t = laser_cycle_frame(_on + _off);
    return (_t < _on);
}

/// Run by an o_laser25: frames until a blinking laser that is off turns on again.
function laser_frames_to_on() {
    var _fps = game_get_speed(gamespeed_fps);
    var _on = max(1, round(on_time * _fps));
    var _off = max(1, round(off_time * _fps));
    var _t = laser_cycle_frame(_on + _off);
    return (_on + _off) - _t;
}

/// Draws one small emitter post standing on the floor at (_px, _py) (darkened by the night
/// lighting like other furniture). Its red tip glows in Draw End (laser_draw_beam).
function laser_draw_post(_px, _py) {
    var _e = S25;
    var _outline = make_color_rgb(28, 28, 34);
    var _metal = make_color_rgb(96, 100, 112);
    var _metal_light = make_color_rgb(150, 154, 166);
    var _x = round(_px / S25) * S25;
    var _y = round(_py / S25) * S25;   // where the post stands on the floor
    draw_sprite_ext(spr_shadow, 0, _x, _y, 10 / 64, 5 / 64, 0, c_white, 0.4);
    draw_box(_x - 2 * _e, _y - 7 * _e, _x + 2 * _e, _y, _outline, 1);
    draw_box(_x - _e, _y - 6 * _e, _x + _e, _y - _e, _metal, 1);
    draw_box(_x - _e, _y - 6 * _e, _x, _y - _e, _metal_light, 1);
}

/// Run by o_laser25 in its Draw event: its emitter posts. A horizontal laser draws both (they
/// stand at the same y, so they sort the same). A vertical laser draws only its bottom post:
/// the top post is a separate o_laser_post25 (made in Create) sorted by its own y.
function laser_draw_posts() {
    if (top_post == noone) laser_draw_post(beam_x1, beam_y1);
    laser_draw_post(beam_x2, beam_y2);
}

/// Cuts the part [_a, _b] out of a list of visible beam pieces (each piece is [start, end]).
/// Returns the new list: a piece can stay, shrink, split in two, or vanish.
function laser_cut_piece(_pieces, _a, _b) {
    var _out = [];
    for (var _i = 0; _i < array_length(_pieces); _i++) {
        var _s = _pieces[_i][0];
        var _t = _pieces[_i][1];
        if (_b <= _s || _a >= _t) {
            array_push(_out, [_s, _t]);       // no overlap: keep it whole
            continue;
        }
        if (_a > _s) array_push(_out, [_s, _a]);   // the bit before the gap
        if (_b < _t) array_push(_out, [_b, _t]);   // the bit after the gap
    }
    return _out;
}

/// Run by an o_laser25 in Draw End. Which pieces of the beam can be seen?
/// WHY: the beam is drawn after the night lighting (so the lighting does not darken it), which is
/// after every person has been drawn. Without this, the beam would be painted across a burglar or
/// a person who stands IN FRONT of it (lower on the screen), making a miss look like a hit.
/// So we leave a gap wherever someone standing in front of the beam covers it.
/// _x1, _y1, _x2, _y2: the beam on screen (already lifted to ankle height by _lift).
/// Returns a list of [start, end] pieces, measured in x for a horizontal beam, in y for a vertical one.
function laser_beam_segments(_x1, _y1, _x2, _y2, _lift) {
    var _flat = (_y1 == _y2);   // horizontal beam?
    var _pieces = _flat ? [[_x1, _x2]] : [[_y1, _y2]];
    // ("with" runs the code as each person, so box_cx()/box_y2() are theirs;
    //  the local variables above can still be used inside it.)
    with (o_player) {
        if (!hidden) _pieces = laser_hide_behind(_pieces, box_cx(), box_y2(), 16, _flat, _x1, _y1, _lift);
    }
    with (o_npc25) {
        var _half = 16;                                   // standing: 32 px wide
        if (kind == "sleeper" && state == "sleep") _half = 24;   // lying down: 48 px wide
        _pieces = laser_hide_behind(_pieces, box_cx(), box_y2(), _half, _flat, _x1, _y1, _lift);
    }
    return _pieces;
}

/// Leaves a gap in the beam pieces where one person (middle _px, feet at _py) covers it.
/// Their picture is _half * 2 px wide and up to 46 px tall, standing on their feet (see style25_draw_player).
function laser_hide_behind(_pieces, _px, _py, _half, _flat, _x1, _y1, _lift) {
    var _cx = round(_px / S25) * S25;
    var _feet = round(_py / S25) * S25;
    var _left = _cx - _half;
    var _right = _cx + _half;
    var _top = _feet - 46;
    if (_flat) {
        // In front if their feet are lower on the screen than the beam's floor line,
        // and their picture reaches up over the beam.
        var _floor = _y1 + _lift;
        if (_feet > _floor && _top < _y1) {
            return laser_cut_piece(_pieces, _left, _right);
        }
        return _pieces;
    }
    // A vertical beam: they hide the parts of it that stand further back than their feet.
    // A beam point drawn at screen y stands on the floor at y + _lift.
    if (_left < _x1 && _right > _x1) {
        return laser_cut_piece(_pieces, _top, _feet - _lift);
    }
    return _pieces;
}

/// Is the point _t (x for a horizontal beam, y for a vertical one) inside a visible piece?
function laser_point_visible(_pieces, _t) {
    for (var _i = 0; _i < array_length(_pieces); _i++) {
        if (_t >= _pieces[_i][0] && _t <= _pieces[_i][1]) return true;
    }
    return false;
}

/// Draws a line along the beam for every visible piece (width _w, in the current colour/alpha).
function laser_draw_pieces(_pieces, _flat, _x1, _y1, _w) {
    for (var _i = 0; _i < array_length(_pieces); _i++) {
        var _s = _pieces[_i][0];
        var _t = _pieces[_i][1];
        if (_flat) draw_line_width(_s, _y1, _t, _y1, _w);
        else draw_line_width(_x1, _s, _x1, _t, _w);
    }
}

/// Run by o_laser25 in Draw End (after the night lighting, like the vision cones):
/// the glowing beam with a soft pulse; while a blinking laser is off, a faint dotted line
/// shows where it will be, flickering just before it turns on again.
/// Parts hidden behind someone standing in front of the beam are left out (laser_beam_segments).
function laser_draw_beam() {
    var _e = S25;
    var _lift = 4 * _e;   // the beam runs at ankle height, between the tips of the posts
    var _x1 = round(beam_x1 / S25) * S25;
    var _y1 = round(beam_y1 / S25) * S25 - _lift;
    var _x2 = round(beam_x2 / S25) * S25;
    var _y2 = round(beam_y2 / S25) * S25 - _lift;
    var _flat = (_y1 == _y2);
    var _pieces = laser_beam_segments(_x1, _y1, _x2, _y2, _lift);
    var _show1 = laser_point_visible(_pieces, _flat ? _x1 : _y1);   // is the first tip uncovered?
    var _show2 = laser_point_visible(_pieces, _flat ? _x2 : _y2);   // and the second?

    // The red tips of the posts (dark once the power is cut)
    var _tip = disabled ? make_color_rgb(60, 20, 20) : LASER_RED;
    if (_show1) draw_box(_x1 - _e, _y1 - _e, _x1 + _e, _y1 + _e, _tip, 1);
    if (_show2) draw_box(_x2 - _e, _y2 - _e, _x2 + _e, _y2 + _e, _tip, 1);
    if (disabled) return;

    if (beam_on) {
        // ART_DIRECTION.md 3.6: an additive halo 6 room px wide (alpha about 0.25, gently
        // pulsing) and a solid 2 room px core at alpha 0.9. The red glow on the floor under the
        // beam is part of the light map (style25_laser_light in scr_night25).
        var _pulse = 0.5 + 0.5 * sin(current_time / 140);
        gpu_set_blendmode(bm_add);
        draw_set_colour(LASER_RED);
        draw_set_alpha(0.2 + 0.1 * _pulse);
        laser_draw_pieces(_pieces, _flat, _x1, _y1, 6);    // soft halo round the beam
        // Glowing tips
        if (_show1) draw_sprite_ext(spr_glow, 0, _x1, _y1, 16 / 96, 16 / 96, 0, LASER_RED, 0.7);
        if (_show2) draw_sprite_ext(spr_glow, 0, _x2, _y2, 16 / 96, 16 / 96, 0, LASER_RED, 0.7);
        gpu_set_blendmode(bm_normal);
        draw_set_alpha(0.9);
        laser_draw_pieces(_pieces, _flat, _x1, _y1, 2);    // the beam itself
        draw_set_colour(c_white);
        draw_set_alpha(1);
        return;
    }

    // Off (blinking lasers only): a faint dotted line, and a flicker just before it comes back.
    var _warn = (laser_frames_to_on() <= round(LASER_WARN_TIME * game_get_speed(gamespeed_fps)));
    if (_warn && (current_time div 50) mod 2 == 0) {
        draw_set_colour(LASER_RED);
        draw_set_alpha(0.55);
        laser_draw_pieces(_pieces, _flat, _x1, _y1, 2);
        draw_set_colour(c_white);
        draw_set_alpha(1);
        return;
    }
    var _len = point_distance(_x1, _y1, _x2, _y2);
    for (var _d = 4; _d < _len - 2; _d += 8) {
        var _dx = _flat ? _x1 + _d : _x1;
        var _dy = _flat ? _y1 : _y1 + _d;
        if (!laser_point_visible(_pieces, _flat ? _dx : _dy)) continue;   // hidden behind someone
        draw_box(_dx - 1, _dy - 1, _dx + 1, _dy + 1, LASER_RED, 0.35);
    }
}


// ============================================================== the fuse box (o_fusebox25)

/// Run by an o_fusebox25 once it has been held long enough: the power goes off for good.
/// Every camera and laser stops, every electric lamp goes out and the house gets a bit darker.
/// Fires keep burning: lights with mains = false (a fireplace's fire, see style25_prop_create).
/// People who are awake nearby hear the click; sleepers sleep through it.
/// _quiet: true when the power was already off before the burglar came (the "Power cut" twist,
/// house_mod_start in scr_map): then there is no click to hear and no sound plays.
function fusebox_cut(_quiet = false) {
    if (cut) return;
    cut = true;
    progress = 0;
    with (o_camera25) {
        disabled = true;
        seeing = false;
        see_rate = 0;
    }
    with (o_laser25) {
        disabled = true;
        beam_on = false;
    }
    with (o_light25) {
        if (mains) {
            intensity = 0;   // o_light25's Step keeps flickering lights at intensity * ..., so 0 stays 0
            power_now = 0;
        }
    }
    with (o_world25) {
        darkness = min(1, darkness + 0.1);
        style25_ambients();   // amb_in / amb_out follow the new darkness (scr_night25)
    }
    if (_quiet) return;
    stealth_noise(box_cx(), box_y2() + 8, FUSE_NOISE_RADIUS, 1, false, noone, true);   // awake people only
    sfx(snd_fuse_cut, box_cx(), box_y2());
    juice_hit(0.35, box_cx(), box_y2(), 3, 0.5, c_black);   // a blackout blink and a short hitstop (scr_juice)
}

/// Where the fuse box's panel is drawn: its top-left corner and size, in room pixels.
/// It hangs on the face of the wall whose foot the instance was placed on.
function fusebox_panel_x1() { return round(box_cx() / S25) * S25 - 6 * S25; }
function fusebox_panel_x2() { return round(box_cx() / S25) * S25 + 6 * S25; }
function fusebox_panel_y1() { return round((box_y2() - 38 * S25) / S25) * S25; }
function fusebox_panel_y2() { return round((box_y2() - 22 * S25) / S25) * S25; }

/// Run by o_fusebox25 in its Draw event: a grey metal panel with a lightning sign and a lever
/// (up while the power is on, down once it is cut).
function fusebox_draw() {
    var _e = S25;
    var _x1 = fusebox_panel_x1();
    var _x2 = fusebox_panel_x2();
    var _y1 = fusebox_panel_y1();
    var _y2 = fusebox_panel_y2();
    var _outline = make_color_rgb(28, 28, 34);
    var _metal = make_color_rgb(126, 130, 140);
    var _metal_dark = make_color_rgb(92, 96, 106);
    security_follow_wall_fade(_x1, _y1, _x2);

    draw_box(_x1, _y1, _x2, _y2, _outline, fade);
    draw_box(_x1 + _e, _y1 + _e, _x2 - _e, _y2 - _e, _metal, fade);
    draw_box(_x1 + _e, _y2 - 2 * _e, _x2 - _e, _y2 - _e, _metal_dark, fade);      // shadow at the bottom
    draw_box(_x1 + 2 * _e, _y1 + 2 * _e, _x1 + 3 * _e, _y2 - 3 * _e, _metal_dark, fade);   // door hinge line

    // A yellow lightning sign
    var _sx = _x1 + 5 * _e;
    var _sy = _y1 + 3 * _e;
    draw_box(_sx + _e, _sy, _sx + 2 * _e, _sy + 2 * _e, HUD_GOLD, fade);
    draw_box(_sx, _sy + 2 * _e, _sx + 2 * _e, _sy + 3 * _e, HUD_GOLD, fade);
    draw_box(_sx, _sy + 3 * _e, _sx + _e, _sy + 5 * _e, HUD_GOLD, fade);

    // The lever on the right: up = power on, down = cut
    var _lx = _x2 - 3 * _e;
    draw_box(_lx, _y1 + 3 * _e, _lx + _e, _y2 - 3 * _e, _outline, fade);   // its slot
    var _ly = cut ? _y2 - 5 * _e : _y1 + 3 * _e;
    draw_box(_lx - _e, _ly, _lx + 2 * _e, _ly + 2 * _e, cut ? STEALTH_RED : make_color_rgb(70, 170, 90), fade);
}

/// Run by o_fusebox25 in Draw End (after the night lighting): the progress bar while E is
/// held, or "OFF" once the power is cut.
function fusebox_draw_status() {
    var _x1 = fusebox_panel_x1();
    var _x2 = fusebox_panel_x2();
    var _y1 = fusebox_panel_y1();
    var _y2 = fusebox_panel_y2();
    var _cx = (_x1 + _x2) / 2;
    if (cut) {
        draw_set_halign(fa_center);
        draw_set_valign(fa_middle);
        ui_text_shadow(_cx, (_y1 + _y2) / 2, "OFF", 11, STEALTH_RED, fade);   // fade: see-through with its wall
        draw_set_halign(fa_left);
        draw_set_valign(fa_top);
        return;
    }
    if (progress > 0) {
        var _full = FUSE_HOLD_TIME * game_get_speed(gamespeed_fps);
        var _by = (_y1 + _y2) / 2;
        draw_box(_cx - 16, _by - 3, _cx + 16, _by + 3, HUD_DARK, 0.9 * fade);
        draw_box(_cx - 15, _by - 2, _cx - 15 + 30 * min(1, progress / _full), _by + 2, HUD_GOLD, fade);
    }
}

/// Run by o_player (from player_draw_use_prompt) while a fuse box is in reach: "E Hold: cut power".
/// It says "Hold" because, unlike the other prompts, E must be held for FUSE_HOLD_TIME seconds.
function fusebox_draw_prompt(_box) {
    var _mid_x = 0;
    var _mid_y = 0;
    with (_box) {
        _mid_x = box_cx();
        _mid_y = fusebox_panel_y1() - 16;
    }
    prompt_draw(_mid_x, _mid_y, ["E"], ["Hold: cut power"], [c_white]);
}

/// Seconds from the alarm to the police in the house you are in: ALARM_TIME, or
/// TWIST_TRIGGER_ALARM with the "Hair trigger" twist (scr_map), cut from Notoriety N3 on, and in
/// the Mansion never shorter than NOTORIETY_ALARM_FLOOR (notoriety_alarm_time in scr_run).
/// The "Inside man" twist (bought on the CASE THE MANSION panel, scr_run) adds INTEL_INSIDER_TIME
/// on top, after the floor (Mansion at N5 with the Hair trigger: 12 + 3 = 15 s).
/// Used by security_alarm_start and the BUSTED debrief.
function security_alarm_time() {
    var _time = notoriety_alarm_time(notoriety(), house_mod_is("trigger"), room == h_mansion);
    if (house_mod_is("insider")) _time += INTEL_INSIDER_TIME;
    return _time;
}


// ============================================================== lamp switches
//
// How it plays (0.9 "Lights Out"):
//   - E next to a switchable electric lamp (a floor lamp, a table lamp or a wall sconce) turns
//     it off: its pool of light goes dark at once. A soft click is heard by awake people close
//     by (LAMP_CLICK_RADIUS); sleepers never hear it. E again turns it back on.
//   - An awake person who sees a dark lamp (LAMP_NOTICE_DELAY frames after it went off) comes
//     over, stands at it for LAMP_RELIGHT_WAIT frames, switches it back on and looks around in
//     the now bright pool (npc_notice_step and the "look" part of stealth_search_step,
//     scr_stealth). A predictable lure that also changes the light.
//   - A lamp nobody can reach stays dark ("free darkness") until the burglar switches it again.
//     A person who is called away from the errand (a noise, the burglar, the alarm) frees the
//     lamp again: it waits a fresh LAMP_NOTICE_DELAY and can be noticed anew (lamp_errand_drop).
//   - People look at, walk to and relight a lamp from the floor just in front of it
//     (lamp_seen_x / lamp_seen_y), never through a wall: a pool that lies inside a wall's foot
//     does not let the next room see it.
//   - With the power out (the fuse box is cut, or the "Power cut" twist) there is nothing to
//     switch: no prompt is shown and nobody relights anything.
// The state lives on the lamp's o_light25 (declared in its Create event): lamp_off, dark_t,
// noticed, switch_t, lamp_full, lamp_prop.

#macro LAMP_CLICK_RADIUS  50    // how far the click of a lamp switch is heard (room pixels, awake people only)
#macro LAMP_CLICK_LOUD    0.25  // how much the click fills a listener's "?" (1 = full)
#macro LAMP_NOTICE_DELAY  45    // frames a lamp must be off before someone who sees it notices
#macro LAMP_SWITCH_GAP    30    // frames after a switch before the same lamp can be switched again
#macro LAMP_RELIGHT_REACH 64    // room pixels from the pool's middle: close enough to switch it back on
#macro LAMP_RELIGHT_WAIT  60    // frames standing at the lamp before it comes back on

/// Can the burglar switch this o_prop25 / o_decor25 off and on? Only electric lamps: a floor
/// lamp, a table lamp or a wall sconce whose light (my_light) runs on the mains and does not
/// flicker. Street lamps, Christmas trees, the TV, fires and candles never are.
function lamp_switchable(_prop) {
    if (!instance_exists(_prop)) return false;
    if (_prop.object_index != o_prop25 && _prop.object_index != o_decor25) return false;
    var _light = _prop.my_light;
    if (_light == noone || !instance_exists(_light)) return false;
    if (!_light.mains || _light.flicker) return false;
    var _key = string_replace_all(string_lower(string_trim(_prop.kind)), " ", "_");   // like style25_look
    return (_key == "floor_lamp" || _key == "table_lamp" || _key == "wall_sconce");
}

/// Is the power out in this house (any fuse box cut, by the burglar or by the "Power cut"
/// twist)? Then no lamp can be switched and nobody relights one.
function lamp_power_out() {
    var _out = false;
    with (o_fusebox25) {
        if (cut) _out = true;
    }
    return _out;
}

/// Run by an o_prop25 / o_decor25 (from player_find_use): how far the burglar at (_px, _py) is
/// from this lamp's switch, or infinity when it cannot be switched from there.
/// Floor and table lamps are reached like a safe (the nearest point of the foot box); a wall
/// sconce like the fuse box (only from the floor in front of / below the wall it hangs on).
function lamp_reach_dist(_px, _py) {
    if (!lamp_switchable(id)) return infinity;
    var _cx = clamp(_px, bbox_left, box_x2());
    var _cy = clamp(_py, bbox_top, box_y2());
    if (look.hang > 0) {
        _cy = box_y2();   // the front edge of the wall's foot
        if (_py <= _cy) return infinity;
    }
    if (!player_can_reach(_px, _py, _cx, _cy, noone)) return infinity;
    return point_distance(_px, _py, _cx, _cy);
}

/// Run by o_player (player_use_step) when E is pressed at the lamp _prop: off if it is lit,
/// on again if it is off. Lights that are not switchable (mains == false, flickering ...) are
/// never touched: lamp_switchable is checked first.
function lamp_toggle(_prop) {
    if (!lamp_switchable(_prop) || lamp_power_out()) return;
    var _light = _prop.my_light;
    if (_light.switch_t > 0) return;
    if (_light.lamp_off) {
        lamp_switch_on(_light, LAMP_SWITCH_GAP);
        return;
    }
    with (_light) {
        lamp_prop = _prop;   // the lamp it belongs to (lamp_seen_y)
        intensity = 0;
        power_now = 0;     // o_light25 Step only rewrites power_now for flickering lights
        lamp_off = true;
        dark_t = 0;
        noticed = false;
        switch_t = LAMP_SWITCH_GAP;
        sfx(snd_pin_click, x, y, 0.6, 0.7);   // the click
        stealth_noise(x, y, LAMP_CLICK_RADIUS, LAMP_CLICK_LOUD, false, noone, true);   // awake people only
    }
    tip_try("lamp", "Lamps can be switched off (E). Someone who sees it will come and switch it back on.");   // First Night (scr_game)
}

/// Switches the o_light25 _light back on to its full intensity (lamp_full), with a click a bit
/// higher than the "off" one. _gap: frames before it can be switched again. Silent for people.
function lamp_switch_on(_light, _gap) {
    with (_light) {
        intensity = lamp_full;
        power_now = intensity;
        lamp_off = false;
        noticed = false;
        switch_t = _gap;
        sfx(snd_pin_click, x, y, 0.6, 0.8);
    }
}

/// Run by an o_npc25 standing at a dark lamp (stealth_search_step, "look"): it switches the
/// o_light25 _light back on. switch_t is LAMP_SWITCH_GAP * 3, so the burglar cannot kill it
/// again on the same frame.
function lamp_relight(_light) {
    if (!instance_exists(_light) || !_light.lamp_off || lamp_power_out()) return;
    lamp_switch_on(_light, LAMP_SWITCH_GAP * 3);
}

/// Run by o_light25 in its Step event: counts dark_t up while the lamp is off, and the
/// switch gap (switch_t) down.
function lamp_step() {
    if (lamp_off) dark_t += 1;
    switch_t = max(0, switch_t - 1);
}

/// Where people look at and walk to for the o_light25 _light (x): the middle of its pool.
function lamp_seen_x(_light) {
    return _light.x;
}

/// Where people look at and walk to for the o_light25 _light (y): its pool, but never above
/// the front edge of its lamp's foot box (lamp_prop) or of the furniture it stands on, and
/// pushed down past the foot of any wall or furniture it still lies in: the
/// floor just in front of the lamp. A lamp's pool can lie inside the foot of the wall it stands
/// against; this point never does, so the room on the other side of that wall cannot see or
/// relight it. A wall sconce's pool already lies on the floor in front of its wall (like its
/// reach rule, lamp_reach_dist).
function lamp_seen_y(_light) {
    var _x = _light.x;
    var _y = _light.y;
    var _prop = _light.lamp_prop;
    if (_prop != noone && instance_exists(_prop)) {
        var _foot = _y;
        with (_prop) _foot = box_y2();
        _y = max(_y, _foot + 1);
        // A table lamp stands on furniture (a nightstand): the o_prop25 whose art holds the
        // lamp's foot. The floor in front of that furniture, not behind it.
        with (o_prop25) {
            if (id != _prop && point_in_rectangle(_x, _foot, art_x1, art_y1, art_x2, art_y2)) {
                _y = max(_y, box_y2() + 1);
            }
        }
    }
    // Out of the wall's foot or furniture it still lies in (a few at most).
    repeat (4) {
        var _w = collision_point(_x, _y, o_wall, false, true);
        if (_w == noone) break;
        with (_w) _y = box_y2() + 1;
    }
    return _y;
}

/// Run by an o_npc25 whose lamp errand ends before the lamp is back on (a noise or the burglar
/// sent them elsewhere, the search ended early): nobody is coming for the o_light25 _light any
/// more, so it can be noticed again after a fresh LAMP_NOTICE_DELAY. Not for a lamp they gave
/// up on (stuck, too far, behind a wall): those clear search_lamp first and stay free darkness.
function lamp_errand_drop(_light) {
    if (_light == noone || !instance_exists(_light)) return;
    if (!_light.lamp_off) return;
    _light.noticed = false;
    _light.dark_t = 0;
}

/// Is the line from (_x1, _y1) to the o_light25 _light (the floor in front of it: lamp_seen_x /
/// lamp_seen_y) blocked by a wall, a shut door or furniture (o_wall and its children)? Like
/// stealth_line_blocked, but the lamp's own furniture and furniture the point lies on (the table
/// under a table lamp) do not count, nor anything the first point stands in. A wall (o_wall25)
/// or a shut door at the lamp's end always counts: nobody sees a lamp through a wall.
function lamp_line_blocked(_x1, _y1, _light) {
    static _list = ds_list_create();
    ds_list_clear(_list);
    var _x2 = lamp_seen_x(_light);
    var _y2 = lamp_seen_y(_light);
    var _n = collision_line_list(_x1, _y1, _x2, _y2, o_wall, false, true, _list, false);
    for (var _i = 0; _i < _n; _i++) {
        var _w = _list[| _i];
        var _skip = false;
        var _is_wall = (_w.object_index == o_wall25 || _w.object_index == o_door25);
        if (_x1 >= _w.bbox_left && _x1 <= _w.bbox_right && _y1 >= _w.bbox_top && _y1 <= _w.bbox_bottom) _skip = true;
        if (!_is_wall && _x2 >= _w.bbox_left && _x2 <= _w.bbox_right && _y2 >= _w.bbox_top && _y2 <= _w.bbox_bottom) _skip = true;
        if (_w == _light.lamp_prop) _skip = true;
        if (_w.object_index == o_prop25 && _w.my_light == _light) _skip = true;
        if (!_skip) return true;
    }
    return false;
}

/// Run by o_player (player_draw_use_prompt) while a lamp is in reach: "E Lamp off" over a lit
/// lamp, "E Lamp on" over one that is off.
function lamp_draw_prompt(_prop) {
    var _mid_x = (_prop.art_x1 + _prop.art_x2) / 2;
    var _mid_y = _prop.art_y1 - 16;
    var _text = _prop.my_light.lamp_off ? "Lamp on" : "Lamp off";
    prompt_draw(_mid_x, _mid_y, ["E"], [_text], [c_white]);
}
