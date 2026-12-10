/// Movement, sneaking, stealing, doors and locks, and reaching the exit.
// The Q that closes a lockpick (o_lockpick) or the hideout menu must not also knock on the same
// frame (or just after): Q does not knock for KNOCK_LOCK_BLOCK frames after either was open.
if (instance_exists(o_lockpick) || hideout_menu_is_open()) {
    knock_block = KNOCK_LOCK_BLOCK;
} else {
    knock_block = max(0, knock_block - 1);
}
// The knock cooldown runs on in real time, also while hidden, picking a lock or in a hitstop
// (so "3 s" is 3 s; the exits below would skip player_knock_step).
if (knock_cd > 0) knock_cd -= 1;
if (style25_active()) style25_dust_step();   // the dust puffs of earlier footsteps fade (scr_style25)
// Stop aiming a coin or holding a knock when one of the exits below stops the step (they skip
// player_coin_step and player_knock_step).
if (global.escaped || global.busted || results_open() || getaway_active() || hideout_menu_is_open() || instance_exists(o_lockpick) || hidden) {
    coin_aim_reset();   // scr_stealth
    knock_reset();
    knock_can = false;  // no "Q Knock" prompt left over
    knock_buffer = false;   // a Q kept from a hitstop must not knock after these exits
}
// A press kept from a hitstop must not fire later, after one of these exits (see the freeze below).
if (global.escaped || global.busted || results_open() || getaway_active() || hideout_menu_is_open()) {
    coin_buffer = false;
    e_buffer = false;
}
if (!hidden) global.breath_heart = 0;   // nobody can listen for your breath outside a wardrobe
if (global.escaped || global.busted) exit;   // the run is over: stand still
if (results_open()) exit;   // the house is done: stand still while its results are shown (scr_score)
if (getaway_active()) exit;   // out the door: the getaway beat plays, nothing more to do here (scr_run)
if (hideout_menu_is_open()) exit;   // the hideout's planning panel is up (scr_hideout)
if (juice_frozen()) {   // a hitstop after a kick or being spotted: stand still a few frames (scr_juice)
    // Keep a quick tap of C or E made during the freeze for the first Step after it.
    if (keyboard_check_pressed(ord("C"))) coin_buffer = true;
    if (keyboard_check_pressed(ord("E"))) e_buffer = true;
    if (keyboard_check_pressed(ord("Q"))) knock_buffer = true;
    // Keep a fuse-box cut alive while E is still held: o_fusebox25's End Step starts it again
    // when holding is false, and End Step order against o_world25 (which ends the freeze) is not fixed.
    if (instance_exists(use_target) && use_target.object_index == o_fusebox25 && keyboard_check(ord("E"))) {
        use_target.holding = true;
    }
    exit;
}
// This Step's presses of E, C and Q, with any kept from a freeze that just ended (used once).
e_pressed = keyboard_check_pressed(ord("E")) || e_buffer;
coin_pressed = keyboard_check_pressed(ord("C")) || coin_buffer;
knock_pressed = keyboard_check_pressed(ord("Q")) || knock_buffer;
e_buffer = false;
coin_buffer = false;
knock_buffer = false;

// Sneaking (2.5D rooms only): hold Shift to walk at half speed, without a sound.
// Checked before the lockpick line, so holding Shift while picking still makes you harder to spot.
// Not while hidden: Shift in a wardrobe holds your breath (breath_step reads the key itself).
sneaking = style25_active() && keyboard_check(vk_shift) && !hidden;

if (instance_exists(o_lockpick)) exit;   // stand still while picking a lock

// Hiding in a wardrobe (2.5D houses, see scr_stealth): nothing happens until E climbs out,
// except holding your breath (Shift) while someone listens (breath_step, scr_stealth).
if (hidden) {
    breath_step();
    if (e_pressed) player_unhide();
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
// (so no footsteps). Time runs on as normal. Holding a knock's preview (Q held): a key calls the
// knock off (player_knock_step) instead of moving, so that step stands still too.
if (coin_aim || knock_aim) {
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
    if (hide_target != noone && e_pressed) {
        player_hide(hide_target);
        exit;
    }
    player_coin_step();   // C throws a coin (scr_stealth)
    player_knock_step();  // Q knocks on the wall to call people over (scr_stealth)
} else if (target == noone && e_pressed) {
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
if (target != noone && (e_pressed || keyboard_check_pressed(vk_space))) {
    // Is it the house's Fence Order item (scr_map)? Checked before it goes in the bag.
    var _is_order = (house_order_name() != "" && target.item_name == house_order_name() && !house_order_filled());
    array_push(global.inventory, { item_name: target.item_name, item_value: target.item_value, item_icon: target.icon });
    global.loot_value += target.item_value;

    // "+$650" floating up from where the item was, with a sound (and more) that grows with
    // the item's value: small, mid, big, or the Fence Order (loot_pickup_fx in scr_juice)
    loot_pickup_fx(target.item_name, target.item_value, _target_x, _target_y, _is_order);

    instance_destroy(target);
    target = noone;
}

// --- Extraction: the getaway beat, then sell the loot, rate the house (results panel), then back
//     to the map or the end.
//     The hideout's front door starts a fresh run instead (scr_hideout).
if (place_meeting(x, y, o_exit)) {
    target = noone;
    use_target = noone;   // no "E Open" prompt left over while the results panel is up
    hide_target = noone;  // nor an "E Hide" during the getaway beat
    if (room == hideout) {
        hideout_start_run();
    } else {
        heist_getaway_begin();   // the getaway beat; heist_complete follows when it is over (scr_run)
    }
    exit;
}
