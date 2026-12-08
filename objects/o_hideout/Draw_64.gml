draw_box(0, 0, 1920, 1080, make_color_rgb(22, 22, 28), 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
ui_text(160, 110, "HIDEOUT", 72, HUD_GOLD, 1);
ui_text(160, 210, "Stash " + money_string(global.save.stash) + "     Reputation " + string(global.save.rep), 34, c_white, 1);
for (var _i = 0; _i < array_length(upgrades); _i++) {
    var _up = upgrades[_i];
    var _level = variable_struct_get(global.save, _up.key);
    var _y = 320 + _i * 90;
    draw_panel(150, _y - 10, 1300, _y + 70, 14, HUD_DARK, 0.9);
    ui_text(180, _y + 10, string(_i + 1) + "   " + _up.name + "  (level " + string(_level) + ")", 34, c_white, 1);
    ui_text(1120, _y + 10, money_string(_up.price * (_level + 1)), 34, HUD_GOLD, 1);
}
ui_text(160, 980, "Press 1-" + string(array_length(upgrades)) + " to upgrade, ENTER to start a run", 26, c_white, 0.6);