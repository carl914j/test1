/// scr_hideout - the hideout between runs: a small 2.5D den (rooms/hideout).
///
/// How it plays:
///   - The burglar walks around the den. Nobody is there: no eye meter, no footstep sounds
///     (stealth_paused in scr_stealth says so for the hideout).
///   - PLANNING BOARD (o_board25, a cork board on a wall): E opens the planning panel. It is the
///     old hideout screen: buy upgrades with 1-3 (paid from the stash; higher levels also need
///     reputation, see hideout_rep_needed), ENTER starts the run,
///     Esc or Q closes the panel. The burglar stands still while it is open.
///   - STASH (o_stash25, a safe): standing next to it shows the stash, reputation and best time.
///   - The front door (o_exit): walking out of it starts the run too.
///   - o_hideout is the panel's controller. The hideout room places one.
///
/// Every way out of the hideout goes through hideout_start_run, which always starts a FRESH run
/// (run_start) before the route map: never the run that just ended, and the upgrades bought a
/// moment ago count (more lockpicks, a better fence cut).


#macro LOCK_ZONE_MAX 0.33   // the widest the lockpick's green zone gets (0.18 + 0.03 x 5 levels), see o_lockpick
// The lockpick's feel (o_lockpick, 0.9 "tumblers"; tools/lock_sim.py checks the numbers):
#macro LOCK_PERFECT_SHARE   0.34   // the middle share of the green zone that is a PERFECT hit
#macro LOCK_SPEEDUP         1.2    // the needle speeds up this much after a good hit (as before)
#macro LOCK_SPEEDUP_PERFECT 1.1    // ... and only this much after a perfect one
#macro LOCK_SHAKE           10     // GUI px the panel jolts sideways on a miss (x 0.6 per frame)
#macro LOCK_PIN_POP         6      // frames a set pin takes to spring up (ease-out)
#macro LOCK_OPEN_HOLD       6      // reserved: a hold before the lock opens (not used: it opens at once)
#macro HIDEOUT_REP_PER_LEVEL 4   // reputation needed per upgrade level already bought (level 1 needs none)

/// Is the planning panel open? (The burglar stands still, Esc closes the panel instead of quitting.)
function hideout_menu_is_open() {
    var _open = false;
    with (o_hideout) {
        if (menu_open) _open = true;
    }
    return _open;
}

/// Opens the planning panel. Run by the burglar (player_use_step) at the planning board.
function hideout_menu_open() {
    with (o_hideout) menu_open = true;
}

/// Leaves the hideout: a brand new run (empty bag, timer at zero, new route, the upgrades
/// counted), then the route map.
/// The notoriety level picked on the panel (global.save.notoriety_pick) is saved again here
/// (hideout_notoriety_step already saves it each time the arrow keys change it).
function hideout_start_run() {
    run_start();
    save_write();   // keeps the notoriety pick for the next time the game starts
    room_goto(map);
}

/// The upgrades on sale at the planning board: o_hideout keeps them in `upgrades`, and the
/// BUSTED screen's "next unlock" bar reads them too (hideout_next_unlock).
/// "key" is the field in global.save that the upgrade raises. Each level costs more
/// (price x the new level), and each level after the first also needs reputation
/// (HIDEOUT_REP_PER_LEVEL per level already bought, see hideout_rep_needed): ranks earn it.
/// "most" is the highest level: the sweet spot must stay smaller than the bar (see LOCK_ZONE_MAX),
/// and the fence never pays more than the loot is worth (80% + 4 x 5% = 100%).
function hideout_upgrades() {
    return [
        { name: "Extra lockpick at the start", key: "up_picks", price: 200, most: 5 },
        { name: "Wider lockpick sweet spot",   key: "up_zone",  price: 300, most: 5 },
        { name: "Better fence cut",            key: "up_cut",   price: 500, most: 4 },
    ];
}

/// The next upgrade the burglar can work towards, for the bar on the BUSTED screen.
/// Of the upgrades not at their top level whose reputation is high enough, the cheapest one:
/// "Ready to buy: ..." when the stash covers it, else "$120 more for ...". When the reputation is
/// too low for all of them, the one that needs the least reputation: "Rep 2/4: ... unlocks".
/// Returns { text, have, need } (have / need fill the bar) or undefined when everything is bought.
function hideout_next_unlock() {
    var _ups = hideout_upgrades();
    var _stash = global.save.stash;
    var _rep = global.save.rep;
    var _buy = undefined;       // the cheapest upgrade the reputation allows
    var _buy_cost = 0;
    var _buy_level = 0;
    var _gate = undefined;      // the upgrade that needs the least reputation
    var _gate_rep = 0;
    var _gate_level = 0;
    for (var _i = 0; _i < array_length(_ups); _i++) {
        var _up = _ups[_i];
        var _level = variable_struct_get(global.save, _up.key);
        if (_level < _up.most) {
            var _cost = _up.price * (_level + 1);
            var _need_rep = hideout_rep_needed(_level);
            if (_rep >= _need_rep) {
                if (!is_struct(_buy) || _cost < _buy_cost) {
                    _buy = _up;
                    _buy_cost = _cost;
                    _buy_level = _level;
                }
            } else if (!is_struct(_gate) || _need_rep < _gate_rep) {
                _gate = _up;
                _gate_rep = _need_rep;
                _gate_level = _level;
            }
        }
    }
    if (is_struct(_buy)) {
        var _name = _buy.name + " (" + string(_buy_level + 1) + ")";
        if (_stash >= _buy_cost) return { text: "Ready to buy: " + _name, have: 1, need: 1 };
        return { text: money_string(_buy_cost - _stash) + " more for " + _name, have: _stash, need: _buy_cost };
    }
    if (is_struct(_gate)) {
        return { text: "Rep " + string(_rep) + "/" + string(_gate_rep) + ": " + _gate.name + " unlocks",
            have: _rep, need: _gate_rep };
    }
    return undefined;
}

/// The reputation needed to buy the next level of an upgrade that is at level _level now.
/// The first level needs none; every level after it needs HIDEOUT_REP_PER_LEVEL more.
/// Reputation is never spent: it only unlocks the higher levels.
function hideout_rep_needed(_level) {
    return HIDEOUT_REP_PER_LEVEL * _level;
}

/// Run by o_hideout in its Step event while the panel is open: keys 1, 2, 3 ... buy the next
/// level of an upgrade if the stash has enough, the reputation is high enough and the upgrade
/// is not at its top level yet. Uses: upgrades.
function hideout_buy_step() {
    for (var _i = 0; _i < array_length(upgrades); _i++) {
        if (keyboard_check_pressed(ord(string(_i + 1)))) {
            var _up = upgrades[_i];
            var _level = variable_struct_get(global.save, _up.key);
            var _cost = _up.price * (_level + 1);
            var _rep_ok = global.save.rep >= hideout_rep_needed(_level);
            if (_level < _up.most && _rep_ok && global.save.stash >= _cost) {
                global.save.stash -= _cost;
                variable_struct_set(global.save, _up.key, _level + 1);
                save_write();
                bought_t = 30;   // the price flashes green for half a second
                bought_i = _i;
            }
        }
    }
}

/// Run by o_hideout in its Step event while the panel is open, next to hideout_buy_step: once a
/// win has unlocked notoriety (global.save.notoriety_max >= 1), Left / Right (or A / D) pick the
/// level of the next run, 0 .. notoriety_max, with a pin click. Never buys anything (that is
/// 1-3). Saved each time the level changes, so quitting from the hideout (Esc, which skips
/// run_end) or closing the window keeps it.
function hideout_notoriety_step() {
    var _top = clamp(global.save.notoriety_max, 0, NOTORIETY_MAX);
    if (_top < 1) return;
    var _dir = 0;
    if (keyboard_check_pressed(vk_left) || keyboard_check_pressed(ord("A"))) _dir -= 1;
    if (keyboard_check_pressed(vk_right) || keyboard_check_pressed(ord("D"))) _dir += 1;
    if (_dir == 0) return;
    var _old = notoriety_picked();
    var _new = clamp(_old + _dir, 0, _top);
    global.save.notoriety_pick = _new;
    if (_new != _old) {
        sfx(snd_pin_click);
        save_write();   // keep the pick even if the game is quit from the hideout (Esc skips run_end)
    }
}

/// "Best 3:12.45", or "Best --" before the first won run. With notoriety unlocked and a best
/// time at the level picked on the panel: that one, "Best 3:12.45 (N2)".
function hideout_best_text() {
    if (global.save.notoriety_max >= 1) {
        var _n = notoriety_picked();
        var _best = global.save.best_by_notoriety;
        var _key = string(_n);
        if (is_struct(_best) && variable_struct_exists(_best, _key)) {
            return "Best " + score_time_text(variable_struct_get(_best, _key)) + " (N" + _key + ")";
        }
    }
    if (global.save.best_time > 0) return "Best " + score_time_text(global.save.best_time);
    return "Best --";
}

/// Run by o_hideout in Draw GUI while the panel is open: the stash, the upgrades with their
/// prices, what the next run starts with, and the keys. Uses: upgrades, bought_t, bought_i.
function hideout_draw_menu() {
    var _gw = display_get_gui_width();
    var _gh = display_get_gui_height();
    draw_box(0, 0, _gw, _gh, c_black, 0.65);

    var _px1 = _gw * 0.5 - 640;
    var _px2 = _gw * 0.5 + 640;
    var _py1 = _gh * 0.5 - 400;
    var _py2 = _gh * 0.5 + 400;
    draw_panel(_px1, _py1, _px2, _py2, 28, HUD_DARK, 0.96);

    draw_set_valign(fa_middle);
    draw_set_halign(fa_left);
    ui_text_shadow(_px1 + 60, _py1 + 70, "PLANNING BOARD", 64, HUD_GOLD, 1);
    ui_text(_px1 + 60, _py1 + 140, "Stash " + money_string(global.save.stash) + "     Reputation " + string(global.save.rep)
        + "     " + hideout_best_text(), 30, c_white, 0.9);

    // The upgrades: one row each, with the price of the next level
    for (var _i = 0; _i < array_length(upgrades); _i++) {
        var _up = upgrades[_i];
        var _level = variable_struct_get(global.save, _up.key);
        var _cost = _up.price * (_level + 1);
        var _y = _py1 + 230 + _i * 96;
        draw_panel(_px1 + 50, _y - 38, _px2 - 50, _y + 38, 14, c_black, 0.35);
        draw_panel(_px1 + 74, _y - 22, _px1 + 118, _y + 22, 8, c_white, 0.92);   // the key
        draw_set_halign(fa_center);
        ui_text(_px1 + 96, _y + 1, string(_i + 1), 28, HUD_DARK, 1);
        draw_set_halign(fa_left);
        // An old save can hold more levels than the top one: show the top one (it is what counts)
        ui_text(_px1 + 146, _y, _up.name + "   (level " + string(min(_level, _up.most)) + ")", 32, c_white, 1);
        draw_set_halign(fa_right);
        var _price_col = (global.save.stash >= _cost) ? HUD_GOLD : make_color_rgb(150, 150, 160);
        if (bought_t > 0 && bought_i == _i) _price_col = UI_GREEN;
        var _rep_need = hideout_rep_needed(_level);
        if (_level >= _up.most) {
            ui_text(_px2 - 80, _y, "MAX", 32, UI_GREEN, 1);   // top level: nothing more to buy
        } else if (global.save.rep < _rep_need) {
            // Locked until the ranks have earned enough reputation
            ui_text(_px2 - 80, _y, "Needs " + string(_rep_need) + " rep", 28, make_color_rgb(150, 150, 160), 1);
        } else {
            ui_text(_px2 - 80, _y, money_string(_cost), 32, _price_col, 1);
        }
    }

    // What the next run starts with (the same numbers run_start uses)
    var _info_y = _py1 + 230 + array_length(upgrades) * 96 + 20;
    draw_set_halign(fa_left);
    var _n = notoriety_picked();
    var _cut = round(run_start_cut(_n) * 100);
    ui_text(_px1 + 60, _info_y, "Next run:  " + string(notoriety_picks(_n)) + " lockpicks,  the fence pays "
        + string(_cut) + "%", 28, c_white, 0.75);

    // Notoriety (only once a win has unlocked it): the level of the next run and what it changes
    var _keys = "1-" + string(array_length(upgrades)) + "  buy an upgrade      ";
    if (global.save.notoriety_max >= 1) {
        hideout_draw_notoriety(_px1 + 60, _py1 + 620, _px2 - _px1 - 120);
        _keys += "<- ->  notoriety      ";
    }

    // Keys
    draw_set_halign(fa_center);
    ui_text(_gw * 0.5, _py2 - 60, _keys + "ENTER  start the run      ESC / Q  close",
        26, c_white, 0.6 + 0.3 * sin(current_time / 350));

    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}

/// The notoriety row of the planning panel, from (_x, _y), _w wide: "NOTORIETY  < 2 >" in gold
/// (an arrow is dim when that way is at its end), and under it, at 26 px, what the level
/// changes (notoriety_effects_text in scr_run), shrunk if it is wider than _w.
function hideout_draw_notoriety(_x, _y, _w) {
    var _n = notoriety_picked();
    var _top = clamp(global.save.notoriety_max, 0, NOTORIETY_MAX);
    draw_set_valign(fa_middle);
    draw_set_halign(fa_left);
    var _label = "NOTORIETY  ";
    ui_text_shadow(_x, _y, _label, 34, HUD_GOLD, 1);
    var _ax = _x + ui_text_width(_label, 34);
    ui_text(_ax, _y, "<", 34, HUD_GOLD, (_n > 0) ? 1 : 0.25);
    _ax += ui_text_width("< ", 34);
    ui_text_shadow(_ax, _y, string(_n), 34, HUD_GOLD, 1);
    _ax += ui_text_width(string(_n) + " ", 34);
    ui_text(_ax, _y, ">", 34, HUD_GOLD, (_n < _top) ? 1 : 0.25);
    _ax += ui_text_width(">     ", 34);
    ui_text(_ax, _y + 2, "unlocked up to N" + string(_top), 24, c_white, 0.55);

    var _text = notoriety_effects_text(_n);
    var _px = min(26, 26 * _w / max(1, ui_text_width(_text, 26)));
    var _col = (_n > 0) ? TWIST_BANE_COLOUR : c_white;
    ui_text(_x, _y + 44, _text, _px, _col, 0.9);
}

/// Run by o_hideout in Draw GUI while the panel is closed: the stash and reputation in the
/// top left corner (where the loot total is in a house).
function hideout_draw_hud() {
    var _text = "Stash " + money_string(global.save.stash) + "    Rep " + string(global.save.rep);
    draw_set_valign(fa_middle);
    draw_set_halign(fa_left);
    draw_panel(24, 20, 24 + ui_text_width(_text, 34) + 48, 92, 20, HUD_DARK, 0.82);
    ui_text(48, 57, _text, 34, HUD_GOLD, 1);
    draw_set_valign(fa_top);
}


// ============================================================== the planning board and the stash

/// The cork board's rectangle on its wall's face (room pixels, whole art pixels).
/// o_board25 is placed on the FOOT of a horizontal wall, like the fuse box.
function board_x1() { return round(bbox_left / S25) * S25; }
function board_x2() { return round(box_x2() / S25) * S25; }
function board_y1() { return round((box_y2() - 42 * S25) / S25) * S25; }
function board_y2() { return round((box_y2() - 16 * S25) / S25) * S25; }

/// Run by o_board25 in its Draw event: a cork board in a wooden frame with the plan pinned on
/// it - a map with the route in red, notes and photos, and red string between the pins.
/// Darkened by the night lighting like the wall it hangs on. Uses: fade (see security_follow_wall_fade).
function board_draw() {
    var _e = S25;
    var _x1 = board_x1();
    var _x2 = board_x2();
    var _y1 = board_y1();
    var _y2 = board_y2();
    security_follow_wall_fade(_x1, _y1, _x2);

    // Frame and cork
    draw_box(_x1, _y1, _x2, _y2, DOOR_OUTLINE, fade);
    draw_box(_x1 + _e, _y1 + _e, _x2 - _e, _y2 - _e, DOOR_WOOD, fade);
    draw_box(_x1 + _e, _y1 + _e, _x2 - _e, _y1 + 2 * _e, DOOR_WOOD_LIGHT, fade);
    draw_box(_x1 + 3 * _e, _y1 + 3 * _e, _x2 - 3 * _e, _y2 - 3 * _e, make_color_rgb(184, 136, 86), fade);
    // A few darker specks in the cork (always the same ones)
    for (var _sx = _x1 + 4 * _e; _sx < _x2 - 4 * _e; _sx += _e) {
        for (var _sy = _y1 + 4 * _e; _sy < _y2 - 4 * _e; _sy += _e) {
            if (style25_hash(_sx, _sy) > 0.86) draw_box(_sx, _sy, _sx + _e, _sy + _e, make_color_rgb(150, 106, 64), fade);
        }
    }

    // The map of the route (left half): pale paper, green blocks, the route in red
    var _mx1 = _x1 + 5 * _e;
    var _mx2 = _x1 + 21 * _e;
    var _my1 = _y1 + 5 * _e;
    var _my2 = _y2 - 5 * _e;
    draw_box(_mx1, _my1, _mx2, _my2, make_color_rgb(226, 220, 196), fade);
    draw_box(_mx1 + 2 * _e, _my1 + 2 * _e, _mx1 + 6 * _e, _my1 + 6 * _e, make_color_rgb(140, 170, 120), fade);
    draw_box(_mx2 - 7 * _e, _my2 - 6 * _e, _mx2 - 2 * _e, _my2 - 2 * _e, make_color_rgb(140, 170, 120), fade);
    draw_box(_mx1 + 3 * _e, _my2 - 4 * _e, _mx2 - 9 * _e, _my2 - 3 * _e, STEALTH_RED, fade);   // the route
    draw_box(_mx2 - 10 * _e, _my1 + 4 * _e, _mx2 - 9 * _e, _my2 - 3 * _e, STEALTH_RED, fade);
    draw_box(_mx2 - 10 * _e, _my1 + 4 * _e, _mx2 - 3 * _e, _my1 + 5 * _e, STEALTH_RED, fade);
    draw_box(_mx2 - 4 * _e, _my1 + 2 * _e, _mx2 - 2 * _e, _my1 + 4 * _e, STEALTH_RED, fade);   // the target

    // Two notes and a photo (right half)
    var _nx = _x1 + 24 * _e;
    draw_box(_nx, _y1 + 5 * _e, _nx + 7 * _e, _y1 + 12 * _e, make_color_rgb(250, 226, 120), fade);
    draw_box(_nx + _e, _y1 + 7 * _e, _nx + 6 * _e, _y1 + 8 * _e, make_color_rgb(150, 120, 60), fade);
    draw_box(_nx + _e, _y1 + 9 * _e, _nx + 5 * _e, _y1 + 10 * _e, make_color_rgb(150, 120, 60), fade);
    draw_box(_nx + 9 * _e, _y1 + 6 * _e, _nx + 17 * _e, _y1 + 15 * _e, make_color_rgb(240, 240, 244), fade);
    draw_box(_nx + 10 * _e, _y1 + 7 * _e, _nx + 16 * _e, _y1 + 12 * _e, make_color_rgb(60, 66, 96), fade);   // the photo
    draw_box(_nx + 2 * _e, _y2 - 10 * _e, _nx + 10 * _e, _y2 - 4 * _e, make_color_rgb(236, 236, 240), fade);
    draw_box(_nx + 3 * _e, _y2 - 8 * _e, _nx + 9 * _e, _y2 - 7 * _e, make_color_rgb(120, 120, 130), fade);

    // Red string between the pins, and the pins
    draw_set_alpha(fade);
    draw_set_colour(STEALTH_RED);
    draw_line_width(_mx2 - 3 * _e, _my1 + _e, _nx + 3 * _e, _y1 + 5 * _e, _e * 0.5);
    draw_line_width(_nx + 3 * _e, _y1 + 5 * _e, _nx + 13 * _e, _y1 + 6 * _e, _e * 0.5);
    draw_line_width(_nx + 13 * _e, _y1 + 6 * _e, _nx + 6 * _e, _y2 - 10 * _e, _e * 0.5);
    draw_set_alpha(1);
    draw_set_colour(c_white);
    draw_box(_mx2 - 4 * _e, _my1, _mx2 - 2 * _e, _my1 + 2 * _e, STEALTH_RED, fade);
    draw_box(_nx + 2 * _e, _y1 + 4 * _e, _nx + 4 * _e, _y1 + 6 * _e, STEALTH_RED, fade);
    draw_box(_nx + 12 * _e, _y1 + 5 * _e, _nx + 14 * _e, _y1 + 7 * _e, STEALTH_RED, fade);
    draw_box(_nx + 5 * _e, _y2 - 11 * _e, _nx + 7 * _e, _y2 - 9 * _e, STEALTH_RED, fade);
}

/// Run by o_player in Draw End (scr_doors): "E Plan heist" over the planning board.
function board_draw_prompt(_board) {
    var _mid_x = 0;
    var _mid_y = 0;
    with (_board) {
        _mid_x = (board_x1() + board_x2()) / 2;
        _mid_y = board_y1() - 16;
    }
    prompt_draw(_mid_x, _mid_y, ["E"], ["Plan heist"], [c_white]);
}

/// Run by o_player in Draw End (scr_doors): the stash, reputation and best time over the
/// stash safe. Nothing to press: it only shows the numbers.
function stash_draw_prompt(_stash) {
    var _mid_x = 0;
    var _mid_y = 0;
    with (_stash) {
        _mid_x = box_cx();
        _mid_y = bbox_top - SAFE25_H * S25 - 16;
    }
    var _texts = ["Stash " + money_string(global.save.stash), "Rep " + string(global.save.rep), hideout_best_text()];
    prompt_draw(_mid_x, _mid_y, ["", "", ""], _texts, [HUD_GOLD, c_white, c_white]);
}
