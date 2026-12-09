/// scr_stealth - sneaking, noise, people who see and hear, the eye meter and BUSTED.
///
/// Only 2.5D rooms (rooms with an o_world25) use any of this. o_world25 creates the
/// controller o_stealth25 by itself, so flat rooms are untouched.
///
/// How it plays:
///   - Walking makes a footstep sound every STEALTH_STEP_EVERY frames. Hold Shift to sneak:
///     half speed, no sound at all.
///   - People (o_npc25) hear sounds. Sleepers wake up when their "?" is full. People who are
///     awake turn round to look where a sound came from.
///   - Awake people see in a cone (drawn on the floor). Walls and furniture block their view,
///     darkness and sneaking make you harder to spot, and being close makes it quicker.
///   - The eye meter (top of the screen) fills while anyone sees you and drains slowly when
///     nobody does. Full = BUSTED. Walking into someone who is awake = BUSTED at once.
///
/// Angles in GameMaker: 0 = right, 90 = up, 180 = left, 270 = down.

#macro STEALTH_VIEW_RANGE  300    // how far people see, in room pixels
#macro STEALTH_VIEW_HALF   35     // half the width of the vision cone, in degrees
#macro STEALTH_STEP_EVERY  20     // frames between two footsteps when walking normally
#macro STEALTH_STEP_RADIUS 120    // how far a footstep can be heard, in room pixels
#macro STEALTH_STEP_LOUD   0.25   // how much one footstep fills a listener's "?" (1 = full)
#macro STEALTH_DRAIN       0.003  // how fast the eye meter empties per step when nobody sees you
#macro STEALTH_SNEAK_SEE   0.35   // sneaking multiplies the see rate by this (less than 0.5: see stealth_see_rate)
#macro STEALTH_RED         make_color_rgb(235, 64, 52)
#macro STEALTH_ORANGE      make_color_rgb(255, 146, 44)
#macro STEALTH_YELLOW      make_color_rgb(255, 222, 96)


// ============================================================== basics

/// True when nothing stealthy should happen: in the hideout, no burglar in the room, the run is
/// over, or the house is finished and its results panel is up (scr_score): nobody can catch you then.
function stealth_paused() {
    if (room == hideout) return true;   // home: nobody to catch you, no eye meter (scr_hideout)
    if (!instance_exists(o_player)) return true;
    if (!variable_global_exists("busted")) return true;
    if (results_open()) return true;
    return global.busted || global.escaped;
}

/// "down", "up", "left", "right" -> an angle in degrees.
function stealth_dir_angle(_name) {
    switch (string_lower(string_trim(_name))) {
        case "up":    return 90;
        case "left":  return 180;
        case "right": return 0;
    }
    return 270;   // "down": towards the camera
}

/// Reads a patrol route: "x,y,wait;x,y,wait;..." (room pixels, wait in seconds).
/// Returns an array of { x, y, wait } with wait in frames. The wait may be left out (0).
function stealth_read_route(_text) {
    var _points = [];
    var _parts = string_split(_text, ";", true);
    for (var _i = 0; _i < array_length(_parts); _i++) {
        var _nums = string_split(_parts[_i], ",", true);
        if (array_length(_nums) >= 2) {
            var _wait = 0;
            if (array_length(_nums) >= 3) _wait = real(string_trim(_nums[2]));
            array_push(_points, {
                x: real(string_trim(_nums[0])),
                y: real(string_trim(_nums[1])),
                wait: round(_wait * game_get_speed(gamespeed_fps)),
            });
        }
    }
    return _points;
}


// ============================================================== noise

/// Something made a sound at (_x, _y). Every o_npc25 within _radius hears it and its "?"
/// fills by _loudness (1 = full at once). Sound goes through walls and shut doors, but only
/// half as far - unless _through_walls is true (a door being kicked in: the whole house hears it).
/// _ignore: a shut door that does not muffle this sound (the sound is made at that door itself,
/// e.g. a pick snapping in its lock), or noone.
/// _awake_only: true = only people who are awake hear it (a quiet click), sleepers do not.
function stealth_noise(_x, _y, _radius, _loudness, _through_walls = false, _ignore = noone, _awake_only = false) {
    with (o_npc25) {
        var _ex = box_cx();
        var _ey = box_cy();
        var _reach = _radius;
        if (!_through_walls && stealth_wall_on_line(_x, _y, _ex, _ey, _ignore)) _reach *= 0.5;
        if (_awake_only && !stealth_npc_awake()) _reach = 0;   // sleepers do not hear this one
        if (kind == "sleeper" && house_mod_is("light")) _reach *= 1.5;   // "Light sleepers" twist (scr_map)
        if (point_distance(_x, _y, _ex, _ey) < _reach) stealth_npc_hear(_x, _y, _loudness);
    }
    // A faint ring on the floor shows the player how far the sound went.
    with (o_stealth25) array_push(rings, { x: _x, y: _y, radius: _radius, t: 0 });
}

/// Run by o_player every step in a 2.5D room: walking makes a footstep sound every
/// STEALTH_STEP_EVERY frames, sneaking (Shift) makes none. Each footstep also kicks up a
/// little dust puff (style25_dust_add). In the hideout footsteps make no sound (nobody to hear).
function stealth_footsteps() {
    var _moved = (x != xprevious || y != yprevious);
    if (!_moved || sneaking) return;
    step_noise_t += 1;
    if (step_noise_t >= STEALTH_STEP_EVERY) {
        step_noise_t = 0;
        style25_dust_add();
        if (room != hideout) stealth_noise(box_cx(), box_cy(), STEALTH_STEP_RADIUS, STEALTH_STEP_LOUD);
    }
}

/// Run by an o_npc25 (from stealth_noise) when it hears a sound at (_x, _y).
function stealth_npc_hear(_x, _y, _amount) {
    heard_x = _x;
    heard_y = _y;
    if (kind == "sleeper" && state == "awake") {
        // Already up: look at the new sound straight away, and stay up longer.
        look_x = _x;
        look_y = _y;
        quiet_t = 0;
    } else {
        heard = min(1, heard + _amount);
    }
}


// ============================================================== sight

/// Is there a wall or a shut door (o_door25) on the line between two points?
/// Open doors have no collision box (see door_open in scr_doors), so they never count.
/// _ignore: one door that does not count (optional), e.g. the door a sound is made at.
function stealth_wall_on_line(_x1, _y1, _x2, _y2, _ignore = noone) {
    if (collision_line(_x1, _y1, _x2, _y2, o_wall25, false, true) != noone) return true;
    // Every shut door on the line, so that the ignored one can be skipped.
    static _list = ds_list_create();
    ds_list_clear(_list);
    var _n = collision_line_list(_x1, _y1, _x2, _y2, o_door25, false, true, _list, false);
    for (var _i = 0; _i < _n; _i++) {
        if (_list[| _i] != _ignore) return true;
    }
    return false;
}

/// Is the line between two points blocked by a wall or furniture (o_wall and its children)?
/// Anything the first point stands inside does not count (someone lying next to a sofa).
function stealth_line_blocked(_x1, _y1, _x2, _y2) {
    static _list = ds_list_create();
    ds_list_clear(_list);
    var _n = collision_line_list(_x1, _y1, _x2, _y2, o_wall, false, true, _list, false);
    for (var _i = 0; _i < _n; _i++) {
        var _w = _list[| _i];
        var _inside = (_x1 >= _w.bbox_left && _x1 <= _w.bbox_right && _y1 >= _w.bbox_top && _y1 <= _w.bbox_bottom);
        if (!_inside) return true;
    }
    return false;
}

/// Can someone at (_x, _y), looking towards _dir, see the burglar?
/// Returns -1 if not, otherwise how close the burglar is: 0 at the far end of the cone, 1 right in front.
function stealth_sees_player(_x, _y, _dir) {
    if (!instance_exists(o_player)) return -1;
    var _px = _x;
    var _py = _y;
    with (o_player) {
        _px = box_cx();
        _py = box_cy();
    }
    var _dist = point_distance(_x, _y, _px, _py);
    if (_dist > STEALTH_VIEW_RANGE) return -1;
    if (abs(angle_difference(point_direction(_x, _y, _px, _py), _dir)) > STEALTH_VIEW_HALF) return -1;
    if (stealth_line_blocked(_x, _y, _px, _py)) return -1;
    return 1 - _dist / STEALTH_VIEW_RANGE;
}

/// How much the eye meter fills per step while someone sees the burglar.
/// _close is 0..1 from stealth_sees_player. Close up is quicker, darkness slows it down to
/// about a third, and sneaking cuts it to STEALTH_SNEAK_SEE (about a third). Sneaking also
/// halves your speed, so it must cut the rate by MORE than half: otherwise crossing a vision
/// cone while sneaking would fill the meter exactly as much as walking across it.
function stealth_see_rate(_close) {
    var _rate = 0.005 + 0.025 * _close;   // in full light: about 3 s at the far end, under 1 s up close
    var _sneak = false;
    var _px = 0;
    var _py = 0;
    with (o_player) {
        _sneak = sneaking;
        _px = box_cx();
        _py = box_cy();
    }
    if (_sneak) _rate *= STEALTH_SNEAK_SEE;
    _rate *= 0.35 + 0.65 * style25_light_at(_px, _py);
    return _rate;
}

/// How far a ray goes before it hits a wall or a shut door (vision cones stop there, not at furniture).
function stealth_ray_length(_x, _y, _dir, _range) {
    var _ex = _x + lengthdir_x(_range, _dir);
    var _ey = _y + lengthdir_y(_range, _dir);
    if (!stealth_wall_on_line(_x, _y, _ex, _ey)) return _range;
    var _lo = 0;
    var _hi = _range;
    repeat (6) {
        var _mid = (_lo + _hi) * 0.5;
        if (stealth_wall_on_line(_x, _y, _x + lengthdir_x(_mid, _dir), _y + lengthdir_y(_mid, _dir))) {
            _hi = _mid;
        } else {
            _lo = _mid;
        }
    }
    return _lo;
}

/// A see-through vision cone on the floor, fading out towards its far end.
/// _range and _half (how far, and half the width in degrees) are the people's unless given:
/// security cameras (scr_security) pass their own.
function stealth_cone_draw(_x, _y, _dir, _col, _alpha, _range = STEALTH_VIEW_RANGE, _half = STEALTH_VIEW_HALF) {
    var _rays = 16;
    var _xs = [];
    var _ys = [];
    var _as = [];
    for (var _i = 0; _i <= _rays; _i++) {
        var _a = _dir - _half + 2 * _half * _i / _rays;
        var _len = stealth_ray_length(_x, _y, _a, _range);
        _xs[_i] = _x + lengthdir_x(_len, _a);
        _ys[_i] = _y + lengthdir_y(_len, _a);
        _as[_i] = _alpha * (1 - 0.8 * _len / _range);
    }
    draw_primitive_begin(pr_trianglelist);
    for (var _i = 0; _i < _rays; _i++) {
        draw_vertex_colour(_x, _y, _col, _alpha);
        draw_vertex_colour(_xs[_i], _ys[_i], _col, _as[_i]);
        draw_vertex_colour(_xs[_i + 1], _ys[_i + 1], _col, _as[_i + 1]);
    }
    draw_primitive_end();
}


// ============================================================== busted

/// Caught. The run is over (you keep 25% of the cash) and the end screen says BUSTED.
/// R then goes back to the hideout.
function stealth_bust(_reason) {
    if (global.busted || global.escaped) return;
    if (results_open()) return;   // the house is finished: too late to catch you
    // Already standing in the exit this step: the burglar got away just in time.
    var _leaving = false;
    with (o_player) {
        if (place_meeting(x, y, o_exit)) _leaving = true;
    }
    if (_leaving) {
        // Keep the meter just below full, so the next house does not start one glance from BUSTED.
        global.detect = min(global.detect, 0.9);
        return;
    }
    global.busted = true;
    global.bust_reason = _reason;
    // Stop any lock picking: its panel would be drawn over the BUSTED screen.
    with (o_lockpick) instance_destroy();
    run_end(false);
}


// ============================================================== the people (o_npc25)

/// Run by o_npc25 in its Step event for a sleeper: asleep -> standing up -> awake -> asleep.
/// Asleep, the "?" fills with every sound; full means they wake up. Awake, they look at the
/// last sound for 4 seconds, then close their eyes, and lie down after 6 quiet seconds.
function stealth_sleeper_step() {
    var _fps = game_get_speed(gamespeed_fps);
    switch (state) {
        case "sleep":
            if (heard >= 1) {
                house_note_wake();   // someone woken up: no GHOST badge for this house (scr_score)
                state = "wake";
                state_t = round(0.5 * _fps);   // half a second to get up
                look_x = heard_x;
                look_y = heard_y;
            }
            break;
        case "wake":
            state_t -= 1;
            if (state_t <= 0) {
                state = "awake";
                quiet_t = 0;
                heard = 0;
            }
            break;
        case "awake":
            quiet_t += 1;
            if (quiet_t > 6 * _fps) {
                state = "sleep";
                heard = 0;
            }
            break;
    }
    if (state == "awake") {
        view_target = point_direction(box_cx(), box_cy(), look_x, look_y);
    }
}

/// Run by o_npc25 in its Step event for a talker: chats facing `facing`, and every
/// `look_every` seconds glances towards `look_dir` for 2 seconds.
function stealth_talker_step() {
    var _fps = game_get_speed(gamespeed_fps);
    routine_t += 1;
    if (routine_t >= round((look_every + 2) * _fps)) routine_t = 0;
    glancing = (routine_t >= round(look_every * _fps));
    view_target = glancing ? stealth_dir_angle(look_dir) : base_dir;
}

/// Run by o_npc25 in its Step event for a patrol: walks from point to point of its route,
/// waits at each point, then walks on to the next (back to the first after the last).
/// Shut doors on the way are opened as they reach them.
function stealth_patrol_step() {
    walking = false;
    if (array_length(points) < 2) return;   // a route needs two points; otherwise stand still
    if (wait_t > 0) {
        wait_t -= 1;
        return;
    }
    var _goal = points[goal];
    var _dx = _goal.x - box_cx();
    var _dy = _goal.y - box_cy();
    var _dist = point_distance(0, 0, _dx, _dy);
    if (_dist <= walk_speed) {
        // Arrived: stand still for the point's wait, then head for the next point.
        x += _dx;
        y += _dy;
        wait_t = _goal.wait;
        goal = (goal + 1) mod array_length(points);
    } else {
        stealth_patrol_open_doors(_dx, _dy, _dist);   // a shut door right ahead: open it (scr_doors)
        x += _dx / _dist * walk_speed;
        y += _dy / _dist * walk_speed;
        view_target = point_direction(0, 0, _dx, _dy);
        walking = true;
        walk_t += 1;
    }
}

/// Run by an o_npc25 sleeper (End Step, once): the bed it lies on, or noone.
/// A bed is an o_prop25 whose kind is a bed (look.bed, see style25_catalog) and whose art
/// rectangle has the sleeper's feet in it. Nobody moves while asleep and people never collide
/// with furniture, so the bed's collision box does not get in their way.
function stealth_npc_find_bed() {
    var _fx = box_cx();
    var _fy = box_y2();
    var _bed = noone;
    with (o_prop25) {
        if (look.bed && _fx >= art_x1 && _fx <= art_x2 && _fy >= art_y1 && _fy <= art_y2) _bed = id;
    }
    return _bed;
}

/// Is this o_npc25 awake (eyes open, or at least standing up)? Sleepers lying down are not.
function stealth_npc_awake() {
    if (kind != "sleeper") return true;
    return (state == "awake");
}

/// Are this o_npc25's eyes open, so it can see (and shows a vision cone)?
/// A sleeper who got up looks around for 4 seconds, then just stands there yawning.
function stealth_npc_eyes_open() {
    if (kind != "sleeper") return true;
    return (state == "awake" && quiet_t < 4 * game_get_speed(gamespeed_fps));
}

/// Run by o_npc25 in its Draw event: the shadow and the pixel-art person.
function stealth_npc_draw() {
    if (!variable_global_exists("s25_npc")) return;   // only 2.5D rooms (o_world25) make the sprites
    var _cx = round(box_cx() / S25) * S25;
    var _by = round(box_y2() / S25) * S25;
    var _spr = style25_npc_sprite(outfit_name);

    if (kind == "sleeper" && state == "sleep") {
        // Lying down: head on the left - or on the right on a flipped bed (headboard on the right).
        var _lie_flip = 1;
        if (on_bed != noone && instance_exists(on_bed) && on_bed.flip) _lie_flip = -1;
        if (on_bed == noone) draw_sprite_ext(spr_shadow, 0, _cx, _by - 4, 52 / 64, 14 / 64, 0, c_white, 0.4);
        draw_sprite_ext(_spr, 9, _cx, _by, _lie_flip * S25, S25, 0, c_white, 1);
        return;
    }

    // Which way: side view for left/right, otherwise towards or away from the camera.
    var _dx = lengthdir_x(1, view_dir);
    var _dy = lengthdir_y(1, view_dir);
    var _first = 0;
    var _flip = 1;
    if (abs(_dx) > abs(_dy) + 0.01) {
        _first = 6;
        if (_dx < 0) _flip = -1;
    } else if (_dy < 0) {
        _first = 3;
    }
    var _frame = _first + (walking ? 1 + ((walk_t div 10) mod 2) : 0);

    draw_sprite_ext(spr_shadow, 0, _cx, _by - 2, 24 / 64, 9 / 64, 0, c_white, 0.45);
    draw_sprite_ext(_spr, _frame, _cx, _by, _flip * S25, S25, 0, c_white, 1);
}

/// Run by o_npc25 in Draw End (after the night lighting, so it stays readable):
/// "z" while asleep, a "?" that grows with what they heard, "!" when they see you,
/// "..." while chatting.
function stealth_npc_draw_marks() {
    var _cx = box_cx();
    var _head = box_y2() - 58;   // just above the head of someone standing
    var _lying = (kind == "sleeper" && state == "sleep");
    if (_lying) _head = box_y2() - 34;

    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);

    if (_lying) {
        // Floating "z"s, slowly rising and fading
        for (var _k = 0; _k < 2; _k++) {
            var _t = ((current_time / 1400) + _k * 0.5) mod 1;
            ui_text(_cx + 10 + _t * 12, _head - _t * 22, "z", 9 + 5 * _t, c_white, 0.9 * (1 - _t));
        }
    }

    if (seeing) {
        // Pops in big the moment they spot the burglar (seen_pop, see o_npc25 Step), then settles.
        ui_text_shadow(_cx, _head - 4 - 6 * seen_pop, "!", 22 * (1 + 0.8 * seen_pop), STEALTH_RED, 1);
    } else if (kind == "sleeper" && state == "wake") {
        ui_text_shadow(_cx, _head - 4, "!?", 18, STEALTH_ORANGE, 1);
    } else if (stealth_npc_eyes_open() && (alert_t > 0 || kind == "sleeper")) {
        ui_text_shadow(_cx, _head - 4, "?", 20, STEALTH_YELLOW, 1);   // looking for what they heard
    } else if (heard > 0.02) {
        // The "?" grows with every sound they hear, and shrinks again while it is quiet.
        ui_text_shadow(_cx, _head - 4, "?", 8 + 12 * heard, STEALTH_YELLOW, 0.4 + 0.6 * heard);
    } else if (kind == "talker" && !glancing) {
        // Speech bubble
        draw_panel(_cx - 13, _head - 13, _cx + 13, _head + 3, 5, c_white, 0.9);
        ui_text(_cx, _head - 6, "...", 10, HUD_DARK, 0.6 + 0.4 * sin(current_time / 220));
    } else if (kind == "sleeper" && state == "awake") {
        ui_text(_cx + 8, _head, "z", 9, c_white, 0.6);   // yawning, about to lie down again
    }

    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}
