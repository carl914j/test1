/// The event screen: what happened and the options. Uses: ev.
draw_box(0, 0, 1920, 1080, make_color_rgb(26, 24, 34), 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
ui_text(160, 200, ev.text, 48, c_white, 1);
for (var _i = 0; _i < array_length(ev.options); _i++) {
    ui_text(200, 380 + _i * 80, string(_i + 1) + "   " + ev.options[_i].label, 34, HUD_GOLD, 1);
}
ui_text(160, 960, "Cash " + money_string(global.run.cash), 30, c_white, 0.7);