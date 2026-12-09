/// A laser beam across the floor (2.5D rooms only, see scr_security).
/// Place a THIN rectangle on the floor where the beam should be: wider than tall makes a
/// horizontal beam (posts at the left and right ends), taller than wide a vertical one
/// (posts at the top and bottom ends). Touching a beam that is on sets off the ALARM.
/// It does not block walking or anyone's view.
/// Variables (double-click the instance in the room editor):
///   blink    - false: always on. true: on for on_time seconds, off for off_time seconds.
///   on_time  - seconds on (blinking lasers)
///   off_time - seconds off (blinking lasers)
///   offset   - seconds to shift its rhythm, so several lasers can blink one after another
/// Uses: beam_x1, beam_y1, beam_x2, beam_y2, clock, beam_on, disabled, top_post.

// The two ends of the beam, along the middle of the rectangle.
if (abs(sprite_width) >= abs(sprite_height)) {
    beam_x1 = bbox_left;
    beam_x2 = box_x2();
    beam_y1 = box_cy();
    beam_y2 = beam_y1;
} else {
    beam_x1 = box_cx();
    beam_x2 = beam_x1;
    beam_y1 = bbox_top;
    beam_y2 = box_y2();
}

clock = 0;          // frames since the room started: drives the blinking
disabled = false;   // true once the power is cut (o_fusebox25)
beam_on = laser_is_on();

depth = -box_y2();  // sorted with the furniture and people by its bottom end

// A vertical laser's top post stands higher up the screen than its bottom one, so it gets its
// own instance, sorted by where it stands (o_laser_post25). A horizontal laser draws both posts itself.
top_post = noone;
if (beam_y1 != beam_y2) {
    top_post = instance_create_depth(beam_x1, beam_y1, -beam_y1, o_laser_post25);
}
