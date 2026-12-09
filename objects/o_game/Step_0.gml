/// Run timer, HUD animation and global keys.
if (!global.escaped && !global.busted && room != hideout) global.time_frames += 1;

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

// R: start the whole heist again from the first level
if (keyboard_check_pressed(ord("R"))) {
    // The player must not act again this frame (stand on the exit, steal something)
    // after the run has been reset. The new room creates a fresh one.
    with (o_player) instance_destroy();
	run_end(false);   // giving up mid-run still banks a quarter of the cash (does nothing if the run is over)
    game_reset();
    if (room == room_first) {
        room_restart();
    } else {
        room_goto(room_first);
    }
}

if (keyboard_check_pressed(vk_escape)) game_end();
