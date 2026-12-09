/// The route map screen (see the map functions in scr_run). The map room places one.
/// Uses: hover.
run_screen_setup();   // a run, and the game controller for the timer and the R / Esc keys (scr_run)
depth = -100;         // its Draw GUI comes after o_game's HUD, so the map covers the HUD
hover = -1;           // the node under the mouse, if you can go there
