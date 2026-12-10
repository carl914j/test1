# House Heist - first playtest, quick guide

This guide is for the first sitting. The full details are in PLAYTEST.md (sections 1-24; round 6 is sections 22-24).
None of this code has ever run in GameMaker. It was only checked with a syntax checker and
Python simulations. Expect some breakage, and report it (see "Crash watch").

## 1. Opening the project

- Use **GameMaker IDE 2024.14.4.222** (the version `test1.yyp` was written for).
- Open `test1.yyp`. Run with **F5**. The first room is `hideout` (top of the Room Order).
- **Sounds** were written as files by `tools/make_sounds.py`, not imported in the IDE.
  Check that they appear under Sounds in the Asset Browser. If the IDE complains about one,
  open it in the Sound Editor and save it once.
- **Font:** `LilitaOne-Regular.ttf` is loaded at runtime from `datafiles/`. If it is missing,
  text falls back to the default font. Ugly, but not a crash.
- **Output window:** read it on the first Run. Three known checker warnings are false alarms.
  Real compile errors are possible.
- **Pixels:** art should be sharp blocks. If it is blurry, check that "Interpolate colours
  between pixels" is off.
- **Window:** alt-tab or resize once in a house and once on the map. The darkness and the town
  picture must come back.
- **Save file:** `%LOCALAPPDATA%\test1\save.json` (Windows).
- **To see the first-night experience** (cottage-only first column, First Night tips, gentle
  rules, longer slip window): close the game, then rename or delete `save.json`.
  You can also edit it and set `"runs": 0` and `"tips_seen": {}`. `tips_seen` also holds the
  once-ever First Sight callouts (`see_camera`, `see_laser`, `see_fuse`, `see_safe`, `see_vault`),
  so emptying it shows them again.
- To jump into one room, drag it to the top of the Room Order. **Put `hideout` back on top
  afterwards.** `test25` is a test house with one of everything. `h_bungalow` is the new house; to try it
  alone, drag it to the top the same way.

## 2. Crash watch: check these first

These spots were never run, or they use names that used to clash with GameMaker built-ins.

| # | Check | Code involved | Working looks like |
|---|---|---|---|
| 1 | Click a lit house on the route map | `node.rm` (was `room`, a built-in) in `scr_run` / `scr_map` | You enter that house, and its name banner shows |
| 2 | Trip an alarm (laser, or kick a locked door in camera view) | `global.alarm_on` (was `global.alarm`) | Alarm panel counts down 10 s, siren plays, people hunt you |
| 3 | Listen to the alarm | music channel `"siren"` (`snd_alarm_loop`, `scr_audio`) | Siren loops. From 3 s left its pitch climbs. It stops dead at the exit |
| 4 | Escape during an alarm, read the results | `alarm_rang` on the house record (`scr_score`) | SILENT lost, "Spare N s" line in the left column |
| 5 | First frame of any 2.5D room | `o_world25`, `style25_assets()` | No black screen, art present, camera follows you |
| 6 | Results -> Crew Kit draft -> map | `scr_score`, `scr_run` perk code | Draft shows alone, after the results, never over them |
| 7 | Press R on the map, on results, on the draft | `o_game` Step | New run, back to `hideout`, no crash |
| 8 | Getaway beat at a house exit | `heist_getaway_begin` (`scr_run`) | 0.67 s slide and stamp, then the results |
| 9 | Lamp switch, knock, wardrobe listen | `scr_security`, `scr_stealth` | Prompts appear; people walk over and back |
| 10 | `h_mansion` with several people on screen | cones now cast 25-49 rays each and stop at furniture (`stealth_cone_draw`, `scr_stealth`) | No slowdown. If it dips, lower `COVER_RAYS` to 20 (see checklist 11) |
| 11 | Enter the Bungalow from the map (gentle run: column 2 is Bungalow or Townhouse) | new room `h_bungalow`, written by `tools/rooms/h_bungalow.py`, not in the IDE | Room loads, "The Bungalow" banner, camera sweeps in the hall, fuse box outside on the yard wall |
| 12 | Hide behind a sofa near someone; let a patrol see you from below the screen | `stealth_cover_at` (o_stealth25 End Step), `edge_eyes_draw`, `exit_compass_draw` (`scr_juice`) | Gem says COVER; red chevron at the screen edge; green EXIT chevrons after 1/4 of the loot |
| 13 | First Sight callout (first camera / fuse box / safe on screen), then restart the game | `sight_*` in `scr_game`, `tips_seen` in `save.json` | Gold ring + label for 2.5 s; after a restart that callout never shows again |
| 14 | Click the Mansion with 1+ intel | `intel_panel_*` in `scr_run`, drawn by `o_map` | CASE THE MANSION panel; cards buy; Enter pays unspent intel and loads the Mansion; banner lists bought twists |
| 15 | ESCAPED and BUSTED screens | `end_show_*` in `scr_score`, `global.end_show` | Rows, trophy trail and money play as a 2-3 s show; E/Space/Enter skips (after 1/3 s); R and Esc work on every frame |

**If something errors, copy back to Claude:**
- The full error text from the error window (it names the object, the event, the script and
  the line, for example "Step Event0 for object o_player ... gml_Script_... line 123").
- Which object and event, if the text does not say.
- What you were doing just before (room, key pressed).
- For map problems: the `MAP JSON: ...` line from the Output window.
- For the end screen or the Mansion panel: how many houses, the notoriety level, and the intel pips.

## 3. A 20-minute guided route

Start with a fresh `save.json` (see section 1). One line per system: what to try -> what
"working" looks like. The core route is about 20 minutes and ends with a bust. The Mansion leg
at the end (intel, Case the Mansion, the ESCAPED finale) needs a whole run: do it if you have
another 15-20 minutes, or as a second sitting.

**Hideout (1 min)**
- Hideout: walk around -> burglar starts under the planning board; no eye meter here.
- Planning board: E at the board, then Enter -> panel opens; Enter starts the run and opens the map.

**Route map (1 min)**
- Map: hover the stops -> lit stops lift with a gold ring; on the first run column 1 is all cottages.
- Twists and orders: hover a diamond or gold crate -> panel lists the twist / ORDER lines.
- Pick: click the cottage -> you enter it (crash check 1).

**Cottage (6 min)**
- First Night tips: play normally -> one tip at a time, 5 s each, never over BUSTED or results.
- Shadow gem: walk from the snow into the house, then under a lamp -> DARK, DIM, LIT bands.
- Cover: crouch behind the living-room sofa while the patrol walks down the hall -> his cone
  visibly stops at the sofa (soft edge) and the gem says COVER in pale blue.
- Edge eyes: let someone below you (off screen) see or hear you -> a red / yellow chevron at the
  screen edge, pointing at them, never on top of a HUD panel.
- Sneak: hold Shift near people -> eye meter fills about 3x slower; no footstep rings.
- Floor talk: walk on the kitchen tiles, then the rug -> footstep ring big on tiles, small on rugs.
- Creaky board: step on the plank left of the TV -> loud creak; a pale glint blinks on it nearby.
- Coin: tap C, then hold C to aim (WASD turns) -> ring shows who hears; they walk over and back.
  While aiming, the camera leans toward the landing cross.
- Knock: stand still at a wall, hold Q -> preview ring; release: people near come to look.
- Lamp: E next to a floor or table lamp -> pool goes dark; click is soft.
- Wardrobe: E at the wardrobe while unseen -> you vanish (eyes peek); E again climbs out.
- Hold breath: if someone says "...hello?" at your wardrobe, hold Shift -> breath bar drains; they shrug and leave.
- Lockpick: E at the bedroom door (2 pins) -> tumbler row, rising clicks, gold PERFECT band.
- Sleeper: sneak up to Dad for the watch -> he only stirs in the last ~70 px (carpet).
- Slip window: let Mum see you once -> "HEY!", red edge, 0.6 s (0.9 s gentle) to break sight -> SLIPPED!
- Close call: let someone pass close without seeing you -> "CLOSE CALL" popup and a soft beat.
- Loot: steal items -> popups scale with value; loot bar fills; chips GH SI CL SP stay gold.
- Exit compass: once a quarter of the loot is taken and the door is off screen -> three green
  chevrons with "EXIT" at the edge.
- Exit: walk out of the front door -> getaway slam, "GHOSTED OUT" or "CLEAN GETAWAY" stamp.

**Results and Crew Kit (1 min)**
- Results: watch it -> tally, 4 badge stamps, rank slam (~2 s); first press skips, second goes on.
  At rank A/S, or with a filled fence order: a gold `+1 INTEL (n/3)` line with 3 pips.
- Perk draft: wait 0.5 s, press 1-3 or click -> card taken, map shows a CREW chip.

**Back on the map, shop, event (2 min)**
- Trophy trail: look at the cottage label -> it shows your rank letter.
- Intel: the Mansion's label (far right) has 3 pips, gold = intel held; hover it -> `INTEL n/3`.
- Shop (if on your road): keys 1-5, Enter leaves -> coins / picks go up in the header.
- Event or dice den: 1-2 / H-L -> outcome text, then Enter back to the map.

**Bungalow (6 min; if column 2 offers only the Townhouse, do these lines there)**
- Enter it -> crash check 11. Small house, no patrol guard, one hall camera, two talkers in the lounge.
- First Sight: the first camera, fuse box and safe you see -> gold ring + one-line label, 2.5 s,
  one at a time; each only once ever (crash check 13).
- Camera: wait at the bottom of the hall and watch the sweep, then go up the side it is not
  watching -> if it catches you, the blue cone turns red; eye meter fills.
- Fuse box: go round outside (front door, right, into the yard), hold E 2 s -> camera and lamps
  die, black flash, small shake; the whole house reads DARK.
- Talkers: they glance down every 6-8 s -> take the cash and the TV between glances.
- Study: 2-pin lock, then the safe; the sleeper in the bedroom (carpet: sneak the last steps).
- Alarm: kick a locked door (F) in a camera's view (or a laser, in a penthouse later) -> crash
  checks 2-3. The EXIT compass shows at once and pulses with the last 5 beats.
- Final seconds: keep running -> big red digits 5..1, red edges pulse with the heartbeat.
- Escape: reach the exit under 1.5 s left -> "BY A HAIR", then silence; results show "Spare N s".
- Fence order (if the house has one): find the glinting item -> OR chip turns gold.

**Bust on purpose (1 min)**
- BUSTED: walk into someone awake -> red flash, then the finale: trophy trail letters stamp down,
  the cash counts DOWN to 25% with a red strike, then debrief lines and the next-unlock bar.
- Skip: bust again later and press E at once -> the show jumps to its end (after 1/3 s).
- Restart: press R at any moment of the show -> back in the hideout, new run, no crash.

**Run to the Mansion (optional, +15-20 min)**
- Play a run through to the last column, aiming for A/S ranks and fence orders -> pips fill.
- Click the Mansion with 1+ intel -> CASE THE MANSION panel (crash check 14). Try 1/2/3 and the
  mouse, a card you cannot afford (soft "no"), Enter too early (it waits), then Enter ->
  `+$N for unspent intel` ($150 each), the Mansion loads; its banner lists the cards (Floor plan: master
  suite unlocked, vault still 4 pins; Inside man: +3 s alarm; Fence on standby: 1.5x loot).
- Escape with the Diamonds -> ESCAPED finale: loot rows slide in, trophy trail, TOTAL, red
  NOTORIETY slam (N1+), NEW BEST! if it is one; ~2.4 s, then "Press R".

Time left over? Open `test25` from the Room Order and try the blinking laser and the safe by ear.

## 4. "Does it feel right?" checklist

Each item: the question, then the macro and the file to tweak.

1. **Gem flicker:** does the shadow gem flick between two bands at a lamp's edge or a fire?
   `LIGHT_BAND_DARK` / `_DIM` / `_LIT` in `scripts/scr_stealth`. The ease (0.2) is a plain
   number in `objects/o_stealth25/Draw_64.gml`.
2. **Cone strength:** do people spot you too fast or too slow? `STEALTH_VIEW_RANGE` (300),
   `STEALTH_VIEW_HALF` (35), `STEALTH_SNEAK_SEE` (0.35) in `scr_stealth`; cameras:
   `CAMERA_VIEW_HALF` in `scr_security`. Cone brightness is set in `o_stealth25/Draw_0.gml`.
3. **Aim feel:** is the coin aim swing too twitchy? `COIN_AIM_TIME` (0.6, try 0.8-1.0) and
   `COIN_TAP_FRAMES` (15) in `scr_stealth`.
4. **Heartbeat loudness:** too loud or busy over the music? `HEART_GAIN_MAX` (0.9),
   `HEART_FAST` (22), `HEART_START` (0.55) in `scr_audio`.
5. **Slip window length:** is 0.6 s fair or a free pass? `SLIP_WINDOW` (36 frames; try 30 or
   42), `SLIP_CLEAR` (6), `SLIP_RESUME` (0.8) in `scr_score`.
6. **Breath listen rate:** is breathing in a wardrobe found too fast? `BREATH_LEAK` (0.012),
   `BREATH_HOLD` (2.2 s), `LISTEN_DIST` (240) in `scr_stealth`.
7. **Alarm crescendo:** do the last 5 s build up? `ALARM_SIREN_PITCH` (1.18),
   `ALARM_SIREN_RAMP` (3), `ALARM_DIGIT_PX` (60), `ALARM_BEAT_SHAKE` (0.08) in `scr_security`;
   siren volume `MUSIC_ALARM_GAIN` (0.45) in `scr_audio`.
8. **Lamp lure:** is off-wait-relight too cheap a way to pull a guard? `LAMP_NOTICE_DELAY` (45),
   `LAMP_SWITCH_GAP` (30) in `scr_security`.
9. **Tile footsteps:** is 160 px on tiles too harsh in the cottage kitchen? `FLOOR_TILE_R` (160),
   `FLOOR_TILE_LOUD` (0.30) in `scr_stealth`.
10. **PERFECT band:** is the gold strip readable at pin 4? `LOCK_PERFECT_SHARE` (0.34) in
    `scr_hideout`.
11. **Cones at furniture:** frame rate fine in the Mansion? Lip behind furniture visible but not
    ugly? `COVER_RAYS` (24, try 20), `COVER_EXTRA_MAX` (24, try 16), `COVER_FILL_ROUNDS` (3, try 2),
    `COVER_LIP_ALPHA` (0.08) in `scr_stealth`.
12. **Edge eyes:** help or noise (three yellow chevrons on tiles)? `EDGE_MAX` (3), `EDGE_HEARD`
    (0.3) in `scr_stealth`. Coin lean too far? `LEAN_MAX` (160).
13. **Exit compass:** does it kill the hunt for the way out? `EXIT_SHARE` (0.25) in `scr_stealth`.
14. **Bungalow camera:** do new players get caught in the hall every time? The hall camera's
    `sweep_time` (6, try 7) on its instance in `h_bungalow` (and in `tools/rooms/h_bungalow.py`).
    Is par 95 s fair? `house_par` in `scr_score`.
15. **Intel:** chased or ignored; cap hit too often; Fence on standby always bought?
    `INTEL_MAX` (3), `INTEL_COST_PLAN` (1), `INTEL_COST_INSIDER` (2), `INTEL_COST_FENCE` (2),
    `INTEL_CASH` (150) in `scr_run`.
16. **Finale:** worth 2.4 s, or always skipped? Does the BUSTED count-down sting or punish?
    `END_SHOW_MIN_WAIT` (20) and the `end_show_*` timings in `scr_score`.

All macros sit at the top of their script (or its section), each with a comment.
60 frames = 1 second.

## 5. Quick key reference

| Key | Action |
|---|---|
| WASD / arrows | walk |
| Shift (hold) | sneak; in a wardrobe with a listener: hold your breath |
| E / Space | steal |
| E | door, lockpick, safe, lamp, wardrobe, planning board |
| E (hold) | fuse box (2 s); crack a safe by ear when out of picks |
| F | kick a locked door (loud) |
| C tap / C hold | throw a coin / aim it, release to throw |
| Q tap / Q hold | knock on a wall / preview who comes |
| Lockpick | E or Space in the green; Q gives up |
| E / Space / Enter | close results |
| 1-3, click, Enter | Crew Kit: take a perk / skip (after 0.5 s) |
| 1-3, click | Case the Mansion: buy a card |
| Enter | Case the Mansion: go in (unspent intel pays $150 each) |
| E / Space / Enter | ESCAPED / BUSTED finale: skip to the end (after 1/3 s) |
| Mouse click | pick the next map stop |
| 1-5, Enter | shop: buy / leave |
| 1-2, then Enter | event: choose / back to the map |
| H / L, Enter | dice den: higher / lower, leave |
| Left / Right | notoriety level on the planning board (after a win) |
| R | give up, new run, back to the first room (keeps 25% cash) |
| Esc | quit the game (counts as giving up); closes the planning panel in the hideout |

No gamepad support. No volume menu: volumes are `vol_master`, `vol_music`, `vol_sfx` in
`save.json`. `"screen_shake": 0` there turns the shake off.
