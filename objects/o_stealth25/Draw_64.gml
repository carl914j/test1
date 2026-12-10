/// HUD: the eye meter (top middle), lockpicks and coins left (next to it), "SNEAKING" while Shift is held,
/// and while the alarm rings a red flashing screen edge and "ALARM  9.4" (see scr_security).
/// Left of the eye meter the shadow gem shows how lit the burglar is (DARK / DIM / LIT / BRIGHT,
/// HIDDEN in a wardrobe). In a house, under the loot panel (top left): a bar of the house's loot
/// taken, four badge chips (GH SI CL SP, greyed and slashed once lost), the SPEEDY par countdown
/// and a short message when a badge is lost.
/// Right of the eye meter the SLIP pip (gold: this house's HEY! slip is still there, grey: used),
/// and while the slip window is open a red screen edge and a white / red blinking meter
/// (slip_step in scr_score).
/// 1.1: "COVER" (pale blue) under the gem while only furniture hides you from a watcher
/// (global.in_cover, o_stealth25 End Step; HIDDEN wins), the edge eyes and the exit compass on the
/// screen's edges (under the panels, scr_juice), and the First Sight callout last (sight_draw, scr_game).
/// Uses: gem_light, gem_band, gem_pop, gem_cover, toasts, badge_prev, badge_house, chip_pop (Create).
/// Hidden once the end screen is up. Everything here is in HUD pixels (1920 x 1080).
if (stealth_paused()) exit;

var _gw = display_get_gui_width();
var _cx = _gw * 0.5;

// Full strength: o_game's Draw GUI End already darkens the whole HUD while the room fades in
var _a = 1;

// The alarm's red flashing glow, under the panels
security_draw_alarm_tint();

// The HEY! slip window (slip_step in scr_score): a pulsing red edge round the whole screen,
// 4 strips 40 px thick, under the panels
var _slip_open = slip_open();
if (_slip_open) {
    var _gh = display_get_gui_height();
    var _vig = 0.35 * (0.7 + 0.3 * sin(global.slip_t * 0.6));
    draw_box(0, 0, _gw, 40, STEALTH_RED, _vig * _a);
    draw_box(0, _gh - 40, _gw, _gh, STEALTH_RED, _vig * _a);
    draw_box(0, 40, 40, _gh - 40, STEALTH_RED, _vig * _a);
    draw_box(_gw - 40, 40, _gw, _gh - 40, STEALTH_RED, _vig * _a);
}

// Edge eyes: chevrons on the screen's edge towards watchers you cannot see, and the exit compass
// (scr_juice). Under the panels, so the eye meter is never covered.
edge_eyes_draw();
exit_compass_draw();

// Is anyone (or any camera) looking right now?
var _seen = false;
with (o_npc25) {
    if (seeing) _seen = true;
}
if (security_camera_sees_player()) _seen = true;
var _col = merge_colour(STEALTH_YELLOW, STEALTH_RED, global.detect);

// --- Panel
draw_panel(_cx - 190, 24, _cx + 190, 88, 18, HUD_DARK, 0.82 * _a);

// --- The eye: half shut while nobody looks, wide open (and red) while someone does
var _ex = _cx - 148;
var _ey = 56;
var _open = _seen ? 13 : 7;
draw_set_alpha(_a);
draw_set_colour(c_white);
draw_ellipse(_ex - 24, _ey - _open, _ex + 24, _ey + _open, false);
draw_set_colour(_seen ? STEALTH_RED : _col);
draw_circle(_ex, _ey, _open - 1, false);
draw_set_colour(HUD_DARK);
draw_circle(_ex, _ey, max(2, _open * 0.45), false);
draw_set_colour(c_white);
draw_set_alpha(1);

// --- The meter (a little shorter in a house: the SLIP pip sits at its right end)
var _show_slip = house_active() && room != hideout;
var _bx1 = _cx - 108;
var _bx2 = _show_slip ? _cx + 136 : _cx + 166;
draw_box(_bx1 - 2, 45, _bx2 + 2, 47, UI_BORDER, _a);   // a 2 px frame (ART_DIRECTION.md 3.2)
draw_box(_bx1 - 2, 65, _bx2 + 2, 67, UI_BORDER, _a);
draw_box(_bx1 - 2, 47, _bx1, 65, UI_BORDER, _a);
draw_box(_bx2, 47, _bx2 + 2, 65, UI_BORDER, _a);
draw_box(_bx1, 47, _bx2, 65, c_black, 0.55 * _a);
var _fill = _a;
if (_seen) _fill = _a * (0.75 + 0.25 * sin(current_time / 60));   // flickers while you are seen
if (_slip_open) {
    // The slip window: the full bar blinks white / red every 4 frames
    var _blink = ((global.slip_t div 4) mod 2 == 0) ? c_white : STEALTH_RED;
    draw_box(_bx1, 47, _bx2, 65, _blink, _a);
} else {
    draw_box(_bx1, 47, _bx1 + (_bx2 - _bx1) * global.detect, 65, _col, _fill);
}

// --- The SLIP pip right of the meter (inside its panel, left of the lockpicks panel): a 10 x 10
//     diamond, gold while this house's HEY! slip is still there (slip_available in scr_score),
//     grey with a red slash once used. "SLIP" under it. Only in a house.
if (_show_slip) {
    var _pip_x = _cx + 163;   // the meter's frame ends at _cx + 138, the panel at _cx + 190
    var _pip_y = 50;
    var _slip_ok = slip_available();
    var _pip_col = _slip_ok ? HUD_GOLD : make_color_rgb(110, 110, 120);
    var _ink_pip = make_color_rgb(28, 18, 21);   // INK (ART_DIRECTION.md)
    var _pip_w = [2, 6, 10, 6, 2];              // a diamond from 5 rows, 2 px each: 10 x 10
    for (var _pr = 0; _pr < 5; _pr++) {          // 2 px outline first, then the fill
        var _phw = _pip_w[_pr] / 2;
        draw_box(_pip_x - _phw - 2, _pip_y - 5 + _pr * 2 - 2, _pip_x + _phw + 2, _pip_y - 5 + _pr * 2 + 4, _ink_pip, _a);
    }
    for (var _pf = 0; _pf < 5; _pf++) {
        var _fhw = _pip_w[_pf] / 2;
        draw_box(_pip_x - _fhw, _pip_y - 5 + _pf * 2, _pip_x + _fhw, _pip_y - 5 + _pf * 2 + 2, _pip_col, _a);
    }
    if (!_slip_ok) {
        // the red slash: 2 px steps from lower left to upper right
        for (var _ps = 0; _ps < 7; _ps++) {
            draw_box(_pip_x - 7 + _ps * 2, _pip_y + 5 - _ps * 2, _pip_x - 5 + _ps * 2, _pip_y + 7 - _ps * 2, STEALTH_RED, _a);
        }
    }
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    ui_text(_pip_x, 73, "SLIP", 14, _slip_ok ? HUD_GOLD : make_color_rgb(110, 110, 120), _a);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}

// --- The shadow gem: how lit the burglar is, left of the eye meter (stealth_light_band).
//     Light makes people spot you quicker (stealth_see_rate). Not in daylight rooms.
var _night = false;
with (o_world25) {
    if (night) _night = true;
}
if (_night && room != hideout) {
    var _hidden = stealth_player_hidden();
    var _lx_p = 0;
    var _ly_p = 0;
    with (o_player) {
        _lx_p = box_cx();
        _ly_p = box_cy();
    }
    var _target = 0;
    if (!_hidden) _target = style25_light_at(_lx_p, _ly_p);
    gem_light = lerp(gem_light, _target, 0.2);
    var _band = stealth_light_band(gem_light);
    if (_band != gem_band) {
        gem_band = _band;
        gem_pop = 1;
    }
    // Getting into cover (global.in_cover, not in a wardrobe) pops the gem like a band change
    var _cover = global.in_cover && !_hidden;
    if (_cover && !gem_cover) gem_pop = 1;
    gem_cover = _cover;
    gem_pop = max(0, gem_pop - 0.1);

    draw_panel(_cx - 266, 24, _cx - 202, 88, 14, HUD_DARK, 0.82 * _a);

    // The gem's colour: near-black in the dark, dull mauve at 0.45, warm lamp yellow in full light
    var _gem_col = make_color_rgb(22, 18, 23);   // #161217
    var _mauve = make_color_rgb(110, 84, 110);
    var _warm = make_color_rgb(251, 190, 84);    // #fbbe54
    if (!_hidden) {
        if (gem_light < 0.45) {
            _gem_col = merge_colour(_gem_col, _mauve, gem_light / 0.45);
        } else {
            _gem_col = merge_colour(_mauve, _warm, (gem_light - 0.45) / 0.55);
        }
    }

    // A diamond from 7 rows of boxes (4 px tall, widths 4 ... 28 ... 4), a bit bigger right
    // after the band changed (widths stay whole 4 px steps, heights whole pixels)
    var _gx = floor(_cx - 234);
    var _gy = 52;
    var _gem_s = 1 + 0.25 * gem_pop;
    var _row_h = round(4 * _gem_s);
    var _widths = [4, 12, 20, 28, 20, 12, 4];
    var _top = _gy - round(3.5 * _row_h);
    var _ink = make_color_rgb(28, 18, 21);   // INK (ART_DIRECTION.md)
    for (var _r = 0; _r < 7; _r++) {          // first the 2 px outline: each row 4 px wider and taller
        var _hw = round(_widths[_r] * _gem_s / 4) * 2;   // half the width: a multiple of 2
        var _ry = _top + _r * _row_h;
        draw_box(_gx - _hw - 2, _ry - 2, _gx + _hw + 2, _ry + _row_h + 2, _ink, _a);
    }
    for (var _f = 0; _f < 7; _f++) {          // then the fill on top
        var _fw = round(_widths[_f] * _gem_s / 4) * 2;
        var _fy = _top + _f * _row_h;
        draw_box(_gx - _fw, _fy, _gx + _fw, _fy + _row_h, _gem_col, _a);
    }
    var _shine = 0.15 + 0.6 * gem_light;
    if (_hidden) _shine = 0.15;
    draw_box(_gx - 6, _top + _row_h + 2, _gx - 2, _top + _row_h + 6, c_white, _shine * _a);   // highlight, upper left

    // The band's name under it ("HIDDEN" while in a wardrobe)
    var _band_name = stealth_light_band_name(gem_band);
    var _band_col = make_color_rgb(150, 160, 200);   // DARK and DIM: cool
    if (gem_band == 2) _band_col = HUD_GOLD;
    if (gem_band == 3) _band_col = STEALTH_ORANGE;
    if (_cover) {
        _band_name = "COVER";      // a watcher could see here, but furniture hides you
        _band_col = BREATH_COL;
    }
    if (_hidden) {
        _band_name = "HIDDEN";     // HIDDEN wins over COVER
        _band_col = make_color_rgb(150, 160, 200);
    }
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    ui_text(_gx, 78, _band_name, 16, _band_col, _a);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}

// --- Lockpicks left: a small panel right of the eye meter, with a pick icon and the number
var _lx = _cx + 202;
var _picks = global.run.picks;
draw_panel(_lx, 24, _lx + 118, 88, 18, HUD_DARK, 0.82 * _a);
var _icon_col = (_picks > 0) ? c_white : STEALTH_RED;
draw_box(_lx + 18, 50, _lx + 34, 62, HUD_GOLD, _a);          // handle
draw_box(_lx + 34, 54, _lx + 60, 58, _icon_col, _a);         // shaft
draw_box(_lx + 56, 46, _lx + 60, 54, _icon_col, _a);         // hook at the tip
draw_set_halign(fa_left);
draw_set_valign(fa_middle);
ui_text(_lx + 70, 57, string(_picks), 30, _icon_col, _a);

// --- Coins left (C throws one, see scr_stealth): a small panel right of the lockpicks.
//     Not in the hideout (no house there, so no coins).
if (house_active()) {
    var _kx = _lx + 130;
    var _coins = coins_left();
    var _coin_col = (_coins > 0) ? HUD_GOLD : STEALTH_RED;
    draw_panel(_kx, 24, _kx + 118, 88, 18, HUD_DARK, 0.82 * _a);
    draw_set_colour(make_color_rgb(28, 18, 21));   // INK outline (ART_DIRECTION.md)
    draw_set_alpha(_a);
    draw_circle(_kx + 38, 56, 15, false);    // the coin's rim
    draw_set_colour(_coin_col);
    draw_circle(_kx + 38, 56, 12, false);    // its face
    draw_set_colour(c_white);
    draw_set_alpha(1);
    draw_box(_kx + 33, 48, _kx + 37, 52, c_white, 0.7 * _a);   // shine
    ui_text(_kx + 66, 57, string(_coins), 30, (_coins > 0) ? c_white : STEALTH_RED, _a);
    // The knock's cooldown pip under the panel (Q knocks, see player_knock_step): a 40 x 4 bar
    // that fills with gold over KNOCK_COOLDOWN after a knock, full and dim white when Q is ready.
    // Hidden during the alarm (no knocking then).
    if (!global.alarm_on) {
        var _knock_cd = 0;
        with (o_player) _knock_cd = knock_cd;
        var _px1 = _kx + 39;
        var _py1 = 92;
        if (_knock_cd > 0) {
            var _part = 1 - _knock_cd / KNOCK_COOLDOWN;
            draw_box(_px1, _py1, _px1 + 40, _py1 + 4, HUD_DARK, 0.82 * _a);
            draw_box(_px1, _py1, _px1 + 40 * _part, _py1 + 4, HUD_GOLD, _a);
        } else {
            draw_box(_px1, _py1, _px1 + 40, _py1 + 4, c_white, 0.35 * _a);
        }
    }
}
draw_set_valign(fa_top);

// --- "ALARM  9.4" under the meter while the alarm rings
// (The stack's sizes are the HUD_* macros in scr_stealth: hud_stack_bottom in scr_juice adds them up
// the same way, so the edge chevrons and First Sight labels keep off it.)
var _below = HUD_STACK_TOP;   // where the next panel under the meter goes
if (global.alarm_on) {
    security_draw_alarm_timer(_cx, _below, _a);
    _below += HUD_ALARM_H;
}

// --- "SNEAKING" under that while Shift is held
var _sneak = false;
with (o_player) _sneak = sneaking;
if (_sneak) {
    draw_panel(_cx - 86, _below, _cx + 86, _below + HUD_SNEAK_H, 12, HUD_DARK, 0.75 * _a);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    ui_text(_cx, _below + 19, "SNEAKING", 22, c_white, 0.9 * _a);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}

// --- Live badges (top left, under o_game's loot panel): which rank badges can still be earned
//     in this house (house_badges_now in scr_score), a bar of the house's loot taken, and a short
//     message when a badge is lost. Only in a house (not the hideout or the route screens).
//     The big score (0.9): the bar eases to the new share, flashes at half (in the Mansion at
//     BOSS_WIN_SHARE, the "WIN" tick: the run now counts as won) and stamps HOUSE CLEARED at
//     100%; the OR chip slams when the order's item is taken (loot_pickup_fx in scr_juice).
//     Their state is in global.loot_bar (not in Create, so the other HUD parts stay as they were).
if (house_active() && house_is_room(room) && room != hideout) {
    var _h = global.house;
    var _badges = house_badges_now(false);
    var _is_boss = variable_global_exists("map") && variable_global_exists("run") && is_struct(global.run)
        && global.map[global.run.node].kind == "boss";
    var _half_share = _is_boss ? BOSS_WIN_SHARE : SCORE_SPEEDY_SHARE;   // the tick that flashes
    // The loot bar's state, started again for every house (and every room: this HUD's id)
    //   key       - which house it belongs to
    //   shown     - the share the bar shows, easing towards the real one
    //   flash     - frames left of the white flash at the half (or WIN) tick
    //   half_done, full_done - the half tick / HOUSE CLEARED have happened in this house
    //   stamp, stamp_col, stamp_t, stamp_len - the stamp under the chips and its frames left
    //   pending   - HOUSE CLEARED waits for a BIG SCORE stamp that is still up (the Mansion's
    //               Diamonds taken last cross the WIN share and 100% with one pickup)
    var _bar_key = string(id) + ":" + string(_h.start_time);
    var _bar_now = 0;
    if (_h.loot_total > 0) _bar_now = clamp((global.loot_value - _h.loot_start) / _h.loot_total, 0, 1);
    if (!variable_global_exists("loot_bar") || !is_struct(global.loot_bar) || global.loot_bar.key != _bar_key) {
        global.loot_bar = {
            key: _bar_key,
            shown: _bar_now,
            flash: 0,
            half_done: (_bar_now >= _half_share),   // never flash for a share the house began with
            full_done: (_bar_now >= 1),
            stamp: "",
            stamp_col: HUD_GOLD,
            stamp_t: 0,
            stamp_len: 1,
            pending: false,
        };
    }
    if (!variable_global_exists("or_slam_t")) global.or_slam_t = 0;
    var _lb = global.loot_bar;

    // A new house: forget the last house's chips (the first frame only records, never toasts)
    if (_h.start_time != badge_house) {
        badge_house = _h.start_time;
        badge_prev = undefined;
        toasts = [];
        chip_pop = [0, 0, 0, 0];
    }

    // Which chips were lost this very frame? They pop and shake, and a message is queued.
    if (is_array(badge_prev)) {
        for (var _i = 0; _i < 4; _i++) {
            if (_badges[_i].lost && !badge_prev[_i]) {
                chip_pop[_i] = 12;
                array_push(toasts, { text: house_badge_lost_text(_badges[_i]), t: 120 });
            }
        }
    }
    badge_prev = [_badges[0].lost, _badges[1].lost, _badges[2].lost, _badges[3].lost];

    // a) The loot bar: how much of the house's loot is taken, with ticks at the shares
    //    GHOST / SILENT (a quarter) and SPEEDY (half) need. The fill eases to the new share
    //    (1/20 of the way per frame) with a bright 2 px leading edge while it moves.
    var _taken = global.loot_value - _h.loot_start;
    var _total = _h.loot_total;
    draw_set_halign(fa_left);
    draw_set_valign(fa_middle);
    if (_total > 0) {
        var _bar_x1 = 24;
        var _bar_x2 = 284;
        var _bar_y1 = 104;
        var _bar_y2 = 116;
        var _bar_w = _bar_x2 - _bar_x1;
        var _share = clamp(_taken / _total, 0, 1);

        // The half (or WIN) tick and 100%: a flash and a tick sound, the stamps (once per house)
        if (!_lb.half_done && _taken >= _half_share * _total) {
            _lb.half_done = true;
            _lb.flash = LOOT_WIN_FLASH;
            sfx(snd_tally_tick, undefined, undefined, 0.6, 1.3);
            if (_is_boss) {
                _lb.stamp = "BIG SCORE - GET OUT";   // the run now counts as won (run_boss_won)
                _lb.stamp_col = HUD_GOLD;
                _lb.stamp_t = 90;
                _lb.stamp_len = 90;
            }
        }
        if (!_lb.full_done && _taken >= _total) {
            _lb.full_done = true;
            if (_lb.stamp == "BIG SCORE - GET OUT" && _lb.stamp_t > 0) {
                _lb.pending = true;   // after the BIG SCORE stamp (see f below), never over it
            } else {
                _lb.stamp = "HOUSE CLEARED";
                _lb.stamp_col = HUD_GOLD;
                _lb.stamp_t = 60;
                _lb.stamp_len = 60;
            }
            var _jx = 0;
            var _jy = 0;
            with (o_player) {
                _jx = box_cx();
                _jy = box_cy();
            }
            juice_hit(0.1, _jx, _jy);   // a small jolt (scr_juice)
        }

        // The shown share eases towards the real one
        _lb.shown += (_share - _lb.shown) / 20;
        var _moving = abs(_share - _lb.shown) > 0.002;
        if (!_moving) _lb.shown = _share;
        var _fill_x = _bar_x1 + round(_bar_w * _lb.shown);

        draw_box(_bar_x1 - 2, _bar_y1 - 2, _bar_x2 + 2, _bar_y1, UI_BORDER, _a);   // 2 px frame
        draw_box(_bar_x1 - 2, _bar_y2, _bar_x2 + 2, _bar_y2 + 2, UI_BORDER, _a);
        draw_box(_bar_x1 - 2, _bar_y1, _bar_x1, _bar_y2, UI_BORDER, _a);
        draw_box(_bar_x2, _bar_y1, _bar_x2 + 2, _bar_y2, UI_BORDER, _a);
        draw_box(_bar_x1, _bar_y1, _bar_x2, _bar_y2, c_black, 0.55 * _a);
        draw_box(_bar_x1, _bar_y1, _fill_x, _bar_y2, HUD_GOLD, _a);
        if (_moving && _fill_x > _bar_x1 + 2) draw_box(_fill_x - 2, _bar_y1, _fill_x, _bar_y2, c_white, _a);   // the leading edge
        var _tick1 = _bar_x1 + round(_bar_w * SCORE_QUIET_SHARE);
        var _tick2 = _bar_x1 + round(_bar_w * SCORE_SPEEDY_SHARE);
        draw_box(_tick1 - 1, _bar_y1, _tick1 + 1, _bar_y2, c_white, 0.9 * _a);
        draw_box(_tick2 - 1, _bar_y1, _tick2 + 1, _bar_y2, c_white, 0.9 * _a);
        if (_is_boss) {
            // The Mansion: the WIN tick (gold, a bit taller) with a small "WIN" inside the bar,
            // right of it (gold on the empty bar, dark once the fill has passed it)
            var _tick_win = _bar_x1 + round(_bar_w * BOSS_WIN_SHARE);
            draw_box(_tick_win - 1, _bar_y1 - 2, _tick_win + 1, _bar_y2 + 2, HUD_GOLD, _a);
            var _win_col = (_fill_x > _tick_win + 30) ? HUD_DARK : HUD_GOLD;
            ui_text(_tick_win + 5, (_bar_y1 + _bar_y2) / 2 + 1, "WIN", 10, _win_col, _a);
        }
        if (_lb.flash > 0) {
            draw_box(_bar_x1, _bar_y1, _bar_x2, _bar_y2, c_white, _a * _lb.flash / LOOT_WIN_FLASH);
            _lb.flash -= 1;
        }
        var _loot_col = UI_TEXT_DIM;
        if (_share >= SCORE_QUIET_SHARE) _loot_col = HUD_GOLD;
        ui_text(_bar_x1, 132, money_string(_taken) + " / " + money_string(_total), 18, _loot_col, _a);
    }

    // b) The four chips: GH SI CL SP
    var _labels = ["GH", "SI", "CL", "SP"];
    var _grey = make_color_rgb(110, 110, 120);
    for (var _c = 0; _c < 4; _c++) {
        var _b = _badges[_c];
        // the "just lost" pop: 1.4x big and shaking, back to normal in 12 frames
        var _pop_k = chip_pop[_c] / 12;
        var _scale = 1 + 0.4 * _pop_k;
        var _shake = 0;
        if (chip_pop[_c] > 0) {
            _shake = round(3 * _pop_k) * ((chip_pop[_c] mod 2 == 0) ? 1 : -1);
            chip_pop[_c] -= 1;
        }
        var _mx = 24 + _c * 48 + 20 + _shake;   // the chip's middle
        var _my = 166;
        var _half = round(20 * _scale);
        var _x1 = _mx - _half;
        var _y1 = _my - _half;
        var _x2 = _mx + _half;
        var _y2 = _my + _half;
        var _label_col = HUD_GOLD;
        if (_b.lost) {
            draw_panel(_x1, _y1, _x2, _y2, 10, HUD_DARK, 0.82 * 0.5 * _a);
            _label_col = _grey;
        } else if (_c == 2 && _b.got) {
            // CLEAN, and everything is taken: a filled gold chip
            draw_panel(_x1, _y1, _x2, _y2, 10, HUD_DARK, 0.82 * _a);
            draw_box(_x1 + 2, _y1 + 2, _x2 - 2, _y2 - 2, HUD_GOLD, _a);
            _label_col = HUD_DARK;
        } else {
            draw_panel(_x1, _y1, _x2, _y2, 10, HUD_DARK, 0.82 * _a);
            if (_c != 2) {
                // still possible: a 2 px gold frame (CLEAN keeps the dim frame until all is taken)
                draw_box(_x1, _y1, _x2, _y1 + 2, HUD_GOLD, _a);
                draw_box(_x1, _y2 - 2, _x2, _y2, HUD_GOLD, _a);
                draw_box(_x1, _y1 + 2, _x1 + 2, _y2 - 2, HUD_GOLD, _a);
                draw_box(_x2 - 2, _y1 + 2, _x2, _y2 - 2, HUD_GOLD, _a);
            }
        }
        draw_set_halign(fa_center);
        ui_text(_mx, _my + 1, _labels[_c], 18 * _scale, _label_col, _a);
        if (_b.lost) {
            // a 2 px slash from the lower left to the upper right corner (a staircase of boxes)
            for (var _k = 0; _k < 14; _k++) {
                var _sx = _x1 + 6 + _k * 2;
                var _sy = _y2 - 8 - _k * 2;
                draw_box(_sx, _sy, _sx + 4, _sy + 2, SCORE_RED, 0.8 * _a);
            }
        }
    }

    // e) A 5th chip "OR" when the house has a Fence Order (scr_map): a gold frame while it is
    //    open, filled gold (like CLEAN) once the ordered item is in the bag. Never lost.
    //    When the item is taken (global.or_slam_t, loot_pickup_fx in scr_juice) it slams down
    //    from 1.6x to 1x over 6 frames inside a gold ring.
    if (house_order_name() != "") {
        var _or_x = 24 + 4 * 48 + 20;   // the chip's middle, right of SP
        var _or_y = 166;
        var _or_scale = 1;
        if (global.or_slam_t > 0) {
            var _slam_k = 1 - global.or_slam_t / 6;
            _or_scale = 1.6 - 0.6 * _slam_k * _slam_k;   // like a results badge stamp (results_pop_scale)
            global.or_slam_t -= 1;
        }
        var _oh = round(20 * _or_scale);   // half the chip's size
        var _oi = _oh - 2;                 // inside the 2 px frame
        draw_panel(_or_x - _oh, _or_y - _oh, _or_x + _oh, _or_y + _oh, 10, HUD_DARK, 0.82 * _a);
        var _or_col = HUD_GOLD;
        if (house_order_filled()) {
            draw_box(_or_x - _oi, _or_y - _oi, _or_x + _oi, _or_y + _oi, HUD_GOLD, _a);
            _or_col = HUD_DARK;
        } else {
            draw_box(_or_x - _oh, _or_y - _oh, _or_x + _oh, _or_y - _oi, HUD_GOLD, _a);
            draw_box(_or_x - _oh, _or_y + _oi, _or_x + _oh, _or_y + _oh, HUD_GOLD, _a);
            draw_box(_or_x - _oh, _or_y - _oi, _or_x - _oi, _or_y + _oi, HUD_GOLD, _a);
            draw_box(_or_x + _oi, _or_y - _oi, _or_x + _oh, _or_y + _oi, HUD_GOLD, _a);
        }
        if (_or_scale > 1) {
            // the gold ring round the slamming chip: 2 px squares on a circle
            var _ring_r = _oh + 6;
            for (var _ri = 0; _ri < 32; _ri++) {
                var _ang = _ri * 360 / 32;
                var _ring_x = round(_or_x + lengthdir_x(_ring_r, _ang));
                var _ring_y = round(_or_y + lengthdir_y(_ring_r, _ang));
                draw_box(_ring_x - 1, _ring_y - 1, _ring_x + 1, _ring_y + 1, HUD_GOLD, _a);
            }
        }
        draw_set_halign(fa_center);
        ui_text(_or_x, _or_y + 1, "OR", 18 * _or_scale, _or_col, _a);
    }

    // d) SPEEDY: the par countdown under its chip in the last 30 seconds (red and blinking
    //    in the last 10)
    var _left = _h.par - (global.time_frames - _h.start_time) / game_get_speed(gamespeed_fps);
    if (!_badges[3].lost && _left < 30) {
        var _count_col = UI_TEXT_DIM;
        var _count_a = _a;
        if (_left < 10) {
            _count_col = STEALTH_RED;
            if ((current_time div 250) mod 2 == 1) _count_a = 0.35 * _a;
        }
        draw_set_halign(fa_center);
        ui_text(24 + 3 * 48 + 20, 198, score_time_text(_left, false), 14, _count_col, _count_a);
    }

    // c) The "badge lost" messages, one at a time (the next one waits), fading out at the end
    if (array_length(toasts) > 0) {
        var _toast = toasts[0];
        var _toast_a = min(1, _toast.t / 20) * _a;
        var _tw = ui_text_width(_toast.text, 20);
        draw_panel(24, 214, 24 + _tw + 28, 248, 10, HUD_DARK, 0.82 * _toast_a);
        draw_set_halign(fa_left);
        ui_text(38, 232, _toast.text, 20, c_white, _toast_a);
        _toast.t -= 1;
        if (_toast.t <= 0) array_delete(toasts, 0, 1);
    }

    // f) The big-score stamp under the chips and the message line: "HOUSE CLEARED" (all the loot,
    //    60 frames) or, in the Mansion, "BIG SCORE - GET OUT" (the WIN share, 90 frames). It
    //    lands from 1.6x to 1x over 6 frames (results_pop_scale) and fades in its last 15 frames.
    //    Left aligned at x 24, middle at y 290 (tools/getaway_sim.py checks it overlaps nothing).
    //    A HOUSE CLEARED that came while BIG SCORE was up (pending) starts when BIG SCORE ends.
    //    loot_stamp_draw (scr_juice) draws it; o_game draws it too, frozen, during the getaway.
    if (_lb.stamp_t <= 0 && _lb.pending) {
        _lb.pending = false;
        _lb.stamp = "HOUSE CLEARED";
        _lb.stamp_col = HUD_GOLD;
        _lb.stamp_t = 60;
        _lb.stamp_len = 60;
    }
    if (_lb.stamp_t > 0) {
        loot_stamp_draw(_lb, _a);
        _lb.stamp_t -= 1;
    }
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}

// The First Sight callout (scr_game): a gold ring round the new thing and its label, on top
sight_draw();
