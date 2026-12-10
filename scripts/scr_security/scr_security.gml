/// scr_security - security cameras, laser beams, the alarm and the fuse box (2.5D rooms only).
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
///
/// Globals (reset per house by o_world25, and for a new run by game_reset):
///   global.alarm_on       - true while the alarm is ringing
///   global.alarm_timer - seconds left before the police arrive
///   global.run_alarm   - true if the alarm went off in this house (for the house's rating)
///
/// Angles in GameMaker: 0 = right, 90 = up, 180 = left, 270 = down.

#macro ALARM_TIME        10     // seconds from the alarm to the police arriving
#macro CAMERA_VIEW_HALF  28     // half the width of a camera's cone, in degrees
#macro FUSE_HOLD_TIME    2      // seconds of holding E to cut the power
#macro FUSE_NOISE_RADIUS 200    // how far the click of the fuse box can be heard (room pixels)
#macro LASER_WARN_TIME   0.3    // seconds of flickering before a blinking laser turns on
#macro CAMERA_BLUE       make_color_rgb(90, 200, 255)
#macro LASER_RED         make_color_rgb(255, 40, 40)


// ============================================================== the alarm

/// Sets the alarm off (does nothing if it is already ringing or the run is over).
/// Everyone in the house wakes up and turns towards the burglar, and the countdown starts.
function security_alarm_start() {
    if (stealth_paused()) return;
    if (global.alarm_on) return;
    global.alarm_on = true;
    global.alarm_timer = security_alarm_time();
    global.run_alarm = true;   // this house had an alarm (phase D: the rating)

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
function security_alarm_step() {
    if (!global.alarm_on) return;
    security_alarm_keep_watching();
    global.alarm_timer -= 1 / game_get_speed(gamespeed_fps);
    if (global.alarm_timer <= 0) {
        global.alarm_timer = 0;
        stealth_bust("The police arrived", "police");
    }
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
function security_draw_alarm_tint() {
    if (!global.alarm_on) return;
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _flash = 0.5 + 0.5 * sin(current_time / 120);   // about 1.3 flashes per second
    draw_sprite_stretched_ext(spr_vignette, 0, 0, 0, _gw, _gh, STEALTH_RED, 0.35 + 0.35 * _flash);
    draw_box(0, 0, _gw, _gh, STEALTH_RED, 0.04 + 0.06 * _flash);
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
/// Used by security_alarm_start and the BUSTED debrief.
function security_alarm_time() {
    return notoriety_alarm_time(notoriety(), house_mod_is("trigger"), room == h_mansion);
}
