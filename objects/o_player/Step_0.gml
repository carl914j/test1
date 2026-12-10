/// Movement, sneaking, stealing, doors and locks, and reaching the exit.
if (style25_active()) style25_dust_step();   // the dust puffs of earlier footsteps fade (scr_style25)
// Stop aiming a coin when one of the exits below stops the step (they skip player_coin_step).
if (global.escaped || global.busted || results_open() || hideout_menu_is_open() || instance_exists(o_lockpick) || hidden) {
    coin_aim_reset();   // scr_stealth
}
if (global.escaped || global.busted) exit;   // the run is over: stand still
if (results_open()) exit;   // the house is done: stand still while its results are shown (scr_score)
if (hideout_menu_is_open()) exit;   // the hideout's planning panel is up (scr_hideout)
if (juice_frozen()) exit;   // a hitstop after a kick or being spotted: stand still a few frames (scr_juice)

// Sneaking (2.5D rooms only): hold Shift to walk at half speed, without a sound.
// Checked before the lockpick line, so holding Shift while picking still makes you harder to spot.
sneaking = style25_active() && keyboard_check(vk_shift);

if (instance_exists(o_lockpick)) exit;   // stand still while picking a lock

// Hiding in a wardrobe (2.5D houses, see scr_stealth): nothing happens until E climbs out.
if (hidden) {
    if (keyboard_check_pressed(ord("E"))) player_unhide();
    exit;
}

// --- Input: WASD or arrow keys
var _dx = (keyboard_check(vk_right) || keyboard_check(ord("D"))) - (keyboard_check(vk_left) || keyboard_check(ord("A")));
var _dy = (keyboard_check(vk_down) || keyboard_check(ord("S"))) - (keyboard_check(vk_up) || keyboard_check(ord("W")));
var _moving = (_dx != 0 || _dy != 0);

if (_moving) {
    facing = point_direction(0, 0, _dx, _dy);
    if (!coin_aim) walk_t += 1;
}

// Same speed on diagonals
var _speed = move_speed;
if (sneaking) _speed *= perk_sneak_speed();   // 0.5, or 0.6 with the Soft Soles perk (scr_run)
if (_dx != 0 && _dy != 0) _speed *= 0.7071;

var _mx = _dx * _speed;
var _my = _dy * _speed;
// Aiming a coin (C held, scr_stealth): the keys only turn the burglar, who stands still
// (so no footsteps). Time runs on as normal.
if (coin_aim) {
    _mx = 0;
    _my = 0;
}

// --- Move one axis at a time so the player slides along walls
if (_mx != 0) {
    if (!place_meeting(x + _mx, y, o_wall)) {
        x += _mx;
    } else {
        while (!place_meeting(x + sign(_mx), y, o_wall)) x += sign(_mx);
    }
}
if (_my != 0) {
    if (!place_meeting(x, y + _my, o_wall)) {
        y += _my;
    } else {
        while (!place_meeting(x, y + sign(_my), o_wall)) y += sign(_my);
    }
}
if (style25_active()) style25_keep_in_room();   // 2.5D rooms: the room's edges stop you (scr_style25)

// --- Footsteps: walking makes a sound the people in the house can hear (2.5D rooms only)
if (style25_active()) stealth_footsteps();

// --- Find the closest item within reach
var _px = box_cx();
var _py = box_cy();
var _best = pickup_range;
var _target = noone;
var _target_x = _px;
var _target_y = _py;
with (o_item) {
    var _ix = box_cx();
    var _iy = box_cy();
    var _dist = point_distance(_px, _py, _ix, _iy);
    if (_dist < _best) {
        _best = _dist;
        _target = id;
        _target_x = _ix;
        _target_y = _iy;
    }
}

target = _target;

// --- Doors and safes (when no loot is in reach)
if (style25_active()) {
    // 2.5D rooms: E opens a door or picks a lock, F kicks a locked door in (see scr_doors).
    use_target = noone;
    hide_target = noone;
    if (target == noone) use_target = player_find_use();
    // A wardrobe to hide in, when there is nothing else to use (scr_stealth).
    if (target == noone && use_target == noone) hide_target = player_find_hide();
    player_use_step();
    if (hide_target != noone && keyboard_check_pressed(ord("E"))) {
        player_hide(hide_target);
        exit;
    }
    player_coin_step();   // C throws a coin (scr_stealth)
} else if (target == noone && keyboard_check_pressed(ord("E"))) {
    // Other rooms: E next to a locked box starts the lockpick game.
    var _lock = collision_circle(_px, _py, pickup_range, o_safe, false, true);
    if (_lock != noone && global.run.picks > 0) {
        instance_create_depth(0, 0, -100, o_lockpick, { lock: _lock });
    }
}

// --- Turn smoothly: towards the way we walk, or towards the loot when standing next to it
var _look = facing;
if (!_moving && !coin_aim && target != noone) _look = point_direction(_px, _py, _target_x, _target_y);
draw_angle += angle_difference(_look, draw_angle) * 0.3;

// --- Steal it with E or Space
if (target != noone && (keyboard_check_pressed(ord("E")) || keyboard_check_pressed(vk_space))) {
    array_push(global.inventory, { item_name: target.item_name, item_value: target.item_value, item_icon: target.icon });
    global.loot_value += target.item_value;

    // "+$650" floating up from where the item was
    var _popup = instance_create_depth(_target_x, _target_y - 14, -30, o_popup);
    _popup.text = "+" + money_string(target.item_value);
    sfx(snd_pickup);   // scr_audio

    instance_destroy(target);
    target = noone;
}

// --- Extraction: sell the loot, rate the house (results panel), then back to the map or the end.
//     The hideout's front door starts a fresh run instead (scr_hideout).
if (place_meeting(x, y, o_exit)) {
    target = noone;
    use_target = noone;   // no "E Open" prompt left over while the results panel is up
    if (room == hideout) {
        hideout_start_run();
    } else {
        heist_complete();
    }
    exit;
}
