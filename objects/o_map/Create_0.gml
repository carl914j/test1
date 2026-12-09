/// The route map screen (see scr_map for how the map is made and painted, scr_run for map_enter).
/// The map room places one.
/// Uses: hover, inspect, map_surf, lamps, flakes.
run_screen_setup();   // a run, and the game controller for the timer and the R / Esc keys (scr_run)
depth = -100;         // its Draw GUI comes after o_game's HUD, so the map covers the HUD
hover = -1;           // the stop under the mouse, if you can go there (a click goes there)
inspect = -1;         // any stop under the mouse (its twist is shown, see map_draw_mod_panel)
map_surf = -1;        // the still map picture, painted in Draw GUI (map_paint_surface)
lamps = map_lamp_spots();   // where the street lamps stand (their glow is drawn every frame)
flakes = [];          // falling snow: [x, y, speed] in art px (map_snow_step)
map_debug_dump();     // "MAP JSON: ..." in the Output window, for tools/render_map.py --json
