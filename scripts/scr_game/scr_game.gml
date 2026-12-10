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
    global.bust_info = undefined;    // how you were caught, for the BUSTED debrief (stealth_bust)
    global.bust_watch = undefined;   // who is watching right now (o_stealth25 End Step)
    // global.tips (First Night tips waiting to be shown) is NOT emptied here: a tip is only
    // marked seen once it has been shown in full (tip_step), so a tip still waiting at a bust or
    // restart shows in the next house. (One still waiting when Esc quits is not saved as seen,
    // so it shows again after the next launch.)
    // A tip that was half shown starts again from the beginning there.
    if (variable_global_exists("tips")) {
        for (var _i = 0; _i < array_length(global.tips); _i++) global.tips[_i].t = 0;
    }
    global.detect = 0;         // the eye meter, 0..1: how close you are to being caught
    global.alarm_on = false;      // true while the alarm rings (scr_security)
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


// ============================================================== the BUSTED debrief

/// "in the dark", "in dim light", "in lamp light" or "in bright light" for a light value 0..1
/// (style25_light_at), using the shadow gem's bands: DARK under 0.22, DIM under 0.35, LIT under 0.55,
/// else BRIGHT (stealth_light_band, LIGHT_BAND_* in scr_stealth).
function bust_light_word(_l) {
    // the shadow gem's bands (stealth_light_band in scr_stealth), so the debrief and the HUD agree
    static _words = ["in the dark", "in dim light", "in lamp light", "in bright light"];
    return _words[stealth_light_band(_l)];
}

/// "guard on patrol", "chatting resident" or "light sleeper" for an o_npc25 kind.
function bust_who_word(_who) {
    if (_who == "patrol") return "guard on patrol";
    if (_who == "sleeper") return "light sleeper";
    return "chatting resident";
}

/// Seconds with one decimal: 5.06 -> "5.1".
function bust_seconds_text(_seconds) {
    return string_format(_seconds, 1, 1);
}

/// The two lines under the reason on the BUSTED screen: what caught you, and what would have
/// worked better. Uses global.bust_info (stealth_bust): { cause, watch }, where watch is the
/// quickest watcher when the meter filled { who, close, light, sneak, rate, searching } or
/// undefined. The seconds are the time to fill an EMPTY meter (stealth_spot_seconds).
/// Returns [line1, line2] (o_game draws exactly two). When the HEY! slip window played a part,
/// line 2 starts with the slip note (bust_slip_line).
function bust_debrief_lines() {
    var _info = variable_global_exists("bust_info") ? global.bust_info : undefined;
    if (!is_struct(_info)) return [global.bust_reason, "Hold SHIFT to sneak and keep out of lamp light."];
    switch (_info.cause) {
        case "hiding":
            return ["They watched you climb in.", "Hide only when no cone is on you."];
        case "breath":
            return ["They heard you breathing in the wardrobe.", "When someone listens, hold SHIFT - and let go before the breath bar runs out."];
        case "touch":
            return ["You walked into someone awake.", "Awake people catch you on touch - sleepers only wake up."];
        case "police":
            return ["The police arrived.", "After the alarm you have " + string(security_alarm_time()) + " s to reach the green EXIT."];
    }
    // Spotted: the eye meter filled.
    var _w = _info.watch;
    if (!is_struct(_w)) return [global.bust_reason, "Hold SHIFT to sneak and keep out of lamp light."];
    var _secs = bust_seconds_text(stealth_spot_seconds(_w.rate));
    if (_w.who == "camera") {
        return ["A security camera caught you - " + _secs + " s",
            "Cameras ignore sneaking; darkness only slows them to 60%. Cut the fuse box or time the sweep."];
    }
    var _who = bust_who_word(_w.who);
    if (_w.searching) _who = "searching " + _who;
    var _how = _w.sneak ? "sneaking" : "walking";
    var _line1 = "A " + _who + " saw you " + bust_light_word(_w.light) + " while " + _how + " - "
        + _secs + " s to spot you";
    // The HEY! slip window (slip_bust in scr_score): say why it did not save you. o_game draws
    // exactly two lines, so the short slip note goes in front of the "what if" on line 2.
    var _slip_line = bust_slip_line(_info);
    if (_slip_line != "") return [_line1, _slip_line + "  " + bust_better_line(_w, true)];
    return [_line1, bust_better_line(_w)];
}

/// The short HEY! slip note of a "spotted" bust by a person (_info: global.bust_info), or "" when
/// the slip played no part. It goes in front of the "what if" on the debrief's second line.
/// _info.slip (slip_bust in scr_score): "ended" (the window ran out with the burglar still in
/// sight) or "used" (this house's slip was already gone); _info.slip_secs is how long the window
/// was (0.6 s, 0.9 s on a gentle first night).
function bust_slip_line(_info) {
    if (!variable_struct_exists(_info, "slip")) return "";
    var _secs = 0.6;
    if (variable_struct_exists(_info, "slip_secs")) _secs = _info.slip_secs;
    if (_info.slip == "ended") return "You had " + bust_seconds_text(_secs) + " s and stayed in sight.";
    if (_info.slip == "used") return "Your slip was already used.";
    return "";
}

/// The best "what if" for a person who spotted you (_w: global.bust_watch): sneaking right
/// there, or sneaking in an unlit spot (light 0.283, an indoor floor with no lamp) when that is
/// quicker to get away with. Never slower than what really happened. _short (optional): use the
/// short "did it right" text, for a line that already starts with the slip note.
function bust_better_line(_w, _short = false) {
    var _best = "";
    var _best_s = stealth_spot_seconds(_w.rate);   // what really happened
    if (!_w.sneak) {
        var _here = stealth_spot_seconds(stealth_see_rate_at(_w.close, _w.light, true));
        if (_here > _best_s) {
            _best_s = _here;
            _best = "Sneaking right there: " + bust_seconds_text(_here) + " s";
        }
    }
    if (_w.light >= 0.35) {
        var _dark = stealth_spot_seconds(stealth_see_rate_at(_w.close, 0.283, true));
        if (_dark > _best_s) {
            _best_s = _dark;
            _best = "Sneaking in an unlit spot: " + bust_seconds_text(_dark) + " s";
        }
    }
    if (_best == "") {
        _best = "You did it right and still got seen: time their look-aways, or wait in the dark.";
        if (_short) _best = "Wait in the dark for a look-away.";   // after a slip note
    }
    return _best;
}

/// The "next unlock" bar on the BUSTED screen (hideout_next_unlock in scr_hideout): a label
/// over a 400 x 10 bar, centred at (_x, _y) (the bar's middle). Nothing if nothing is left to buy.
function bust_draw_unlock(_x, _y) {
    var _next = hideout_next_unlock();
    if (!is_struct(_next)) return;
    draw_set_halign(fa_center);
    ui_text(_x, _y - 26, _next.text, 22, UI_TEXT_DIM, 1);
    var _x1 = _x - 200;
    var _y1 = _y - 5;
    draw_box(_x1 - 2, _y1 - 2, _x1 + 402, _y1 + 12, UI_BORDER, 1);   // the 2 px frame
    draw_box(_x1, _y1, _x1 + 400, _y1 + 10, UI_FILL, 1);
    var _part = clamp(_next.have / max(1, _next.need), 0, 1);
    draw_box(_x1, _y1, _x1 + 400 * _part, _y1 + 10, HUD_GOLD, 1);
}


// ============================================================== First Night tips

#macro TIP_TIME 300   // frames a tip stays up (5 s)
#macro TIP_RUNS 3     // tips are only shown in the first runs (global.save.runs counts them)

/// Shows a one-time tip _text (id _id) at the bottom of the screen - only in the first TIP_RUNS
/// runs, only once ever (global.save.tips_seen remembers it once tip_step has shown it in full;
/// written by save_write in run_end),
/// and at most 3 waiting at once. Safe to call every step: it returns at once when it has
/// nothing to do. Uses: global.save.runs, global.save.tips_seen, global.tips.
function tip_try(_id, _text) {
    if (!variable_global_exists("save")) return;
    if (global.save.runs >= TIP_RUNS) return;
    if (global.busted) return;   // nobody reads tips on the BUSTED screen
    if (room == hideout) return; // tips are about the houses (tip_draw shows none at home)
    if (!is_struct(global.save.tips_seen)) global.save.tips_seen = {};
    if (variable_struct_exists(global.save.tips_seen, _id)) return;
    if (!variable_global_exists("tips")) global.tips = [];
    for (var _i = 0; _i < array_length(global.tips); _i++) {
        if (global.tips[_i].tip_id == _id) return;   // already waiting
    }
    if (array_length(global.tips) >= 3) return;  // full: try again the next time it happens
    array_push(global.tips, { tip_id: _id, text: _text, t: 0 });
}

/// Run by o_game every step: the first waiting tip counts up and goes away after TIP_TIME
/// frames. Stands still while nothing stealthy happens (hideout, route map, results, BUSTED)
/// and outside a 2.5D house (the flat tutorial), where tip_draw shows nothing.
function tip_step() {
    if (!variable_global_exists("tips")) return;
    if (array_length(global.tips) == 0) return;
    if (stealth_paused() || !style25_active()) return;   // same as tip_draw: never count a tip nobody sees
    var _tip = global.tips[0];
    _tip.t += 1;
    if (_tip.t >= TIP_TIME) {
        // Seen only now it has been shown (not when queued: a tip still waiting at Esc would be
        // saved as seen and never show).
        if (!is_struct(global.save.tips_seen)) global.save.tips_seen = {};
        variable_struct_set(global.save.tips_seen, _tip.tip_id, true);
        array_delete(global.tips, 0, 1);
    }
}

/// Run by o_game in Draw GUI: the first waiting tip, one line in a panel centred just above the
/// control bar (so it never covers the alarm / SNEAKING stack under the eye meter). Only in a
/// 2.5D house that is going on. It fades in over 10 frames and out over the last 20.
function tip_draw() {
    if (!variable_global_exists("tips")) return;
    if (array_length(global.tips) == 0) return;
    if (!style25_active() || room == hideout || global.busted || global.escaped || results_open() || getaway_active()) return;
    var _tip = global.tips[0];
    var _alpha = min(1, _tip.t / 10, (TIP_TIME - _tip.t) / 20);
    if (_alpha <= 0) return;
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    var _w = ui_text_width(_tip.text, 24) + 48;
    var _y = _gh - 120;
    draw_panel_ui(_gw * 0.5 - _w * 0.5, _y - 24, _gw * 0.5 + _w * 0.5, _y + 24, _alpha, UI_BORDER);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    ui_text(_gw * 0.5, _y + 1, _tip.text, 24, UI_TEXT, _alpha);
}
