/// HUD: loot total, bag contents, level, timer, controls.
/// End screen once the exit of the last level is reached.
var _gw = display_get_gui_width();
var _gh = display_get_gui_height();
var _count = array_length(global.inventory);

draw_set_font(-1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);

// --- Top bar
draw_set_color(c_black);
draw_set_alpha(0.6);
draw_rectangle(0, 0, _gw, 76, false);
draw_set_alpha(1);

draw_set_color(c_yellow);
draw_text_transformed(24, 12, "LOOT  $" + string(global.loot_value), 2, 2, 0);

var _bag = "Bag (" + string(_count) + "): ";
if (_count == 0) _bag += "empty";
for (var _i = 0; _i < _count; _i++) {
    _bag += global.inventory[_i].item_name;
    if (_i < _count - 1) _bag += ", ";
}
draw_set_color(c_white);
draw_text(24, 50, _bag);

draw_set_halign(fa_center);
draw_text_transformed(_gw * 0.5, 12, "LEVEL " + string(level_number()) + " / " + string(level_total()), 2, 2, 0);

draw_set_halign(fa_right);
draw_text_transformed(_gw - 24, 12, "TIME  " + format_time(global.time_frames), 2, 2, 0);

// --- Bottom bar: controls
draw_set_color(c_black);
draw_set_alpha(0.6);
draw_rectangle(0, _gh - 44, _gw, _gh, false);
draw_set_alpha(1);
draw_set_color(c_white);
draw_set_halign(fa_center);
draw_text_transformed(_gw * 0.5, _gh - 34, "WASD / Arrows: move     E or Space: steal     Reach the green EXIT     R: restart heist", 1.5, 1.5, 0);

// --- End screen
if (global.escaped) {
    draw_set_color(c_black);
    draw_set_alpha(0.85);
    draw_rectangle(0, 0, _gw, _gh, false);
    draw_set_alpha(1);

    draw_set_color(c_lime);
    draw_text_transformed(_gw * 0.5, 120, "YOU ESCAPED!", 5, 5, 0);

    draw_set_color(c_white);
    var _line_y = 250;
    if (_count == 0) {
        draw_text_transformed(_gw * 0.5, _line_y, "...but you left empty-handed.", 2, 2, 0);
        _line_y += 36;
    }
    for (var _j = 0; _j < _count; _j++) {
        var _entry = global.inventory[_j];
        draw_text_transformed(_gw * 0.5, _line_y, _entry.item_name + "   $" + string(_entry.item_value), 2, 2, 0);
        _line_y += 36;
    }

    _line_y += 20;
    draw_set_color(c_yellow);
    draw_text_transformed(_gw * 0.5, _line_y, "TOTAL  $" + string(global.loot_value) + "      TIME  " + format_time(global.time_frames), 3, 3, 0);

    draw_set_color(c_white);
    draw_text_transformed(_gw * 0.5, _line_y + 80, "Press R to play again  -  Esc to quit", 1.5, 1.5, 0);
}

draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_color(c_white);
draw_set_alpha(1);
