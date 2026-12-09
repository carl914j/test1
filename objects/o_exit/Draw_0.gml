/// Glowing green zone with an EXIT label (START in the hideout).
var _x1 = bbox_left;
var _y1 = bbox_top;
var _x2 = box_x2();
var _y2 = box_y2();
var _cx = (_x1 + _x2) * 0.5;
var _cy = (_y1 + _y2) * 0.5;
var _pulse = 0.5 + 0.5 * sin(current_time / 320);

draw_panel(_x1, _y1, _x2, _y2, 8, HUD_GREEN, 0.3 + 0.2 * _pulse);

gpu_set_blendmode(bm_add);
draw_sprite_ext(spr_glow, 0, _cx, _cy, (_x2 - _x1) * 2.4 / 96, (_y2 - _y1) * 2.4 / 96, 0, HUD_GREEN, 0.25 + 0.2 * _pulse);
gpu_set_blendmode(bm_normal);

// A thin bright frame, inset a little
draw_box(_x1 + 4, _y1 + 4, _x2 - 4, _y1 + 6, c_white, 0.5);
draw_box(_x1 + 4, _y2 - 6, _x2 - 4, _y2 - 4, c_white, 0.5);
draw_box(_x1 + 4, _y1 + 6, _x1 + 6, _y2 - 6, c_white, 0.5);
draw_box(_x2 - 6, _y1 + 6, _x2 - 4, _y2 - 6, c_white, 0.5);

draw_set_halign(fa_center);
draw_set_valign(fa_middle);
var _label = "EXIT";
if (room == hideout) _label = "START";   // the hideout's front door starts the run (scr_hideout)
ui_text_shadow(_cx, _cy, _label, min(18, (_x2 - _x1) * 0.32), c_white, 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
