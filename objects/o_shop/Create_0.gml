display_set_gui_size(1920, 1080);
items = [
    { name: "3 lockpicks",              price: 150, buy: function() { global.run.picks += 3; } },
    { name: "Better fence (+10% cash)", price: 400, buy: function() { global.run.cut += 0.1; } },
    { name: "Mystery bag",              price: 200, buy: function() { global.run.cash += choose(0, 50, 150, 600); } },
];
message = "";