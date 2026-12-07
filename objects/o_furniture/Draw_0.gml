/// Coloured block with an outline and its name in the middle.
draw_self();

draw_set_color(c_black);
draw_set_alpha(0.5);
draw_rectangle(bbox_left, bbox_top, bbox_right, bbox_bottom, true);

draw_set_color(c_white);
draw_set_alpha(0.8);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
draw_text((bbox_left + bbox_right) * 0.5, (bbox_top + bbox_bottom) * 0.5, label);

draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_alpha(1);
