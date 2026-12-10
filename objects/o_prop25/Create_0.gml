/// Solid furniture in the 2.5D look (see scr_style25). The player cannot walk through it.
/// Place a block where the furniture should STAND: the art is centred on the block and
/// its bottom edge is the floor line. The block's size does not matter.
/// kind - sofa, sofa pillows, sofa side, armchair, armchair side, coffee table, bookshelf,
///        bookshelf dark, bookshelf low, clock, fireplace, floor lamp, plant, coat rack,
///        mirror, wardrobe, dresser, drawers, cabinet, nightstand, tv desk, ironing board,
///        fridge, stove, counter, table, desk, chair, bath, toilet, sink,
///        crate, toolbox, tyre, mailbox, barrel_fire (lit), street_lamp (lit), pine, xmas_tree
///        (lit), fence, fence_side, bed single, bed double (headboard on the left; flip puts it
///        on the right). A sleeper
///        (o_npc25) whose feet are on a bed is drawn lying on top of it.
/// flip - mirror it left to right
/// Lamps, the fireplace and the TV light up by themselves.
/// The burglar can hide in a wardrobe or a cabinet (E Hide, see scr_stealth).
/// no_hide - a wardrobe / cabinet that is NOT a hiding spot (keeps houses at 1-3 of them)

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
