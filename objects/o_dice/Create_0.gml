/// The dice den on the route: high or low, betting a quarter of the cash. The den room places one.
/// One bet per visit: the den gives you a single go (the odds favour a careful player).
/// Uses: card, result, bet, played.
run_screen_setup();   // a run, and the game controller for the timer and the R / Esc keys (scr_run)
depth = -100;         // its Draw GUI comes after o_game's HUD, so the den covers the HUD
card = irandom_range(1, 10);
result = "";
bet = 0;
played = false;       // true once the one bet of this visit is won or lost (a tie does not count)
