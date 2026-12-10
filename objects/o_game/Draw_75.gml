/// Draw GUI End: drawn after every other HUD, so it is always on top (also on the route map).
/// The screen flash of the impact juice, then the results panel of a finished house, then the
/// speedrun timer (see scr_score).
/// Uses: fade (the black fade-in at room start must cover these too)

// The juice screen flash (scr_juice, e.g. red when you are BUSTED, black when a fuse box is cut).
// Drawn here, after every Draw GUI (o_game's HUD and o_stealth25's HUD), so it tints the whole
// HUD, and under the results, the draft and the timer. Only in 2.5D rooms: o_world25 counts it down.
if (instance_exists(o_world25)) juice_draw_flash();
results_draw();
perk_draft_draw();   // the Crew Kit draft after a house's results (scr_run)
score_draw_timer();

// Room-start fade from black. It is drawn only here (Draw GUI End runs after every
// other HUD), so one black box covers the whole HUD, the panels above and the timer.
if (fade > 0) draw_box(0, 0, display_get_gui_width(), display_get_gui_height(), c_black, fade);
