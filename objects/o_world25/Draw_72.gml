/// Before the room is drawn: make the runtime sprites once, and draw pixel art crisp.
/// Then paint the night outside everything (VOID): the floors are drawn over it.
style25_assets();
gpu_set_texfilter(false);
var _cam = view_camera[0];
var _vx = camera_get_view_x(_cam);
var _vy = camera_get_view_y(_cam);
draw_box(_vx, _vy, _vx + S25_VIEW_W, _vy + S25_VIEW_H, S25_VOID, 1);
