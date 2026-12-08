/// Solid block the player cannot walk through.
/// Stretch it to any size in the room editor. Walls that touch join up automatically
/// when the game runs (see wall_setup in scr_art).
depth = 0;            // above floors and furniture, below loot and the player
wall_ready = false;   // the wooden trim is worked out on the first draw
wall_runs = [];
