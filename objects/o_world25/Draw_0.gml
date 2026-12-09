/// Night lighting, drawn after everything else in the room.
/// A light map (dark blue, plus a soft pool of colour per o_light25) is multiplied
/// over the room: dark where there is no light, full colour where there is.
if (night) {
    var _cam = view_camera[0];
    var _vx = camera_get_view_x(_cam);
    var _vy = camera_get_view_y(_cam);

    if (!surface_exists(light_surf)) light_surf = surface_create(S25_VIEW_W, S25_VIEW_H);
    surface_set_target(light_surf);
    draw_clear(ambient);
    gpu_set_texfilter(true);
    gpu_set_blendmode(bm_add);
    with (o_light25) {
        var _size = radius * S25 * 2 / 128;   // the light sprite is 128 pixels across
        draw_sprite_ext(global.s25_light, 0, x - _vx, y - _vy, _size, _size, 0, col, power_now);
    }
    gpu_set_blendmode(bm_normal);
    surface_reset_target();

    gpu_set_blendmode_ext(bm_dest_colour, bm_zero);   // multiply
    draw_surface(light_surf, _vx, _vy);
    gpu_set_blendmode(bm_normal);

    // A faint glow right around each light, so lamps and the fire look bright.
    gpu_set_blendmode(bm_add);
    with (o_light25) {
        var _glow = radius * S25 * 0.9 / 128;
        draw_sprite_ext(global.s25_light, 0, x, y, _glow, _glow, 0, col, 0.22 * power_now);
    }
    gpu_set_blendmode(bm_normal);
}

// Everything drawn after this (snow, "+$650", the HUD) is smooth again.
gpu_set_texfilter(true);
