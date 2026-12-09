/// The dice den screen: the card, the bet, the cash and the last result.
/// Uses: card, result, bet, played.
draw_box(0, 0, 1920, 1080, make_color_rgb(20, 30, 24), 1);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
ui_text(960, 150, "HIGH OR LOW", 72, HUD_GOLD, 1);
draw_panel(860, 300, 1060, 580, 18, c_white, 1);
ui_text(960, 440, string(card), 140, HUD_DARK, 1);
ui_text(960, 660, "Bet " + money_string(bet) + "     Cash " + money_string(global.run.cash), 34, c_white, 1);
ui_text(960, 740, result, 34, HUD_GREEN, 1);
if (played) {
    ui_text(960, 820, "One bet per visit: the house won't take another", 28, c_white, 0.75);
    ui_text(960, 960, "ENTER: leave", 26, c_white, 0.6);
} else {
    ui_text(960, 960, "H: higher     L: lower     ENTER: leave", 26, c_white, 0.6);
}
draw_set_halign(fa_left);
draw_set_valign(fa_top);