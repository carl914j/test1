/// The shop on the route: a screen of its own (map_enter in scr_run). The shop room places one.
/// Uses: items, message.
run_screen_setup();   // a run, and the game controller for the timer and the R / Esc keys (scr_run)
depth = -100;         // its Draw GUI comes after o_game's HUD, so the shop covers the HUD

items = [
    { name: "3 lockpicks",              price: 150, buy: function() { global.run.picks += 3; } },
    { name: "Better fence (+10% cash)", price: 400, buy: function() { global.run.cut += 0.1; } },
    { name: "Mystery bag",              price: 200, buy: function() { global.run.cash += choose(0, 50, 150, 600); } },
];

message = "";   // what the last key press did ("Bought: ..." or "Not enough cash")
