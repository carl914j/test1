if (shop_open) {
draw_box(0, 0, 1920, 1080, make_color_rgb(30, 26, 24), 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
ui_text(160, 120, "SHOP", 72, HUD_GOLD, 1);
ui_text(160, 220, "Cash " + money_string(global.run.cash) + "     Lockpicks " + string(global.run.picks), 34, c_white, 1);
for (var _i = 0; _i < array_length(items); _i++) {
    var _y = 330 + _i * 90;
    draw_panel(150, _y - 10, 1100, _y + 70, 14, HUD_DARK, 0.9);
    ui_text(180, _y + 10, string(_i + 1) + "   " + items[_i].name, 34, c_white, 1);
    ui_text(950, _y + 10, money_string(items[_i].price), 34, HUD_GOLD, 1);
}
ui_text(160, 900, message, 30, HUD_GREEN, 1);
ui_text(160, 980, "Press 1-" + string(array_length(items)) + " to buy, F to leave", 26, c_white, 0.6);
}

if (!shop_open) {
    var _player = instance_nearest(x, y, o_player);

    if (_player != noone && point_distance(x, y, _player.x, _player.y) < 64) {
        ui_text(850, 850, "Press E to interact", 30, c_white, 1);
    }
}