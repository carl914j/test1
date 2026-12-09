/// A locked box with loot inside (lockpick game with E).
/// 2.5D rooms draw a steel safe standing on its rectangle (see safe_draw_25 in scr_doors);
/// other rooms draw the crate with "LOCKED" on it, as before.
if (style25_active()) {
    safe_draw_25();
    exit;
}
draw_fit(spr_crate, 1, bbox_left, bbox_top, box_x2(), box_y2(), 0, c_white, 1);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
ui_text(box_cx(), box_cy(), "LOCKED", 10, c_white, 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
