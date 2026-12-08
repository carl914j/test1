# Turning the heist game into a roguelite: a step-by-step guide

This guide adds, one step at a time:

1. **Meta progression**: a save file that keeps your stash, reputation and upgrades between runs.
2. **A run**: cash, lockpicks and a fence cut that last for one run.
3. **A route map**: choose your path through houses, shops, events and a boss house.
4. **A shop.**
5. **Lockpicking**: locked boxes with a timing minigame.
6. **Gambling**: a high/low card game, plus risky choices in events.
7. **Events**: short "special scenario" choices.
8. **The hideout**: spend your stash on permanent upgrades, then start a run.

Every step builds on what is already in the project (`o_player`, `o_game`, `o_item`, `o_exit`, `scr_game`, and the drawing helpers in `scr_art`). Your rooms `tutorial` and `level1` become the houses on the map.

**Do the steps in order.** The project only compiles once every room and object named in the code exists, so step 1 creates all of them first.

---

## How things work in GameMaker (quick reference)

| To do this | Do this |
|---|---|
| Make a script | Asset Browser, right-click **Scripts** > Create > Script. Name it, delete the example function, paste the code. |
| Make an object | Right-click **Objects** > Create > Object. Name it. |
| Add an event to an object | Open the object > **Add Event** > pick the event (Create, Step, Draw > Draw GUI). |
| Add a variable you can set per instance | Open the object > **Variable Definitions** > Add. |
| Make a room | Right-click **tutorial** > **Duplicate**, rename it, then open it and delete every instance on every layer. Duplicating keeps the window and view settings, so the window does not change size between rooms. |
| Put an object in a room | Open the room, select the **Instances** layer, drag the object in. |
| Change which room starts the game | Asset Browser > Quick Access > **Room Order**. The top room runs first. Drag to reorder. |
| Find a line of code | Ctrl+F in the open file, or Ctrl+Shift+F to search the whole project. |

Useful helpers already in the project (from `scr_art`):

- `ui_text(x, y, text, size_px, colour, alpha)`: draws text at an exact size. Alignment comes from `draw_set_halign` / `draw_set_valign`.
- `draw_panel(x1, y1, x2, y2, radius, colour, alpha)`: a rounded panel.
- `draw_box(x1, y1, x2, y2, colour, alpha)`: a plain rectangle.
- `money_string(1270)` gives `"$1,270"`.
- Colours: `HUD_DARK`, `HUD_GOLD`, `HUD_GREEN`.

All the new screens (map, shop, hideout ...) draw in the **Draw GUI** event, which always uses a 1920x1080 canvas no matter how the room is set up.

---

## Step 1: Create the empty rooms and objects

Create these now, even though most stay empty until later steps.

**Rooms** (duplicate `tutorial` and clear it each time, see the table above). In each one, place the object listed next to it on the Instances layer:

| Room | Object to place in it |
|---|---|
| `r_hideout` | `o_hideout` |
| `r_map` | `o_map` |
| `r_shop` | `o_shop` |
| `r_den` | `o_dice` |
| `r_event` | `o_event` |

**Objects**: `o_hideout`, `o_map`, `o_shop`, `o_dice`, `o_event`, `o_lock`, `o_lockpick`. None needs a sprite except `o_lock` (see step 6).

**Room Order**: drag `r_hideout` to the top. The game now starts in the hideout.

---

## Step 2: The save file (`scr_save`)

Create a script `scr_save`:

```gml
/// scr_save - what survives between runs, stored in a small JSON file.
/// The file lives in %LOCALAPPDATA%\test1\ on Windows. Delete it to start over.
#macro SAVE_FILE "save.json"

function save_load() {
    // Defaults. Add a new field here when you add a new upgrade.
    global.save = { stash: 0, rep: 0, up_picks: 0, up_zone: 0, up_cut: 0 };
    if (!file_exists(SAVE_FILE)) return;
    try {
        var _file = file_text_open_read(SAVE_FILE);
        var _data = json_parse(file_text_read_string(_file));
        file_text_close(_file);
        // Copy over what the file has, so an old save still gets new default fields.
        var _names = variable_struct_get_names(_data);
        for (var _i = 0; _i < array_length(_names); _i++) {
            variable_struct_set(global.save, _names[_i], variable_struct_get(_data, _names[_i]));
        }
    } catch (_error) {
        show_debug_message("Save file unreadable, starting fresh: " + string(_error));
    }
}

function save_write() {
    var _file = file_text_open_write(SAVE_FILE);
    file_text_write_string(_file, json_stringify(global.save));
    file_text_close(_file);
}
```

---

## Step 3: The run and the map (`scr_run`)

A **run** is one trip through the map. Its money is `global.run.cash`. The existing `global.loot_value` keeps counting everything you stole this run (the HUD and the end screen still use it); whenever you leave a house, the new part of it is sold to the fence and becomes cash.

Create a script `scr_run`:

```gml
/// scr_run - one run: the route map, cash, lockpicks.

function run_start() {
    randomize();                 // without this, every run rolls the same "random" numbers
    if (!variable_global_exists("save")) save_load();
    game_reset();                // empty bag, timer at zero (scr_game)
    global.run = {
        cash: 0,
        banked: 0,               // how much of global.loot_value is already sold
        cut: 0.8 + 0.05 * global.save.up_cut,   // the fence pays 80% of the value, more with upgrades
        picks: 3 + global.save.up_picks,
        heists: 0,
        node: 0,                 // where you are on the map
        over: false,
    };
    map_build();
}

/// Called by o_player when it reaches the exit of a house.
function heist_complete() {
    var _gain = global.loot_value - global.run.banked;
    global.run.banked = global.loot_value;
    global.run.cash += round(_gain * global.run.cut);
    global.run.heists += 1;
    if (global.map[global.run.node].kind == "boss") {
        run_end(true);
        global.escaped = true;   // shows the existing end screen; R then goes back to the hideout
    } else {
        room_goto(r_map);
    }
}

/// Ends the run and moves part of the cash into the permanent stash.
function run_end(_won) {
    if (global.run.over) return;
    global.run.over = true;
    var _keep = _won ? 1 : 0.25;         // giving up keeps a quarter
    global.save.stash += round(global.run.cash * _keep);
    global.save.rep += global.run.heists;
    save_write();
}

// ------------------------------------------------------------ the map

function map_node(_x, _y, _kind, _room, _next) {
    return { x: _x, y: _y, kind: _kind, room: _room, next: _next, done: false };
}

/// The route. x and y are screen positions on the 1920x1080 map.
/// _next lists the nodes you can go to from this one (by their number in the list).
function map_build() {
    global.map = [
        map_node( 160, 540, "start", noone,    [1, 2]),   // 0
        map_node( 460, 340, "house", tutorial, [3]),      // 1
        map_node( 460, 740, "house", level1,   [4]),      // 2
        map_node( 760, 340, "shop",  noone,    [5]),      // 3
        map_node( 760, 740, "event", noone,    [5, 6]),   // 4
        map_node(1100, 540, "house", level1,   [7]),      // 5
        map_node(1100, 840, "den",   noone,    [7]),      // 6
        map_node(1500, 540, "boss",  level1,   []),       // 7
    ];
    global.map[0].done = true;
}

function map_can_go(_i) {
    var _next = global.map[global.run.node].next;
    for (var _k = 0; _k < array_length(_next); _k++) {
        if (_next[_k] == _i) return true;
    }
    return false;
}

function map_enter(_i) {
    global.run.node = _i;
    var _node = global.map[_i];
    _node.done = true;
    switch (_node.kind) {
        case "house":
        case "boss":  room_goto(_node.room); break;
        case "shop":  room_goto(r_shop);     break;
        case "den":   room_goto(r_den);      break;
        case "event": room_goto(r_event);    break;
    }
}

function map_label(_kind) {
    switch (_kind) {
        case "start": return "START";
        case "house": return "HOUSE";
        case "shop":  return "SHOP";
        case "den":   return "DICE";
        case "event": return "?";
        case "boss":  return "BOSS";
    }
    return _kind;
}
```

To change the map, edit the list in `map_build`. To make a boss house of its own, build a new room and put its name in the `"boss"` line.

---

## Step 4: Connect the houses to the map

Three small edits to existing code.

**a) `o_player` > Step**: find the block at the bottom that starts with `// --- Extraction` and replace the whole block with:

```gml
// --- Extraction: sell the loot and go back to the map (or finish the run at the boss)
if (place_meeting(x, y, o_exit)) {
    target = noone;
    heist_complete();
    exit;
}
```

**b) `o_game` > Create**: after the line `if (!variable_global_exists("inventory")) game_reset();` add:

```gml
if (!variable_global_exists("run")) run_start();   // lets you test a house room on its own
```

**c) `o_game` > Step**: in the `R` block, add one line right after `with (o_player) instance_destroy();`:

```gml
    run_end(false);   // giving up mid-run still banks a quarter of the cash (does nothing if the run is over)
```

R still runs `room_goto(room_first)`, which is now the hideout.

**d) Optional, the HUD**: in `o_game` > Draw GUI, line 42 shows "LEVEL 1 / 2", which no longer means much. Replace it with:

```gml
var _level = "HEIST " + string(global.run.heists + 1) + "   " + money_string(global.run.cash);
```

---

## Step 5: The map screen (`o_map`)

**Create**
```gml
display_set_gui_size(1920, 1080);
if (!variable_global_exists("run")) run_start();
hover = -1;   // the node under the mouse, if you can go there
```

**Step**
```gml
var _mx = device_mouse_x_to_gui(0);
var _my = device_mouse_y_to_gui(0);
hover = -1;
for (var _i = 0; _i < array_length(global.map); _i++) {
    var _node = global.map[_i];
    if (map_can_go(_i) && point_distance(_mx, _my, _node.x, _node.y) < 45) hover = _i;
}
if (hover >= 0 && mouse_check_button_pressed(mb_left)) map_enter(hover);
```

**Draw GUI**
```gml
draw_box(0, 0, 1920, 1080, make_color_rgb(24, 26, 34), 1);

// Routes
draw_set_colour(make_color_rgb(90, 94, 110));
for (var _i = 0; _i < array_length(global.map); _i++) {
    var _a = global.map[_i];
    for (var _k = 0; _k < array_length(_a.next); _k++) {
        var _b = global.map[_a.next[_k]];
        draw_line_width(_a.x, _a.y, _b.x, _b.y, 6);
    }
}

// Nodes: grey = not reachable, dark = visited, gold = you can go there, green = you are here
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
for (var _i = 0; _i < array_length(global.map); _i++) {
    var _node = global.map[_i];
    var _col = make_color_rgb(150, 150, 160);
    if (_node.done) _col = make_color_rgb(70, 70, 80);
    if (map_can_go(_i)) _col = HUD_GOLD;
    if (_i == global.run.node) _col = HUD_GREEN;
    draw_set_colour(_col);
    draw_circle(_node.x, _node.y, (_i == hover) ? 50 : 42, false);
    ui_text(_node.x, _node.y, map_label(_node.kind), 20, HUD_DARK, 1);
}

draw_set_halign(fa_left);
draw_set_valign(fa_top);
ui_text(40, 30, "Cash " + money_string(global.run.cash) + "     Lockpicks " + string(global.run.picks), 40, c_white, 1);
ui_text(40, 1010, "Click a gold circle to go there", 24, c_white, 0.6);
draw_set_colour(c_white);
```

**Try it now:** drag `r_map` to the top of Room Order for a moment and press Run. Clicking a HOUSE node should take you into `tutorial` or `level1`, and the exit should bring you back to the map with cash. The shop, dice and event nodes lead to empty rooms until you do the next steps. Drag `r_hideout` back to the top once step 10 is done.

---

## Step 6: The shop (`o_shop`)

Each item is a struct with a name, a price and a `buy` function. To add an item, add a line.

**Create**
```gml
display_set_gui_size(1920, 1080);
items = [
    { name: "3 lockpicks",              price: 150, buy: function() { global.run.picks += 3; } },
    { name: "Better fence (+10% cash)", price: 400, buy: function() { global.run.cut += 0.1; } },
    { name: "Mystery bag",              price: 200, buy: function() { global.run.cash += choose(0, 50, 150, 600); } },
];
message = "";
```

**Step**
```gml
for (var _i = 0; _i < array_length(items); _i++) {
    if (keyboard_check_pressed(ord(string(_i + 1)))) {
        var _item = items[_i];
        if (global.run.cash >= _item.price) {
            global.run.cash -= _item.price;
            _item.buy();
            message = "Bought: " + _item.name;
        } else {
            message = "Not enough cash";
        }
    }
}
if (keyboard_check_pressed(vk_enter)) room_goto(r_map);
```

**Draw GUI**
```gml
draw_box(0, 0, 1920, 1080, make_color_rgb(30, 26, 24), 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
ui_text(160, 120, "SHOP", 72, HUD_GOLD, 1);
ui_text(160, 220, "Cash " + money_string(global.run.cash) + "     Lockpicks " + string(global.run.picks), 34, c_white, 1);
for (var _i = 0; _i < array_length(items); _i++) {
    var _y = 330 + _i * 90;
    draw_panel(150, _y - 10, 1100, _y + 70, 14, HUD_DARK, 0.9);
    ui_text(180, _y + 10, string(_i + 1) + "   " + items[_i].name, 34, c_white, 1);
    ui_text(950, _y + 10, money_string(items[_i].price), 34, HUD_GOLD, 1);
}
ui_text(160, 900, message, 30, HUD_GREEN, 1);
ui_text(160, 980, "Press 1-" + string(array_length(items)) + " to buy, ENTER to leave", 26, c_white, 0.6);
```

---

## Step 7: Lockpicking

### `o_lock`: a locked box with loot inside
- **Sprite:** `spr_block` (like walls, so you can stretch it in the room editor).
- **Parent:** `o_wall` (Object > Parent), so the player cannot walk through it.
- **Variable Definitions:** `item_name` (String, "Jewelry"), `item_value` (Integer, 600), `pins` (Integer, 3).

**Create**
```gml
depth = 5;   // same as furniture
```

**Draw**
```gml
draw_fit(spr_crate, 1, bbox_left, bbox_top, box_x2(), box_y2(), 0, c_white, 1);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
ui_text(box_cx(), box_cy(), "LOCKED", 10, c_white, 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
```

Place a few in your houses and set each one's loot in its Variable Definitions, just like `o_item`.

### `o_player` > Step: starting the minigame
Near the top, right after `if (global.escaped) exit;`, add:

```gml
if (instance_exists(o_lockpick)) exit;   // stand still while picking a lock
```

Then find the line `target = _target;` and add this right after it:

```gml
// --- Locked boxes: E next to one starts the lockpick game (when no loot is in reach)
if (target == noone && keyboard_check_pressed(ord("E"))) {
    var _lock = collision_circle(_px, _py, pickup_range, o_lock, false, true);
    if (_lock != noone && global.run.picks > 0) {
        instance_create_depth(0, 0, -100, o_lockpick, { lock: _lock });
    }
}
```

The `{ lock: _lock }` at the end hands the box to the new minigame before its Create event runs.

### `o_lockpick`: the minigame
A needle swings across a bar. Press E while it is inside the green zone to set a pin. A miss breaks a lockpick. Each pin makes the needle faster. The `up_zone` upgrade from the hideout widens the zone.

**Create**
```gml
ready = false;   // skips the frame in which E opened the lock
pin = 0;
needle = 0;      // 0 = left end of the bar, 1 = right end
dir = 1;
spd = 0.012;
zone_w = 0.18 + 0.03 * global.save.up_zone;
zone_x = random_range(0.05, 0.95 - zone_w);
flash = 0;       // red flash after a miss
```

**Step**
```gml
if (!instance_exists(lock)) { instance_destroy(); exit; }
if (!ready) { ready = true; exit; }

needle += spd * dir;
if (needle > 1) { needle = 1; dir = -1; }
if (needle < 0) { needle = 0; dir = 1; }
flash = max(0, flash - 0.05);

if (keyboard_check_pressed(ord("E")) || keyboard_check_pressed(vk_space)) {
    if (needle >= zone_x && needle <= zone_x + zone_w) {
        pin += 1;
        spd *= 1.2;
        zone_x = random_range(0.05, 0.95 - zone_w);
        if (pin >= lock.pins) {
            // Open: the loot appears where the box was, ready to steal with E.
            with (lock) {
                instance_create_depth(box_cx() - 16, box_cy() - 16, -10, o_item, { item_name: item_name, item_value: item_value });
                instance_destroy();
            }
            instance_destroy();
            exit;
        }
    } else {
        global.run.picks -= 1;   // the pick breaks
        flash = 1;
        if (global.run.picks <= 0) { instance_destroy(); exit; }
    }
}

if (keyboard_check_pressed(ord("Q"))) instance_destroy();   // give up (Esc would quit the game)
```

**Draw GUI**
```gml
if (!instance_exists(lock)) exit;
var _x1 = 660;
var _x2 = 1260;
var _y = 540;
var _w = _x2 - _x1;
draw_panel(_x1 - 40, _y - 130, _x2 + 40, _y + 110, 20, HUD_DARK, 0.92);
draw_box(_x1, _y - 12, _x2, _y + 12, make_color_rgb(60, 64, 76), 1);
draw_box(_x1 + zone_x * _w, _y - 12, _x1 + (zone_x + zone_w) * _w, _y + 12, HUD_GREEN, 1);
draw_box(_x1 + needle * _w - 3, _y - 26, _x1 + needle * _w + 3, _y + 26, (flash > 0) ? c_red : c_white, 1);
draw_set_halign(fa_center);
draw_set_valign(fa_top);
ui_text(960, _y - 100, "Pin " + string(pin + 1) + " of " + string(lock.pins), 34, c_white, 1);
ui_text(960, _y + 45, "E: set pin     Q: give up     Lockpicks: " + string(global.run.picks), 24, HUD_GOLD, 1);
draw_set_halign(fa_left);
```

---

## Step 8: Gambling, the dice den (`o_dice`)

High/low: you see a card from 1 to 10 and bet whether the next one is higher or lower. The bet is a quarter of your cash (at least $50).

**Create**
```gml
display_set_gui_size(1920, 1080);
card = irandom_range(1, 10);
result = "";
bet = 0;
```

**Step**
```gml
bet = max(50, round(global.run.cash * 0.25));
var _guess = 0;
if (keyboard_check_pressed(ord("H"))) _guess = 1;
if (keyboard_check_pressed(ord("L"))) _guess = -1;

if (_guess != 0) {
    if (global.run.cash < bet) {
        result = "You can't cover the bet";
    } else {
        var _next = irandom_range(1, 10);
        if (_next == card) {
            result = "Same card: bet returned";
        } else if (sign(_next - card) == _guess) {
            global.run.cash += bet;
            result = "You win " + money_string(bet);
        } else {
            global.run.cash -= bet;
            result = "You lose " + money_string(bet);
        }
        card = _next;
    }
}
if (keyboard_check_pressed(vk_enter)) room_goto(r_map);
```

**Draw GUI**
```gml
draw_box(0, 0, 1920, 1080, make_color_rgb(20, 30, 24), 1);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
ui_text(960, 150, "HIGH OR LOW", 72, HUD_GOLD, 1);
draw_panel(860, 300, 1060, 580, 18, c_white, 1);
ui_text(960, 440, string(card), 140, HUD_DARK, 1);
ui_text(960, 660, "Bet " + money_string(bet) + "     Cash " + money_string(global.run.cash), 34, c_white, 1);
ui_text(960, 740, result, 34, HUD_GREEN, 1);
ui_text(960, 960, "H: higher     L: lower     ENTER: leave", 26, c_white, 0.6);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
```

To change the odds, change the card range or pay out more than the bet.

---

## Step 9: Events (`o_event`)

One random scenario with two or three choices. Each choice has a label and an `act` function. Add new events to the list.

**Create**
```gml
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
```

**Step**
```gml
for (var _i = 0; _i < array_length(ev.options); _i++) {
    if (keyboard_check_pressed(ord(string(_i + 1)))) {
        ev.options[_i].act();
        global.run.cash = max(0, global.run.cash);
        room_goto(r_map);
    }
}
```

**Draw GUI**
```gml
draw_box(0, 0, 1920, 1080, make_color_rgb(26, 24, 34), 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
ui_text(160, 200, ev.text, 48, c_white, 1);
for (var _i = 0; _i < array_length(ev.options); _i++) {
    ui_text(200, 380 + _i * 80, string(_i + 1) + "   " + ev.options[_i].label, 34, HUD_GOLD, 1);
}
ui_text(160, 960, "Cash " + money_string(global.run.cash), 30, c_white, 0.7);
```

---

## Step 10: The hideout and permanent upgrades (`o_hideout`)

**Create**
```gml
display_set_gui_size(1920, 1080);
if (!variable_global_exists("save")) save_load();
// "key" is the field in global.save that the upgrade raises. Each level costs more.
upgrades = [
    { name: "Extra lockpick at the start", key: "up_picks", price: 100 },
    { name: "Wider lockpick sweet spot",   key: "up_zone",  price: 150 },
    { name: "Better fence cut",            key: "up_cut",   price: 200 },
];
```

**Step**
```gml
for (var _i = 0; _i < array_length(upgrades); _i++) {
    if (keyboard_check_pressed(ord(string(_i + 1)))) {
        var _up = upgrades[_i];
        var _level = variable_struct_get(global.save, _up.key);
        var _cost = _up.price * (_level + 1);
        if (global.save.stash >= _cost) {
            global.save.stash -= _cost;
            variable_struct_set(global.save, _up.key, _level + 1);
            save_write();
        }
    }
}
if (keyboard_check_pressed(vk_enter)) {
    run_start();
    room_goto(r_map);
}
```

**Draw GUI**
```gml
draw_box(0, 0, 1920, 1080, make_color_rgb(22, 22, 28), 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
ui_text(160, 110, "HIDEOUT", 72, HUD_GOLD, 1);
ui_text(160, 210, "Stash " + money_string(global.save.stash) + "     Reputation " + string(global.save.rep), 34, c_white, 1);
for (var _i = 0; _i < array_length(upgrades); _i++) {
    var _up = upgrades[_i];
    var _level = variable_struct_get(global.save, _up.key);
    var _y = 320 + _i * 90;
    draw_panel(150, _y - 10, 1300, _y + 70, 14, HUD_DARK, 0.9);
    ui_text(180, _y + 10, string(_i + 1) + "   " + _up.name + "  (level " + string(_level) + ")", 34, c_white, 1);
    ui_text(1120, _y + 10, money_string(_up.price * (_level + 1)), 34, HUD_GOLD, 1);
}
ui_text(160, 980, "Press 1-" + string(array_length(upgrades)) + " to upgrade, ENTER to start a run", 26, c_white, 0.6);
```

**The full loop now works:** hideout > map > houses, shop, dice, events > boss house > end screen > R > hideout with a bigger stash.

---

## Testing tips

- Make sure `r_hideout` is at the top of Room Order.
- To test one screen, drag its room to the top of Room Order for a moment. Every screen calls `run_start()` itself if no run exists yet.
- `show_debug_message("cash " + string(global.run.cash));` prints to the Output window while the game runs.
- To reset all progress, delete `%LOCALAPPDATA%\test1\save.json` (paste that into the Explorer address bar).
- If GameMaker says a variable is "not set before reading it", the name is misspelled or the line that sets it is in a different event than you think.

## Ideas for next

- **Getting caught:** a per-house timer in `o_game` (a variable set to 0 in Create, counted up in Step). When it runs out: `with (o_player) instance_destroy(); run_end(false); room_goto(r_hideout);`
- **Perks after each house:** on the map, if a flag is set, show three random perks (structs with a name and an `apply` function, just like the shop items) and let the player pick one.
- **Random maps:** build `global.map` in a loop with `irandom` instead of the fixed list.
- **Push your luck at the exit:** when the player reaches the exit, offer "leave now" or "one more room at double value".
- **Locked doors:** a copy of `o_lock` that has no loot and just destroys itself when opened.
