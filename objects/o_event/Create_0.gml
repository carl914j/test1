/// A random event on the route: a choice with 1 or 2. The event room places one.
/// Uses: ev (the event: its text and options).
run_screen_setup();   // a run, and the game controller for the timer and the R / Esc keys (scr_run)
depth = -100;         // its Draw GUI comes after o_game's HUD, so the event covers the HUD
var _events = [
    { text: "A stranger offers a tip about the next house.", options: [
        { label: "Pay $100 for it (it may be a scam)", act: function() { global.run.cash -= 100; if (irandom(1) == 0) global.run.picks += 2; } },
        { label: "Walk on",                            act: function() { } },
    ] },
    { text: "A police checkpoint blocks the road.", options: [
        { label: "Bribe them ($150)",                  act: function() { global.run.cash -= 150; } },
        { label: "Bluff (50%: lose a third of your cash)", act: function() { if (irandom(1) == 0) global.run.cash -= round(global.run.cash / 3); } },
    ] },
    { text: "A parcel sits on a doorstep.", options: [
        { label: "Open it",  act: function() { global.run.cash += choose(0, 50, 300); } },
        { label: "Leave it", act: function() { } },
    ] },
];
ev = _events[irandom(array_length(_events) - 1)];