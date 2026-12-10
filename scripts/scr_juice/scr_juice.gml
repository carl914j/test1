/// scr_juice - impact juice in the 2.5D houses (screen shake, hitstop, screen flash) and the
/// guard "tells" (footfall rings and little arrows that warn you before someone turns).
///
/// IMPACT JUICE (0.7):
///   - TRAUMA: a big moment adds "trauma" (0..1) with juice_hit. The camera shakes by
///     JUICE_SHAKE_MAX x trauma x trauma room pixels (so a small hit is a small nudge and a big
///     one a real jolt), always in whole art pixels (S25), and trauma drains by JUICE_DECAY per
///     frame (1.0 is gone in 34 frames). Far away things shake less: the hit is scaled by
///     audio_distance_gain (the same fall-off as the sounds, scr_audio), and by the save
///     file's screen_shake setting (0..1, 0 = no shake at all).
///   - HITSTOP (freeze): for a few frames the burglar, the people and the eye meter stand
///     still, so a kick or being spotted "lands". Only for hits close to the burglar (gain at
///     least JUICE_FREEZE_MIN_GAIN). The speedrun timer keeps counting on purpose (a freeze is
///     never a free pause), cameras and lasers keep their own clocks (a 3-5 frame freeze is too
///     short to matter there).
///   - FLASH: a full-screen colour that fades out over JUICE_FLASH_TIME frames (o_game Draw GUI End).
///   o_world25 still has its old `shake` variable: anything that sets it (shake = 6) is turned
///   into trauma by juice_step, so old code keeps working.
///
/// GUARD TELLS (0.7): only drawing and sound for the player, nothing about what people see,
/// hear or do changes.
///   - Footfall rings: the NPC_RING_MAX nearest walking people within NPC_RING_NEAR of the
///     burglar leave a faint blue ring on the floor every NPC_STEP_RING_EVERY frames (fainter
///     with a wall in between). These are NOT noises (stealth_noise): nobody hears them.
///   - A talker about to glance shows an arrow towards where they will look, TELL_TIME seconds
///     before the glance. A patrol about to walk on shows an arrow towards its next point in the
///     last PATROL_TELL_TIME seconds of its wait. A camera about to turn blinks the edges of its
///     cone in the last CAMERA_TELL_TIME seconds of its wait (camera_turn_soon, scr_security).
///
/// global.juice = { trauma, freeze, fresh, flash_col, flash_a, flash_t, ox, oy } is reset by
/// o_world25 in its Create event (every 2.5D room).

#macro JUICE_SHAKE_MAX        14     // camera shake in room pixels at trauma 1
#macro JUICE_DECAY            0.03   // trauma lost per frame (1.0 is gone in 34 frames)
#macro JUICE_FLASH_TIME       10     // frames a screen flash takes to fade out
#macro JUICE_FREEZE_MIN_GAIN  0.5    // hits quieter than this (far away) never freeze the game
#macro NPC_STEP_RING_EVERY    26     // frames between two footfall rings of a walking person
#macro NPC_STEP_RING_R        70     // how big a footfall ring grows (room pixels)
#macro NPC_RING_NEAR          420    // only people this close to the burglar show footfall rings
#macro NPC_RING_MAX           3      // at most this many people show footfall rings at once
#macro NPC_STEP_SFX_MAX       2      // the nearest this many also play a quiet footstep
#macro NPC_STEP_PITCH         0.85   // their footsteps sound a bit lower than yours
#macro TELL_TIME              0.6    // seconds a talker's arrow shows before they glance
#macro PATROL_TELL_TIME       0.5    // seconds a patrol's arrow shows before they walk on
#macro CAMERA_TELL_TIME       0.4    // seconds a camera's cone edges blink before it turns
#macro NPC_RING_COLOUR        make_color_rgb(170, 190, 230)   // footfall rings: a cool, faint blue


// ============================================================== impact juice

/// Run by o_world25 in its Create event: no shake, no freeze, no flash.
function juice_reset() {
    global.juice = {
        trauma: 0,            // 0..1, how hard the camera shakes
        freeze: 0,            // frames left of hitstop
        fresh: false,         // true on the frame a freeze was set (that frame does not count)
        flash_col: c_white,   // colour of the screen flash
        flash_a: 0,           // how strong the flash started (alpha)
        flash_t: 0,           // frames left of the flash fading out
        ox: 0,                // this frame's camera shake, in room pixels
        oy: 0,
    };
}

/// Does global.juice exist yet?
function juice_ready() {
    return variable_global_exists("juice") && is_struct(global.juice);
}

/// The save file's screen_shake setting (0 = off, 1 = full), 1 if there is none.
function juice_shake_setting() {
    if (!variable_global_exists("save")) return 1;
    if (!variable_struct_exists(global.save, "screen_shake")) return 1;
    var _value = global.save.screen_shake;
    if (!is_numeric(_value)) return 1;
    return clamp(_value, 0, 1);
}

/// Something big happened at (_x, _y) in the room: shake the camera by _trauma (0..1),
/// freeze the game for _freeze frames (only when it happened near the burglar) and flash the
/// screen in _col at alpha _flash (0 = no flash). Only in 2.5D rooms (with an o_world25).
function juice_hit(_trauma, _x, _y, _freeze = 0, _flash = 0, _col = c_white) {
    if (!instance_exists(o_world25)) return;
    if (!juice_ready()) juice_reset();
    var _j = global.juice;
    var _gain = audio_distance_gain(_x, _y);   // 1 next to the burglar, AUDIO_FAR_GAIN far away (scr_audio)

    _j.trauma = min(1, _j.trauma + _trauma * _gain * juice_shake_setting());

    if (_freeze > 0 && _gain >= JUICE_FREEZE_MIN_GAIN && _freeze > _j.freeze) {
        _j.freeze = _freeze;
        _j.fresh = true;
    }

    if (_flash > 0) {
        // Keep the stronger of the new flash and what is left of the old one, and start fading again.
        var _now = _j.flash_a * _j.flash_t / JUICE_FLASH_TIME;
        if (_flash >= _now) {
            _j.flash_a = _flash;
            _j.flash_col = _col;
        } else {
            _j.flash_a = _now;
        }
        _j.flash_t = JUICE_FLASH_TIME;
    }
}

/// Run by o_world25 in its End Step, before it moves the camera: turns the old `shake`
/// variable into trauma, works out this frame's shake (global.juice.ox, oy, whole art pixels),
/// and lets the trauma, the freeze and the flash run down.
function juice_step() {
    if (!juice_ready()) juice_reset();
    var _j = global.juice;

    // Old code (and other parts of the game) still write `shake = 6`: turn it into trauma.
    if (shake > 0) {
        var _cam = view_camera[0];
        var _mid_x = camera_get_view_x(_cam) + camera_get_view_width(_cam) / 2;
        var _mid_y = camera_get_view_y(_cam) + camera_get_view_height(_cam) / 2;
        juice_hit(min(1, shake / JUICE_SHAKE_MAX), _mid_x, _mid_y);
        shake = 0;
    }

    // The shake: trauma squared, so small hits stay small. A random side per axis.
    var _size = round(JUICE_SHAKE_MAX * _j.trauma * _j.trauma / S25) * S25;
    _j.ox = _size * choose(-1, 1);
    _j.oy = _size * choose(-1, 1);
    _j.trauma = max(0, _j.trauma - JUICE_DECAY);

    // The freeze counts down (not on the frame it was set: that frame already ran).
    if (_j.fresh) {
        _j.fresh = false;
    } else {
        _j.freeze = max(0, _j.freeze - 1);
    }

    // The flash fades out
    _j.flash_t = max(0, _j.flash_t - 1);
}

/// True while a hitstop freezes the burglar, the people and the eye meter.
function juice_frozen() {
    if (!instance_exists(o_world25)) return false;
    if (!juice_ready()) return false;
    return global.juice.freeze > 0;
}

/// Run by o_game in its Draw GUI End event (in 2.5D rooms): the screen flash (a full-screen colour fading out).
function juice_draw_flash() {
    if (!juice_ready()) return;
    var _j = global.juice;
    if (_j.flash_t <= 0 || _j.flash_a <= 0) return;
    var _alpha = _j.flash_a * _j.flash_t / JUICE_FLASH_TIME;
    draw_box(0, 0, display_get_gui_width(), display_get_gui_height(), _j.flash_col, _alpha);
}


// ============================================================== guard tells (o_npc25)

/// Run by o_stealth25 in its End Step: the ids of the NPC_RING_MAX walking people nearest to
/// the burglar (within NPC_RING_NEAR), nearest first. Only they show footfall rings.
function npc_step_near_list() {
    var _list = [];
    if (!instance_exists(o_player)) return _list;
    var _bx = 0;
    var _by = 0;
    with (o_player) {
        _bx = box_cx();
        _by = box_cy();
    }
    // Every walking person close enough, with their distance
    var _all = [];
    with (o_npc25) {
        if (walking) {
            var _d = point_distance(_bx, _by, box_cx(), box_cy());
            if (_d <= NPC_RING_NEAR) array_push(_all, { who: id, dist: _d });
        }
    }
    // Pick the nearest one, then the next nearest, ... (at most NPC_RING_MAX)
    repeat (NPC_RING_MAX) {
        var _best = -1;
        for (var _i = 0; _i < array_length(_all); _i++) {
            if (_best == -1 || _all[_i].dist < _all[_best].dist) _best = _i;
        }
        if (_best == -1) break;
        array_push(_list, _all[_best].who);
        array_delete(_all, _best, 1);
    }
    return _list;
}

/// Run by an o_npc25 in its Step event while it walks: every NPC_STEP_RING_EVERY frames a faint
/// footfall ring on the floor (only if it is one of the nearest walkers, o_stealth25.step_near),
/// and for the nearest NPC_STEP_SFX_MAX a quiet, low footstep. Nobody hears these: it is NOT a
/// noise (stealth_noise), only a hint for the player.
function npc_footfall_step() {
    if (!walking) {
        step_ring_t = 0;
        return;
    }
    step_ring_t += 1;
    if (step_ring_t < NPC_STEP_RING_EVERY) return;
    step_ring_t = 0;

    // Is this person one of the nearest walkers? (its place in the list: 0 = the nearest)
    var _place = -1;
    var _me = id;
    with (o_stealth25) {
        for (var _i = 0; _i < array_length(step_near); _i++) {
            if (step_near[_i] == _me) _place = _i;
        }
    }
    if (_place == -1) return;

    // A wall between the burglar and them: the ring is fainter
    var _fx = box_cx();
    var _fy = box_cy();
    var _wall = false;
    with (o_player) _wall = stealth_wall_on_line(box_cx(), box_cy(), _fx, _fy);
    var _ring = { x: _fx, y: _fy, radius: NPC_STEP_RING_R, t: 0, npc: true, a: _wall ? 0.25 : 0.5 };
    with (o_stealth25) array_push(rings, _ring);
    if (_place < NPC_STEP_SFX_MAX) sfx(snd_step, _fx, _fy, 0.6, NPC_STEP_PITCH);
}

/// Run by an o_npc25: the direction (degrees) of its "tell" arrow right now, or -1 for none.
/// A talker shows where it will glance in the last TELL_TIME seconds of chatting; a patrol
/// standing at a point shows where it walks next in the last PATROL_TELL_TIME seconds of its
/// wait. Never while searching or staring at something (their "?" or "!" is shown then).
/// Only reads the routine's clocks: it changes nothing.
function npc_tell_dir() {
    if (search != "" || alert_t > 0) return -1;
    var _fps = game_get_speed(gamespeed_fps);
    if (kind == "talker") {
        if (glancing) return -1;
        // routine_t counts up to round(look_every * fps), where the glance starts
        if (routine_t >= round((look_every - TELL_TIME) * _fps)) return stealth_dir_angle(look_dir);
        return -1;
    }
    if (kind == "patrol") {
        var _n = array_length(points);
        if (_n < 2 || walking) return -1;
        // Standing on the point it last reached (the one before `goal`)?
        var _here = points[(goal + _n - 1) mod _n];
        if (point_distance(box_cx(), box_cy(), _here.x, _here.y) > 1) return -1;
        // After the arrival step wait_t counts wait, wait - 1, ... 0, then it walks: the last
        // PATROL_TELL_TIME seconds are wait_t < that many frames.
        if (_here.wait > 0 && wait_t < round(PATROL_TELL_TIME * _fps)) {
            var _next = points[goal];
            return point_direction(box_cx(), box_cy(), _next.x, _next.y);
        }
    }
    return -1;
}

/// The arrow glyph (stealth_glyph_rows) that points closest to the direction _dir (degrees).
function npc_tell_glyph(_dir) {
    var _quarter = round(_dir / 90) mod 4;
    if (_quarter < 0) _quarter += 4;
    switch (_quarter) {
        case 0: return ">";
        case 1: return "^";
        case 2: return "<";
    }
    return "v";
}
