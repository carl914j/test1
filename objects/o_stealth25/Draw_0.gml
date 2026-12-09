/// Vision cones (people and security cameras) and sound rings on the floor. Drawn after the
/// night lighting (o_world25, depth -14000), so they are never darkened: yellow while someone
/// looks around, orange to red while they can see the burglar (cameras: blue, then red).
var _detect = 0;
if (variable_global_exists("detect")) _detect = global.detect;

with (o_npc25) {
    if (stealth_npc_eyes_open()) {
        var _col = STEALTH_YELLOW;
        var _alpha = 0.2;
        if (seeing) {
            _col = merge_colour(STEALTH_ORANGE, STEALTH_RED, _detect);
            _alpha = 0.34;
        }
        stealth_cone_draw(box_cx(), box_cy(), view_dir, _col, _alpha, STEALTH_VIEW_RANGE, stealth_npc_view_half());
    }
}

// Security cameras' cones (blue, red while they see the burglar; see scr_security)
security_draw_cones();

// Sound rings: grow outwards to how far the sound was heard, and fade
for (var _i = 0; _i < array_length(rings); _i++) {
    var _ring = rings[_i];
    var _t = _ring.t / ring_life;
    draw_set_colour(c_white);
    draw_set_alpha(0.3 * (1 - _t));
    draw_circle(_ring.x, _ring.y, _ring.radius * (0.3 + 0.7 * _t), true);
}
draw_set_alpha(1);
draw_set_colour(c_white);

// Thrown coins in the air, and their glint where they landed (scr_stealth)
coins_draw();
