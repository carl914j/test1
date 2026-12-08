/// Solid furniture. It is a child of o_wall, so the player collides with it.
/// Set per instance in the room editor (double-click the instance):
///   label - picks the art: SOFA, ARMCHAIR, CHAIR, TABLE, ROUND TABLE, TV STAND, SHELF,
///           COUNTER, STOVE, SINK, FRIDGE, BED, PLANT, LAMP, CRATE ...
///           Add a colour for a variant: ORANGE SOFA, GREY ARMCHAIR, BLUE ARMCHAIR.
///           Anything else becomes a wooden block with the label written on it.
///   face  - "auto" turns its back to the nearest wall, or type up / down / left / right.
/// The colour set in the room editor is only for telling things apart while editing.
depth = 5;   // under walls, loot and the player; above floors and shadows
look_create();
