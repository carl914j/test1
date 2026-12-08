/// Floor texture picked by "style", plus an optional room name.
var _x1 = bbox_left;
var _y1 = bbox_top;
var _x2 = bbox_right + 1;
var _y2 = bbox_bottom + 1;
var _style = string_lower(style);

if (string_pos("wood", _style) > 0) {
    if (string_pos("dark", _style) > 0) {
        draw_tiled_area(spr_floor_wood_dark, _x1, _y1, _x2, _y2);
    } else {
        draw_tiled_area(spr_floor_wood, _x1, _y1, _x2, _y2);
    }
} else if (string_pos("tile", _style) > 0) {
    draw_tiled_area(spr_floor_tile, _x1, _y1, _x2, _y2);
    // Thin grout lines every 24 pixels turn the stone texture into kitchen tiles.
    var _grout = make_color_rgb(100, 133, 135);
    for (var _gx = ceil(_x1 / 24) * 24; _gx < _x2; _gx += 24) {
        draw_box(_gx - 0.5, _y1, _gx + 0.5, _y2, _grout, 0.35);
    }
    for (var _gy = ceil(_y1 / 24) * 24; _gy < _y2; _gy += 24) {
        draw_box(_x1, _gy - 0.5, _x2, _gy + 0.5, _grout, 0.35);
    }
} else if (string_pos("carpet", _style) > 0) {
    draw_tiled_area(spr_floor_carpet, _x1, _y1, _x2, _y2);
} else if (string_pos("clay", _style) > 0) {
    draw_tiled_area(spr_floor_clay, _x1, _y1, _x2, _y2);
} else if (string_pos("path", _style) > 0 || string_pos("dirt", _style) > 0) {
    draw_tiled_area(spr_floor_dirt, _x1, _y1, _x2, _y2);
} else if (string_pos("grass", _style) > 0) {
    draw_tiled_area(spr_grass, _x1, _y1, _x2, _y2);
} else {
    draw_box(_x1, _y1, _x2, _y2, image_blend, 1);
}

if (label != "") {
    draw_set_halign(fa_left);
    draw_set_valign(fa_bottom);
    ui_text(_x1 + 10, _y2 - 6, label, 15, c_black, 0.28);
    draw_set_valign(fa_top);
}
