/// The shop screen: cash, lockpicks and coins, the items and their prices. Uses: items, message.
draw_box(0, 0, 1920, 1080, MAP_GROUND, 1);   // the night map's snow colour (scr_map)
draw_sprite_stretched_ext(spr_vignette, 0, 0, 0, 1920, 1080, c_white, 0.5);
draw_set_halign(fa_left);
draw_set_valign(fa_middle);
ui_text_shadow(160, 140, "SHOP", 72, HUD_GOLD, 1);
var _head = "Cash " + money_string(global.run.cash) + "      Lockpicks " + string(global.run.picks)
    + "      Coins " + string(global.run.coins);
draw_panel_ui(150, 206, 150 + ui_text_width(_head, 34) + 48, 270, 1, UI_BORDER);
ui_text(174, 239, _head, 34, UI_TEXT, 1);
for (var _i = 0; _i < array_length(items); _i++) {
    var _y = 340 + _i * 92;   // middle of the row
    var _why = items[_i].sold_out();
    var _can_pay = (global.run.cash >= items[_i].price);
    draw_panel_ui(150, _y - 38, 1180, _y + 38, 1, UI_BORDER);
    draw_panel(174, _y - 20, 214, _y + 20, 4, UI_TEXT, 1);   // the key cap
    draw_set_halign(fa_center);
    ui_text(194, _y + 1, string(_i + 1), 28, UI_FILL, 1);
    draw_set_halign(fa_left);
    ui_text(240, _y, items[_i].name, 34, (_why == "") ? UI_TEXT : UI_TEXT_DIM, 1);
    draw_set_halign(fa_right);
    if (_why != "") {
        ui_text(1150, _y, _why, 32, UI_GREEN, 1);   // can't be bought any more
    } else {
        ui_text(1150, _y, money_string(items[_i].price), 34, _can_pay ? HUD_GOLD : UI_TEXT_OFF, 1);
    }
    draw_set_halign(fa_left);
}
var _msg_col = (string_pos("Bought", message) == 1) ? UI_GREEN : SCORE_RED;   // bought, or why not
ui_text(160, 860, message, 30, _msg_col, 1);
ui_text(160, 1000, "Press 1-" + string(array_length(items)) + " to buy, F or ENTER to leave", 26, UI_TEXT_DIM, 1);
draw_set_valign(fa_top);
