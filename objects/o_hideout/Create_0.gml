/// The hideout's planning panel (see scr_hideout). The hideout room places one.
/// The panel opens at the planning board (o_board25): buy upgrades, then start a run.
/// Uses: upgrades, menu_open, bought_t, bought_i.
display_set_gui_size(1920, 1080);
if (!variable_global_exists("save")) save_load();
depth = -100;   // its Draw GUI comes after o_game's HUD, so the panel covers the HUD

// "key" is the field in global.save that the upgrade raises. Each level costs more
// (price x the new level), and each level after the first also needs reputation
// (HIDEOUT_REP_PER_LEVEL per level already bought, see scr_hideout): ranks earn it.
// "most" is the highest level: the sweet spot must stay smaller than the bar (see LOCK_ZONE_MAX),
// and the fence never pays more than the loot is worth (80% + 4 x 5% = 100%).
upgrades = [
    { name: "Extra lockpick at the start", key: "up_picks", price: 200, most: 5 },
    { name: "Wider lockpick sweet spot",   key: "up_zone",  price: 300, most: 5 },
    { name: "Better fence cut",            key: "up_cut",   price: 500, most: 4 },
];
menu_open = false;   // true while the planning panel is up (the burglar stands still)
bought_t = 0;        // frames left of the green flash on a price just paid
bought_i = -1;       // which upgrade was just bought
