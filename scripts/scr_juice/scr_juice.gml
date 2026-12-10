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
/// GUARD THOUGHTS (0.8): drawing only as well (o_stealth25 Draw, after the sound rings).
///   - GHOST: when someone loses sight of the burglar, an orange burglar silhouette stays where
///     they last saw them (ghost_* in o_npc25, set in its Step) while they search there; it
///     fades over GHOST_FADE frames when that search ends, and goes at once if they see you again.
///   - NOISE PIN: a small yellow diamond with a "?" on the spot someone is going to check because
///     they HEARD something (search_kind "noise"), while they turn, walk there and look around.
///   - INTENT LINE: marching yellow dots from a searcher who is turning or walking ("turn", "go")
///     to the spot, for searchers within NPC_RING_NEAR of the burglar; fainter through a wall.
///   None of these is drawn during the alarm (everyone hunts you then: it would only clutter).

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
#macro GHOST_FADE             20     // frames the last-known-position ghost takes to fade out
#macro GHOST_SAME             8      // ghosts closer than this (room px) are drawn once
#macro INTENT_DOT_GAP         14     // room px between two dots of a searcher's intent line
#macro INTENT_SPEED           0.5    // room px per frame the dots march towards the spot
#macro INTENT_ALPHA           0.45   // the intent dots, nothing in between
#macro INTENT_ALPHA_WALL      0.2    // the intent dots with a wall between the burglar and the searcher
#macro PIN_ALPHA              0.6    // the yellow diamond where a sound is being searched for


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


// ============================================================== guard thoughts (0.8)

/// Run by o_stealth25 in its Draw event: the last-known-position ghosts. For each o_npc25 that
/// holds one (ghost_a > 0), a flat orange burglar silhouette where it last saw the burglar,
/// pulsing between about 0.25 and 0.45 alpha (times ghost_a). Ghosts closer than GHOST_SAME to
/// one already listed are drawn once (the strongest). Only reads the people: it changes nothing.
function npc_ghost_draw() {
    if (global.alarm_on) return;
    if (!variable_global_exists("s25_burglar") || global.s25_burglar == -1) return;   // made by style25_assets
    // Collect them, one per spot
    var _list = [];
    with (o_npc25) {
        if (ghost_a > 0) {
            var _same = -1;
            for (var _i = 0; _i < array_length(_list); _i++) {
                if (point_distance(_list[_i].x, _list[_i].y, ghost_x, ghost_y) < GHOST_SAME) _same = _i;
            }
            var _g = { x: ghost_x, y: ghost_y, a: ghost_a, frame: ghost_frame, flip: ghost_flip };
            if (_same == -1) {
                array_push(_list, _g);
            } else if (ghost_a > _list[_same].a) {
                _list[_same] = _g;
            }
        }
    }
    if (array_length(_list) == 0) return;
    var _pulse = 0.35 + 0.10 * sin(current_time / 250);
    gpu_set_fog(true, STEALTH_ORANGE, 0, 0);   // every pixel of the sprite becomes flat orange
    for (var _i = 0; _i < array_length(_list); _i++) {
        var _g = _list[_i];
        var _gx = round(_g.x / S25) * S25;
        var _feet = round((_g.y + 6) / S25) * S25;   // the feet box is 12 px tall: its bottom edge
        draw_sprite_ext(global.s25_burglar, _g.frame, _gx, _feet, _g.flip * S25, S25, 0, c_white, _g.a * _pulse);
    }
    gpu_set_fog(false, c_white, 0, 0);
}

/// Run by o_stealth25 in its Draw event: the noise pins. For each o_npc25 searching because it
/// heard something (search_kind "noise") or saw a dark lamp ("lamp", lamp switches in
/// scr_security) and turning, walking or looking ("turn", "go", "look"): a 5 x 5 art px yellow
/// diamond on the spot (search_x, search_y) with a small "?" above it - or, for a lamp, a tiny
/// light bulb (3 x 3 art px on a 1 x 2 stem), so the player learns why they are coming.
/// Only reads the people: it changes nothing.
function npc_noise_pin_draw() {
    if (global.alarm_on) return;
    var _e = S25;
    with (o_npc25) {
        var _pin = (search_kind == "noise" || search_kind == "lamp");
        if (_pin && (search == "turn" || search == "go" || search == "look")) {
            var _cx = round(search_x / _e) * _e;
            var _cy = round(search_y / _e) * _e;
            // Rows 1, 3, 5, 3, 1 art px wide, the middle row on the spot
            for (var _r = -2; _r <= 2; _r++) {
                var _half = 2 - abs(_r);
                draw_box(_cx - _half * _e, _cy + _r * _e, _cx + (_half + 1) * _e, _cy + (_r + 1) * _e, STEALTH_YELLOW, PIN_ALPHA);
            }
            if (search_kind == "lamp") {
                // The bulb: a 1 x 2 stem standing where the "?" would, a 3 x 3 glass on top,
                // with a dark outline like the "?" has (STEALTH_INK_CHAR)
                draw_box(_cx - 2 * _e, _cy - 9 * _e, _cx + 3 * _e, _cy - 4 * _e, STEALTH_INK_CHAR, PIN_ALPHA);
                draw_box(_cx - _e, _cy - 4 * _e, _cx + 2 * _e, _cy - 3 * _e, STEALTH_INK_CHAR, PIN_ALPHA);
                draw_box(_cx, _cy - 5 * _e, _cx + _e, _cy - 3 * _e, STEALTH_YELLOW, PIN_ALPHA);
                draw_box(_cx - _e, _cy - 8 * _e, _cx + 2 * _e, _cy - 5 * _e, STEALTH_YELLOW, PIN_ALPHA);
            } else {
                stealth_draw_glyph("?", _cx, _cy - 3 * _e, 1, STEALTH_YELLOW, PIN_ALPHA);
            }
        }
    }
}

/// Run by o_stealth25 in its Draw event: the intent lines. For each o_npc25 searching in "turn"
/// or "go" within NPC_RING_NEAR of the burglar: 2 x 2 art px dots every INTENT_DOT_GAP room px
/// from its feet to the spot it is going to, marching towards the spot at INTENT_SPEED px per
/// frame (worked out from current_time, so it needs no variable). Fainter (INTENT_ALPHA_WALL)
/// with a wall or shut door between the burglar and the searcher. Only reads: it changes nothing.
function npc_intent_draw() {
    if (global.alarm_on) return;
    if (!instance_exists(o_player)) return;
    var _bx = 0;
    var _by = 0;
    with (o_player) {
        _bx = box_cx();
        _by = box_cy();
    }
    var _e = S25;
    var _frames = current_time * game_get_speed(gamespeed_fps) / 1000;
    var _phase = (_frames * INTENT_SPEED) mod INTENT_DOT_GAP;   // 0 .. INTENT_DOT_GAP: how far the dots have marched
    with (o_npc25) {
        if ((search == "turn" || search == "go") && point_distance(_bx, _by, box_cx(), box_cy()) <= NPC_RING_NEAR) {
            var _x1 = box_cx();
            var _y1 = box_y2();
            var _len = point_distance(_x1, _y1, search_x, search_y);
            var _dir = point_direction(_x1, _y1, search_x, search_y);
            var _alpha = INTENT_ALPHA;
            if (stealth_wall_on_line(_bx, _by, box_cx(), box_cy())) _alpha = INTENT_ALPHA_WALL;
            var _d = _phase;
            while (_d < _len) {
                var _dx = round((_x1 + lengthdir_x(_d, _dir)) / _e) * _e;
                var _dy = round((_y1 + lengthdir_y(_d, _dir)) / _e) * _e;
                draw_box(_dx - _e, _dy - _e, _dx + _e, _dy + _e, STEALTH_YELLOW, _alpha);
                _d += INTENT_DOT_GAP;
            }
        }
    }
}


// ============================================================== big score: value-scaled loot (0.9)
// A pickup feels as big as the item is worth (loot_pickup_fx, run by o_player when it steals):
//   small (under LOOT_TIER_MID)   - the pickup sound a bit higher, a normal "+$150" popup
//   mid   (LOOT_TIER_MID and up)  - the pickup sound, a bigger popup and 3 gold sparks
//   big   (LOOT_TIER_BIG and up)  - a 4-frame hitstop with a small gold flash, the bell cascade
//                                   (snd_big_score), a big popup that stays longer, 6 sparks
//   the Fence Order's item        - the popup says "ORDER  +$450" (the bounty), the OR chip on the
//                                   HUD slams (global.or_slam_t, o_stealth25 Draw GUI) and a stamp
//                                   sound plays, on top of its value tier
// The HUD's loot bar also flashes when half the house is taken and stamps HOUSE CLEARED at 100%
// (LOOT_WIN_FLASH, o_stealth25 Draw GUI). tools/getaway_sim.py counts the items in each tier.

#macro LOOT_TIER_MID  400   // $ from which an item is "mid"
#macro LOOT_TIER_BIG  1000  // $ from which an item is "big"
#macro LOOT_WIN_FLASH 8     // frames the loot bar flashes white when half the house is taken

/// The tier of an item worth _value: 0 small, 1 mid, 2 big.
function loot_tier(_value) {
    if (_value >= LOOT_TIER_BIG) return 2;
    if (_value >= LOOT_TIER_MID) return 1;
    return 0;
}

/// Run by o_player when it steals _name (worth _value) at (_x, _y) in the room: the popup,
/// sound, sparks and hitstop for its value tier (see above). _is_order: it is the house's Fence
/// Order item and the order was not filled before (o_player works that out from _name with
/// house_order_name / house_order_filled before the item goes in the bag).
function loot_pickup_fx(_name, _value, _x, _y, _is_order) {
    var _popup = instance_create_depth(_x, _y - 14, -30, o_popup);
    _popup.text = "+" + money_string(_value);
    var _tier = loot_tier(_value);
    var _sparks = 0;
    if (_tier == 2) {
        juice_hit(0.2, _x, _y, 4, 0.12, HUD_GOLD);   // a short hitstop and a gold flash
        sfx(snd_big_score);
        _popup.size = 30;
        _popup.life_max = 70;
        _sparks = 6;
    } else if (_tier == 1) {
        sfx(snd_pickup, _x, _y, 1, 1.0);
        _popup.size = 20;
        _sparks = 3;
    } else {
        sfx(snd_pickup, _x, _y, 1, 1.12);
    }
    // Gold sparks flying up and out from the item (the popup draws them)
    for (var _i = 0; _i < _sparks; _i++) {
        var _dir = 50 + 80 * (_i + 0.5) / _sparks + random_range(-10, 10);   // a fan, upwards
        var _speed = random_range(2, 3.5);
        array_push(_popup.sparks, {
            x: _x,
            y: _y - 6,
            vx: lengthdir_x(_speed, _dir),
            vy: lengthdir_y(_speed, _dir),
        });
    }
    // The Fence Order's item: the bounty on the popup, and the OR chip on the HUD slams down
    if (_is_order) {
        var _bounty = 0;
        if (house_active() && variable_struct_exists(global.house, "order_bounty")) _bounty = global.house.order_bounty;
        _popup.text = "ORDER  +" + money_string(_bounty);
        global.or_slam_t = 6;
        var _stamp = asset_get_index("snd_stamp_good");   // by name: nothing if the sound is missing
        if (_stamp != -1 && audio_exists(_stamp)) sfx(_stamp, _x, _y);
    }
}

/// Draws the loot bar's stamp (_lb is global.loot_bar: "HOUSE CLEARED" / "BIG SCORE - GET OUT")
/// under the HUD chips at alpha _a: it lands from 1.6x to 1x (results_pop_scale) and fades in
/// its last 15 frames. Only draws: o_stealth25 Draw GUI counts _lb.stamp_t down, and o_game
/// Draw GUI draws it, frozen, while the burglar slips out (the stealth HUD is hidden then).
function loot_stamp_draw(_lb, _a) {
    if (_lb.stamp_t <= 0) return;
    var _st = _lb.stamp_len - _lb.stamp_t;   // frames since it appeared
    var _st_scale = results_pop_scale(_st, 0);
    var _st_a = clamp(_lb.stamp_t / 15, 0, 1) * _a;
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    ui_text(26, 292, _lb.stamp, 28 * _st_scale, c_black, 0.6 * _st_a);   // a dark outline under it
    ui_text(22, 288, _lb.stamp, 28 * _st_scale, c_black, 0.6 * _st_a);
    ui_text_shadow(24, 290, _lb.stamp, 28 * _st_scale, _lb.stamp_col, _st_a);
}


// ============================================================== edge eyes and the exit compass (1.1)
//
// Readable danger off screen (drawing only, o_stealth25 Draw GUI, under the eye meter):
//   - EDGE EYES: a small pixel chevron on the screen's edge, pointing at a watcher you cannot see:
//     red (pulsing with how fast they fill the meter) while a person sees you, orange while
//     someone searches a spot within EDGE_SEARCH_NEAR of you, yellow while someone's "?" is more
//     than EDGE_HEARD full, camera blue while a working camera sees you. During the alarm the
//     nearest hunters are red. At most EDGE_MAX, nearest first, twice as big within EDGE_NEAR.
//   - EXIT COMPASS: three green chevrons and "EXIT" pointing at the nearest exit once a quarter of
//     the house's loot is taken (EXIT_SHARE), or at once when the alarm rings. In the alarm's
//     final seconds it pops bigger on every beat. Not while hidden in a wardrobe.
// The macros (EDGE_*, EXIT_SHARE) are in scr_stealth.

/// The rows of an edge chevron pointing towards _dir (snapped to the nearest of 8 directions):
/// "#" body, "." empty (edge_glyph_draw adds the INK outline). Built by hand, so every
/// direction stays crisp pixel art (no sprite rotation).
function edge_glyph_rows(_dir) {
    var _oct = round(((_dir mod 360) + 360) / 45) mod 8;   // 0 right, 1 up-right, 2 up ... 7 down-right
    switch (_oct) {
        case 0: return ["##...", ".##..", "..##.", "...##", "..##.", ".##..", "##..."];   // right
        case 1: return ["#####", "#####", "...##", "...##", "...##"];                      // up-right
        case 2: return ["...#...", "..###..", ".##.##.", "##...##", "#.....#"];            // up
        case 3: return ["#####", "#####", "##...", "##...", "##..."];                      // up-left
        case 4: return ["...##", "..##.", ".##..", "##...", ".##..", "..##.", "...##"];   // left
        case 5: return ["##...", "##...", "##...", "#####", "#####"];                      // down-left
        case 6: return ["#.....#", "##...##", ".##.##.", "..###..", "...#..."];            // down
    }
    return ["...##", "...##", "...##", "#####", "#####"];                                  // down-right
}

/// Draws an edge chevron (edge_glyph_rows) centred at (_gx, _gy) in HUD px, pointing towards _dir,
/// in _col with a 1 art px INK outline (STEALTH_INK_CHAR, like the "!" and "?" marks).
/// One art pixel is 2 x _scale HUD px (rounded to whole pixels).
function edge_glyph_draw(_gx, _gy, _dir, _col, _scale, _alpha) {
    var _rows = edge_glyph_rows(_dir);
    var _h = array_length(_rows);
    var _w = string_length(_rows[0]);
    var _e = max(1, round(2 * _scale));
    var _left = round(_gx - _w * _e / 2);
    var _top = round(_gy - _h * _e / 2);
    // The outline: every empty cell (also the ring round the glyph) next to a body pixel
    for (var _y = -1; _y <= _h; _y++) {
        for (var _x = -1; _x <= _w; _x++) {
            if (stealth_glyph_filled(_rows, _x, _y)) continue;
            var _near = false;
            for (var _ny = -1; _ny <= 1; _ny++) {
                for (var _nx = -1; _nx <= 1; _nx++) {
                    if (stealth_glyph_filled(_rows, _x + _nx, _y + _ny)) _near = true;
                }
            }
            if (_near) draw_box(_left + _x * _e, _top + _y * _e, _left + (_x + 1) * _e, _top + (_y + 1) * _e, STEALTH_INK_CHAR, _alpha);
        }
    }
    // The body
    for (var _y = 0; _y < _h; _y++) {
        for (var _x = 0; _x < _w; _x++) {
            if (stealth_glyph_filled(_rows, _x, _y)) {
                draw_box(_left + _x * _e, _top + _y * _e, _left + (_x + 1) * _e, _top + (_y + 1) * _e, _col, _alpha);
            }
        }
    }
}

/// Half the size (HUD px) of an edge chevron drawn at _scale (edge_glyph_draw): its longest
/// side is 7 art px plus a 1 art px outline at each end.
function edge_glyph_half(_scale) {
    return 9 * max(1, round(2 * _scale)) * 0.5;
}

/// Is the room point (_x, _y) off screen, or within EDGE_INSET room px of the view's edge?
function edge_off_screen(_x, _y) {
    var _cam = view_camera[0];
    var _vx = camera_get_view_x(_cam) + EDGE_INSET;
    var _vy = camera_get_view_y(_cam) + EDGE_INSET;
    var _vx2 = camera_get_view_x(_cam) + camera_get_view_width(_cam) - EDGE_INSET;
    var _vy2 = camera_get_view_y(_cam) + camera_get_view_height(_cam) - EDGE_INSET;
    return (_x < _vx || _x > _vx2 || _y < _vy || _y > _vy2);
}

/// The bottom of the stack under the eye meter (HUD px): HUD_STACK_TOP, plus the ALARM panel
/// while the alarm rings, plus the SNEAKING panel while Shift is held - the same sums as
/// o_stealth25's Draw GUI uses to lay that stack out (both use the HUD_* macros in scr_stealth).
/// Uses: global.alarm_on, o_player.sneaking.
function hud_stack_bottom() {
    var _below = HUD_STACK_TOP;
    if (global.alarm_on) _below += HUD_ALARM_H;
    var _sneak = false;
    with (o_player) _sneak = sneaking;
    if (_sneak) _below += HUD_SNEAK_H;
    return _below;
}

/// The HUD panels the edge chevrons and the First Sight label must not sit on, as an array of
/// [x1, y1, x2, y2] in HUD px (each drawn later than the chevrons, so it would hide them):
///   - the top band: o_game's loot panel and bag slots, the gem, eye meter, lockpick and coin
///     panels (from the left edge to EDGE_HUD_X2 right of the middle, down to HUD_STACK_TOP),
///   - the ALARM / SNEAKING stack under the eye meter (hud_stack_bottom) and, in the alarm's
///     final seconds, the slamming digit under it (scr_security),
///   - in a house: the live-badge block on the left (loot bar, chips, OR chip, stamp) and the
///     "badge lost" message (o_stealth25's toasts),
///   - o_game's TIME / BEST panels in the top right corner (score_draw_timer),
///   - o_game's key bar at the bottom, and a First Night tip above it while one is up.
function edge_hud_rects() {
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _cx = _gw * 0.5;
    var _rects = [];
    array_push(_rects, [0, 0, _cx + EDGE_HUD_X2, HUD_STACK_TOP]);
    var _stack = hud_stack_bottom();
    if (_stack > HUD_STACK_TOP) array_push(_rects, [_cx - HUD_STACK_HALF, HUD_STACK_TOP, _cx + HUD_STACK_HALF, _stack]);
    if (global.alarm_on && global.alarm_beat > 0 && global.alarm_timer <= ALARM_FINAL) {
        var _dy = HUD_STACK_TOP + ALARM_DIGIT_DY;
        array_push(_rects, [_cx - ALARM_DIGIT_PX, _dy - ALARM_DIGIT_PX * 0.8, _cx + ALARM_DIGIT_PX, _dy + ALARM_DIGIT_PX * 0.8]);
    }
    if (house_active() && house_is_room(room) && room != hideout) {
        array_push(_rects, [0, HUD_STACK_TOP, EDGE_LEFT_HUD_X2, EDGE_LEFT_HUD_Y2]);
        var _toast_w = 0;
        with (o_stealth25) {
            if (array_length(toasts) > 0) _toast_w = ui_text_width(toasts[0].text, 20) + 28;
        }
        if (_toast_w > 0) array_push(_rects, [24, 214, 24 + _toast_w, 248]);
    }
    // o_game's TIME (and BEST) panels in the top right, drawn over us in Draw GUI End
    if (score_timer_shown()) {
        var _ty2 = (global.save.best_time > 0) ? TIMER_BEST_Y2 : TIMER_PANEL_Y2;
        array_push(_rects, [_gw - TIMER_PANEL_X1OFF, TIMER_PANEL_Y1, _gw - TIMER_PANEL_X2OFF, _ty2]);
    }
    array_push(_rects, [0, _gh - 70, _gw, _gh]);   // o_game's key bar
    // A First Night tip (not a First Sight callout) above the key bar: tip_draw's panel
    if (variable_global_exists("tips") && array_length(global.tips) > 0) {
        var _tip = global.tips[0];
        var _sight = variable_struct_exists(_tip, "sight") && _tip.sight;
        if (!_sight) {
            var _tw = ui_text_width(_tip.text, 24) + 48;
            array_push(_rects, [_cx - _tw * 0.5, _gh - 144, _cx + _tw * 0.5, _gh - 96]);
        }
    }
    return _rects;
}

/// Does the box _x1, _y1, _x2, _y2 (HUD px) overlap any rectangle in _rects (edge_hud_rects)?
function edge_rects_hit(_rects, _x1, _y1, _x2, _y2) {
    for (var _i = 0; _i < array_length(_rects); _i++) {
        var _r = _rects[_i];
        if (_x2 > _r[0] && _x1 < _r[2] && _y2 > _r[1] && _y1 < _r[3]) return true;
    }
    return false;
}

/// Where on the screen's edge a chevron for the room point (_x, _y) goes: on the line from the
/// middle of the screen towards the point, EDGE_GUI_IN HUD px inside the left, right and top
/// edges and EDGE_GUI_BOTTOM inside the bottom one. If the chevron (_half HUD px from its middle
/// to its edge) would sit on a HUD panel (edge_hud_rects), it slides along that same line
/// towards the middle, 4 px at a time, until it is clear. _reach is for a row of chevrons (the
/// exit compass): the row runs _reach HUD px inwards from the spot, and the whole row must be clear.
/// The direction from the middle is kept (the chevron still points straight at the point).
/// Returns [x, y, dir] in HUD px (dir: the way to the point, degrees). Shared by the edge eyes
/// and the exit compass.
function edge_place(_x, _y, _half = 14, _reach = 0) {
    var _cam = view_camera[0];
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _kx = _gw / camera_get_view_width(_cam);    // HUD px per room px
    var _ky = _gh / camera_get_view_height(_cam);
    var _tx = (_x - camera_get_view_x(_cam)) * _kx;   // the point on the HUD (off its edges)
    var _ty = (_y - camera_get_view_y(_cam)) * _ky;
    var _cx = _gw * 0.5;
    var _cy = _gh * 0.5;
    var _dx = _tx - _cx;
    var _dy = _ty - _cy;
    var _len = max(1, point_distance(0, 0, _dx, _dy));
    var _t = edge_place_t(_dx, _dy, _gw, _gh);
    var _rects = edge_hud_rects();
    var _h = _half + EDGE_GUI_PAD;
    for (var _step = 0; _step < 200 && _t > 0; _step++) {
        // the spot and (for a row) the middle and the inner end of the row
        var _hit = false;
        for (var _k = 0; _k <= 2; _k++) {
            var _tk = _t - (_reach * _k / 2) / _len;
            var _qx = _cx + _dx * _tk;
            var _qy = _cy + _dy * _tk;
            if (edge_rects_hit(_rects, _qx - _h, _qy - _h, _qx + _h, _qy + _h)) _hit = true;
            if (_reach <= 0) break;
        }
        if (!_hit) break;
        _t -= 4 / _len;
    }
    _t = max(0, _t);
    return [_cx + _dx * _t, _cy + _dy * _t, point_direction(_cx, _cy, _tx, _ty)];
}

/// edge_place's helper: how far (0..1) along the line from the middle of a _gw x _gh screen by
/// (_dx, _dy) HUD px the inset edge is reached first (EDGE_GUI_IN at the top and sides,
/// EDGE_GUI_BOTTOM at the bottom).
function edge_place_t(_dx, _dy, _gw, _gh) {
    var _cx = _gw * 0.5;
    var _cy = _gh * 0.5;
    var _t = 1;
    if (_dx > 0.001) _t = min(_t, (_gw - EDGE_GUI_IN - _cx) / _dx);
    if (_dx < -0.001) _t = min(_t, (_cx - EDGE_GUI_IN) / -_dx);
    if (_dy > 0.001) _t = min(_t, (_gh - EDGE_GUI_BOTTOM - _cy) / _dy);
    if (_dy < -0.001) _t = min(_t, (_cy - EDGE_GUI_IN) / -_dy);
    return max(0, _t);
}

/// Run by o_stealth25 in Draw GUI (under the eye meter): the edge eyes (see the top of this part).
/// Uses o_npc25's seeing, see_rate, search, search_x, search_y and heard, and o_camera25's
/// seeing and disabled. Nothing while the game is paused (results, BUSTED, the getaway).
function edge_eyes_draw() {
    if (stealth_paused()) return;
    var _px = 0;
    var _py = 0;
    with (o_player) {
        _px = box_cx();
        _py = box_cy();
    }
    var _pulse = 0.5 + 0.5 * sin(current_time / 120);
    var _list = [];   // { x, y, col, a, d }
    with (o_npc25) {
        var _nx = box_cx();
        var _ny = box_cy();
        if (edge_off_screen(_nx, _ny)) {
            var _col = -1;
            var _al = 1;
            if (global.alarm_on && stealth_npc_awake()) {
                _col = STEALTH_RED;                  // the alarm: everyone hunts you
                _al = 0.6 + 0.4 * _pulse;
            } else if (seeing) {
                _col = STEALTH_RED;
                _al = 0.5 + 0.5 * min(1, see_rate / EDGE_SEE_MAX);
            } else if ((search == "go" || search == "look") && point_distance(search_x, search_y, _px, _py) <= EDGE_SEARCH_NEAR) {
                _col = STEALTH_ORANGE;
            } else if (heard > EDGE_HEARD) {
                _col = STEALTH_YELLOW;
            }
            if (_col != -1) array_push(_list, { x: _nx, y: _ny, col: _col, a: _al, d: point_distance(_nx, _ny, _px, _py) });
        }
    }
    with (o_camera25) {
        if (seeing && !disabled && edge_off_screen(eye_x, eye_y)) {
            array_push(_list, { x: eye_x, y: eye_y, col: CAMERA_BLUE, a: 0.6 + 0.4 * _pulse, d: point_distance(eye_x, eye_y, _px, _py) });
        }
    }
    if (array_length(_list) == 0) return;
    array_sort(_list, function(_a, _b) { return _a.d - _b.d; });   // nearest first
    for (var _i = 0; _i < min(EDGE_MAX, array_length(_list)); _i++) {
        var _w = _list[_i];
        var _scale = (_w.d <= EDGE_NEAR) ? EDGE_SCALE * 2 : EDGE_SCALE;
        var _spot = edge_place(_w.x, _w.y, edge_glyph_half(_scale), 0);
        edge_glyph_draw(_spot[0], _spot[1], _spot[2], _w.col, _scale, _w.a);
    }
}

/// Run by o_stealth25 in Draw GUI (under the eye meter): the exit compass (see the top of this
/// part). Three green chevrons in a row on the screen's edge towards the nearest o_exit, "EXIT"
/// under them. Only when that exit is off screen, once EXIT_SHARE of the house's loot is taken
/// or the alarm rings; never while hidden in a wardrobe or while the game is paused. In the
/// alarm's final seconds it pops to 1.25x on every beat (global.alarm_beat_t, scr_security).
function exit_compass_draw() {
    if (stealth_paused()) return;
    if (stealth_player_hidden()) return;
    var _show = global.alarm_on;
    if (house_active()) {
        var _h = global.house;
        if (_h.loot_total > 0 && global.loot_value - _h.loot_start >= _h.loot_total * EXIT_SHARE) _show = true;
    }
    if (!_show) return;
    var _px = 0;
    var _py = 0;
    with (o_player) {
        _px = box_cx();
        _py = box_cy();
    }
    // The nearest exit (by the middle of its rectangle)
    var _ex = 0;
    var _ey = 0;
    var _best = -1;
    with (o_exit) {
        var _mx = (bbox_left + bbox_right) * 0.5;
        var _my = (bbox_top + bbox_bottom) * 0.5;
        var _d = point_distance(_mx, _my, _px, _py);
        if (_best < 0 || _d < _best) {
            _best = _d;
            _ex = _mx;
            _ey = _my;
        }
    }
    if (_best < 0) return;
    if (!edge_off_screen(_ex, _ey)) return;
    // The final seconds: a pop on every beat, 1.25x back to 1x over 15 frames
    var _scale = 1;
    if (global.alarm_on && global.alarm_beat > 0 && global.alarm_timer <= ALARM_FINAL) {
        _scale = 1 + 0.25 * max(0, 1 - global.alarm_beat_t / 15);
    }
    var _e = 2 * EDGE_SCALE * _scale;           // one art pixel, in HUD px
    var _gap = 5 * _e;                          // from one chevron to the next (they just touch)
    // The spot is the outermost chevron; the whole row (2 gaps inwards) is kept off the panels
    var _spot = edge_place(_ex, _ey, edge_glyph_half(EDGE_SCALE * _scale), 2 * _gap);
    var _alphas = [1, 0.7, 0.45];               // the one nearest the edge is the brightest
    var _bx = lengthdir_x(_gap, _spot[2]);
    var _by = lengthdir_y(_gap, _spot[2]);
    for (var _i = 2; _i >= 0; _i--) {
        edge_glyph_draw(_spot[0] - _bx * _i, _spot[1] - _by * _i, _spot[2], UI_GREEN, EDGE_SCALE * _scale, _alphas[_i]);
    }
    // "EXIT" under the middle chevron when they point sideways, beside it when they point up
    // or down (the row of chevrons is upright then), kept on the screen
    var _gh = display_get_gui_height();
    var _gw = display_get_gui_width();
    var _tx = _spot[0] - _bx;
    var _ty = _spot[1] - _by + 6 * _e;
    if (abs(_by) > abs(_bx)) {
        _tx = _spot[0] - _bx + 9 * _e;
        _ty = _spot[1] - _by;
        if (_tx > _gw - 40) _tx = _spot[0] - _bx - 9 * _e;
    }
    _tx = clamp(_tx, 40, _gw - 40);
    _ty = clamp(_ty, 16, _gh - 16);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    ui_text_shadow(_tx, _ty, "EXIT", 16, UI_GREEN, 1);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}
