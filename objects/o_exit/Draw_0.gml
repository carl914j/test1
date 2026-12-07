/// Pulsing green zone with an EXIT label.
image_alpha = 0.65 + 0.25 * sin(current_time / 300);
draw_self();

draw_set_color(c_white);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
draw_text((bbox_left + bbox_right) * 0.5, (bbox_top + bbox_bottom) * 0.5, "EXIT");
draw_set_halign(fa_left);
draw_set_valign(fa_top);
