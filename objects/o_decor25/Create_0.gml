/// Decoration in the 2.5D look that the player can walk over (see scr_style25).
/// Placed like o_prop25: the art stands on the bottom edge of the block.
/// kind - rug, rug long, rug oval (these lie on the floor), table lamp,
///        small things for tables and shelves: book_open, books, mug, plant_small, flowers,
///        vase, bottle, jar, plate, teapot, fishbowl, phone, candle (lit), box,
///        wall-hung things (place them on the FOOT of their wall, at the foot's bottom edge):
///        picture, picture_small, wall_clock, wall_sconce (lit), wall_shelf, string_lights,
///        string_lights_wall (a run hung high on an outside fence or wall),
///        or any o_prop25 kind
/// flip - mirror it left to right
/// Put a table lamp on a table by placing it on the table's top: it is drawn in front of it.

// Set by style25_prop_create (declared here so other objects can read them): what it looks
// like (a style25_catalog entry) and the rectangle its art covers, in room pixels.
look = undefined;
art_x1 = 0;
art_y1 = 0;
art_x2 = 0;
art_y2 = 0;
my_light = noone;     // the o_light25 a lamp or fire makes (style25_prop_create)
my_light_full = 1;    // that light's full intensity (its glowing parts fade with it, scr_night25)
style25_prop_create();
