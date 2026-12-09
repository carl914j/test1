# Stealth guide: locked doors, NPCs, cameras, lasers and a speedrun timer

This guide makes the heist harder. You build it yourself in GameMaker, one step at a time.
Every step ends with something you can test with F5.

What you end up with:

| Feature | How it plays |
|---|---|
| **Sneak** | Hold **Shift** to walk slowly and silently. Walking normally makes noise. |
| **Sleeping NPCs** | Can't see, but hear you walking nearby. Too much noise and they wake up and look around. |
| **Talking NPCs** | Stand and chat, then glance around now and then. Their vision cone shows where they look. |
| **Being seen** | An eye meter fills while anyone sees you (slower if you sneak). Full = **BUSTED**. Furniture and walls block sight, so duck behind sofas. |
| **Locked doors** | E next to a door = lockpick minigame. No picks left? E kicks it in, which is LOUD. |
| **Cameras** | Sweep left and right. If one sees you long enough, the **alarm** goes off. |
| **Lasers** | Touching a beam sets off the alarm. They can blink on and off for timing puzzles. |
| **Alarm** | Everyone wakes up and you have 10 seconds to reach the exit, or you're BUSTED. |
| **Fuse box** | Pick it to switch off every laser and camera in the house. |
| **Speedrun timer** | Counts the whole run to a hundredth of a second, saves your best time and shows NEW BEST. |
| **BUSTED** | The run ends and you keep 25% of your cash. R goes back to the hideout. |

> Your friend is building the levels, so test everything in **your own test room** (step 0).
> Once it works, they can drop the new objects into their houses.

---

## Step 0: a test room

1. Right-click **Rooms** > **Create Room**, and name it `stealth_test`.
2. Give it the same layers as a house: `Instances` (and a floor if you like).
3. Place `o_player`, a few `o_wall`s, some `o_item`s, an `o_exit`, and a sofa or bed (`o_furniture`).
4. While testing, drag `stealth_test` to the **top** of the Room Order. Move `hideout` back to the top when you're done.

---

## Step 1: create the new objects (empty for now)

Create these objects first, so the script in step 2 can refer to them.

| Object | Sprite | Parent | Variable Definitions (Variables button) |
|---|---|---|---|
| `o_lockable` | none | `o_wall` | none |
| `o_door` | `spr_block` | `o_lockable` | `pins` Real `3` |
| `o_fusebox` | `spr_block` | `o_lockable` | `pins` Real `2` |
| `o_npc` | `spr_player` | none | `asleep` Boolean `true`, `look_dir` Real `270`, `view_range` Real `320`, `view_fov` Real `80` |
| `o_camera` | `spr_block` | none | `base_dir` Real `270`, `sweep` Real `50`, `view_range` Real `360`, `view_fov` Real `50`, `sweep_speed` Real `1` |
| `o_laser` | `spr_block` | none | `on_secs` Real `2`, `off_secs` Real `0` |

Also open **`o_safe`** and change its **Parent** from `o_wall` to `o_lockable`. Its own variables (`item_name`, `item_value`, `pins`) stay as they are.

Why `o_lockable`: doors, safes and fuse boxes are all "things you pick with E". They share one parent, so the player
code looks for `o_lockable` and doesn't care which one it is. Its parent is `o_wall`, so they still block the player
and block sight.

Angles in GameMaker: **0 = right, 90 = up, 180 = left, 270 = down**.

---

## Step 2: the stealth script

Right-click **Scripts** > **Create Script**, name it `scr_stealth`, and paste this in:

```gml
/// scr_stealth - noise, sight, alarms and getting busted.

/// Something made a sound at (_x, _y). NPCs within _radius hear it.
/// _amount is how much it adds to their "noise" meter; at 1 they wake up / turn round.
function make_noise(_x, _y, _radius, _amount) {
    with (o_npc) {
        if (point_distance(x, y, _x, _y) < _radius) {
            noise += _amount;
            noise_x = _x;
            noise_y = _y;
        }
    }
}

/// Is the line between two points blocked by a wall or furniture?
/// Whatever the watcher itself stands or lies on (a bed, the wall a camera hangs on) does not count.
function sight_blocked(_x1, _y1, _x2, _y2) {
    static _list = ds_list_create();
    ds_list_clear(_list);
    var _n = collision_line_list(_x1, _y1, _x2, _y2, o_wall, false, true, _list, false);
    for (var _i = 0; _i < _n; _i++) {
        var _w = _list[| _i];
        var _inside = (_x1 >= _w.bbox_left && _x1 <= _w.bbox_right && _y1 >= _w.bbox_top && _y1 <= _w.bbox_bottom);
        if (!_inside) return true;
    }
    return false;
}

/// Can a watcher at (_x, _y), looking towards _dir, see the player?
/// Returns -1 if not, otherwise 0..1: how close the player is (1 = right in front of them).
function sees_player(_x, _y, _dir, _fov, _range) {
    if (!instance_exists(o_player)) return -1;
    var _px = 0;
    var _py = 0;
    with (o_player) { _px = box_cx(); _py = box_cy(); }

    var _dist = point_distance(_x, _y, _px, _py);
    if (_dist > _range) return -1;
    if (abs(angle_difference(point_direction(_x, _y, _px, _py), _dir)) > _fov * 0.5) return -1;
    if (sight_blocked(_x, _y, _px, _py)) return -1;
    return 1 - _dist / _range;
}

/// How far a ray goes before it hits a wall (used to draw vision cones that stop at walls).
function ray_length(_x, _y, _dir, _range) {
    if (!sight_blocked(_x, _y, _x + lengthdir_x(_range, _dir), _y + lengthdir_y(_range, _dir))) return _range;
    var _lo = 0;
    var _hi = _range;
    repeat (7) {
        var _mid = (_lo + _hi) * 0.5;
        if (sight_blocked(_x, _y, _x + lengthdir_x(_mid, _dir), _y + lengthdir_y(_mid, _dir))) _hi = _mid; else _lo = _mid;
    }
    return _lo;
}

/// A see-through vision cone that stops at walls.
function cone_draw(_x, _y, _dir, _fov, _range, _col, _alpha) {
    var _rays = 18;
    draw_primitive_begin(pr_trianglefan);
    draw_vertex_colour(_x, _y, _col, _alpha);
    for (var _i = 0; _i <= _rays; _i++) {
        var _a = _dir - _fov * 0.5 + _fov * _i / _rays;
        var _len = ray_length(_x, _y, _a, _range);
        draw_vertex_colour(_x + lengthdir_x(_len, _a), _y + lengthdir_y(_len, _a), _col, _alpha * 0.3);
    }
    draw_primitive_end();
}

/// Cameras and lasers call this. 10 seconds to reach the exit, and everyone wakes up.
function trigger_alarm() {
    if (global.alarm >= 0 || global.busted || global.escaped) return;   // already ringing
    global.alarm = 10 * game_get_speed(gamespeed_fps);
    var _px = 0;
    var _py = 0;
    with (o_player) { _px = box_cx(); _py = box_cy(); }
    with (o_npc) { noise = 1; noise_x = _px; noise_y = _py; }
}

/// Caught. The run is over; R takes you back to the hideout.
function bust(_reason) {
    if (global.busted || global.escaped) return;
    global.busted = true;
    global.bust_reason = _reason;
    run_end(false);   // keeps 25% of the run's cash, like giving up
}

/// Frames -> "m:ss.cc" (minutes, seconds, hundredths) for the speedrun timer.
function format_time_cs(_frames) {
    var _secs = _frames / game_get_speed(gamespeed_fps);
    var _min = floor(_secs / 60);
    var _sec = floor(_secs) mod 60;
    var _cs = floor(frac(_secs) * 100);
    var _ss = string_replace_all(string_format(_sec, 2, 0), " ", "0");
    var _cc = string_replace_all(string_format(_cs, 2, 0), " ", "0");
    return string(_min) + ":" + _ss + "." + _cc;
}
```

---

## Step 3: new globals (scr_game, scr_run, scr_save, o_game Create)

**scr_game**: in `game_reset()`, add two lines at the end:

```gml
    global.busted = false;      // true once you are caught
    global.bust_reason = "";
```

**scr_save**: in `save_load()`, add `best_time` to the defaults:

```gml
    global.save = { stash: 0, rep: 0, up_picks: 0, up_zone: 0, up_cut: 0, best_time: 0 };
```

**scr_run**: in `run_start()`, add a field to `global.run`:

```gml
        new_best: false,         // set when this run beats the best time
```

In `heist_complete()`, save the best time when the boss house is done. Replace the `if (... == "boss")` part with:

```gml
    if (global.map[global.run.node].kind == "boss") {
        if (global.save.best_time == 0 || global.time_frames < global.save.best_time) {
            global.save.best_time = global.time_frames;
            global.run.new_best = true;
        }
        run_end(true);           // also writes the save file
        global.escaped = true;
    } else {
        room_goto(map);
    }
```

**o_game Create**: add this after the `global.escaped = false;` line. Each room starts calm:

```gml
global.detect = 0;        // 0..1 eye meter, BUSTED at 1
global.detect_gain = 0;   // NPCs that see you raise this each step
global.alarm = -1;        // -1 = quiet, above 0 = frames left before the police arrive
```

---

## Step 4: o_game Step (timer, eye meter, alarm)

Replace the first line (`if (!global.escaped && room != hideout) ...`) with:

```gml
/// Speedrun timer: stops when you escape or get busted. It also runs on the map and in shops,
/// because it measures the whole run.
if (!global.escaped && !global.busted && room != hideout) global.time_frames += 1;

// Eye meter: fills while anyone sees you, drains when nobody does.
if (global.detect_gain > 0) {
    global.detect = min(1, global.detect + global.detect_gain);
} else {
    global.detect = max(0, global.detect - 0.004);
}
global.detect_gain = 0;
if (global.detect >= 1) bust("Spotted by the homeowner");

// Alarm: reach the exit before it runs out.
if (global.alarm > 0 && !global.escaped && !global.busted) {
    global.alarm -= 1;
    if (global.alarm == 0) bust("The police showed up");
}
```

---

## Step 5: o_player (sneaking, noise, locks)

**Create**: add these lines:

```gml
sneak_speed = 2;     // speed while holding Shift
sneaking = false;
lock_target = noone; // door / safe / fuse box in reach
```

**Step**: four changes.

1. First line: stop when busted too:

```gml
if (global.escaped || global.busted) exit;
```

2. Right after the `_moving` line, add:

```gml
sneaking = keyboard_check(vk_shift);
```

3. Replace `var _speed = move_speed;` with:

```gml
var _speed = sneaking ? sneak_speed : move_speed;
```

4. Replace the whole `// --- Locked boxes ...` block (the `if (target == noone && keyboard_check_pressed(ord("E")))` part) with:

```gml
// --- Footsteps: walking makes noise that sleepers can hear. Sneaking is silent.
if (_moving && !sneaking) make_noise(_px, _py, 150, 0.012);

// --- Locks (doors, safes, fuse boxes): E next to one, when no loot is in reach
lock_target = noone;
if (target == noone) lock_target = collision_circle(_px, _py, pickup_range, o_lockable, false, true);
if (lock_target != noone && keyboard_check_pressed(ord("E"))) {
    if (global.run.picks > 0) {
        instance_create_depth(0, 0, -100, o_lockpick, { lock: lock_target });
    } else if (lock_target.can_force) {
        // No picks left: kick the door in. It opens, but the whole house hears it.
        with (lock_target) {
            make_noise(box_cx(), box_cy(), 700, 1.5);
            event_user(0);
        }
        lock_target = noone;
    }
}
```

**Draw**: draw the burglar see-through while sneaking. In the `draw_sprite_ext(spr_player, ...)` line, change the last
argument from `1` to `sneaking ? 0.6 : 1`.

Then add this at the end of the Draw event, so the prompt shows over a lock:

```gml
// Prompt above the lock that E would pick
if (instance_exists(lock_target) && !instance_exists(o_lockpick)) {
    var _msg = "No lockpicks";
    if (global.run.picks > 0) _msg = "Pick lock  (" + string(global.run.picks) + " picks)";
    else if (lock_target.can_force) _msg = "Kick door in  (LOUD)";
    var _lw = 28 + ui_text_width(_msg, 12) + 10;
    var _lx = lock_target.bbox_left + abs(lock_target.sprite_width) * 0.5;
    var _ly = lock_target.bbox_top - 26;
    var _lx1 = clamp(_lx - _lw * 0.5, 4, max(4, room_width - _lw - 4));
    draw_panel(_lx1, _ly - 12, _lx1 + _lw, _ly + 12, 9, HUD_DARK, 0.88);
    draw_panel(_lx1 + 6, _ly - 8, _lx1 + 22, _ly + 8, 4, c_white, 0.95);
    draw_set_valign(fa_middle);
    draw_set_halign(fa_center);
    ui_text(_lx1 + 14, _ly, "E", 11, HUD_DARK, 1);
    draw_set_halign(fa_left);
    ui_text(_lx1 + 28, _ly, _msg, 12, c_white, 1);
    draw_set_valign(fa_top);
}
```

---

## Step 6: lockpicking works on any lock

The lockpick shouldn't need to know what it is opening. Each lockable object has a **User Event 0**
(Add Event > Other > User Events > User Event 0) that runs when it is opened.

**o_lockpick Step**: replace the "Open" part:

```gml
        if (pin >= lock.pins) {
            with (lock) event_user(0);   // the door / safe / fuse box decides what "open" means
            instance_destroy();
            exit;
        }
```

and in the `else` (missed pin), add a noise line under `flash = 1;`:

```gml
        with (lock) make_noise(box_cx(), box_cy(), 260, 0.6);   // a snapping pick is loud
```

**o_lockable Create**:

```gml
event_inherited();   // o_wall's setup
can_force = false;   // only doors can be kicked in
```

**o_safe Create**: put `event_inherited();` as the **first** line, above `depth = 5;`.

**o_safe User Event 0** (moved out of o_lockpick):

```gml
/// Opened: the loot appears where the box was, ready to steal with E.
instance_create_depth(box_cx() - 16, box_cy() - 16, -10, o_item, { item_name: item_name, item_value: item_value });
instance_destroy();
```

Test: F5, pick your safe, and it should still work like before.

---

## Step 7: locked doors (o_door)

Put a door in a gap in a wall, stretched to fill the gap (for example 96 x 24).

**Create**:

```gml
event_inherited();
can_force = true;   // with no picks left you can kick it in
```

**Draw**:

```gml
/// A wooden door with a gold lock plate.
var _x1 = bbox_left;
var _y1 = bbox_top;
var _x2 = box_x2();
var _y2 = box_y2();
var _cx = box_cx();
var _cy = box_cy();
draw_box(_x1, _y1, _x2, _y2, make_colour_rgb(70, 44, 26), 1);
draw_box(_x1 + 4, _y1 + 4, _x2 - 4, _y2 - 4, make_colour_rgb(128, 82, 46), 1);
draw_box(_cx - 6, _cy - 8, _cx + 6, _cy + 8, HUD_GOLD, 1);
draw_box(_cx - 1, _cy - 4, _cx + 1, _cy + 4, HUD_DARK, 1);
```

**User Event 0**:

```gml
/// Unlocked: the doorway is free.
var _pop = instance_create_depth(box_cx(), box_cy() - 14, -30, o_popup);
_pop.text = "Unlocked";
instance_destroy();
```

Test: walk up to the door, press E, play the minigame, and the door disappears. To test kicking it in,
temporarily change `picks: 3 + global.save.up_picks` in `run_start` to `picks: 0`, then change it back.

---

## Step 8: NPCs (o_npc)

Place them like the player. The sprite shows where they are, and `look_dir` is where they face.
For a **sleeper**, tick `asleep` and put them on or next to a bed. For **talkers**, untick `asleep`, place two
NPCs close together, and give them `look_dir`s that face each other (for example 0 and 180).

**Create**:

```gml
/// A person in the house.
/// asleep = true:  lies still, can't see, but hears footsteps.
/// asleep = false: chats, and glances around now and then.
depth = -15;
npc_mode = asleep ? "sleep" : "talk";
state = npc_mode;          // "sleep", "talk" or "look" (woken up / heard something / sees you)
facing = look_dir;
look_target = look_dir;
noise = 0;                 // 0..1, at 1 they wake up / turn round
noise_x = x;
noise_y = y;
timer = irandom_range(2, 5) * game_get_speed(gamespeed_fps);
glancing = false;
seeing = false;
tint = asleep ? make_colour_rgb(170, 180, 255) : make_colour_rgb(255, 190, 150);
```

**Step**:

```gml
/// Hearing, looking around and spotting the player.
if (global.escaped || global.busted) exit;
var _fps = game_get_speed(gamespeed_fps);
timer = max(0, timer - 1);
noise = max(0, noise - 0.003);

// Heard enough: wake up / turn round and look where it came from
if (noise >= 1) {
    noise = 0;
    state = "look";
    look_target = point_direction(x, y, noise_x, noise_y);
    timer = 4 * _fps;
}

switch (state) {
    case "talk":
        // Chat, glance somewhere for a moment, chat again
        if (timer <= 0) {
            glancing = !glancing;
            if (glancing) {
                look_target = look_dir + random_range(-130, 130);
                timer = 1.5 * _fps;
            } else {
                look_target = look_dir;
                timer = random_range(3, 6) * _fps;
            }
        }
        break;
    case "look":
        // Nothing more happened: back to sleep / back to the conversation
        if (timer <= 0) {
            state = npc_mode;
            look_target = look_dir;
            glancing = false;
            timer = random_range(3, 6) * _fps;
        }
        break;
}

// Eyes open: can they see the player?
seeing = false;
if (state != "sleep") {
    var _close = sees_player(x, y, facing, view_fov, view_range);
    if (_close >= 0) {
        seeing = true;
        var _rate = 0.008 + 0.03 * _close;   // about 2 s far away, under half a second up close
        if (o_player.sneaking) _rate *= 0.5;
        global.detect_gain = max(global.detect_gain, _rate);
        state = "look";                      // keep watching you
        timer = 3 * _fps;
        with (o_player) other.look_target = point_direction(other.x, other.y, box_cx(), box_cy());
    }
}
facing += angle_difference(look_target, facing) * 0.08;

// Too close: grabbed if they're awake, woken up if they're asleep
with (o_player) {
    if (point_distance(box_cx(), box_cy(), other.x, other.y) < 40) {
        if (other.state == "sleep") {
            other.noise = 1;
            other.noise_x = box_cx();
            other.noise_y = box_cy();
        } else {
            bust("Grabbed by the homeowner");
        }
    }
}
```

**Draw**:

```gml
/// Vision cone when awake, the body, and z / ? / ! above the head.
var _awake = (state != "sleep");
if (_awake) cone_draw(x, y, facing, view_fov, view_range, seeing ? c_red : HUD_GOLD, seeing ? 0.35 : 0.18);

draw_sprite_ext(spr_shadow, 0, x + 2, y + 3, 38 / 64, 38 / 64, 0, c_white, 0.55);
var _col = _awake ? tint : merge_colour(tint, c_black, 0.35);
draw_sprite_ext(spr_player, 0, x, y, 0.8, 0.8, _awake ? facing : look_dir, _col, 1);

draw_set_halign(fa_center);
draw_set_valign(fa_middle);
if (state == "sleep") {
    var _t = (current_time / 900) mod 1;
    ui_text(x + 12 + _t * 10, y - 22 - _t * 18, "z", 16, c_white, 1 - _t);
    if (noise > 0.1) ui_text_shadow(x, y - 40, "?", 22, HUD_GOLD, noise);   // stirring
} else if (seeing) {
    ui_text_shadow(x, y - 40, "!", 30, c_red, 1);
} else if (state == "look") {
    ui_text_shadow(x, y - 40, "?", 26, HUD_GOLD, 1);
} else {
    ui_text(x, y - 36, "...", 18, c_white, 0.5 + 0.4 * sin(current_time / 200));
}
draw_set_halign(fa_left);
draw_set_valign(fa_top);
```

Test: walk past a sleeper normally and the `?` grows until they wake. Do it again holding Shift and they sleep on.
Stand in a talker's cone and watch the eye meter (step 11) fill.

---

## Step 9: cameras (o_camera)

Place one in a corner, sized about 24 x 24. It may sit on the wall. Point `base_dir` into the room;
`sweep` is how far it turns either way.

**Create**:

```gml
depth = -12;
t = random(360);   // where in its sweep it starts
facing = base_dir;
spot = 0;          // fills while it sees you; the alarm goes off at 1
seeing = false;
active = true;     // a fuse box can switch it off
```

**Step**:

```gml
if (global.escaped || global.busted || !active) exit;
t += sweep_speed;
facing = base_dir + dsin(t) * sweep;
var _close = sees_player(box_cx(), box_cy(), facing, view_fov, view_range);
seeing = (_close >= 0);
if (seeing) {
    spot += 0.02;                 // under a second of being seen
    if (spot >= 1) trigger_alarm();
} else {
    spot = max(0, spot - 0.01);
}
```

**Draw**:

```gml
var _cx = box_cx();
var _cy = box_cy();
if (active) cone_draw(_cx, _cy, facing, view_fov, view_range, seeing ? c_red : c_aqua, seeing ? 0.3 + 0.3 * spot : 0.14);
draw_panel(_cx - 12, _cy - 12, _cx + 12, _cy + 12, 5, HUD_DARK, 1);
var _led = active && (seeing || (current_time div 500) mod 2 == 0);
draw_set_colour(_led ? c_red : c_dkgray);
draw_circle(_cx + lengthdir_x(7, facing), _cy + lengthdir_y(7, facing), 4, false);
draw_set_colour(c_white);
```

---

## Step 10: lasers (o_laser) around the diamond

Each laser is one stretched instance, either a thin horizontal one (for example 200 x 8) or a thin vertical one.
The beam runs along the long side. Put four around an `o_item` with `item_name` "Diamond" and `item_value` 5000,
and leave one gap that blinks (`off_secs` 1.5) so a patient player can time it.

`off_secs` = 0 means always on.

**Create**:

```gml
depth = -12;
t = 0;
on = true;
```

**Step**:

```gml
if (global.escaped || global.busted) exit;
if (off_secs > 0) {
    t += 1 / game_get_speed(gamespeed_fps);
    on = (t mod (on_secs + off_secs)) < on_secs;
}
if (on && place_meeting(x, y, o_player)) trigger_alarm();
```

**Draw**:

```gml
/// Two emitters and a flickering red beam between them.
var _x1 = bbox_left;
var _y1 = bbox_top;
var _x2 = box_x2();
var _y2 = box_y2();
var _cx = box_cx();
var _cy = box_cy();
var _horiz = (_x2 - _x1) >= (_y2 - _y1);
var _glow = 0.75 + 0.25 * sin(current_time / 40);

if (_horiz) {
    draw_box(_x1, _cy - 6, _x1 + 8, _cy + 6, HUD_DARK, 1);
    draw_box(_x2 - 8, _cy - 6, _x2, _cy + 6, HUD_DARK, 1);
} else {
    draw_box(_cx - 6, _y1, _cx + 6, _y1 + 8, HUD_DARK, 1);
    draw_box(_cx - 6, _y2 - 8, _cx + 6, _y2, HUD_DARK, 1);
}
if (on) {
    gpu_set_blendmode(bm_add);
    if (_horiz) {
        draw_box(_x1 + 8, _cy - 4, _x2 - 8, _cy + 4, c_red, 0.25 * _glow);
        draw_box(_x1 + 8, _cy - 1, _x2 - 8, _cy + 1, c_red, _glow);
    } else {
        draw_box(_cx - 4, _y1 + 8, _cx + 4, _y2 - 8, c_red, 0.25 * _glow);
        draw_box(_cx - 1, _y1 + 8, _cx + 1, _y2 - 8, c_red, _glow);
    }
    gpu_set_blendmode(bm_normal);
}
```

### Fuse box (o_fusebox)

Put one somewhere out of the way, ideally behind a locked door or in view of a camera, so it costs something to reach.

**Create**:

```gml
event_inherited();
```

**Draw**:

```gml
draw_panel(bbox_left, bbox_top, box_x2(), box_y2(), 4, make_colour_rgb(60, 64, 76), 1);
draw_set_halign(fa_center);
draw_set_valign(fa_middle);
ui_text(box_cx(), box_cy(), "FUSE", 10, HUD_GOLD, 1);
draw_set_halign(fa_left);
draw_set_valign(fa_top);
```

**User Event 0**:

```gml
/// Picked: every laser goes dark and every camera stops.
with (o_laser) instance_destroy();
with (o_camera) active = false;
var _pop = instance_create_depth(box_cx(), box_cy() - 14, -30, o_popup);
_pop.text = "Security off";
instance_destroy();
```

---

## Step 11: HUD (o_game Draw GUI)

**Timer**: replace the `// --- Timer` block with this. It shows hundredths and your best time:

```gml
// --- Speedrun timer (top right), not shown in the hideout
if (room != hideout) {
    draw_panel(_gw - 294, 28, _gw - 24, 84, 18, HUD_DARK, 0.82);
    draw_set_halign(fa_left);
    ui_text(_gw - 270, 57, "TIME", 22, c_white, 0.6);
    draw_set_halign(fa_right);
    ui_text(_gw - 48, 57, format_time_cs(global.time_frames), 30, c_white, 1);
    if (global.save.best_time > 0) {
        ui_text(_gw - 48, 104, "BEST " + format_time_cs(global.save.best_time), 20, HUD_GOLD, 0.8);
    }
}

// --- Eye meter (top middle): fills while someone sees you
if (global.detect > 0.01 && !global.busted) {
    var _mw = 360;
    var _mx = _gw * 0.5 - _mw * 0.5;
    var _my = 110;
    draw_panel(_mx - 14, _my - 14, _mx + _mw + 14, _my + 30, 12, HUD_DARK, 0.8);
    draw_box(_mx, _my, _mx + _mw, _my + 16, make_colour_rgb(60, 64, 76), 1);
    draw_box(_mx, _my, _mx + _mw * global.detect, _my + 16, merge_colour(HUD_GOLD, c_red, global.detect), 1);
}

// --- Alarm: red flashing screen and a countdown
if (global.alarm > 0) {
    var _flash = 0.5 + 0.5 * sin(current_time / 120);
    draw_box(0, 0, _gw, _gh, c_red, 0.08 + 0.08 * _flash);
    draw_set_halign(fa_center);
    var _left = ceil(global.alarm / game_get_speed(gamespeed_fps));
    ui_text_shadow(_gw * 0.5, 250, "ALARM!  GET OUT  " + string(_left), 56, c_red, 1);
}
```

**Controls bar**: add Shift. Replace the two arrays and change the hard-coded `4` and `3` so the loops use the
array length:

```gml
var _keys = ["WASD", "SHIFT", "E", "R", "ESC"];
var _acts = ["Move", "Sneak", "Steal / Pick", "Restart", "Quit"];
var _n = array_length(_keys);
```

Then use `for (var _k = 0; _k < _n; _k++)` in both loops, and `if (_k < _n - 1)` instead of `if (_k < 3)`.

**End screen**: in the "Total and time" part, change the time line to:

```gml
    var _time_text = "Time  " + format_time_cs(global.time_frames);
    if (global.run.new_best) _time_text += "   NEW BEST!";
    ui_text(_gw * 0.5, _sum_y + 100, _time_text, 26, global.run.new_best ? HUD_GOLD : c_white, 0.85);
```

**BUSTED screen**: add this right **before** `// --- Fade in from black`:

```gml
// --- Busted
if (global.busted) {
    draw_box(0, 0, _gw, _gh, c_black, 0.75);
    draw_set_halign(fa_center);
    draw_set_valign(fa_middle);
    ui_text_shadow(_gw * 0.5, _gh * 0.5 - 100, "BUSTED!", 110, c_red, 1);
    ui_text(_gw * 0.5, _gh * 0.5 + 10, global.bust_reason, 34, c_white, 0.9);
    ui_text(_gw * 0.5, _gh * 0.5 + 70, "You keep 25% of your cash.   Time " + format_time_cs(global.time_frames), 28, c_white, 0.7);
    ui_text(_gw * 0.5, _gh * 0.5 + 130, "Press R to go back to the hideout", 26, c_white, 0.6 + 0.3 * sin(current_time / 350));
}
```

**Hideout** (optional, in o_hideout Draw GUI under the Stash line):

```gml
if (global.save.best_time > 0) ui_text(160, 262, "Best run  " + format_time_cs(global.save.best_time), 30, HUD_GOLD, 1);
```

---

## Testing checklist

- [ ] Walk past a sleeper: `?` appears and they wake up. Sneak past: they stay asleep.
- [ ] Talkers glance around. Standing in a cone fills the eye meter, and hiding behind a sofa stops it.
- [ ] Full eye meter shows BUSTED, and R returns to the hideout with 25% of the cash in the stash.
- [ ] A camera that sees you for about a second sets off the alarm, the NPCs turn towards you, and you get 10 s to exit.
- [ ] Touching a laser sets off the alarm. A blinking laser can be timed.
- [ ] Picking the fuse box turns off the lasers and cameras.
- [ ] A door opens with the lockpick. With 0 picks, kicking it in wakes everyone nearby.
- [ ] A safe still gives its loot.
- [ ] Timer shows hundredths and stops on BUSTED / escape. Finishing the boss saves BEST, and beating it shows NEW BEST.

## Tuning knobs

| What | Where | Value |
|---|---|---|
| Footstep loudness | o_player Step `make_noise(_px, _py, 150, 0.012)` | radius / amount |
| How fast you're spotted | o_npc Step `0.008 + 0.03 * _close` | bigger = harder |
| Sneak bonus | o_npc Step `_rate *= 0.5` | smaller = sneaking is stronger |
| Eye meter drain | o_game Step `0.004` | bigger = more forgiving |
| Camera speed | o_camera Step `spot += 0.02` | |
| Alarm length | scr_stealth `trigger_alarm` `10 *` | seconds |
| NPC view | each instance: `view_range`, `view_fov` | per NPC |

## Ideas for later

- **Patrolling guards** that walk between points (paths) with the same cone code.
- **Hiding spots**: closets where you're invisible (skip `sees_player` while you're inside one).
- **Noisy floors**: creaky floorboards that make noise even while sneaking.
- **Shop items**: smoke bomb (empties the eye meter), camera jammer, silent shoes (smaller footstep radius).
- **Upgrades**: quieter footsteps, longer alarm time.
- **Leaderboard** of best times per character.
