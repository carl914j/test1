/// Depth sorting: whatever stands lower on the screen is drawn in front (like the player).
/// A sleeper on a bed is drawn just in front of the bed instead, so they lie on top of it
/// (see stealth_npc_find_bed). Uses: kind, on_bed, bed_looked.
if (!bed_looked) {
    bed_looked = true;
    if (kind == "sleeper") on_bed = stealth_npc_find_bed();
}
if (on_bed != noone && instance_exists(on_bed)) {
    depth = on_bed.depth - 1;
} else {
    depth = -box_y2();
}
