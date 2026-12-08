/// A stretchable piece of floor.
/// Set per instance in the room editor (double-click the instance):
///   style - "wood", "wood dark", "tile", "carpet", "clay", "path", "grass",
///           or "plain" for a flat fill in the instance's colour
///   label - room name printed in the bottom-left corner (leave empty for none)
depth = 50;   // always under everything else, whatever layer it was placed on
if (image_blend == c_white) image_blend = make_color_rgb(200, 200, 200);
