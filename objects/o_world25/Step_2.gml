/// Depth sorting and the camera, after everything has moved this step.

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
// Screen shake (a door kicked in): a jolt of whole art pixels that dies down quickly.
var _shake_x = 0;
var _shake_y = 0;
if (shake > 0) {
    _shake_x = round(random_range(-shake, shake) / S25) * S25;
    _shake_y = round(random_range(-shake, shake) / S25) * S25;
    shake = max(0, shake - 0.5);
}
camera_set_view_pos(_cam, round(cam_x / S25) * S25 + _shake_x, round(cam_y / S25) * S25 + _shake_y);
