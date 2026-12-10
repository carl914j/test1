/// The lockpick panel (HUD pixels): "Pin n of m", the tumbler row (one pin per lock pin: dark
/// grey until set, then it springs up 16 px - gold for PERFECT, white for good), the bar with the
/// green zone and its brighter PERFECT band, the needle, a "PERFECT" that fades over the bar, and
/// the keys with the lockpicks left (red for a moment after a miss). A miss shakes the panel.
/// Uses: lock, pin, needle, zone_x, zone_w, flash, pin_kind, pin_pop, shake, shake_side,
/// perfect_t, picks_red (Create / Step).
if (!instance_exists(lock)) exit;
var _ox = round(shake * shake_side);   // the miss shake: the whole panel jolts sideways
var _x1 = 660 + _ox;
var _x2 = 1260 + _ox;
var _mx = 960 + _ox;
var _y = 540;
var _w = _x2 - _x1;
var _ink = make_color_rgb(28, 18, 21);   // INK (ART_DIRECTION.md)
draw_panel(_x1 - 40, _y - 170, _x2 + 40, _y + 110, 20, HUD_DARK, 0.92);

// The bar, the green zone and, in its middle, the brighter PERFECT band (LOCK_PERFECT_SHARE)
draw_box(_x1, _y - 12, _x2, _y + 12, make_color_rgb(60, 64, 76), 1);
draw_box(_x1 + zone_x * _w, _y - 12, _x1 + (zone_x + zone_w) * _w, _y + 12, HUD_GREEN, 1);
var _band_half = zone_w * LOCK_PERFECT_SHARE * 0.5;
var _zone_mid = zone_x + zone_w * 0.5;
draw_box(_x1 + (_zone_mid - _band_half) * _w, _y - 2, _x1 + (_zone_mid + _band_half) * _w, _y + 2, HUD_GOLD, 0.9);
draw_box(_x1 + needle * _w - 3, _y - 26, _x1 + needle * _w + 3, _y + 26, (flash > 0) ? c_red : c_white, 1);

// The tumbler row: 12 x 40 pins, 20 px apart, centred over the bar at _y - 70
var _n = array_length(pin_kind);
for (var _i = 0; _i < _n; _i++) {
    var _px = round(_mx + (_i - (_n - 1) / 2) * 20);
    var _lift = 0;
    var _pin_col = make_color_rgb(70, 72, 84);   // not set yet: dark grey
    if (pin_kind[_i] != "") {
        var _k = min(1, pin_pop[_i] / LOCK_PIN_POP);
        _lift = round(16 * (1 - (1 - _k) * (1 - _k)));   // ease-out: quick, then settles
        _pin_col = (pin_kind[_i] == "perfect") ? HUD_GOLD : c_white;
    }
    var _top = _y - 90 - _lift;
    draw_box(_px - 8, _top - 2, _px + 8, _top + 42, _ink, 1);   // 2 px outline
    draw_box(_px - 6, _top, _px + 6, _top + 40, _pin_col, 1);
}

draw_set_halign(fa_center);
draw_set_valign(fa_top);
ui_text(_mx, _y - 160, "Pin " + string(min(pin + 1, lock.pins)) + " of " + string(lock.pins), 34, c_white, 1);

// "PERFECT" 22 px above the bar, fading over 20 frames
if (perfect_t > 0) {
    draw_set_valign(fa_bottom);
    ui_text(_mx, _y - 12 - 22, "PERFECT", 16, HUD_GOLD, perfect_t / 20);
    draw_set_valign(fa_top);
}

// The keys, then the lockpicks left (the number is red for a moment after a miss)
var _keys = "E: set pin     Q: give up     Lockpicks: ";
var _num = string(global.run.picks);
var _kw = ui_text_width(_keys, 24);
var _nw = ui_text_width(_num, 24);
var _kx = _mx - (_kw + _nw) / 2;
draw_set_halign(fa_left);
ui_text(_kx, _y + 45, _keys, 24, HUD_GOLD, 1);
ui_text(_kx + _kw, _y + 45, _num, 24, (picks_red > 0) ? STEALTH_RED : HUD_GOLD, 1);
draw_set_halign(fa_left);
