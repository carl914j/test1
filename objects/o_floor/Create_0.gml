/// A stretchable piece of floor. Place it on the "Floor" layer so it draws under everything.
/// Set per instance in the room editor:
///   Colour - the floor colour
///   style  - "plain", "wood" or "tile"
///   label  - room name printed in the bottom-left corner (leave empty for none)
if (image_blend == c_white) image_blend = make_color_rgb(200, 200, 200);
