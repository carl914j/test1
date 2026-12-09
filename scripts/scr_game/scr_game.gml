/// Shared helpers for the heist game.
/// Levels are ordinary rooms: build them in the room editor and order them in
/// the Room Order list. Nothing in this file needs to change to add a level.

/// Start a fresh run: empty bag, no loot, timer at zero.
function game_reset() {
    global.inventory = [];     // array of { item_name, item_value }
    global.loot_value = 0;
    global.escaped = false;    // true once the exit of the LAST level is reached
    global.time_frames = 0;
    global.busted = false;     // true once someone caught you (scr_stealth): the run is over
    global.bust_reason = "";   // shown on the BUSTED screen
    global.detect = 0;         // the eye meter, 0..1: how close you are to being caught
    global.alarm = false;      // true while the alarm rings (scr_security)
    global.alarm_timer = 0;    // seconds left before the police arrive
    global.run_alarm = false;  // did the alarm go off in this house?
    global.house = undefined;    // the house being rated (scr_score)
    global.results = undefined;  // the results panel of a finished house (scr_score)
}

/// Frames -> "m:ss" (the speedrun timer uses score_time_text in scr_score: "m:ss.hh")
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

/// The "Steal Laptop $900" prompt over the item the player can reach, or (2.5D rooms) the
/// "E Open" / "E Pick lock" prompt over the door or safe in reach. Run by o_player.
function player_draw_prompt() {
    if (instance_exists(target)) {
        var _text_px = 12;
        var _name = "Steal " + target.item_name;
        var _price = money_string(target.item_value);
        var _name_w = ui_text_width(_name, _text_px);
        var _price_w = ui_text_width(_price, _text_px);
        var _w = 28 + _name_w + 8 + _price_w + 10;

        var _mid_x = target.bbox_left + abs(target.sprite_width) * 0.5;
        var _mid_y = target.bbox_top - 26;
        var _x1 = clamp(_mid_x - _w * 0.5, 4, max(4, room_width - _w - 4));

        draw_panel(_x1, _mid_y - 12, _x1 + _w, _mid_y + 12, 9, HUD_DARK, 0.88);
        draw_panel(_x1 + 6, _mid_y - 8, _x1 + 22, _mid_y + 8, 4, c_white, 0.95);   // the "E" key

        draw_set_valign(fa_middle);
        draw_set_halign(fa_center);
        ui_text(_x1 + 14, _mid_y, "E", 11, HUD_DARK, 1);
        draw_set_halign(fa_left);
        ui_text(_x1 + 28, _mid_y, _name, _text_px, c_white, 1);
        ui_text(_x1 + 28 + _name_w + 8, _mid_y, _price, _text_px, HUD_GOLD, 1);
        draw_set_valign(fa_top);
    } else if (instance_exists(use_target)) {
        player_draw_use_prompt();   // a door or safe in reach (2.5D rooms, see scr_doors)
    } else if (hidden) {
        player_draw_hidden();       // hiding in a wardrobe: peeking eyes and "E Leave" (scr_stealth)
    } else if (instance_exists(hide_target)) {
        player_draw_hide_prompt();  // "E Hide" over a wardrobe in reach (scr_stealth)
    }
}
