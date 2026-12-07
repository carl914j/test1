/// Draw the burglar as two circles, plus the "steal" prompt over the item in reach.
var _cx = (bbox_left + bbox_right) * 0.5;
var _cy = (bbox_top + bbox_bottom) * 0.5;

// Body
draw_set_color(make_color_rgb(25, 25, 35));
draw_circle(_cx, _cy, 14, false);

// Face, pushed toward the direction the player is moving
draw_set_color(make_color_rgb(240, 200, 160));
draw_circle(_cx + lengthdir_x(6, facing), _cy + lengthdir_y(6, facing), 6, false);

// Prompt above the item that E would steal
if (instance_exists(target)) {
    var _tx = (target.bbox_left + target.bbox_right) * 0.5;
    var _ty = target.bbox_top - 24;
    var _text = "[E] Steal " + target.item_name + "  $" + string(target.item_value);
    var _half = string_width(_text) * 0.5 + 8;

    draw_set_color(c_black);
    draw_set_alpha(0.8);
    draw_rectangle(_tx - _half, _ty - 12, _tx + _half, _ty + 12, false);
    draw_set_alpha(1);

    draw_set_color(c_white);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    draw_text(_tx, _ty, _text);
    draw_set_halign(fa_left);
    draw_set_valign(fa_top);
}

draw_set_color(c_white);
