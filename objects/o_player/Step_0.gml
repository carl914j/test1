/// Movement, stealing and reaching the exit.
if (global.escaped) exit;

// --- Input: WASD or arrow keys
var _dx = (keyboard_check(vk_right) || keyboard_check(ord("D"))) - (keyboard_check(vk_left) || keyboard_check(ord("A")));
var _dy = (keyboard_check(vk_down) || keyboard_check(ord("S"))) - (keyboard_check(vk_up) || keyboard_check(ord("W")));

if (_dx != 0 || _dy != 0) {
    facing = point_direction(0, 0, _dx, _dy);
}

// Same speed on diagonals
var _speed = move_speed;
if (_dx != 0 && _dy != 0) _speed *= 0.7071;

var _mx = _dx * _speed;
var _my = _dy * _speed;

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

// --- Find the closest item within reach
var _px = (bbox_left + bbox_right) * 0.5;
var _py = (bbox_top + bbox_bottom) * 0.5;
var _best = pickup_range;
var _target = noone;
with (o_item) {
    var _dist = point_distance(_px, _py, (bbox_left + bbox_right) * 0.5, (bbox_top + bbox_bottom) * 0.5);
    if (_dist < _best) {
        _best = _dist;
        _target = id;
    }
}
target = _target;

// --- Steal it with E or Space
if (target != noone && (keyboard_check_pressed(ord("E")) || keyboard_check_pressed(vk_space))) {
    array_push(global.inventory, { item_name: target.item_name, item_value: target.item_value });
    global.loot_value += target.item_value;
    instance_destroy(target);
    target = noone;
}

// --- Extraction: the exit leads to the next room, or ends the run on the last one
if (place_meeting(x, y, o_exit)) {
    target = noone;
    if (room == room_last) {
        global.escaped = true;
    } else {
        room_goto_next();
    }
}
