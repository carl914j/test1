/// The hideout's planning panel (see scr_hideout). The hideout room places one.
/// The panel opens at the planning board (o_board25): buy upgrades, then start a run.
/// Uses: upgrades, menu_open, bought_t, bought_i.
display_set_gui_size(1920, 1080);
if (!variable_global_exists("save")) save_load();
depth = -100;   // its Draw GUI comes after o_game's HUD, so the panel covers the HUD

// "key" is the field in global.save that the upgrade raises. Each level costs more.
upgrades = [
    { name: "Extra lockpick at the start", key: "up_picks", price: 100 },
    { name: "Wider lockpick sweet spot",   key: "up_zone",  price: 150 },
    { name: "Better fence cut",            key: "up_cut",   price: 200 },
];
menu_open = false;   // true while the planning panel is up (the burglar stands still)
bought_t = 0;        // frames left of the green flash on a price just paid
bought_i = -1;       // which upgrade was just bought
