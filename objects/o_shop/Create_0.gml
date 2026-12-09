/// The shop on the route: a screen of its own (map_enter in scr_run). The shop room places one.
/// Five items, keys 1-5. Background: the night map's ground colour (ART_DIRECTION.md 4B.7).
/// Uses: items, message, fence_bought, fence_refresh.
run_screen_setup();   // a run, and the game controller for the timer and the R / Esc keys (scr_run)
depth = -100;         // its Draw GUI comes after o_game's HUD, so the shop covers the HUD

#macro FENCE_PRICE 400     // price of the full +10% fence upgrade
#macro COINS_PRICE 90      // 3 coins to throw
#macro TOWN_MAP_PRICE 120  // the Town map: all twists on the route map shown

// "sold_out" says why an item can't be bought any more ("" = it can): the shop shows that
// word instead of the price and takes no cash.
// The fence can be bought once per visit, and never pays more than the loot is worth (100%).
// Its name and price are set by fence_refresh (below): near 100% it gives less and costs less.
items = [
    { name: "3 lockpicks",              price: 150,
      buy: function() { global.run.picks += 3; },
      sold_out: function() { return ""; } },
    { name: "Better fence (+10% cash)", price: FENCE_PRICE,
      buy: function() { global.run.cut = min(1, global.run.cut + 0.1); o_shop.fence_bought = true; },
      sold_out: function() {
          if (global.run.cut >= 0.999) return "MAX";   // 0.999: a cut a hair under 1 is full too
          if (o_shop.fence_bought) return "SOLD OUT";
          return "";
      } },
    { name: "Mystery bag",              price: 200,
      buy: function() { global.run.cash += choose(0, 50, 150, 600); },
      sold_out: function() { return ""; } },
    // Coins to throw (global.run.coins: the gameplay track reads them when a house starts)
    { name: "3 coins (throw one to distract)", price: COINS_PRICE,
      buy: function() { global.run.coins += 3; },
      sold_out: function() { return ""; } },
    // The town map: every house's twist is shown on the route map for the rest of the run
    { name: "Town map (shows every house's twist)", price: TOWN_MAP_PRICE,
      buy: function() { global.run.scouted = true; },
      sold_out: function() {
          if (global.run.scouted) return "OWNED";
          return "";
      } },
];

message = "";          // what the last key press did ("Bought: ..." or "Not enough cash")
fence_bought = false;  // true once the fence was bought on this visit (one per visit)

/// Sets the fence row's name and price from the run's cut: normally +10% for FENCE_PRICE,
/// but when less than 10% is left before 100%, only the real gain, at a price scaled down to
/// match (e.g. at 95%: "+5% cash, to 100%" for half the price). Run by Create and by Step.
fence_refresh = function() {
    var _fence = items[1];
    var _gain = min(0.1, 1 - global.run.cut);   // what buying would really add
    if (_gain >= 0.1 || _gain <= 0.001) {
        _fence.name = "Better fence (+10% cash)";   // full step (or MAX: the row shows MAX)
        _fence.price = FENCE_PRICE;
    } else {
        _fence.name = "Better fence (+" + string(round(_gain * 100)) + "% cash, to 100%)";
        _fence.price = round(FENCE_PRICE * _gain / 0.1);
    }
};
fence_refresh();
