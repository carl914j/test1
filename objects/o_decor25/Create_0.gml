/// Decoration in the 2.5D look that the player can walk over (see scr_style25).
/// Placed like o_prop25: the art stands on the bottom edge of the block.
/// kind - rug, rug long, rug oval (these lie on the floor), table lamp,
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
style25_prop_create();
