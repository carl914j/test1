/// Vision cones (people and security cameras) and sound rings on the floor. Drawn after the
/// night lighting (o_world25, depth -14000), so they are never darkened. The cones are drawn
/// additively like beams of light (stealth_cone_draw): warm yellow while someone looks around,
/// orange to red while they can see the burglar (cameras: blue, then red). ART_DIRECTION.md 3.6.
/// Footfall rings of people (npc: true, see npc_footfall_step in scr_juice) are thin and blue.
/// Then the guard thoughts (scr_juice, drawing only): last-known-position ghosts, noise pins and
/// intent lines, and the coin aim / knock previews.
/// Uses: rings, ring_life, coins, global.detect (and o_player's coin aim and knock, see
/// coin_aim_draw and knock_aim_draw), and the red "!!" over a watcher frozen by the HEY! slip
/// window (global.slip_t, global.slip_who: slip_step in scr_score).
var _detect = 0;
if (variable_global_exists("detect")) _detect = global.detect;

with (o_npc25) {
    if (stealth_npc_eyes_open()) {
        if (seeing) {
            stealth_cone_draw(box_cx(), box_cy(), view_dir, merge_colour(STEALTH_ORANGE, STEALTH_RED, _detect),
                0.20, 0.04, 0.55, STEALTH_VIEW_RANGE, stealth_npc_view_half());
        } else {
            stealth_cone_draw(box_cx(), box_cy(), view_dir, STEALTH_CONE,
                0.10, 0.02, 0.30, STEALTH_VIEW_RANGE, stealth_npc_view_half());
        }
    }
}

// Security cameras' cones (blue, red while they see the burglar; see scr_security)
security_draw_cones();

// Sound rings: grow outwards to how far the sound was heard, and fade. Each ring is 2 room
// pixels thick (two circles, r and r - 1), its radius snapped to whole art pixels.
draw_set_circle_precision(32);
draw_set_colour(STEALTH_RING);
for (var _i = 0; _i < array_length(rings); _i++) {
    var _ring = rings[_i];
    var _t = _ring.t / ring_life;
    var _r = round(_ring.radius * (0.3 + 0.7 * _t) / S25) * S25;
    if (variable_struct_exists(_ring, "npc")) {
        // A person's footfall (scr_juice): 1 px thin, cool blue, fainter through a wall
        draw_set_colour(NPC_RING_COLOUR);
        draw_set_alpha(_ring.a * (1 - _t));
        draw_circle(_ring.x, _ring.y, _r, true);
        draw_set_colour(STEALTH_RING);
    } else {
        draw_set_alpha(0.45 * (1 - _t));
        draw_circle(_ring.x, _ring.y, _r, true);
        draw_circle(_ring.x, _ring.y, _r - 1, true);
    }
}
draw_set_circle_precision(24);
draw_set_alpha(1);
draw_set_colour(c_white);

// Guard thoughts (scr_juice): where a searcher last saw the burglar (orange ghost), the spot of
// a sound they go to check (yellow pin), and marching dots towards where they are heading.
npc_ghost_draw();
npc_noise_pin_draw();
npc_intent_draw();

// While the burglar aims a coin: its arc, landing cross and earshot ring (scr_stealth)
coin_aim_draw();
// While the burglar holds Q: the knock's earshot ring (scr_stealth)
knock_aim_draw();

// Thrown coins in the air, and their glint where they landed (scr_stealth)
coins_draw();

// The HEY! slip window (slip_step in scr_score): a red "!!" pulsing over the frozen watcher's
// head while the burglar still has time to break line of sight. Two pixel glyphs 24 px apart
// (each is 20 px wide with its outline at 2x, so they never overlap even at the pulse's 2.3x).
if (slip_open() && instance_exists(global.slip_who)) {
    var _bang = 2 * (1 + 0.15 * sin(global.slip_t * 0.6));
    with (global.slip_who) {
        var _bcx = box_cx();
        var _bottom = box_y2() - 58 - 6;   // 6 px above the top of the head
        stealth_draw_glyph("!", _bcx - 12, _bottom, _bang, STEALTH_RED, 1);
        stealth_draw_glyph("!", _bcx + 12, _bottom, _bang, STEALTH_RED, 1);
    }
}
