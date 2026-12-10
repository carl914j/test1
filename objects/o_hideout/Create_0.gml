/// The hideout's planning panel (see scr_hideout). The hideout room places one.
/// The panel opens at the planning board (o_board25): buy upgrades, then start a run.
/// Uses: upgrades, menu_open, bought_t, bought_i.
display_set_gui_size(1920, 1080);
if (!variable_global_exists("save")) save_load();
depth = -100;   // its Draw GUI comes after o_game's HUD, so the panel covers the HUD

// The upgrades on sale (hideout_upgrades in scr_hideout: the BUSTED screen reads the same list).
upgrades = hideout_upgrades();
menu_open = false;   // true while the planning panel is up (the burglar stands still)
bought_t = 0;        // frames left of the green flash on a price just paid
bought_i = -1;       // which upgrade was just bought
