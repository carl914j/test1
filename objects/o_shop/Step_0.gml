// for (var _i = 0; _i < array_length(items); _i++) {
//    if (keyboard_check_pressed(ord(string(_i + 1)))) {
//        var _item = items[_i];
//        if (global.run.cash >= _item.price) {
//            global.run.cash -= _item.price;
//            _item.buy();
//            message = "Bought: " + _item.name;
//        } else {
//            message = "Not enough cash";
//        }
//    }
//}

// Check if player is nearby
var _player = instance_nearest(x, y, o_player);

if (_player != noone && point_distance(x, y, _player.x, _player.y) < 64) {

    if (!shop_open && keyboard_check_pressed(ord("E"))) {
        shop_open = true;
    }
}

// Shop controls
if (shop_open) {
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

    if (keyboard_check_pressed(ord("F"))) {
        shop_open = false;
    }
}