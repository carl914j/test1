/// Keys 1-2 pick an option: it happens, then back to the route map. Uses: ev.
for (var _i = 0; _i < array_length(ev.options); _i++) {
    if (keyboard_check_pressed(ord(string(_i + 1)))) {
        ev.options[_i].act();
        global.run.cash = max(0, global.run.cash);
        room_goto(map);
    }
}