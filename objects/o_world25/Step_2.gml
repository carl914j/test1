/// Depth sorting and the camera, after everything has moved this step, with the screen shake
/// of the impact juice (juice_step in scr_juice). While the burglar aims a coin the camera
/// leans half way towards where it would land (LEAN_MAX, scr_stealth).

// Whatever stands lower on the screen is drawn in front.
with (o_player) depth = -box_y2();
with (o_popup) depth = -14200;   // "+$650" text: in front of the lighting

// The camera follows the burglar, stays inside the room and moves in whole art pixels.
var _cam = view_camera[0];
camera_set_view_size(_cam, S25_VIEW_W, S25_VIEW_H);
var _tx = cam_x;
var _ty = cam_y;
with (o_player) {
    _tx = box_cx() - S25_VIEW_W / 2;
    _ty = box_cy() - 24 - S25_VIEW_H / 2;
    // Aiming a coin (coin_aim_update in scr_stealth): the camera leans half way towards the
    // landing cross, at most LEAN_MAX room px, so you can see where it will land.
    if (variable_instance_exists(id, "coin_aim") && coin_aim) {
        var _lean_x = (coin_aim_x - box_cx()) * 0.5;
        var _lean_y = (coin_aim_y - box_cy()) * 0.5;
        var _lean = point_distance(0, 0, _lean_x, _lean_y);
        if (_lean > LEAN_MAX) {
            _lean_x *= LEAN_MAX / _lean;
            _lean_y *= LEAN_MAX / _lean;
        }
        _tx += _lean_x;
        _ty += _lean_y;
    }
}
if (!cam_ready) {
    cam_ready = true;
    cam_x = _tx;
    cam_y = _ty;
}
cam_x += (_tx - cam_x) * 0.12;
cam_y += (_ty - cam_y) * 0.12;
cam_x = clamp(cam_x, 0, max(0, room_width - S25_VIEW_W));
cam_y = clamp(cam_y, 0, max(0, room_height - S25_VIEW_H));
// Shake, hitstop and flash (scr_juice): this frame's shake is a jolt of whole art pixels
// (global.juice.ox, oy), added after the camera was kept inside the room.
juice_step();
camera_set_view_pos(_cam, round(cam_x / S25) * S25 + global.juice.ox, round(cam_y / S25) * S25 + global.juice.oy);
