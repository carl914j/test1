/// A door in the 2.5D look (see scr_doors). Place it in a doorway: the gap left between two
/// walls, exactly filling it (its rectangle is the door's FOOT, like a wall's).
/// It is a child of o_wall, so while it is shut it blocks the burglar and people's view.
/// Variables (double-click the instance in the room editor):
///   locked   - shut with a lock: pick it (E) or kick it in (F). Unlocked doors open with E.
///   pins     - how many pins the lock has (lockpick game)
///   vertical - true for a door in a vertical wall (seen side-on), false for a horizontal wall
///   style    - the wall around it, for horizontal walls: "olive", "panel", "stripes", "brick", "siding"
/// Uses: door_x1, door_y1, door_x2, door_y2 (its rectangle), is_open, fade, bolt.

// The doorway's rectangle. Kept here because an open door has no collision box (and so
// no bbox) any more: see door_open in scr_doors.
door_x1 = bbox_left;
door_y1 = bbox_top;
door_x2 = box_x2();
door_y2 = box_y2();

is_open = false;     // doors start shut; once open they stay open
bolt = 0;            // "Deadbolts" twist (house_mod_deadbolts in scr_map): kicks that only knock a bolt off
fade = 1;            // turns see-through while the player is behind it
depth = -door_y2;    // sorted with the walls, furniture and people
