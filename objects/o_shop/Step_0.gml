/// Keys 1-3 buy an item with the run's cash. F or ENTER goes back to the route map.
/// Uses: items, message.
for (var _i = 0; _i < array_length(items); _i++) {
    if (keyboard_check_pressed(ord(string(_i + 1)))) {
        var _item = items[_i];
        if (global.run.cash >= _item.price) {
            global.run.cash -= _item.price;
            _item.buy();
            message = "Bought: " + _item.name;
        } else {
            message = "Not enough cash";
        }
    }
}

if (keyboard_check_pressed(ord("F")) || keyboard_check_pressed(vk_enter)) room_goto(map);
