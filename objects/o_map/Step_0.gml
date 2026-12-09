/// The stop under the mouse (hover: only ones you can go to; inspect: any), a left click goes
/// there (map_enter), and the snow falls. Uses: hover, inspect, flakes.
var _mx = device_mouse_x_to_gui(0);
var _my = device_mouse_y_to_gui(0);
/// @type {Array<Struct>}
var _nodes = global.map;   // (the @type line: the GML checker mistakes global.map for the room "map")
hover = -1;
inspect = -1;
for (var _i = 0; _i < array_length(_nodes); _i++) {
    if (map_hit(_i, _mx, _my)) {   // on the drawn building (roof included), not a circle round its foot
        inspect = _i;
        if (map_can_go(_i)) hover = _i;
    }
}
map_snow_step(flakes);
if (hover >= 0 && mouse_check_button_pressed(mb_left)) map_enter(hover);
