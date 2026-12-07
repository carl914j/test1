/// Touching this takes the player to the next room in the Room Order,
/// or ends the run if this is the last room (see o_player Step).

// Default colour for instances that were not given one in the room editor.
if (image_blend == c_white) image_blend = make_color_rgb(60, 220, 110);
