/// Game controller: HUD, timer, restart and quit keys.
/// o_player creates this automatically, so it never has to be placed in a room.

// Only ever keep one controller per room.
if (instance_number(o_game) > 1) {
    instance_destroy();
    exit;
}

// First room of the game: start a fresh run. Later rooms keep the loot.
if (!variable_global_exists("inventory")) game_reset();
