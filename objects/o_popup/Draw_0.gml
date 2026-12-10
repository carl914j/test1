/// Text in its colour (col, gold by default) that pops in big, settles, and fades out at the end.
var _size = 16 * (1 + 0.5 * max(0, 1 - life / 8));
var _alpha = clamp((55 - life) / 20, 0, 1);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
ui_text_shadow(x, y, text, _size, col, _alpha);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
