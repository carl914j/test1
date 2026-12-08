display_set_gui_size(1920, 1080);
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