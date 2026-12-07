/// Something the player can steal.
/// item_name and item_value are Variable Definitions: double-click an instance
/// in the room editor to give each one its own name and price.
depth = -10; // drawn on top of furniture

// Default colour for instances that were not given one in the room editor.
if (image_blend == c_white) image_blend = make_color_rgb(240, 200, 60);
