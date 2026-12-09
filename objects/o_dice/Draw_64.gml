/// The dice den screen: the card, the bet, the cash and the last result.
/// Uses: card, result, bet, played.
draw_box(0, 0, 1920, 1080, MAP_GROUND, 1);   // the night map's snow colour (scr_map)
draw_sprite_stretched_ext(spr_vignette, 0, 0, 0, 1920, 1080, c_white, 0.5);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
ui_text_shadow(960, 150, "HIGH OR LOW", 72, HUD_GOLD, 1);
draw_panel_ui(840, 280, 1080, 600, 1, UI_BORDER);    // the card: a light face in a dark frame
draw_panel(856, 296, 1064, 584, 4, UI_TEXT, 1);
ui_text(960, 440, string(card), 140, UI_FILL, 1);
draw_panel_ui(560, 624, 1360, 696, 1, UI_BORDER);
ui_text(960, 661, "Bet " + money_string(bet) + "      Cash " + money_string(global.run.cash), 34, UI_TEXT, 1);
var _col = UI_TEXT;
if (string_pos("win", result) > 0) _col = UI_GREEN;
if (string_pos("lose", result) > 0 || string_pos("can't", result) > 0) _col = SCORE_RED;
ui_text(960, 750, result, 34, _col, 1);
if (played) {
    ui_text(960, 820, "One bet per visit: the house won't take another", 28, UI_TEXT_DIM, 1);
    ui_text(960, 960, "ENTER: leave", 26, UI_TEXT_DIM, 1);
} else {
    ui_text(960, 960, "H: higher     L: lower     ENTER: leave", 26, UI_TEXT_DIM, 1);
}
draw_set_halign(fa_left);
draw_set_valign(fa_top);
