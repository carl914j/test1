/// Floor colour, an optional pattern, and an optional room name.
draw_self();

var _l = bbox_left;
var _t = bbox_top;
var _r = bbox_right;
var _b = bbox_bottom;

draw_set_color(c_black);
draw_set_alpha(0.12);

if (style == "wood") {
    // Plank lines every 32 pixels
    for (var _y = _t + 32; _y < _b; _y += 32) {
        draw_line(_l, _y, _r, _y);
    }
} else if (style == "tile") {
    // Checkerboard of 32x32 tiles
    for (var _tx = _l; _tx <= _r; _tx += 32) {
        for (var _ty = _t; _ty <= _b; _ty += 32) {
            if ((((_tx - _l) + (_ty - _t)) div 32) mod 2 == 0) {
                draw_rectangle(_tx, _ty, min(_tx + 31, _r), min(_ty + 31, _b), false);
            }
        }
    }
}

if (label != "") {
    draw_set_alpha(0.3);
    draw_set_halign(fa_left);
    draw_set_valign(fa_bottom);
    draw_text_transformed(_l + 10, _b - 4, label, 2, 2, 0);
    draw_set_valign(fa_top);
}

draw_set_alpha(1);
draw_set_color(c_white);
