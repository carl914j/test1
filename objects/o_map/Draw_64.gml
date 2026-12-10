/// The route map as a snowy town at night (ART_DIRECTION.md 3.1, functions in scr_map):
/// the still picture (painted once into map_surf), glows, snow, the vignette, the stop under the
/// mouse, gold rings round the stops you can go to, the burglar where you are, the labels,
/// the twist of the stop under the mouse, and cash / lockpicks / coins; on top, the CASE THE
/// MANSION panel while it is up (intel_panel_draw in scr_run).
/// Uses: hover, inspect, map_surf, lamps, flakes.
/// @type {Array<Struct>}
var _nodes = global.map;   // (the @type line: the GML checker mistakes global.map for the room "map")
// R (o_game Step, after ours) can build a new, smaller map this frame before the room changes:
// hover / inspect were set against the old map, so drop them rather than index past the end.
if (keyboard_check_pressed(ord("R"))) {
    hover = -1;
    inspect = -1;
}
if (hover >= array_length(_nodes)) hover = -1;
if (inspect >= array_length(_nodes)) inspect = -1;

// The still map: painted the first time, and again if the surface was lost (alt-tab, resize)
if (!surface_exists(map_surf)) map_surf = map_paint_surface();
gpu_set_texfilter(false);   // crisp 4x pixels
draw_surface_ext(map_surf, 0, 0, 4, 4, 0, c_white, 1);

// Soft things with filtering ON (as art_init / o_game): the glows are scaled by odd amounts
// and the 192x108 vignette is stretched 10x, so nearest sampling would show steps in them.
gpu_set_texfilter(true);
map_draw_glows(lamps, hover);
gpu_set_texfilter(false);   // the snowflakes are whole art pixels
map_draw_snow(flakes);
gpu_set_texfilter(true);
draw_sprite_stretched_ext(spr_vignette, 0, 0, 0, 1920, 1080, c_white, 0.5);   // dark corners, as in o_game

gpu_set_texfilter(false);   // crisp pixels again: the raised stop, the rings, the burglar
if (hover >= 0) map_draw_hover_icon(hover);
for (var _i = 0; _i < array_length(_nodes); _i++) {
    if (map_can_go(_i)) map_draw_ring(_i, _i == hover);
}

// The burglar stands 14 art px right of the stop you are at (frame 0: facing the camera)
var _here = _nodes[global.run.node];
if (variable_global_exists("s25_burglar") && sprite_exists(global.s25_burglar)) {
    draw_sprite_ext(global.s25_burglar, 0, (_here.x div 4 + 14) * 4, (_here.y div 4 + 6) * 4, 4, 4, 0, c_white, 1);
}
gpu_set_texfilter(true);    // smooth text again (see art_init)

map_draw_labels(hover);
map_draw_mod_panel(inspect);
map_draw_header();
perk_draw_owned(24, 104);   // the Crew Kit perks owned this run, under the header (scr_run)
intel_panel_draw();         // the CASE THE MANSION panel over everything, while it is up (scr_run)

draw_set_halign(fa_left);
draw_set_valign(fa_top);
draw_set_colour(c_white);
draw_set_alpha(1);
