/// A locked box with loot inside (lockpick game with E).
/// 2.5D rooms draw a steel safe standing on its rectangle (see safe_draw_25 in scr_doors);
/// while a Fence Order asks for what is inside (house_order_name in scr_map), a gold ring
/// grows from it every ORDER_GLINT_EVERY frames (the safe is gone once it is opened: then
/// the dropped loot glints instead). Other rooms draw the crate with "LOCKED" on it, as before.
if (style25_active()) {
    safe_draw_25();
    if (house_order_name() != "" && item_name == house_order_name()) {
        house_order_ring(box_cx(), box_y2() - SAFE25_H * S25 * 0.5, max(box_x2() - bbox_left, SAFE25_H * S25) * 0.5 + 4);
    }
    exit;
}
draw_fit(spr_crate, 1, bbox_left, bbox_top, box_x2(), box_y2(), 0, c_white, 1);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
ui_text(box_cx(), box_cy(), "LOCKED", 10, c_white, 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
