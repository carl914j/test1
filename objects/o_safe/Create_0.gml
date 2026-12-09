/// A locked box with loot inside: E starts the lockpick game (o_lockpick), and when it
/// opens, an o_item with item_name and item_value appears. pins: how many pins the lock has.
/// In 2.5D rooms it is drawn as a steel safe standing on its rectangle, and o_world25 sorts it
/// with the furniture (depth = -bottom edge) on the first step.
depth = 5;   // same as furniture
