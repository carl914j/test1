/// Coloured square with a pulsing yellow glow so loot stands out.
var _cx = (bbox_left + bbox_right) * 0.5;
var _cy = (bbox_top + bbox_bottom) * 0.5;
var _pulse = 1 + 0.15 * sin(current_time / 200);

draw_set_color(c_yellow);
draw_set_alpha(0.35);
draw_circle(_cx, _cy, 17 * _pulse, false);
draw_set_alpha(1);

draw_self();

draw_set_color(c_white);
draw_rectangle(bbox_left, bbox_top, bbox_right, bbox_bottom, true);
