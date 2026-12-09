/// The event screen: what happened and the options (greyed out when you can't pay for one).
/// Uses: ev, message.
draw_box(0, 0, 1920, 1080, make_color_rgb(26, 24, 34), 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
ui_text(160, 200, ev.text, 48, c_white, 1);
for (var _i = 0; _i < array_length(ev.options); _i++) {
    var _option = ev.options[_i];
    var _col = HUD_GOLD;
    if (global.run.cash < _option.cost) _col = make_color_rgb(150, 150, 160);   // too expensive
    ui_text(200, 380 + _i * 80, string(_i + 1) + "   " + _option.label, 34, _col, 1);
}
ui_text(160, 900, message, 30, HUD_GREEN, 1);
ui_text(160, 960, "Cash " + money_string(global.run.cash), 30, c_white, 0.7);
