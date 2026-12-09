/// HUD: the eye meter (top middle), lockpicks and coins left (next to it), "SNEAKING" while Shift is held,
/// and while the alarm rings a red flashing screen edge and "ALARM  9.4" (see scr_security).
/// Hidden once the end screen is up. Everything here is in HUD pixels (1920 x 1080).
if (stealth_paused()) exit;

var _gw = display_get_gui_width();
var _cx = _gw * 0.5;

// Full strength: o_game's Draw GUI End already darkens the whole HUD while the room fades in
var _a = 1;

// The alarm's red flashing glow, under the panels
security_draw_alarm_tint();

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

// --- The meter
var _bx1 = _cx - 108;
var _bx2 = _cx + 166;
draw_box(_bx1 - 2, 45, _bx2 + 2, 47, UI_BORDER, _a);   // a 2 px frame (ART_DIRECTION.md 3.2)
draw_box(_bx1 - 2, 65, _bx2 + 2, 67, UI_BORDER, _a);
draw_box(_bx1 - 2, 47, _bx1, 65, UI_BORDER, _a);
draw_box(_bx2, 47, _bx2 + 2, 65, UI_BORDER, _a);
draw_box(_bx1, 47, _bx2, 65, c_black, 0.55 * _a);
var _fill = _a;
if (_seen) _fill = _a * (0.75 + 0.25 * sin(current_time / 60));   // flickers while you are seen
draw_box(_bx1, 47, _bx1 + (_bx2 - _bx1) * global.detect, 65, _col, _fill);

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
}
draw_set_valign(fa_top);

// --- "ALARM  9.4" under the meter while the alarm rings
var _below = 96;   // where the next panel under the meter goes
if (global.alarm) {
    security_draw_alarm_timer(_cx, _below, _a);
    _below += 72;
}

// --- "SNEAKING" under that while Shift is held
var _sneak = false;
with (o_player) _sneak = sneaking;
if (_sneak) {
    draw_panel(_cx - 86, _below, _cx + 86, _below + 36, 12, HUD_DARK, 0.75 * _a);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    ui_text(_cx, _below + 19, "SNEAKING", 22, c_white, 0.9 * _a);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}
