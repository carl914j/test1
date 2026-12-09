/// A random event on the route: a choice with 1 or 2, then what happened. The event room places one.
/// Uses: ev (the event: its text and options), message, outcome.
/// Each option has a "cost": the cash it takes. An option you can't pay for can't be picked
/// (like the shop's "Not enough cash"). The bluff costs nothing up front: it may take a third.
/// Each option's act() does what happens and returns one line saying what it was (outcome).
run_screen_setup();   // a run, and the game controller for the timer and the R / Esc keys (scr_run)
depth = -100;         // its Draw GUI comes after o_game's HUD, so the event covers the HUD
var _events = [
    { text: "A stranger offers a tip about the next house.", options: [
        { label: "Pay $100 for it (it may be a scam)", cost: 100,
          act: function() {
              if (irandom(1) == 0) {
                  global.run.picks += 2;
                  return "The tip comes with 2 lockpicks. Not a scam!";
              }
              return "He takes the money and vanishes. A scam.";
          } },
        { label: "Walk on", cost: 0, act: function() { return "You walk on into the snow."; } },
    ] },
    { text: "A police checkpoint blocks the road.", options: [
        { label: "Bribe them ($150)", cost: 150, act: function() { return "They wave you through."; } },
        { label: "Bluff (50%: lose a third of your cash)", cost: 0,
          act: function() {
              if (irandom(1) == 0) {
                  var _fine = round(global.run.cash / 3);
                  global.run.cash -= _fine;
                  return "They don't buy it: a fine of " + money_string(_fine) + ".";
              }
              return "They believe every word. Off you go.";
          } },
    ] },
    { text: "A parcel sits on a doorstep.", options: [
        { label: "Open it", cost: 0,
          act: function() {
              var _cash = choose(0, 50, 300);
              global.run.cash += _cash;
              if (_cash == 0) return "Socks. Just socks.";
              return "Cash inside: +" + money_string(_cash) + "!";
          } },
        { label: "Leave it", cost: 0, act: function() { return "Not your parcel. Tonight, anyway."; } },
    ] },
    { text: "A tipsy locksmith stumbles out of a bar.", options: [
        { label: "Buy his spare picks ($120 for 2)", cost: 120,
          act: function() {
              global.run.picks += 2;
              return "Two good lockpicks: +2 lockpicks.";
          } },
        { label: "Lift his wallet (50%: $200, or lose a lockpick)", cost: 0,
          act: function() {
              if (irandom(1) == 0) {
                  global.run.cash += 200;
                  return "Smooth: +$200.";
              }
              global.run.picks = max(0, global.run.picks - 1);
              return "He grabs your sleeve. You drop a lockpick running off.";
          } },
    ] },
];
// The bus driver tells you about every house: only while you don't know them all yet
if (!global.run.scouted) {
    array_push(_events, { text: "A night bus driver knows every house in town.", options: [
        { label: "Pay $80 to hear about them (all twists shown)", cost: 80,
          act: function() {
              global.run.scouted = true;
              return "Every house's twist is now on your map.";
          } },
        { label: "Ask for spare change (+2 coins)", cost: 0,
          act: function() {
              global.run.coins += 2;
              return "He laughs and hands you 2 coins: +2 coins.";
          } },
    ] });
}
ev = _events[irandom(array_length(_events) - 1)];
message = "";   // "Not enough cash" after picking an option you can't pay for
outcome = "";   // what happened, once an option is picked ("" = not picked yet)
