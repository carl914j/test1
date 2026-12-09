/// HUD: the eye meter (top middle) and "SNEAKING" while Shift is held.
/// Hidden once the end screen is up. Everything here is in HUD pixels (1920 x 1080).
if (stealth_paused()) exit;

var _gw = display_get_gui_width();
var _cx = _gw * 0.5;

// Fade in with the room, like the rest of the HUD
var _a = 1;
with (o_game) _a = 1 - fade;

// Is anyone looking right now?
var _seen = false;
with (o_npc25) {
    if (seeing) _seen = true;
}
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
draw_box(_bx1, 47, _bx2, 65, c_black, 0.55 * _a);
var _fill = _a;
if (_seen) _fill = _a * (0.75 + 0.25 * sin(current_time / 60));   // flickers while you are seen
draw_box(_bx1, 47, _bx1 + (_bx2 - _bx1) * global.detect, 65, _col, _fill);

// --- "SNEAKING" under the meter while Shift is held
var _sneak = false;
with (o_player) _sneak = sneaking;
if (_sneak) {
    draw_panel(_cx - 86, 96, _cx + 86, 132, 12, HUD_DARK, 0.75 * _a);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    ui_text(_cx, 115, "SNEAKING", 22, c_white, 0.9 * _a);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}
