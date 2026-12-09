/// The event screen: what happened and the options (greyed out when you can't pay for one),
/// then the outcome of the option picked. Uses: ev, message, outcome.
draw_box(0, 0, 1920, 1080, MAP_GROUND, 1);   // the night map's snow colour (scr_map)
draw_sprite_stretched_ext(spr_vignette, 0, 0, 0, 1920, 1080, c_white, 0.5);
draw_set_halign(fa_left);
draw_set_valign(fa_middle);
ui_text_shadow(160, 200, ev.text, 48, UI_TEXT, 1);
for (var _i = 0; _i < array_length(ev.options); _i++) {
    var _option = ev.options[_i];
    var _y = 360 + _i * 96;   // middle of the row
    var _can_pay = (global.run.cash >= _option.cost);
    var _col = _can_pay ? UI_TEXT : UI_TEXT_OFF;   // too expensive: greyed out
    if (outcome != "") _col = UI_TEXT_DIM;         // already picked
    draw_panel_ui(150, _y - 38, 1400, _y + 38, 1, UI_BORDER);
    draw_panel(174, _y - 20, 214, _y + 20, 4, _can_pay ? UI_TEXT : UI_TEXT_OFF, 1);   // the key cap
    draw_set_halign(fa_center);
    ui_text(194, _y + 1, string(_i + 1), 28, UI_FILL, 1);
    draw_set_halign(fa_left);
    ui_text(240, _y, _option.label, 34, _col, 1);
}
if (outcome != "") {
    draw_panel_ui(150, 600, 1400, 690, 1, HUD_GOLD);
    ui_text(180, 645, outcome, 36, HUD_GOLD, 1);
    ui_text(160, 1000, "ENTER, E or Space: back to the map", 26, UI_TEXT_DIM, 1);
} else {
    ui_text(160, 860, message, 30, SCORE_RED, 1);
    ui_text(160, 1000, "Press 1 or 2 to choose", 26, UI_TEXT_DIM, 1);
}
ui_text(160, 940, "Cash " + money_string(global.run.cash) + "      Lockpicks " + string(global.run.picks)
    + "      Coins " + string(global.run.coins), 30, UI_TEXT_DIM, 1);
draw_set_valign(fa_top);
