/// The stash in the hideout (2.5D rooms only, see scr_hideout): a steel safe where the money
/// you keep between runs lives. Its rectangle is where it stands; it is solid (a child of
/// o_wall). Standing next to it shows the stash, reputation and best time (stash_draw_prompt).
/// It has no lock and no loot: it is not an o_safe.
depth = -box_y2();   // sorted with the furniture
