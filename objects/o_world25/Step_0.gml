/// Hide the old top-down helpers, put loot on top of furniture, sort safes, and let it snow.

// o_game creates these for the flat look; this room draws its own floor and shadows.
with (o_ground) visible = false;
with (o_shadows) visible = false;

// Once, after every instance exists: loot and small decorations standing on a piece of
// furniture are drawn just in front of it, so a laptop on a table is not hidden by it.
if (!sorted) {
    sorted = true;
    with (o_item) {
        var _ix = box_cx();
        var _iy = box_cy();
        var _item_depth = -box_y2();
        with (o_prop25) {
            if (_ix >= art_x1 && _ix < art_x2 && _iy >= art_y1 && _iy < art_y2) _item_depth = min(_item_depth, depth - 1);
        }
        depth = _item_depth;
    }
    // Safes stand on the floor like furniture.
    with (o_safe) depth = -box_y2();
    with (o_decor25) {
        if (!look.flat && look.hang == 0) {   // things hung on a wall stay in front of their wall
            var _dx = (art_x1 + art_x2) / 2;
            var _dy = art_y2 - 1;
            var _decor_depth = depth;
            with (o_prop25) {
                if (_dx >= art_x1 && _dx < art_x2 && _dy >= art_y1 && _dy < art_y2) _decor_depth = min(_decor_depth, depth - 1);
            }
            depth = _decor_depth;
        }
    }
}

// Snow. The flake sprite is made in the first Draw Begin, so start the snow after that.
if (snow && snow_sys == -1 && variable_global_exists("s25_ready")) {
    snow_sys = part_system_create();
    part_system_automatic_draw(snow_sys, false);   // drawn by o_world25's Draw (style25_snow_draw), only outside
    snow_type = part_type_create();
    part_type_sprite(snow_type, global.s25_flake, false, false, false);
    part_type_size(snow_type, 1, 2, 0, 0);
    part_type_alpha3(snow_type, 0, 0.55, 0);
    part_type_colour1(snow_type, make_color_rgb(200, 200, 215));
    part_type_speed(snow_type, 0.5, 1.1, 0, 0);
    part_type_direction(snow_type, 255, 285, 0, 3);
    part_type_life(snow_type, 240, 420);
}
if (snow_sys != -1) {
    var _cam = view_camera[0];
    var _vx = camera_get_view_x(_cam);
    var _vy = camera_get_view_y(_cam);
    repeat (2) {
        part_particles_create(snow_sys,
            random_range(_vx - 40, _vx + S25_VIEW_W + 40),
            random_range(_vy - 20, _vy + S25_VIEW_H), snow_type, 1);
    }
}
