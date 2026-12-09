/// The node under the mouse (only ones you can go to), and a left click goes there (map_enter).
/// Uses: hover.
var _mx = device_mouse_x_to_gui(0);
var _my = device_mouse_y_to_gui(0);
hover = -1;
for (var _i = 0; _i < array_length(global.map); _i++) {
    var _node = global.map[_i];
    if (map_can_go(_i) && point_distance(_mx, _my, _node.x, _node.y) < 45) hover = _i;
}
if (hover >= 0 && mouse_check_button_pressed(mb_left)) map_enter(hover);