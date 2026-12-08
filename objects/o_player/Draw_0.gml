/// Draw the burglar, plus the "steal" prompt over the item in reach.
var _cx = (bbox_left + bbox_right + 1) * 0.5;
var _cy = (bbox_top + bbox_bottom + 1) * 0.5;

// Soft shadow under the feet
draw_sprite_ext(spr_shadow, 0, _cx + 2, _cy + 3, 38 / 64, 38 / 64, 0, c_white, 0.55);

// The character: frame 0 walking, frame 1 reaching out when loot is in reach.
var _wobble = sin(walk_t * 0.45) * 0.04;
var _frame = instance_exists(target) ? 1 : 0;
draw_sprite_ext(spr_player, _frame, _cx, _cy, 0.8 * (1 + _wobble), 0.8 * (1 - _wobble), draw_angle, c_white, 1);

// Prompt above the item that E would steal
if (instance_exists(target)) {
    var _text_px = 12;
    var _name = "Steal " + target.item_name;
    var _price = money_string(target.item_value);
    var _name_w = ui_text_width(_name, _text_px);
    var _price_w = ui_text_width(_price, _text_px);
    var _w = 28 + _name_w + 8 + _price_w + 10;

    var _mid_x = (target.bbox_left + target.bbox_right + 1) * 0.5;
    var _mid_y = target.bbox_top - 26;
    var _x1 = clamp(_mid_x - _w * 0.5, 4, max(4, room_width - _w - 4));

    draw_panel(_x1, _mid_y - 12, _x1 + _w, _mid_y + 12, 9, HUD_DARK, 0.88);
    draw_panel(_x1 + 6, _mid_y - 8, _x1 + 22, _mid_y + 8, 4, c_white, 0.95);   // the "E" key

    draw_set_valign(fa_middle);
    draw_set_halign(fa_center);
    ui_text(_x1 + 14, _mid_y, "E", 11, HUD_DARK, 1);
    draw_set_halign(fa_left);
    ui_text(_x1 + 28, _mid_y, _name, _text_px, c_white, 1);
    ui_text(_x1 + 28 + _name_w + 8, _mid_y, _price, _text_px, HUD_GOLD, 1);
    draw_set_valign(fa_top);
}
