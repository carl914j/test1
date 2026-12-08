display_set_gui_size(1920, 1080);
if (!variable_global_exists("save")) save_load();
// "key" is the field in global.save that the upgrade raises. Each level costs more.
upgrades = [
    { name: "Extra lockpick at the start", key: "up_picks", price: 100 },
    { name: "Wider lockpick sweet spot",   key: "up_zone",  price: 150 },
    { name: "Better fence cut",            key: "up_cut",   price: 200 },
];