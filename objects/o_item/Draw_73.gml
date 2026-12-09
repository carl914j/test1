/// Draw End: in 2.5D rooms, the loot's soft glint, drawn after the night lighting so the loot
/// can be found in the dark (see loot25_draw_glint in scr_loot25). Flat rooms: nothing.
if (style25_active()) loot25_draw_glint();
