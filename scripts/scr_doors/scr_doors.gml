/// scr_doors - doors, locks and safes in the 2.5D look (rooms with an o_world25).
///
/// How it plays:
///   - A closed door blocks the burglar, the people in the house and their view.
///   - E next to an unlocked door opens it (a quiet creak). Doors stay open.
///   - E next to a locked door (padlock mark) starts the lockpick game. Every pin you miss
///     breaks a pick and makes a small noise. When all pins are set, the door opens.
///   - F next to a locked door kicks it in at once: VERY loud (the whole house can hear it
///     through the walls), the screen shakes, and it counts as a kick (global.run_kicks).
///   - E next to a safe starts the same lockpick game; when it opens, its loot appears.
///   - With no lockpicks left, HOLD E next to a safe to crack it by ear: SAFE_CRACK_TIME
///     seconds per pin, silent. Letting go keeps the pins already found (crack_progress on
///     the safe). So a run that broke all its picks can still open the boss house's safe.
///   - People on patrol open closed doors on their way (they live there: they have the keys).
///
/// An open door has no collision box at all: o_door25 removes its sprite and mask when it
/// opens (an instance without a sprite or mask never collides). That is why doors keep
/// their rectangle in door_x1, door_y1, door_x2, door_y2 instead of using bbox_left etc.

#macro DOOR_CREAK_RADIUS 60      // how far opening a door can be heard (room pixels)
#macro DOOR_CREAK_LOUD   0.25    // how much it fills a listener's "?" (a footstep is 0.25 too)
#macro DOOR_KICK_RADIUS  400     // how far a kick can be heard - walls do not stop it
#macro DOOR_KICK_LOUD    1       // full "?" at once: sleepers wake up, everyone looks
#macro LOCK_MISS_RADIUS  80      // a missed pin (the pick snaps) can be heard this far
#macro LOCK_MISS_LOUD    0.35
#macro SAFE_CRACK_TIME   3       // seconds of holding E per pin to crack a safe by ear (no picks left)

#macro DOOR_WOOD       make_color_rgb(145, 80, 39)    // colours of the doors on the art sheet
#macro DOOR_WOOD_LIGHT make_color_rgb(176, 108, 58)
#macro DOOR_WOOD_DARK  make_color_rgb(117, 61, 30)
#macro DOOR_OUTLINE    make_color_rgb(78, 45, 23)


// ============================================================== doors

/// Run by an o_door25: opens it for good. It stops blocking and is drawn open.
function door_open() {
    if (is_open) return;
    is_open = true;
    locked = false;
    // No sprite and no mask = no collision box: nobody bumps into it, nobody's view is blocked.
    sprite_index = -1;
    mask_index = -1;
    // A door in a vertical wall swings open against the top of its doorway (see door_draw),
    // so it is sorted by where it now stands.
    if (vertical) depth = -(door_y1 + 2 * S25);
}

/// Run by an o_door25 when the burglar opens it with E: it opens with a quiet creak.
function door_open_creak() {
    door_open();
    stealth_noise((door_x1 + door_x2) / 2, (door_y1 + door_y2) / 2, DOOR_CREAK_RADIUS, DOOR_CREAK_LOUD);
    sfx(snd_door_creak, (door_x1 + door_x2) / 2, (door_y1 + door_y2) / 2);
}

/// Run by an o_door25 when the burglar kicks it in (F): it flies open, very loudly.
function door_kick() {
    door_open();
    stealth_noise((door_x1 + door_x2) / 2, (door_y1 + door_y2) / 2, DOOR_KICK_RADIUS, DOOR_KICK_LOUD, true);
    sfx(snd_kick, (door_x1 + door_x2) / 2, (door_y1 + door_y2) / 2);
    if (!variable_global_exists("run_kicks")) global.run_kicks = 0;
    global.run_kicks += 1;   // kicks spoil the house's rating
    juice_hit(0.7, (door_x1 + door_x2) / 2, (door_y1 + door_y2) / 2, 4);   // a big jolt and a short hitstop (scr_juice)
    // Kicked in right in front of a security camera: that sets the alarm off (scr_security).
    if (security_camera_sees_player()) security_alarm_start();
}

/// The x (or y) inside the doorway that is closest to _x (or _y). Run by an o_door25.
function door_closest_x(_x) {
    return clamp(_x, door_x1, door_x2);
}
function door_closest_y(_y) {
    return clamp(_y, door_y1, door_y2);
}

/// Run by an o_npc25 on patrol before it takes a step towards (_dx, _dy) away (_dist long):
/// a closed door right ahead is opened. People who live there have the keys, so it does not
/// matter if it is locked. It is quiet: they open their own doors every day.
function stealth_patrol_open_doors(_dx, _dy, _dist) {
    var _ahead = min(_dist, 40);
    var _x1 = box_cx();
    var _y1 = box_cy();
    var _door = collision_line(_x1, _y1, _x1 + _dx / _dist * _ahead, _y1 + _dy / _dist * _ahead, o_door25, false, true);
    if (_door != noone) {
        with (_door) {
            door_open();
            sfx(snd_door_creak, (door_x1 + door_x2) / 2, (door_y1 + door_y2) / 2);
        }
    }
}


// ============================================================== locks (doors and safes)

/// Is this lock (an o_door25 or an o_safe) still shut?
function lock_is_shut(_lock) {
    if (!instance_exists(_lock)) return false;
    if (_lock.object_index == o_door25) return !_lock.is_open;
    return true;
}

/// A sound at a lock (o_door25 or o_safe): used when a pin is missed. 2.5D rooms only.
/// The sound comes from inside the door itself, so that door does not muffle it
/// (it is passed to stealth_noise as the door to ignore); other walls and doors still do.
function lock_noise(_lock, _radius, _loudness) {
    if (!style25_active() || !instance_exists(_lock)) return;
    var _x = 0;
    var _y = 0;
    with (_lock) {
        if (object_index == o_door25) {
            _x = (door_x1 + door_x2) / 2;
            _y = (door_y1 + door_y2) / 2;
        } else {
            _x = box_cx();
            _y = box_cy();
        }
    }
    stealth_noise(_x, _y, _radius, _loudness, false, _lock);
}

/// Every pin is set: a door opens, a safe pops open and its loot appears where it stood.
/// Run by o_lockpick.
function lock_open(_lock) {
    with (_lock) {
        if (object_index == o_door25) {
            door_open();
            sfx(snd_lock_open, (door_x1 + door_x2) / 2, (door_y1 + door_y2) / 2);
            juice_hit(0.12, (door_x1 + door_x2) / 2, (door_y1 + door_y2) / 2);   // a small nudge (scr_juice)
        } else {
            sfx(snd_safe_open, box_cx(), box_cy());
            juice_hit(0.25, box_cx(), box_cy(), 0, 0.15, HUD_GOLD);   // a jolt and a gold glint (scr_juice)
            var _item = instance_create_depth(box_cx() - 16, box_cy() - 16, -10, o_item, { item_name: item_name, item_value: item_value });
            if (style25_active()) {
                // 2.5D rooms: loot is a bit smaller, and sorted like everything else on the floor.
                _item.image_xscale = 0.625;
                _item.image_yscale = 0.625;
                _item.x = box_cx() - 10;
                _item.y = box_cy() - 10;
                _item.depth = -box_y2();
            }
            instance_destroy();
        }
    }
}


// ============================================================== the burglar

/// Run by o_player (2.5D rooms): can the burglar at (_px, _py) reach the point (_cx, _cy) on
/// the thing _target without a wall or another shut door in between? You cannot use things
/// through a wall. The point is moved 1 px towards the burglar first, otherwise the line would
/// end on the wall the door sits in. _target: the door itself (it does not block), or noone.
function player_can_reach(_px, _py, _cx, _cy, _target) {
    _cx -= sign(_cx - _px);
    _cy -= sign(_cy - _py);
    return !stealth_wall_on_line(_px, _py, _cx, _cy, _target);
}

/// Run by o_player (2.5D rooms): the closest shut door, safe, fuse box, planning board or stash
/// (the last two only in the hideout) within reach, or noone.
/// Distances go to the nearest point of the door or safe, so long doorways work too.
/// Doors and safes behind a wall (in another room) do not count.
/// A fuse box (scr_security) hangs on a wall's face: it is only in reach from the floor in
/// front of (below) that wall, and not once the power is cut.
/// A switchable lamp (lamp switches in scr_security) is in reach like a safe (floor and table
/// lamps) or like the fuse box (a wall sconce); not with the power out and not in the hideout.
/// It stays the target right after it was switched (so E never falls through to a door or
/// wardrobe behind it): lamp_toggle itself ignores presses during the LAMP_SWITCH_GAP.
function player_find_use() {
    var _px = box_cx();
    var _py = box_cy();
    var _best = pickup_range;
    var _found = noone;
    with (o_door25) {
        if (!is_open) {
            var _cx = door_closest_x(_px);
            var _cy = door_closest_y(_py);
            var _dist = point_distance(_px, _py, _cx, _cy);
            if (_dist < _best && player_can_reach(_px, _py, _cx, _cy, id)) {
                _best = _dist;
                _found = id;
            }
        }
    }
    with (o_safe) {
        // A safe is not a door, so nothing needs to be ignored (noone).
        var _cx = clamp(_px, bbox_left, box_x2());
        var _cy = clamp(_py, bbox_top, box_y2());
        var _dist = point_distance(_px, _py, _cx, _cy);
        if (_dist < _best && player_can_reach(_px, _py, _cx, _cy, noone)) {
            _best = _dist;
            _found = id;
        }
    }
    with (o_fusebox25) {
        // The nearest point of the front edge of the wall it hangs on
        var _cx = clamp(_px, bbox_left, box_x2());
        var _cy = box_y2();
        var _dist = point_distance(_px, _py, _cx, _cy);
        var _in_front = (_py > _cy);
        if (!cut && _in_front && _dist < _best && player_can_reach(_px, _py, _cx, _cy, noone)) {
            _best = _dist;
            _found = id;
        }
    }
    // Lamp switches (scr_security): lamp_reach_dist is infinity for anything that is not a
    // switchable lamp, or that cannot be switched from here.
    // o_player only looks for a wardrobe (player_find_hide) when use_target is noone, so a
    // lamp must never shadow a nearer wardrobe: a lamp only counts when it is strictly closer
    // than the nearest wardrobe the burglar could hide in (player_find_hide's rule, inlined
    // here because player_find_hide fires a First Night tip).
    if (room != hideout && !lamp_power_out()) {
        var _hide_best = pickup_range;
        with (o_prop25) {
            if (look.hide && !no_hide) {
                var _hx = clamp(_px, bbox_left, box_x2());
                var _hy = box_y2();
                var _hd = point_distance(_px, _py, _hx, _hy);
                if (_py > _hy && _hd < _hide_best && player_can_reach(_px, _py, _hx, _hy, noone)) _hide_best = _hd;
            }
        }
        with (o_prop25) {
            var _dist = lamp_reach_dist(_px, _py);
            if (_dist < _best && _dist < _hide_best) {
                _best = _dist;
                _found = id;
            }
        }
        with (o_decor25) {
            var _dist = lamp_reach_dist(_px, _py);
            if (_dist < _best && _dist < _hide_best) {
                _best = _dist;
                _found = id;
            }
        }
    }
    // The hideout (scr_hideout): the planning board hangs on a wall like the fuse box,
    // the stash stands on the floor like a safe.
    with (o_board25) {
        var _cx = clamp(_px, bbox_left, box_x2());
        var _cy = box_y2();
        var _dist = point_distance(_px, _py, _cx, _cy);
        if (_py > _cy && _dist < _best && player_can_reach(_px, _py, _cx, _cy, noone)) {
            _best = _dist;
            _found = id;
        }
    }
    with (o_stash25) {
        var _cx = clamp(_px, bbox_left, box_x2());
        var _cy = clamp(_py, bbox_top, box_y2());
        var _dist = point_distance(_px, _py, _cx, _cy);
        if (_dist < _best && player_can_reach(_px, _py, _cx, _cy, noone)) {
            _best = _dist;
            _found = id;
        }
    }
    if (_found != noone && _found.object_index == o_door25 && _found.locked) tip_try("lock", "E picks the lock (picks left: " + string(global.run.picks) + "). F kicks it in, but it's LOUD.");   // First Night (scr_game)
    return _found;
}

/// Run by o_player (2.5D rooms) when no loot is in reach: E opens a door or starts picking
/// a lock, F kicks a locked door in, holding E at a fuse box cuts the power, holding E at a
/// safe with no lockpicks left cracks it by ear, E at the hideout's planning board opens the
/// planning panel, E at a lamp switches it off or on (lamp_toggle in scr_security).
/// Uses use_target (from player_find_use).
function player_use_step() {
    if (use_target == noone) return;
    // A lamp (the only o_prop25 / o_decor25 player_find_use returns): E switches it.
    if (use_target.object_index == o_prop25 || use_target.object_index == o_decor25) {
        if (e_pressed) lamp_toggle(use_target);
        return;
    }
    // The hideout (scr_hideout): E at the planning board opens the planning panel.
    // The stash has nothing to press: its prompt only shows the numbers.
    if (use_target.object_index == o_board25) {
        if (e_pressed) hideout_menu_open();
        return;
    }
    if (use_target.object_index == o_stash25) return;
    if (use_target.object_index == o_fusebox25) {
        // Held, not pressed: the fuse box counts the steps E is held (see o_fusebox25 End Step).
        if (keyboard_check(ord("E"))) use_target.holding = true;
        return;
    }
    var _press_e = e_pressed;   // o_player Step: E pressed, or pressed during a hitstop just over
    var _press_f = keyboard_check_pressed(ord("F"));
    var _is_door = (use_target.object_index == o_door25);

    // A safe with no lockpicks left: hold E to crack it by ear (see safe_crack_step).
    if (!_is_door && global.run.picks <= 0) {
        if (keyboard_check(ord("E"))) safe_crack_step(use_target);
        return;
    }

    if (_is_door && !use_target.locked) {
        if (_press_e) with (use_target) door_open_creak();
    } else {
        // Locked door or safe: pick it with E (if there are picks left)...
        if (_press_e && global.run.picks > 0) {
            instance_create_depth(0, 0, -100, o_lockpick, { lock: use_target });
        } else if (_press_f && _is_door) {
            // ... or kick a locked door in with F.
            with (use_target) door_kick_try();
        }
    }
}

/// Run by o_player (player_use_step) in every step E is held next to a safe while there
/// are no lockpicks left: one more step of listening to the dial. After SAFE_CRACK_TIME
/// seconds per pin the safe opens like a picked one. Silent; letting go keeps the progress.
/// Uses the safe's crack_progress and pins.
function safe_crack_step(_safe) {
    if (stealth_paused()) return;
    with (_safe) {
        crack_progress += 1;
        // A soft click each time a pin is found by ear (every SAFE_CRACK_TIME seconds, less with Safe Ears)
        var _per_pin = perk_crack_time() * game_get_speed(gamespeed_fps);
        if (crack_progress mod _per_pin == 0) sfx(snd_pin_click, box_cx(), box_cy(), 0.6);
        if (crack_progress >= safe_crack_full(id)) lock_open(id);
    }
}

/// How many steps of holding E crack _safe by ear (SAFE_CRACK_TIME seconds per pin, or
/// PERK_CRACK_TIME with the Safe Ears perk: perk_crack_time in scr_run).
function safe_crack_full(_safe) {
    return perk_crack_time() * _safe.pins * game_get_speed(gamespeed_fps);
}

/// "3 picks" / "1 pick"
function picks_string() {
    var _n = global.run.picks;
    if (_n == 1) return "1 pick";
    return string(_n) + " picks";
}

/// Run by o_player in Draw End (2.5D rooms): the prompt over the door or safe in reach,
/// e.g. "E Open", "E Pick lock (3 picks)  F Kick", "No lockpicks - F Kick" or, at a safe with
/// no picks left, "E Hold: crack by ear (12 s)" with its progress bar, or at a lamp
/// "E Lamp off" / "E Lamp on".
function player_draw_use_prompt() {
    if (!instance_exists(use_target) || instance_exists(o_lockpick)) return;
    if (global.busted || global.escaped) return;   // the run is over
    if (use_target.object_index == o_fusebox25) {
        if (!use_target.cut) fusebox_draw_prompt(use_target);   // "E Hold: cut power" (scr_security)
        return;
    }
    // The hideout (scr_hideout): "E Plan heist", or the stash's numbers.
    if (use_target.object_index == o_board25) {
        if (!hideout_menu_is_open()) board_draw_prompt(use_target);
        return;
    }
    if (use_target.object_index == o_stash25) {
        stash_draw_prompt(use_target);
        return;
    }
    // A lamp: "E Lamp off" / "E Lamp on" (scr_security)
    if (use_target.object_index == o_prop25 || use_target.object_index == o_decor25) {
        lamp_draw_prompt(use_target);
        return;
    }
    if (!lock_is_shut(use_target)) return;

    var _keys = [];
    var _texts = [];
    var _cols = [];
    var _mid_x = 0;
    var _mid_y = 0;
    var _px = box_cx();
    var _py = box_cy();

    if (use_target.object_index == o_door25) {
        with (use_target) {
            // Over the part of the door the burglar is standing next to.
            if (vertical) {
                _mid_x = (door_x1 + door_x2) / 2;
                _mid_y = door_closest_y(_py) - S25_WALL_H * S25 - 6;
            } else {
                _mid_x = door_closest_x(_px);
                _mid_y = door_y1 - S25_WALL_H * S25 - 16;
            }
        }
        if (!use_target.locked) {
            _keys = ["E"];
            _texts = ["Open"];
            _cols = [c_white];
        } else if (global.run.picks > 0) {
            _keys = ["E", "F"];
            _texts = ["Pick lock (" + picks_string() + ")", "Kick"];
            _cols = [c_white, STEALTH_ORANGE];
        } else {
            _keys = ["", "F"];
            _texts = ["No lockpicks -", "Kick"];
            _cols = [c_ltgray, STEALTH_ORANGE];
        }
    } else {
        // A safe
        _mid_x = use_target.bbox_left + abs(use_target.sprite_width) * 0.5;
        _mid_y = use_target.bbox_top - SAFE25_H * S25 - 16;
        if (global.run.picks > 0) {
            _keys = ["E"];
            _texts = ["Pick lock (" + picks_string() + ")"];
            _cols = [c_white];
        } else {
            // No picks left: crack it by ear (see safe_crack_step), with a progress bar under the prompt.
            _keys = ["E"];
            _texts = ["Hold: crack by ear (" + string(perk_crack_time() * use_target.pins) + " s)"];
            _cols = [c_white];
            safe_draw_crack_bar(use_target, _mid_x, _mid_y + 18);
        }
    }
    prompt_draw(_mid_x, _mid_y, _keys, _texts, _cols);
}

/// Run by player_draw_use_prompt: the "crack by ear" progress bar of _safe, centred on _mid_x,
/// at _y (room pixels). Nothing is drawn before E has been held.
function safe_draw_crack_bar(_safe, _mid_x, _y) {
    if (_safe.crack_progress <= 0) return;
    var _part = min(1, _safe.crack_progress / safe_crack_full(_safe));
    draw_box(_mid_x - 24, _y - 3, _mid_x + 24, _y + 3, HUD_DARK, 0.9);
    draw_box(_mid_x - 23, _y - 2, _mid_x - 23 + 46 * _part, _y + 2, HUD_GOLD, 1);
}

/// A prompt panel like the "Steal Laptop $900" one: for each entry a key cap (skipped when
/// the key is "") and a text. _mid_x, _mid_y is the middle of the panel (room pixels).
function prompt_draw(_mid_x, _mid_y, _keys, _texts, _cols) {
    var _text_px = 12;
    var _count = array_length(_texts);

    // How wide the whole panel is
    var _w = 6;
    for (var _i = 0; _i < _count; _i++) {
        if (_keys[_i] != "") _w += 22;
        _w += ui_text_width(_texts[_i], _text_px) + 10;
    }
    var _x1 = clamp(_mid_x - _w * 0.5, 4, max(4, room_width - _w - 4));
    draw_panel(_x1, _mid_y - 12, _x1 + _w, _mid_y + 12, 9, HUD_DARK, 0.88);

    draw_set_valign(fa_middle);
    var _x = _x1 + 6;
    for (var _i = 0; _i < _count; _i++) {
        if (_keys[_i] != "") {
            draw_panel(_x, _mid_y - 8, _x + 16, _mid_y + 8, 4, c_white, 0.95);   // the key
            draw_set_halign(fa_center);
            ui_text(_x + 8, _mid_y, _keys[_i], 11, HUD_DARK, 1);
            _x += 22;
        }
        draw_set_halign(fa_left);
        ui_text(_x, _mid_y, _texts[_i], _text_px, _cols[_i], 1);
        _x += ui_text_width(_texts[_i], _text_px) + 10;
    }
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}


// ============================================================== drawing doors

/// Run by o_door25 in its Draw event.
///   Horizontal wall: the door seen from the front, in a door frame, with the wall's top over it.
///   Vertical wall: seen side-on, a closed door is a thin wooden slab across the doorway; an open
///   one has swung round against the top of the doorway and shows its front (to the right).
function door_draw() {
    var _h = S25_WALL_H * S25;
    if (vertical) {
        var _cx = round((door_x1 + door_x2) / 2 / S25) * S25;
        if (is_open) {
            // The open door, standing against the upper end of the doorway, facing the camera.
            var _foot = door_y1 + 2 * S25;
            // It fades when the burglar is behind it, like walls and tall furniture.
            var _leaf_x2 = door_x2 + 26 * S25;
            var _leaf_target = style25_hides_player(door_x2, _foot - 46 * S25, _leaf_x2, _foot, _foot) ? 0.45 : 1;
            fade += (_leaf_target - fade) * 0.2;
            draw_sprite_ext(spr_shadow, 0, door_x2 + 26, _foot - 2, 56 / 64, 8 / 64, 0, c_white, 0.35 * fade);
            style25_part(style25_sheet(TopDownHouse_DoorsAndWindows), 131, 2, 26, 46, door_x2, _foot - 46 * S25, false, fade);
        } else {
            var _target = style25_hides_player(door_x1, door_y1 - _h, door_x2, door_y2, door_y2) ? 0.45 : 1;
            fade += (_target - fade) * 0.2;
            door_draw_slab(_cx - 3 * S25, _cx + 3 * S25, door_y1, door_y2, 46 * S25, fade);
        }
    } else {
        var _target = style25_hides_player(door_x1, door_y1 - _h, door_x2, door_y2, door_y2) ? 0.45 : 1;
        fade += (_target - fade) * 0.2;
        door_draw_front(_h);
    }
}

/// A door seen side-on (in a vertical wall): its top edge and, at the bottom, its front edge.
/// _x1.._x2 is how thick it is, _y1.._y2 how long, _tall how tall (all room pixels).
function door_draw_slab(_x1, _x2, _y1, _y2, _tall, _alpha) {
    var _e = S25;   // outline: one art pixel
    draw_box(_x1, _y1 - _tall, _x2, _y2 - _tall, DOOR_WOOD_LIGHT, _alpha);   // top edge
    draw_box(_x1, _y2 - _tall, _x2, _y2, DOOR_WOOD, _alpha);                 // front edge
    // Panels on the top edge, so it reads as a door and not as a wall
    for (var _py = _y1 + 12 * S25; _py < _y2 - 6 * S25; _py += 16 * S25) {
        draw_box(_x1 + _e, _py - _tall, _x2 - _e, _py - _tall + _e, DOOR_WOOD_DARK, _alpha);
    }
    draw_box(_x1 + _e, _y2 - _tall + 4 * _e, _x2 - _e, _y2 - _tall + 5 * _e, DOOR_WOOD_DARK, _alpha);
    // Outline
    draw_box(_x1, _y1 - _tall, _x1 + _e, _y2, DOOR_OUTLINE, _alpha);
    draw_box(_x2 - _e, _y1 - _tall, _x2, _y2, DOOR_OUTLINE, _alpha);
    draw_box(_x1, _y1 - _tall, _x2, _y1 - _tall + _e, DOOR_OUTLINE, _alpha);
    draw_box(_x1, _y2 - _tall, _x2, _y2 - _tall + _e, DOOR_OUTLINE, _alpha);
    draw_box(_x1, _y2 - _e, _x2, _y2, DOOR_OUTLINE, _alpha);
}

/// A door in a horizontal wall: the wall's face on both sides of the door frame, the frame,
/// the door (closed, or ajar when open) and the top of the wall over it. _h: wall height.
function door_draw_front(_h) {
    var _sheet = style25_sheet(TopDownHouse_DoorsAndWindows);   // the night copy (scr_night25)
    var _gap = door_x2 - door_x1;
    var _scale_x = min(S25, _gap / 32);           // narrow doorways squeeze the door a little
    var _frame_w = 32 * _scale_x;
    var _fx = round(((door_x1 + door_x2) / 2 - _frame_w / 2) / S25) * S25;
    var _top = door_y2 - _h;

    // The wall face on the left and right of the frame (if the doorway is wider than the door)
    var _face = style25_face(style);
    door_draw_face(_face, door_x1, _fx, door_y2, fade);
    door_draw_face(_face, _fx + _frame_w, door_x2, door_y2, fade);

    // Frame, then the door in it (the ajar door when open: you can see through the doorway)
    draw_sprite_part_ext(_sheet, 0, 96, 0, 32, 48, _fx, _top, _scale_x, S25, c_white, fade);
    if (is_open) {
        draw_sprite_part_ext(_sheet, 0, 160, 0, 32, 49, _fx, _top, _scale_x, S25, c_white, fade);
    } else {
        draw_sprite_part_ext(_sheet, 0, 128, 0, 32, 48, _fx, _top, _scale_x, S25, c_white, fade);
    }

    // The top of the wall over the doorway, with its light front edge (CAP_HI) like the walls'
    draw_box(door_x1, door_y1 - _h, door_x2, door_y2 - _h, S25_CAP, fade);
    draw_box(door_x1, door_y1 - _h, door_x2, door_y1 - _h + S25, S25_CAP_EDGE, fade);
    draw_box(door_x1, door_y2 - _h - S25, door_x2, door_y2 - _h, S25_CAP_HI, fade);
}

/// Part of a wall's front face from _s to _t (room x), standing on the floor line _y2.
/// The pattern lines up with the walls next to it, with the same tint and shading
/// (same as style25_wall_draw: inner faces darker, top darkened, a shadow along the foot).
function door_draw_face(_face, _s, _t, _y2, _alpha) {
    if (_t <= _s) return;
    var _h = S25_WALL_H * S25;
    var _cw = _face[3] * S25;
    var _tint = style25_is_siding(style) ? c_white : S25_FACE_TINT;
    for (var _c = floor(_s / _cw); _c * _cw < _t; _c++) {
        var _a = max(_s, _c * _cw);
        var _b = min(_t, (_c + 1) * _cw);
        if (_b > _a) {
            draw_sprite_part_ext(_face[0], 0, _face[1] + (_a - _c * _cw) / S25, _face[2], (_b - _a) / S25, S25_WALL_H,
                _a, _y2 - _h, S25, S25, _tint, _alpha);
        }
    }
    style25_face_shade(_s, _t, _y2, _alpha);
    draw_box(_s, _y2 - _h, _t, _y2 - _h + S25, S25_CAP_EDGE, _alpha);   // under the top
}

/// Run by o_door25 in Draw End (after the night lighting, so it is easy to see):
/// a small padlock on a locked door.
function door_draw_lock_mark() {
    if (is_open || !locked) return;
    // Not while the burglar's "Pick lock / Kick" prompt is shown over this door: the padlock
    // would be drawn over the prompt (and the prompt already says the door is locked).
    var _me = id;
    var _prompted = false;
    with (o_player) {
        if (use_target == _me && !instance_exists(o_lockpick)) _prompted = true;
    }
    if (_prompted) return;
    var _x = (door_x1 + door_x2) / 2;
    var _y = door_y2 - 30 * S25;   // on the front of the door, about handle height
    // A door in a vertical wall: on the middle of its top edge (its front edge is usually
    // hidden behind the wall below the doorway).
    if (vertical) _y = (door_y1 + door_y2) / 2 - 46 * S25;
    door_draw_padlock(_x, _y);
}

/// A padlock, 7 x 9 art pixels, centred on (_x, _y).
function door_draw_padlock(_x, _y) {
    static _rows = [
        "..ooo..",
        ".o...o.",
        ".o...o.",
        "ooooooo",
        "oyyyyyo",
        "oyyoyyo",
        "oyyoyyo",
        "oYYYYYo",
        "ooooooo",
    ];
    var _ox = round(_x / S25) * S25 - 3 * S25;
    var _oy = round(_y / S25) * S25 - 4 * S25;
    for (var _row = 0; _row < array_length(_rows); _row++) {
        var _line = _rows[_row];
        for (var _col = 0; _col < string_length(_line); _col++) {
            var _c = string_char_at(_line, _col + 1);
            var _colour = -1;
            if (_c == "o") _colour = make_color_rgb(35, 26, 33);
            if (_c == "y") _colour = HUD_GOLD;
            if (_c == "Y") _colour = make_color_rgb(196, 150, 40);
            if (_colour != -1) {
                draw_box(_ox + _col * S25, _oy + _row * S25, _ox + (_col + 1) * S25, _oy + (_row + 1) * S25, _colour, 1);
            }
        }
    }
}


// ============================================================== safes in the 2.5D look

#macro SAFE25_H 20   // height of a safe's front, in art pixels

/// Run by o_safe in its Draw event in a 2.5D room. The safe's rectangle is where it stands
/// on the floor (its top is drawn above that, like furniture): a dark steel box with a dial.
function safe_draw_25() {
    var _e = S25;   // one art pixel
    var _x1 = round(bbox_left / S25) * S25;
    var _x2 = round(box_x2() / S25) * S25;
    var _y1 = round(bbox_top / S25) * S25;
    var _y2 = round(box_y2() / S25) * S25;
    var _h = SAFE25_H * S25;
    var _outline = make_color_rgb(24, 24, 30);
    var _steel = make_color_rgb(70, 74, 84);
    var _steel_light = make_color_rgb(104, 110, 124);
    var _steel_dark = make_color_rgb(50, 52, 60);

    // Shadow on the floor
    draw_sprite_ext(spr_shadow, 0, (_x1 + _x2) / 2, _y2 - 2, (_x2 - _x1) * 1.2 / 64, 14 / 64, 0, c_white, 0.4);

    // Body: the top (seen from above) and the front
    draw_box(_x1, _y1 - _h, _x2, _y2 - _h, _steel_light, 1);
    draw_box(_x1, _y2 - _h, _x2, _y2, _steel, 1);
    draw_box(_x1 + 2 * _e, _y2 - _h + 2 * _e, _x2 - 2 * _e, _y2 - 2 * _e, _steel_dark, 1);   // the door of the safe
    draw_box(_x1 + 3 * _e, _y2 - _h + 3 * _e, _x2 - 3 * _e, _y2 - 3 * _e, _steel, 1);

    // Outline
    draw_box(_x1, _y1 - _h, _x2, _y1 - _h + _e, _outline, 1);
    draw_box(_x1, _y2 - _h, _x2, _y2 - _h + _e, _outline, 1);
    draw_box(_x1, _y2 - _e, _x2, _y2, _outline, 1);
    draw_box(_x1, _y1 - _h, _x1 + _e, _y2, _outline, 1);
    draw_box(_x2 - _e, _y1 - _h, _x2, _y2, _outline, 1);

    // The dial (a small round knob with a mark) and the handle next to it
    var _dx = round(((_x1 + _x2) / 2 - 3 * _e) / S25) * S25;
    var _dy = _y2 - round(_h / 2 / S25) * S25;
    draw_box(_dx - 2 * _e, _dy - 3 * _e, _dx + 3 * _e, _dy + 2 * _e, _outline, 1);
    draw_box(_dx - _e, _dy - 2 * _e, _dx + 2 * _e, _dy + _e, make_color_rgb(190, 192, 200), 1);
    draw_box(_dx, _dy - 2 * _e, _dx + _e, _dy - _e, _outline, 1);                    // the mark on the dial
    draw_box(_dx + 5 * _e, _dy - 3 * _e, _dx + 6 * _e, _dy + 3 * _e, HUD_GOLD, 1);  // handle
}

/// Run by an o_door25 when F kicks it (player_use_step). A door with a bolt left (the
/// "Deadbolts" twist, scr_map) does not open yet: the kick knocks the bolt off, just as loud
/// as a real kick, shakes the screen and counts as a kick (it spoils SILENT and GHOST),
/// and "BOLTED!" pops up. The next kick opens it (door_kick). Uses bolt, door_x1..door_y2.
function door_kick_try() {
    if (bolt > 0) {
        bolt -= 1;
        var _cx = (door_x1 + door_x2) / 2;
        var _cy = (door_y1 + door_y2) / 2;
        stealth_noise(_cx, _cy, DOOR_KICK_RADIUS, DOOR_KICK_LOUD, true);
        sfx(snd_kick, _cx, _cy);
        if (!variable_global_exists("run_kicks")) global.run_kicks = 0;
        global.run_kicks += 1;   // a kick that lands is a kick
        with (o_world25) shake = max(shake, 6);
        // "BOLTED!" floats up from where the padlock is drawn (door_draw_lock_mark)
        var _py = door_y2 - 30 * S25;
        if (vertical) _py = _cy - 46 * S25;
        var _popup = instance_create_depth(_cx, _py, -30, o_popup);
        _popup.text = "BOLTED!";
        // Kicked in front of a security camera: the alarm (scr_security)
        if (security_camera_sees_player()) security_alarm_start();
        return;
    }
    door_kick();
}
