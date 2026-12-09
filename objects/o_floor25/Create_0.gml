/// A stretchable floor for the 2.5D look (see scr_style25).
/// style - "wood", "wood light", "carpet", "tiles" or "snow"
/// Snow is drawn under every other floor, so an indoor floor can be placed on top of it.
depth = (string_pos("snow", string_lower(style)) > 0) ? 65 : 60;
