/// Keys 1-3 buy an item with the run's cash (not when it is sold out, see Create).
/// F or ENTER goes back to the route map. Uses: items, message, fence_refresh.
fence_refresh();   // the fence's name and price follow the run's cut (see Create)
for (var _i = 0; _i < array_length(items); _i++) {
    if (keyboard_check_pressed(ord(string(_i + 1)))) {
        var _item = items[_i];
        var _why = _item.sold_out();
        if (_why != "") {
            message = _item.name + ": " + string_lower(_why);
        } else if (global.run.cash >= _item.price) {
            global.run.cash -= _item.price;
            _item.buy();
            message = "Bought: " + _item.name;
            fence_refresh();   // the fence row may have changed (the screen is drawn after Step)
        } else {
            message = "Not enough cash";
        }
    }
}

if (keyboard_check_pressed(ord("F")) || keyboard_check_pressed(vk_enter)) room_goto(map);
