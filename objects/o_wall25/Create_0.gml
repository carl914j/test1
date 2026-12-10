/// A wall in the 2.5D look (see scr_style25). The player cannot walk through it.
/// Its rectangle in the room editor is the wall's FOOT, where it stands on the floor.
/// The wall is drawn 96 pixels taller than that, upwards: the top of the wall, and below
/// it the front face (only where no other wall continues straight down).
/// style   - the front face: "olive", "panel", "stripes", "brick" (inside) or "siding" (outside)
/// windows - how many windows to put in the front face (lit from inside at night on "siding")
depth = -box_y2();   // sorted with the furniture and the player
wall_ready = false;  // which edges join other walls is worked out on the first draw
wall_open = [];
wall_face = [];
fade = 1;            // turns see-through while the player is behind it
outdoor = style25_is_siding(style);   // the outside of the house: cold night light, lit windows (scr_night25)
