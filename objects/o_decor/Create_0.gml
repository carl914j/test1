/// Decoration the player can walk over (or under). Not solid - use o_furniture for
/// things that should block the way.
/// Set per instance in the room editor (double-click the instance):
///   label - picks the art: RUG, GREEN RUG, RUNNER, MAT, WINDOW, BUSH, AUTUMN BUSH,
///           ROCK, PLATE, PLATES, BOARD, TOASTER, CUPS, PLANT, LAMP, CRATE ...
///   face  - only matters for art with a front; "auto" or up / down / left / right.
look_create();

depth = -1;                                                         // on top of walls and furniture
if (look == "rug" || look == "rug_long" || look == "mat") depth = 45;   // lying on the floor
if (look == "bush") depth = -25;                                    // the player walks under the leaves

// Tall things throw a shadow on the ground (see o_shadows).
casts_shadow = (look == "bush" || look == "plant" || look == "crate" || look == "lamp" || look == "rock");
