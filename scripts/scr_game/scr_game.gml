/// Shared helpers for the heist game.
/// Levels are ordinary rooms: build them in the room editor and order them in
/// the Room Order list. Nothing in this file needs to change to add a level.

/// Start a fresh run: empty bag, no loot, timer at zero.
function game_reset() {
    global.inventory = [];     // array of { item_name, item_value }
    global.loot_value = 0;
    global.escaped = false;    // true once the exit of the LAST level is reached
    global.time_frames = 0;
}

/// Frames -> "m:ss"
function format_time(_frames) {
    var _total = floor(_frames / game_get_speed(gamespeed_fps));
    var _min = _total div 60;
    var _sec = _total mod 60;
    var _pad = "";
    if (_sec < 10) _pad = "0";
    return string(_min) + ":" + _pad + string(_sec);
}

/// Position of the current room in the Room Order (1 = first level).
function level_number() {
    var _room = room_first;
    var _n = 1;
    while (_room != room && _room != room_last) {
        _room = room_next(_room);
        _n += 1;
    }
    return _n;
}

/// How many rooms (levels) the game has.
function level_total() {
    var _room = room_first;
    var _n = 1;
    while (_room != room_last) {
        _room = room_next(_room);
        _n += 1;
    }
    return _n;
}
