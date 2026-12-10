/// Game controller: HUD, timer, restart and quit keys.
/// o_player creates this automatically, so it never has to be placed in a room.

// Only ever keep one controller per room.
if (instance_number(o_game) > 1) {
    instance_destroy();
    exit;
}

// First room of the game: start a fresh run. Later rooms keep the loot.
if (!variable_global_exists("inventory")) game_reset();
if (!variable_global_exists("run")) run_start();   // lets you test a house room on its own
global.escaped = false;   // a room never starts on the end screen
global.alarm_on = false;     // a house alarm never follows the burglar onto the route screens
global.alarm_timer = 0;
global.results = undefined;   // ...nor on the results panel of the last house (scr_score)
global.house = undefined;     // the house rating starts on the first Step (see Step)
house_pending = house_is_room(room);   // true: start rating this house on the first Step

// Smooth scaling and fonts (see scr_art).
art_init();

// The HUD is laid out for a 1920x1080 screen and scales with the window.
display_set_gui_size(1920, 1080);

// Helpers that draw the grass under the level and the shadows on the floor.
if (!instance_exists(o_ground)) instance_create_depth(0, 0, 75, o_ground);
if (!instance_exists(o_shadows)) instance_create_depth(0, 0, 40, o_shadows);

// HUD animation
shown_loot = global.loot_value;   // the number on screen counts up towards the real total
last_loot = global.loot_value;
pop = 0;                          // 1 right after stealing something, fades to 0
fade = 1;                         // black fade-in when a room starts
banner_t = 150;                   // frames left to show the room name
