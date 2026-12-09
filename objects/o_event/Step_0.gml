/// Keys 1-2 pick an option: its cost is paid and it happens (outcome). Then ENTER, E or Space
/// goes back to the route map. Only one option per visit: the loop stops at the first one picked.
/// An option that costs more than the cash you have is refused. Uses: ev, message, outcome.
if (outcome != "") {
    if (keyboard_check_pressed(vk_enter) || keyboard_check_pressed(ord("E")) || keyboard_check_pressed(vk_space)) {
        room_goto(map);
    }
    exit;
}
for (var _i = 0; _i < array_length(ev.options); _i++) {
    if (keyboard_check_pressed(ord(string(_i + 1)))) {
        var _option = ev.options[_i];
        if (global.run.cash < _option.cost) {
            message = "Not enough cash";
            break;
        }
        global.run.cash -= _option.cost;
        outcome = _option.act();
        global.run.cash = max(0, global.run.cash);   // the bluff can't take more than you have
        break;
    }
}
