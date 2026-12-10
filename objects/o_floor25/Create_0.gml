/// A stretchable floor for the 2.5D look (see scr_style25).
/// style - "wood", "wood light", "carpet", "tiles" (inside) or "snow", "dirt" (outside)
/// Snow is drawn under every other floor, so an indoor floor can be placed on top of it;
/// dirt (paths, drives) lies on the snow too, under the indoor floors.
/// Sets: outdoor (snow or dirt: outside the house; it gets the cold night light, see scr_night25).
var _s = string_lower(style);
outdoor = (string_pos("snow", _s) > 0 || string_pos("dirt", _s) > 0);
depth = 60;                                          // indoor floors
if (outdoor) depth = 64;                             // dirt: on the snow
if (string_pos("snow", _s) > 0) depth = 65;          // snow: under everything
