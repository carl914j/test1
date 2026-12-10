/// Run timer, the house rating and results panel, HUD animation, First Night tips and global keys.
/// Uses: house_pending, shown_loot, last_loot, pop, fade, banner_t (see scr_score for the rating).

// A house starts being rated on its first Step: by then every item and safe in the room exists.
if (house_pending) {
    house_pending = false;
    house_start();
    perk_house_start();   // Crew Kit perks that act at the start of a house (scr_run)
}

// The speedrun timer counts frames while the run is going (scr_score).
if (score_timer_running()) global.time_frames += 1;

// The getaway beat after touching a house's exit counts down, then the house is finished
// (heist_complete in scr_run opens the results panel). Not during a hitstop, so a freeze never
// eats frames of the beat.
if (!juice_frozen()) getaway_step();

// The results panel after a house: its animation, and E / Space / Enter to go on.
results_step();
// The Run Finale (1.1): the ESCAPED / BUSTED screen's show, and E / Space / Enter to skip it
// (end_show_step in scr_score). R and Esc below work at any frame of it.
end_show_step();
// The Crew Kit draft after the results (1-3 / click: take a perk, Enter: skip; scr_run).
perk_draft_step();

// The First Night tip on screen counts down (tip_step in scr_game).
tip_step();

// Which music plays: the night music, the alarm siren, or nothing (scr_audio).
audio_step();

// The loot counter rolls up to the new total and "pops" when something is stolen.
if (global.loot_value != last_loot) {
    last_loot = global.loot_value;
    pop = 1;
}
shown_loot += (global.loot_value - shown_loot) * 0.2;
if (abs(global.loot_value - shown_loot) < 1) shown_loot = global.loot_value;
pop = max(0, pop - 0.08);
fade = max(0, fade - 0.06);
banner_t = max(0, banner_t - 1);

// R: give up and start a brand new run from the first room (new map, timer at zero)
if (keyboard_check_pressed(ord("R"))) {
    // The player must not act again this frame (stand on the exit, steal something)
    // after the run has been reset. The new room creates a fresh one.
    // R during the getaway beat (0.9): finish the house first, as if the beat had run out, so
    // its loot is sold and banked before run_end (heist_complete opens the results, so
    // run_boss_won then judges the Mansion from them as usual).
    if (getaway_active()) heist_complete();
    audio_stop_sound(snd_results);   // the results are never seen (or are left): no jingle in the hideout
    with (o_player) instance_destroy();
    // Giving up mid-run still banks a quarter of the cash (does nothing if the run is over).
    // On the boss house's results panel the run is already won if the big score was taken
    // (run_boss_won): R there counts as a win, the same as Esc below.
    // In the hideout no run has begun yet (like Esc below): R there must not count a run.
    if (room != hideout) run_end(run_boss_won());
    run_start();      // fresh run: empty bag, timer at zero, new map, rep counted from 0 (scr_run)
    // run_start -> game_reset already sets global.escaped and global.busted back to false, so
    // even if this frame's Draw GUI still runs before the room changes, it shows no end screen with
    // the new, empty run's numbers.
    if (room == room_first) {
        room_restart();
    } else {
        room_goto(room_first);
    }
}

// Esc quits - except in the hideout while the planning panel is open: there Esc closes the
// panel (o_hideout End Step, which runs after this).
// Quitting in the middle of a run counts as giving up (like R): a quarter of the cash and the
// reputation earned so far are kept. run_end does nothing if the run is already over.
if (keyboard_check_pressed(vk_escape) && !hideout_menu_is_open()) {
    if (variable_global_exists("run") && room != hideout) {
        // Esc during the getaway beat (0.9): finish the house first so its loot is banked.
        if (getaway_active()) heist_complete();
        // Quitting on the boss house's results panel still counts as a won run
        // when the big score was taken (run_boss_won in scr_run).
        run_end(run_boss_won());
    }
    game_end();
}
