/// Night lighting, drawn after everything else in the room, then the falling snow.
/// A light map (dark warm brown inside the house, cold near-black outside, plus a soft pool
/// of colour per o_light25, see style25_light_map in scr_night25) is multiplied over the room:
/// dark where there is no light, full colour where there is. Then the things that give light
/// are drawn again at full brightness (style25_emissive_pass).
if (night) {
    var _cam = view_camera[0];
    var _vx = camera_get_view_x(_cam);
    var _vy = camera_get_view_y(_cam);

    if (!surface_exists(light_surf)) light_surf = surface_create(S25_VIEW_W, S25_VIEW_H);
    surface_set_target(light_surf);
    gpu_set_texfilter(true);
    style25_light_map(_vx, _vy);
    surface_reset_target();

    gpu_set_blendmode_ext(bm_dest_colour, bm_zero);   // multiply
    draw_surface(light_surf, _vx, _vy);
    gpu_set_blendmode(bm_normal);

    style25_emissive_pass();
}

// Everything drawn after this (snow, "+$650", the HUD) is smooth again.
gpu_set_texfilter(true);

// The falling snow, only over the outside (style25_snow_draw, scr_night25). Drawn here, at
// o_world25's depth, so the "!"/"?" marks and the "+$650" popups are drawn over it.
style25_snow_draw();
