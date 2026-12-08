/// Loot icon with a pulsing glow so it stands out. It lights up when it is in reach.
var _cx = (bbox_left + bbox_right + 1) * 0.5;
var _cy = (bbox_top + bbox_bottom + 1) * 0.5;
var _size = max(bbox_right - bbox_left, bbox_bottom - bbox_top) * 1.6;   // 32 for a 20x20 item

var _in_reach = false;
with (o_player) {
    if (target == other.id) _in_reach = true;
}

var _pulse = 0.5 + 0.5 * sin(current_time / 260 + bob);
var _lift = sin(current_time / 420 + bob) * 1.5;
var _glow = _size * (_in_reach ? 3.2 : 2.3) * (1 + 0.12 * _pulse);

gpu_set_blendmode(bm_add);
draw_sprite_ext(spr_glow, 0, _cx, _cy, _glow / 96, _glow / 96, 0, _in_reach ? c_white : HUD_GOLD, _in_reach ? 0.75 : (0.4 + 0.2 * _pulse));
gpu_set_blendmode(bm_normal);

draw_sprite_ext(spr_shadow, 0, _cx, _cy + _size * 0.42, _size * 0.9 / 64, _size * 0.4 / 64, 0, c_white, 0.5);

var _scale = _size / 64 * (_in_reach ? 1.15 : 1);
draw_sprite_ext(spr_loot, icon, _cx, _cy - 2 + _lift, _scale, _scale, 0, c_white, 1);
