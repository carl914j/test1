/// Shadows of every wall and piece of furniture, shifted down and to the right.
/// They are painted as solid shapes onto one surface and that surface is drawn
/// see-through, so overlapping shadows do not get darker where they overlap.
if (!surface_exists(surf)) {
    surf = surface_create(room_width, room_height);
    surface_set_target(surf);
    draw_clear_alpha(c_black, 0);

    with (o_wall) {
        if (object_index == o_wall) {
            draw_box(bbox_left + 6, bbox_top + 8, bbox_right + 7, bbox_bottom + 9, c_black, 1);
        }
    }
    with (o_furniture) look_draw_self(4, 5, c_black, 1, true);
    with (o_decor) {
        if (casts_shadow) look_draw_self(5, 7, c_black, 1, true);
    }

    surface_reset_target();
}

// Two faint layers, slightly apart, give the shadow a softer edge.
draw_surface_ext(surf, -2, -3, 1, 1, 0, c_white, 0.12);
draw_surface_ext(surf, 0, 0, 1, 1, 0, c_white, 0.16);
