for (var _i = 0; _i < array_length(upgrades); _i++) {
    if (keyboard_check_pressed(ord(string(_i + 1)))) {
        var _up = upgrades[_i];
        var _level = variable_struct_get(global.save, _up.key);
        var _cost = _up.price * (_level + 1);
        if (global.save.stash >= _cost) {
            global.save.stash -= _cost;
            variable_struct_set(global.save, _up.key, _level + 1);
            save_write();
        }
    }
}
if (keyboard_check_pressed(vk_enter)) {
    run_start();
    room_goto(r_map);
}