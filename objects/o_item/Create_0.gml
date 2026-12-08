/// Something the player can steal.
/// item_name and item_value are Variable Definitions: double-click an instance
/// in the room editor to give each one its own name and price.
/// The icon is picked from the name (Laptop, Cash, Watch ... see loot_icon in scr_art).
depth = -10;                     // drawn on top of furniture and walls
icon = loot_icon(item_name);     // which frame of spr_loot to show
bob = random(360);               // so items do not all bob in step
