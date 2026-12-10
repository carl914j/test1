/// Text in its colour (col, gold by default) that pops in big, settles, and fades out at the end.
/// The sparks: 2 x 2 art-pixel gold squares (snapped to the art grid, S25) for the first 20 frames.
/// Uses: text, col, size, life, life_max, sparks.
var _size = size * (1 + 0.5 * max(0, 1 - life / 8));
var _alpha = clamp((life_max - life) / 20, 0, 1);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
ui_text_shadow(x, y, text, _size, col, _alpha);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
if (life < 20) {
    var _spark_a = 1 - life / 20;
    for (var _i = 0; _i < array_length(sparks); _i++) {
        var _sx = round(sparks[_i].x / S25) * S25;
        var _sy = round(sparks[_i].y / S25) * S25;
        draw_box(_sx - S25, _sy - S25, _sx + S25, _sy + S25, HUD_GOLD, _spark_a);
    }
}
