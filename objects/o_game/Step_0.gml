/// Run timer and global keys.
if (!global.escaped) global.time_frames += 1;

// R: start the whole heist again from the first level
if (keyboard_check_pressed(ord("R"))) {
    game_reset();
    if (room == room_first) {
        room_restart();
    } else {
        room_goto(room_first);
    }
}

if (keyboard_check_pressed(vk_escape)) game_end();
