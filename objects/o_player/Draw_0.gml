/// Draw the burglar, plus the "steal" prompt over the item in reach.

// 2.5D rooms (with an o_world25) draw the pixel-art burglar instead (see scr_style25),
// and the prompt in Draw End.
if (style25_active()) {
    style25_dust_draw();     // footstep dust under the feet
    if (!hidden) style25_draw_player();   // hiding in a wardrobe: only the eyes show (Draw End)
    exit;
}

var _cx = box_cx();
var _cy = box_cy();

// Soft shadow under the feet
draw_sprite_ext(spr_shadow, 0, _cx + 2, _cy + 3, 38 / 64, 38 / 64, 0, c_white, 0.55);

// The character: frame 0 walking, frame 1 reaching out when loot is in reach.
var _wobble = sin(walk_t * 0.45) * 0.04;
var _frame = instance_exists(target) ? 1 : 0;
draw_sprite_ext(spr_player, _frame, _cx, _cy, 0.8 * (1 + _wobble), 0.8 * (1 - _wobble), draw_angle, c_white, 1);

// Prompt above the item that E would steal
player_draw_prompt();
