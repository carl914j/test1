/// Draw GUI End: drawn after every other HUD, so it is always on top (also on the route map).
/// The results panel of a finished house, then the speedrun timer (see scr_score).
/// Uses: fade (the black fade-in at room start must cover these too)
results_draw();
perk_draft_draw();   // the Crew Kit draft after a house's results (scr_run)
score_draw_timer();

// Room-start fade from black. It is drawn only here (Draw GUI End runs after every
// other HUD), so one black box covers the whole HUD, the panels above and the timer.
if (fade > 0) draw_box(0, 0, display_get_gui_width(), display_get_gui_height(), c_black, fade);
