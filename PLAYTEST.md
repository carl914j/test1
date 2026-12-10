# House Heist - playtest guide (branch `claude/heist-25d`)

Welcome! This branch turns House Heist into a stealth game in a new "2.5D" night look.
Everything here was written and checked **without GameMaker** (there was no engine available),
so this is the very first time it runs for real. Please read "Check these first" before you
play, and tell us whatever breaks.

---

## 1. What is new on this branch

- **2.5D night style** - a 3/4 view (you see the fronts of walls and furniture), pixel art drawn
  at 2x, things lower on the screen are drawn in front (you can walk behind a sofa), a dark
  night with pools of lamp light, and snow outside. A room uses this look when it contains an
  `o_world25`. Your friend's flat rooms (`tutorial`, `level1`-`level3`) are untouched.
- **Stealth** - people live in the houses: sleepers, talkers and guards on patrol with fixed,
  learnable rhythms. Awake people have a vision cone on the floor. Being seen fills the **eye
  meter** at the top; full = **BUSTED** (the run is over). Walking makes footstep noise; hold
  Shift to sneak (half speed, and people fill the eye meter about 3x slower). Darkness makes
  you harder to spot. No combat - being seen is failure.
- **Doors** - E opens a door (quiet creak). Locked doors (padlock) start the **lockpick** game;
  F **kicks** a locked door in (very loud, wakes people, hurts your rating). With no picks, kicking
  is the only way through a locked door.
- **Safes** - E starts the lockpick game. In 2.5D houses with no lockpicks left, **hold E** to
  crack a safe by ear instead (3 s per pin, silent, a gold bar shows progress, kept if you let go).
- **Security** - sweeping **cameras** (blue cones), **lasers** (red beams, some blink), an
  **alarm** (10 s to reach the exit before the police arrive) and a **fuse box** (hold E for 2 s:
  cameras, lasers and lamps all switch off for good).
- **Scoring** - a **speedrun timer** (m:ss.hh) for the whole run, a best time in the save file,
  and a **results panel** after each house with up to 4 badges: GHOST (never seen, no alarm, no
  kicks, nobody woken), SILENT (no alarm, no kicks), CLEAN (everything stolen), SPEEDY (under par
  time). SPEEDY also needs half the house's loot, GHOST and SILENT a quarter of it (a quick grab
  by the door now earns rank D). 4 badges = rank S ... 0 = D. Ranks give reputation (S 5, A 3,
  B 2, C 1) and bonus cash; the reputation is banked when the run ends, even if you are caught.
- **Winning** - the run only counts as won (all cash kept, best time) if you leave the mansion
  with at least half its loot - in practice the vault's Diamonds. Out without it = "NO BIG
  SCORE": you keep 25%, like giving up.
- **Four new houses** - `h_cottage` (easy), `h_townhouse` (medium), `h_apartment`
  (medium-hard) and `h_mansion` (the boss).
- **Route map (0.5)** - a new map every run, drawn as a snowy town at night: 5-6 columns of stops
  between the hideout and the mansion, 2-3 stops per column, roads only go one column on (1-2 roads
  out of each stop, never crossing). Column 1 is the tutorial or the cottage; later columns mix the
  townhouse and the penthouse with shops, events (?) and dice dens. Every way through has a shop
  and 3-4 houses, and never the same stop twice in a row. About half (55%) of the 2.5D houses
  (cottage, townhouse, penthouse; never the mansion) have a **twist** (a diamond by the name; point
  at the house to read it). Gold = a boon: *Power cut*, *Big score*, *Spare key*; red = a bane that
  pays +30% cash and +1 REP at rank B or better: *Light sleepers*, *Hair trigger*, *Deadbolts*. From
  column 3 a house can have one of each (see section 11). You see the twists of the stops you can go
  to next; the shop's Town map (or the bus driver event) shows them all. The twists are shown under
  the house's name when it starts.
- **0.5 panels** - every HUD panel outside the friend's flat rooms is a dark square-ish panel
  with a thin grey border, white text is a soft white (`draw_panel` / `draw_panel_ui` in `scr_art`).
- **Hideout** - the den between runs is now a 2.5D room: a planning board (upgrades, start the
  run), a stash safe (shows stash, reputation, best time) and a front door out. Upgrades cost
  more per level (base $200 / $300 / $500 x the next level), and each level after the first also
  needs reputation: 4 x the levels of that upgrade you already own. Reputation is never spent.
- **Route screens** - shop (3 lockpicks $150, better fence +10% $400, mystery bag $200, 3 coins
  $90, Town map $120 (every twist shown, once per run); the
  fence: once per visit, never above 100%; when less than +10% is left the row shows the real
  gain and the price drops to match), event (5 events: tip, checkpoint, parcel, tipsy locksmith,
  night bus driver; options you can't pay for, like the $100 tip or
  the $150 bribe, are greyed out and refused; after picking, the screen says what happened),
  dice den (one bet per visit, a quarter of your
  cash; a tie gives the bet back and you may guess again).
- Also: loot pixel art, house titles on arrival, footstep dust, "!" and "?" alert marks.

### New in 0.5 (gameplay track)

- **People search for you.** When someone who is up fills their "?" (footsteps, a door, a coin)
  or loses sight of you after seeing you, they turn towards the spot (half a second), **walk
  there**, look left and right for 3 s, then walk back the way they came and carry on: talkers
  face their partner again, patrols carry on along their route, a woken sleeper walks back to bed
  and lies down. While searching their cone is a bit wider (45 instead of 35 degrees each side)
  and a bouncing "?" hangs over their head. They open unlocked doors on the way; walls, furniture
  and **locked doors stop them** - if they are stuck for 1 s they give up and turn back.
  When the alarm rings, **everyone hunts you**: they keep heading for where you are.
- **Hiding spots.** E next to a wardrobe or tall cabinet (prompt "E Hide") climbs in: you are not
  drawn (two eyes peek out of the door), nobody and no camera can see you, no footsteps. E again
  climbs out. Anyone who **saw you climb in** walks over, looks around and opens it: BUSTED.
  Everyone else walks right past. Every house has 1-3 (test25: by the living room's top wall;
  the mansion: master-suite wardrobe at x 1970, guest-room wardrobe, dining-hall cabinet at
  x 400; its other wardrobe/cabinets have `no_hide` set). While someone awake stands right where
  you would step out, E does nothing and the prompt reads "Someone is right outside" (searchers
  stop in front of a hidden burglar, not on top). During an alarm nobody is sent towards you
  while you hide: they finish looking around and walk back.
- **Coins.** You start every house with 2 coins (HUD, right of the lockpicks). **C** throws one
  160 px the way you face (it flies over furniture but stops at the first wall or shut door).
  Where it lands it makes a noise (radius 180): people who hear it go to look there. Careful:
  a coin near a sleeper wakes them (no GHOST badge then).
- **Sound and music.** Footsteps (a soft step only you hear while sneaking), doors, lock pins,
  kicks, loot, safes, the "!" and "?" stings, the fuse box, coins, wardrobes, an alarm siren, the
  BUSTED sting and a results jingle, plus a calm night music loop in the 2.5D rooms and on the
  route screens (none in your friend's flat rooms). Sounds far from the burglar are quieter.
  All of it is generated by `tools/make_sounds.py` (no recordings). Volumes are in the save file
  (`vol_master`, `vol_music`, `vol_sfx`, 0..1); there is no volume menu yet.

### New in 0.5 (look, VFX and QA)

- **Night look** (art track, `scr_night25`): a dark warm light inside the house and a cold
  near-black night outside, lamps throw soft pools on the floor with a bright core, lit windows
  and fires glow, the art sheets are darkened for the night, snow only falls outside.
- **Vision cones** are now drawn like beams of light (added on top of the dark floor, not grey
  fog): a warm yellow wedge with a thin bright line along both edges; orange to red while
  someone sees you; cameras blue, red while they see you.
- **Sound rings** are thin warm-white rings (2 px) that fade out as they grow.
- **"!" and "?"** over people's heads are pixel-art glyphs with a dark outline. They pop in at
  double size for a few frames, then settle (the "?" also jumps to double size when it is
  nearly full). Same timing and places as before.
- **Lasers** have a soft red halo and light the floor under them red (part of the light map,
  so it also counts as light for the guards' eyes).
- **Footstep dust** is grey-brown indoors and white puffs of snow outside.
- **Fixes**: the *Power cut* twist no longer plays the fuse box click when the house starts;
  bought coins are no longer used up by a flat room (only 2.5D houses take them); doors and
  other sounds in the hideout no longer draw sound rings there.

### New in 0.6 (HUD: shadow gem and live badges)

- **Shadow gem** (left of the eye meter): a small pixel diamond that shows how lit the burglar is
  right now (`style25_light_at` under his feet, eased so it does not jump). Near-black in the dark,
  dull mauve in a dim room, warm lamp yellow in full light, with the band's name under it. It pops
  a little bigger when the band changes. In a wardrobe it goes dark and reads **HIDDEN**. Not shown
  in the hideout or in daylight rooms. Light decides how fast people fill the eye meter
  (x (0.35 + 0.65 x light), see section 8), so the bands mean:

  | Band | light | people spot you at |
  |---|---|---|
  | DARK | below 0.22 | x0.35 .. x0.49 of full speed |
  | DIM | 0.22 .. 0.35 | up to x0.58 |
  | LIT | 0.35 .. 0.55 | up to x0.71 |
  | BRIGHT | 0.55 and up | up to x1.0 |

  The thresholds are `LIGHT_BAND_DARK / _DIM / _LIT` in `scr_stealth` (`stealth_light_band`).
- **Live badges** (top left, under the loot total): a **loot bar** for this house (gold fill, white
  ticks at 25% = what GHOST and SILENT need and 50% = what SPEEDY needs; the "$taken / $total"
  under it turns gold past 25%), and four **chips** GH SI CL SP. Gold frame = still possible;
  grey with a red slash = lost for this house (GHOST: seen, alarm, a kick or someone woken;
  SILENT: alarm or a kick; SPEEDY: over par). CL has a dim frame until everything is taken, then
  it turns solid gold. When a chip is lost it pops and shakes and a message shows under the chips
  ("GHOST lost: someone saw you"), one at a time for 2 s. In the last 30 s of the par time the
  SPEEDY countdown shows under SP (red and blinking under 10 s). The chips use the same rules as
  the results panel (`house_badges_now` in `scr_score`, which `house_rate` now calls too); the
  loot shares and "left empty-handed" are only decided at the exit, the bar shows those.
- **Measured light** (`python3 tools/light_bands.py`, walkable floor on an 8 px grid, power on):

  | Room | DARK | DIM | LIT | BRIGHT | median |
  |---|---|---|---|---|---|
  | test25 | 56.6% | 39.5% | 3.3% | 0.7% | 0.177 |
  | h_cottage | 54.4% | 40.7% | 4.4% | 0.5% | 0.177 |
  | h_townhouse | 38.7% | 56.4% | 4.1% | 0.9% | 0.283 |
  | h_apartment | 7.6% | 87.1% | 4.6% | 0.7% | 0.283 |
  | h_mansion | 30.5% | 63.7% | 4.9% | 0.9% | 0.283 |

  Indoors without a lamp is DIM (0.283), outside on the snow DARK (0.177), lamp pools LIT and
  their cores BRIGHT (up to about 0.9). So the gem mostly says "inside / outside" and lights up
  in lamp pools: about 5% of the floor. `--png out.png` draws the bands over the room.
- **Badge check**: `python3 tools/badge_sim.py` runs the old and new badge rules over 768 cases
  (seen, alarm, kicks, wakes, flat room, empty-handed, loot share, time) and fails if the results
  panel would rate anything differently, or if a chip shown as lost could still be earned.
- **Check these first**: does the gem flicker between two bands at the edge of a lamp pool or next
  to a flickering fire (it pops on every change)? Do the "lost" messages feel spammy (an alarm
  loses GHOST and SILENT at once: two messages, 4 s)?
- **Bag next to the gem**: in houses the bag stops 12 px short of the gem panel (`_bag_lim` in
  `o_game/Draw_64.gml`), so night houses show "+N" one or two slots sooner than day rooms.

## 2. Controls

| Key | What it does |
|---|---|
| WASD / arrow keys | walk |
| Shift (hold) | sneak: half speed, no footstep noise (2.5D rooms) |
| E or Space | steal the item in reach |
| E | open a door / pick a lock or safe / use the planning board |
| E (hold, no picks left) | crack a safe by ear (2.5D houses; 3 s per pin) |
| E (hold 2 s) | cut the power at a fuse box (the prompt says "Hold") |
| E next to a wardrobe / tall cabinet | hide inside it (2.5D houses); E again climbs out |
| C | C tap: throw a coin the way you face; hold C: aim (WASD turns, distance swings long-short), release to throw - the ring shows who will hear it |
| Q (next to a wall or shut door, in a house) | knock: tap to knock, hold to see who would come (ring + yellow ?); awake people come to where you stood; 3 s cooldown; not during the alarm |
| F | kick a locked door in (loud!) |
| Lockpick game | E or Space when the moving needle is in the green zone; Q gives up |
| E / Space / Enter | close the results panel after a house |
| 1-3 or mouse click / Enter | Crew Kit draft after a house: take a perk / skip (Enter works after 0.5 s) |
| Mouse click | choose the next stop on the route map |
| 1-5 | buy in the shop (1-3 on the planning board); 1-2 pick an option in an event |
| Enter (or F) | leave the shop |
| Enter / E / Space | after an event's outcome: back to the map |
| H / L, Enter | dice den: bet higher / lower (one bet per visit, a tie does not count), Enter leaves |
| R | give up and start a new run (goes back to the FIRST room in the Room Order); you keep 25% of the cash |
| Esc | quit the game (in the hideout's planning panel: closes the panel; Q does too) |

## 3. How to try it quickly

**Normal start:** press Run (F5). The first room is `hideout`. Press E at the cork board on the
top wall (or walk out of the front door), then click a lit house with a gold ring on the route map.

**Jump straight into one room** (any house, or the `test25` test house with one of everything):

1. Open the **Room Manager** / **Room Order** list (in GameMaker 2024 it is reached from the
   Asset Browser's menu; where exactly can differ between IDE versions).
2. Drag the room you want (e.g. `h_mansion`) to the **top** of the list. The top room is the
   one the game starts in.
3. Run the game. A run is started automatically, so you have lockpicks and a timer.
4. **Move `hideout` back to the top when you are done!** Otherwise the game starts in a house.

Good to know when testing a room on its own:
- R (and "Press R" on the BUSTED screen) goes to the first room in the list, so it restarts
  the room you moved there - handy for retrying.
- Leaving a house on its own takes you to the route map. The mansion only shows the "you won"
  end screen when you reach it through the map.
- Your stash/reputation/best time live in `save.json` in `%LOCALAPPDATA%\test1\`. Delete the
  file to start with an empty stash.

## 4. House by house: what to try

Par times (for the SPEEDY badge) are in `house_par` in `scripts/scr_score`.

### test25 (test house, not on the map)
- [ ] Sleeper by the sofa: walk near him -> "?" fills; sneak (Shift) -> he stays asleep.
- [ ] Two talkers in the kitchen chat 5 s / 7 s, then glance away for 2 s (every 7 s / 9 s).
- [ ] The guard patrols the living room; his cone is blocked by walls and furniture.
- [ ] Kitchen door opens with E; the bathroom door is locked (3 pins): pick it, or kick it (F)
      and watch everyone react.
- [ ] Safe in the bathroom (3 pins, Jewels $2500) behind a static laser: go round its end.
- [ ] Blinking laser across the front doorway (2 s on / 2 s off); camera in the kitchen.
- [ ] Fuse box outside, right of the front door: hold E 2 s -> camera, lasers and lamps go off.
- [ ] Touch a laser -> alarm, 10 s countdown (its panel hides the house title); reach the exit in
      time = escaped but no SILENT badge. Everyone (the sleeper too) walks towards you.
- [ ] **0.5 search:** walk (don't sneak) near the sleeper until his "?" is full: he gets up,
      walks to where you were, looks left/right, walks back and lies down again (~2 s later).
- [ ] **0.5 search:** let the guard see you briefly, then step out of his cone: he walks to where
      he last saw you, looks around, walks back to where he left his loop and carries on.
- [ ] **0.5 coin:** from the living room, face the kitchen door and press C: the coin lands at
      the door (it stops at walls); throw one into the kitchen once the door is open - the
      talkers walk over to look, then go back to their spots facing each other.
- [ ] **0.5 wardrobe:** the wardrobe by the floor lamp (top wall). Hide while the guard is not
      looking: he walks past. Hide while he watches you: he comes over, looks around and opens
      it - BUSTED. While hidden, the eye meter drains and the guard cannot see you.

### h_cottage (easy, par 75 s) - Mum walks fridge <-> sofa (~17 s per trip), Dad sleeps
- [ ] Route 1 (fast, lit): enter the front door while Mum is at the fridge, grab the TV from
      its right side or above, pick the **bedroom lock (2 pins)** - Mum cannot see that door.
- [ ] Route 2 (dark): walk round in the snow to the back doorway; take wine and cash in the
      kitchen while Mum is at the sofa (her back to you); hide behind the table when she returns.
- [ ] Bathroom (unlocked door): the necklace, nobody can see it.
- [ ] Bedroom: **sneak** to the watch next to Dad; the laptop on the desk is far enough to walk.
- [ ] Out the front door -> results panel. A careful run should get GHOST + SILENT.

### h_bungalow (easy-medium, par 95 s) - no guard: 2 talkers, 1 sleeper, 1 camera, an outside fuse box (1.1, section 22)
- [ ] Hall camera (70 deg sweep, 6 s per turn): cross while it looks the other way, or hide in
      the hall wardrobe; OR turn right outside into the yard and cut the **fuse box** on the
      kitchen's yard wall (camera and lamps die, the house goes DARK), then use the back doorway.
- [ ] Lounge (its doorway is inside the camera's sweep): wait for the glances. The cash can only be
      taken from just below the right talker, the TV from inside the left one's down glance.
- [ ] Bedroom (carpet): sneak to the necklace by the sleeper; **study lock (2 pins)** off the kitchen
      -> rare book + safe (jewels, 2 pins).

### h_townhouse (medium, par 120 s) - guard loop in the west (~33 s), 2 talkers, 1 sleeper, 1 camera
- [ ] Route 1 (fast, lit): front door -> entry -> hall under the camera (time its sweep) ->
      **study lock (3 pins)** -> laptop + **safe** (gold coins) -> back out.
- [ ] Route 2 (dark): round the right side in the snow to the kitchen's back door -> cash ->
      **fuse box** in the kitchen's top-right corner (camera and lamps die) -> dark hall.
- [ ] Route 3 (west): pick the bedroom lock (3 pins) in a gap of the guard's loop, OR go
      through the bathroom (open doorway at the far west) and its door into the bedroom.
- [ ] Dining room: right **below the table** is a blind spot of both talkers (NOT of the guard) -
      take the silver from there. The left talker glances down every 7 s, the right one right
      every 9 s, each for 2 s. The guard checks the spot about every 33 s (walks up the dining
      doorway and stands by the table for 2 s): go while he is in the west hall or living room.
- [ ] Living room (TV, camera) is free while the guard is in the hall.

### h_apartment (medium-hard, par 140 s) - penthouse, guard (~77 s loop), 2 cameras, 2 lasers, sleeper
- [ ] Entry corridor: two **blinking lasers** with offset rhythm - walk through the lower one the
      moment it goes off and the upper one is off when you get there. That only works walking up:
      on the way out, go through the upper beam when it turns off, then **stop between the beams**
      (or sneak down, going through the upper beam in the last second before it comes back on).
- [ ] Route 1 (fast, lit): into the hall while the guard is in the living room, cross under
      cameras A and B in their ~1 s gap (every 10 s), **pick the office lock (3 pins)** while
      camera B looks west -> laptop + safe.
- [ ] Route 2 (power cut): pick the **closet lock (3 pins)** between the lasers, cut the power
      at the fuse box -> cameras and lasers dead, only the guard is left.
- [ ] Route 3 (dark side): master bedroom door -> sneak past the sleeper -> balcony door ->
      snowy balcony -> the office's balcony door (no lock, no camera).
- [ ] Small loot in the bedrooms and bathroom. Exit: front door, down the stairs on the landing
      (mind the corridor lasers on the way down, see above).

### h_mansion (boss, par 200 s) - 2 guards, butler + maid, 2 sleepers, 3 cameras, laser grid, vault
- [ ] Route 1 (front, lit): grand hall under camera 2 -> grand arch in a gap of both guards ->
      gallery: weave the 3 lasers **right, left, right**, then left along the top -> **vault
      lock (4 pins)** under camera 1 -> safe (diamonds) + 3 gold items.
- [ ] No lockpicks left (spend them all, or skip the shop's picks): kick the vault door (F, loud), then at
      the safe the prompt says "E Hold: crack by ear (12 s)" - hold E until the gold bar fills.
- [ ] Route 2 (servants' door, dark): round the right side in the snow -> utility room ->
      **fuse box** while guard 2 is away (he waits 3 s next to it each loop and hears the click)
      -> all cameras and gallery lasers dead -> kitchen behind the talkers, or the spine -> vault.
- [ ] Kitchen: the butler glances down every 8 s, the maid right (towards the utility door) every
      10 s, each for 2 s. Their blind spot is flush against the table's **top edge** (a step further
      up they see you over its corners): take the cash from there. Below the table the butler sees you.
- [ ] Side loot: library, dining hall (guard 1's loop), master suite (lock, 2 pins, sleeper),
      guest room (sleeper, laptop).
- [ ] Reached via the map: escaping with the Diamonds ends the run with the win screen and can
      set a best time. Escaping without them shows "NO BIG SCORE" (25% kept, no best time).
      On its results panel, R and Esc also count as a win only if the Diamonds were taken.

### Route map, shop, event, dice (0.5)
- [ ] Every run makes a new map (R restarts with a new one). Roads are L-shaped streets that never
      cross; stops you can go to have lit windows and a pulsing gold ring; the mouse over one lifts
      it, outlines it and turns its label border gold; a click goes there.
- [ ] Clicking anywhere on a building (roof, upper tower windows, the mansion's chimneys) picks it;
      empty snow under it does not. Each lit window of a stop you can go to has its own soft glow.
- [ ] Press R on the route map (mouse over a stop on the far right / its twist panel open): no crash,
      a new map appears.
- [ ] The burglar stands next to the stop you are at (green label). Visited houses have dark windows
      and police tape on the door; stops you can't reach yet are darker with grey labels.
      Footprints show the roads you walked.
- [ ] A diamond next to a house's name = a twist (gold = boon, red = bane; two diamonds = a double,
      only from column 3); point at it to read one line per twist, plus the gold "Risky: ..." line
      on a bane house. Buy the Town map in a shop: every house's diamonds show (the footer says so).
- [ ] Twists in the house: *Power cut* - cameras and lasers off, darker, the fuse box lever down,
      nobody reacts to a click at the start; *Big score* - item prices 1.5x (results panel total too);
      *Spare key* - one locked door has no padlock and opens with E; *Light sleepers* - sleepers wake
      from further away (sneak!); *Hair trigger* - the alarm counts from 6, cameras fill the meter
      faster; *Deadbolts* - locks have one pin more, the first kick only says BOLTED!. One line per
      twist under the house title (red for a bane). Full checklist: section 11.
- [ ] Alt-tab / resize the window on the map: the town picture must come back (it is repainted).
- [ ] Look for a hitch of a frame or two when the map opens (the town is painted then).
- [ ] Shop: 5 items, keys 1-5; coins add to "Coins" in the header; the Town map shows OWNED after.
- [ ] Event: pick 1 or 2, read the outcome, Enter/E/Space back to the map.
- [ ] Panels everywhere (HUD, eye meter, results, hideout, lockpick, prompts over doors/items) are
      the new dark square style and readable; the friend's flat rooms look exactly as before.

### 0.5: everything together
- [ ] **Cones and marks in the dark**: cones read as soft light on the floor, not grey fog; the
      edge lines show exactly where the cone ends; "!" and "?" are crisp pixel glyphs (no blurry
      text) and pop to double size for a moment. Cones and marks are not darkened by the lighting.
- [ ] **Lasers**: the floor under a laser that is on glows red; a blinking laser's glow goes out
      with it; after the fuse box (or the Power cut twist) there is no glow at all.
- [ ] **Dust**: walk (don't sneak) indoors -> grey-brown puffs; on the snow outside -> white puffs.
- [ ] **Coin + search**: throw a coin past a talker or guard: they walk to it, look around, and
      walk back home. Throw a coin while someone is opening your wardrobe ("check", orange "?"):
      they go to the coin instead (you are saved). A coin near a sleeper wakes them.
- [ ] **Hide + search**: hide while nobody sees you, with a searcher on the way: they stop in front
      of the wardrobe, look around and leave. Hide while someone watches: BUSTED when they open it.
- [ ] **Power cut twist**: the house starts darker (indoors and out), windows are dark, the fuse
      box shows OFF, no click is heard and nobody turns round at the start. Fires still burn.
- [ ] **Light sleepers twist**: walking past a sleeper wakes them from further away (sneak!).
- [ ] **Big score twist**: item prices on the "Steal" prompts are 1.5x; the results total matches.
- [ ] **Coins carry over**: buy coins in a shop (or get them from the bus driver), then enter the
      next 2.5D house: the HUD shows 2 + the bought coins; unthrown coins are gone in the house after.
- [ ] **Sounds**: no "!"/"?"/alarm sounds in the hideout and no sound rings there; the results
      jingle plays when the panel opens and the night music stops under it; BUSTED stops the music.
- [ ] **Flow**: hideout -> map -> house -> results -> map -> ... -> mansion -> win screen -> R ->
      hideout. The timer runs on the map and in houses, stops on results and in the hideout.

### hideout
- [ ] The burglar starts under the planning board (not by the front door).
- [ ] E at the planning board opens the panel; 1-3 buy upgrades from the stash; Enter starts a run.
      Levels 2+ show "Needs N rep" until your reputation is high enough.
- [ ] Standing next to the stash safe shows stash, reputation and best time.
- [ ] Walking out of the front door also starts a run. No eye meter here.

### 0.6: bust debrief and First Night
**Bust debrief.** The BUSTED panel (taller now) says under the reason what caught you, and in gold
what would have worked better. The seconds come from the real see-rate formula
(`stealth_see_rate_at`, `stealth_spot_seconds` in `scr_stealth`; text in `bust_debrief_lines` in `scr_game`):
- Spotted by a person: "A guard on patrol / chatting resident / light sleeper saw you in the dark /
  in dim light / in lamp light / in bright light while walking / sneaking - 1.8 s to spot you"
  ("searching ..." if they were searching). Gold line: "Sneaking right there: 5.1 s", or, in lamp
  or bright light, "Sneaking in an unlit spot: Y s" when that is slower to spot.
- Spotted by a camera: "A security camera caught you - X s" / "Cameras ignore sneaking; darkness
  only slows them to 60%. Cut the fuse box or time the sweep."
- Found in a wardrobe: "They watched you climb in." / "Hide only when no cone is on you."
- Walked into someone: "You walked into someone awake." / "Awake people catch you on touch -
  sleepers only wake up."
- Alarm ran out: "The police arrived." / "After the alarm you have 10 s to reach the green EXIT."
- [ ] Get busted each way (walk into a cone in lamp light, sneak into one in the dark, stand in a
      camera sweep, climb into a wardrobe in view, bump into a talker, let the alarm run out) and
      check the lines make sense and fit inside the panel.
- [ ] **Next unlock bar** at the bottom of the BUSTED panel: the cheapest upgrade your reputation
      allows ("$120 more for Extra lockpick at the start (2)" with a gold bar, or "Ready to buy: ..."),
      or, if reputation blocks them all, "Rep 2/4: ... unlocks". Nothing when everything is bought.
      The stash already includes the 25% you kept. The last line reads "R: plan the next heist".

**First Night tips** (`tip_try` / `tip_step` / `tip_draw` at the end of `scr_game`). Only while
`runs` in the save is under 3 (a run counts when it ends: won, busted, given up with R or Esc),
each tip once ever, one at a time for 5 s, just above the key bar at the bottom:

| Tip | When |
|---|---|
| seen: "You're being seen. Hold SHIFT to sneak and stay out of lamp light." | the eye meter passes 25% |
| loot: "Take at least 1/4 of the loot for a rank, then walk to the green EXIT." | first item stolen in a house |
| sleeper: "Footsteps wake sleepers. Sneak (SHIFT) past beds." | a sleeper's "?" passes 40% |
| lock: "E picks the lock (picks left: N). F kicks it in, but it's LOUD." | standing at a locked door |
| hide: "E: hide. Nobody sees you inside - unless they watched you climb in." | standing at a wardrobe |
| search: "They heard something and will come and look. Move away, or throw a coin (C) to lead them off." | someone starts a search (not in the alarm) |

- [ ] With a fresh save, play the first run: tips show one at a time, never over the alarm or
      SNEAKING text under the eye meter, never on the BUSTED or results screens.
- [ ] **First route**: on the very first run (`runs` = 0) every stop of the first column is the
      cottage (no flat tutorial). For the first 3 runs the map footer starts with "Goal: reach the
      Mansion and steal the Diamonds". `python3 tools/render_map.py --test 2000 --first-run` checks it.
- [ ] **Old save**: a `save.json` from before First Night (no `"runs"` key) with any progress
      (stash, rep, an upgrade or a best time) loads with `runs` = `TIP_RUNS` (3): no cottage-only
      route, no tips, no "Goal:" footer. A save with only volume settings stays a first run.
- [ ] A tip counts as seen only after it has been up its full 5 s. Press Esc while a tip is still
      waiting or showing: after the next launch it shows again.
- To see the tips again: delete `save.json` (%LOCALAPPDATA%\test1\), or edit it: set `"runs"` to 0
  and `"tips_seen"` to `{}`.

## 5. Known limitations - check these first

None of this has ever run in GameMaker. It was checked with a GML checker, a project-file checker,
a room renderer and a path check (everything reachable, patrols clear of walls). Please check:

1. **Does it compile?** Look at the Output window for errors on the first Run. The checker still
   reports 3 known warnings (false alarms in older code); real compile errors are possible.
2. **The first frame of a 2.5D room**: the camera, lighting and art are built at room start
   (`o_world25`, `style25_assets()` paints sprites from pixel strings). Look for black screens,
   missing art, a camera not following the burglar, or a flash of wrong colours.
3. **Window size / alt-tab**: the night lighting is drawn on a surface. If the window is
   minimised or resized, check the darkness comes back correctly.
4. **Pixel crispness**: art should be sharp 4x4 blocks on a 1920x1080 screen. Blurry = check
   "Interpolate colours between pixels" is off and the window/view sizes.
5. **Timing**: patrol loops, camera sweeps and laser rhythms are counted in frames at 60 fps.
   If the routes in section 4 feel off (gaps too short, guards out of sync), tune them (section 7).
6. **Vision cones**: do walls and furniture really block sight? Is darkness helping as expected?
   Could a guard see you through a closed door? Can you get BUSTED unfairly at a doorway?
7. **Depth sorting**: walking behind/in front of furniture, beds and doors; NPCs and the burglar
   overlapping walls at the top of a room.
8. **Doors**: patrols open closed doors on their way - check they never get stuck. Open doors
   should not block anyone. Kicking should jolt the screen (impact juice, section 12: trauma 0.7,
   a 4-frame hitstop when the door is near you, a far-off kick is only a small rumble) and wake people.
9. **Performance** in `h_mansion` (the biggest room, many people and cameras doing line-of-sight
   checks every frame). Watch for slowdown.
10. **Room flow**: hideout -> map -> house -> results -> map ... -> mansion -> win screen;
    BUSTED -> R -> hideout; Esc quits. The timer should stop on results panels and in the hideout.
11. **Save file**: an old `save.json` from before this branch should still load (new fields get
    defaults). Best time appears only after winning a run.
12. **Your friend's rooms** (`tutorial`, `level1`-`level3`) should look and play exactly as before.
    In them you can't earn GHOST/SILENT, so rank B is the best there - that is on purpose.
13. **Route map (0.5)**: the map art is painted at runtime into a surface (`map_paint_surface` in
    `scr_map`); `tools/render_map.py` draws a close copy, but the real thing was never seen. Check
    pixel crispness (texfilter off), the burglar sprite next to the current stop, and that clicking
    still only works on lit stops. Each time the map opens, `o_map`'s Create logs the map, where
    you stand and the roads walked (`MAP JSON: ...` in the Output window, `map_debug_dump`): save
    that line to a file and `python3 tools/render_map.py --json file` draws that exact map. The
    glows and the vignette are drawn smooth (texfilter on); look for steps in the dark corners.
14. **Sounds (0.5)**: the sound assets were written as files, not imported in the IDE. Check they
    show up in the Asset Browser under Sounds and play (footsteps, doors, the night music). If the
    IDE complains about a sound's settings, open it in the Sound Editor and save it once.
15. **Searching people (0.5)**: watch for people walking into walls, getting stuck in doorways,
    or not finding their way back (they retrace their own steps, so they should always get home).
    A woken sleeper must lie down on his bed again, not next to it.
16. **Not done**: no gamepad support, no minimap, no volume menu. People search but never chase
    (they walk at 1.6 px per step, you walk at 3). No footprints in the snow (optional in
    ART_DIRECTION.md, left out: they would need their own floor-level drawer for correct depth).
17. **Additive cones and glyphs (0.5)**: cones use additive blending (`bm_add`) and edge lines with
    `draw_line_width_colour`; "!" and "?" are drawn pixel by pixel (`stealth_draw_glyph`). Check
    the cones are not too bright over a lamp's pool, and that the marks are crisp at 1x and 2x.
18. **Stealth balance under the new lighting (0.5)**: worked out on paper (section 8), not
    played. If guards feel quicker right next to floor lamps, that is the lamps' brighter core.
19. **Twists never seen running**: Power cut (darker ambients via `fusebox_cut(true)` at the
    first Step), Big score and Light sleepers were only checked by reading the code, and so were
    the 0.7 twists (Spare key, Hair trigger, Deadbolts, the double twists and the bane payout):
    `tools/twist_sim.py`, `tools/render_map.py --test` and `tools/reach.py --mod key|bolts` check
    the numbers and the rules, not the feel. See section 11's checklist.
20. **Bust debrief seconds (0.6)** are the time to fill an EMPTY eye meter at the moment of the
    bust (same light, distance and stance). If the meter was already half full, you were really
    caught quicker than it says. `tools/bust_sim.py` checks the numbers against section 8.
21. **Light words on the BUSTED screen (0.6)**: `bust_light_word` uses `stealth_light_band`, so
    the debrief and the shadow gem always use the same bands.
22. **First Night tips (0.6) were never seen running**: check their timing, that they fade in and
    out, and that the panel fits the longest tip ("They heard something ...").
23. **Built-in name clashes fixed by the runtime audit (0.8 QA)**: two names collided with
    GameMaker built-in variables. The checker cannot see this, and it could have crashed the game
    or silently broken it. (a) The route-map stop field `room` (the engine's current-room global)
    is now `rm` (`map_node` in scr_run, all of scr_map). The map debug dump still writes the
    JSON key `"room"` through `_row[$ "room"]`, so `tools/render_map.py` reads it unchanged.
    (b) `global.alarm` (the built-in `alarm` array name) is now `global.alarm_on` everywhere,
    including the two `variable_global_exists("alarm_on")` checks. On the first Run, check that
    choosing a house on the map enters that house, and that tripping an alarm shows the alarm
    HUD and plays the alarm music.

## 6. How the levels are built (and how to edit one)

The 2.5D rooms were **not drawn by hand** in the room editor: each one is built by a small
Python script that writes the room's `.yy` file. They now live in the repo, in `tools/`:

```
tools/
  gmyy.py          helpers that write GameMaker files (objects, scripts, rooms) + project check
  reach.py         path check: can every item/safe/fuse box/exit be reached? patrols clear of walls?
  render_room.py   draws a 2.5D room to a PNG (approximate, no GameMaker needed)
  burglar.py       the burglar's pixel art, used by render_room.py
  make_sounds.py   makes every sound effect and the music (WAVs) and registers them (0.5)
  search_sim.py    walks every person's search behaviour frame by frame in a room: never
                   inside a wall, always back home (0.5)
  rooms/           one script per room: test25, h_cottage, h_townhouse, h_apartment,
                   h_mansion, hideout, screens (map, shop, den, event)
  render_map.py    the route map: tests the map generator and draws maps to PNG (see its top)
```

GameMaker ignores the folder. You need Python 3 (plus `pip install numpy pillow` for `reach.py` /
`render_room.py`). Run everything **from the project folder** (the one with `test1.yyp`), with
GameMaker closed (or reload the project afterwards):

```
python3 tools/rooms/h_cottage.py                 # rebuild one room from its script
python3 tools/gmyy.py                            # must print "project files OK"
python3 tools/reach.py h_cottage                 # must print OK
python3 tools/render_room.py . h_cottage out.png --night   # look at out.png
python3 tools/search_sim.py h_cottage            # people's searches never get stuck (0.5)
python3 tools/make_sounds.py                     # rebuild all sounds (0.5)
```

The top of each room script is its README: a map of the rooms and the intended routes. Inside,
`r.rect('o_wall25', x1, y1, x2, y2, style=...)` places a wall's **foot** (walls are drawn 96 px
taller upwards), `r.stand('o_prop25', x, y, kind='sofa')` places furniture by where it stands,
`o_npc25` lines set people (`kind='sleeper' / 'talker' / 'patrol'`, routes, rhythms), and
`o_camera25`, `o_laser25`, `o_fusebox25`, `o_door25` (`locked=True, pins=3`), `o_safe`, `o_item`
set up security and loot. Change a number, re-run the script, re-run `reach.py`.

**Important:** re-running a script **overwrites** that room, so changes made in the room editor are
lost. Pick one way per room (it is fine to stop using the script and edit it only in the IDE).
`tutorial` and `level1`-`level3` have no scripts - they are your friend's, edit them in the IDE.

## 7. Tuning numbers (where the macros are)

All `#macro` lines sit at the top of their script, each with a comment:

| Script | What you can tune |
|---|---|
| `scr_stealth` | `STEALTH_VIEW_RANGE` 300 (how far people see), `STEALTH_VIEW_HALF` 35 (cone half-angle), `STEALTH_STEP_EVERY` 20, `STEALTH_STEP_RADIUS` 120, `STEALTH_STEP_LOUD` 0.25 (footsteps), `STEALTH_DRAIN` 0.003 (eye meter drain), `STEALTH_SNEAK_SEE` 0.35 (how fast you are spotted while sneaking) |
| `scr_stealth` (0.5) | `SEARCH_SPEED` 1.6, `SEARCH_BACK_SPEED` 1.2, `SEARCH_REACT` 0.5 s, `SEARCH_LOOK_TIME` 3 s, `SEARCH_STUCK_TIME` 1 s, `SEARCH_VIEW_EXTRA` 10 degrees, `SEARCH_CHECK_TIME` 1 s (opening a wardrobe), `COIN_START` 2, `COIN_RANGE` 160, `COIN_NOISE_RADIUS` 180, `COIN_TAP_FRAMES` 15 (shorter C press, ~0.25 s = quick throw), `COIN_AIM_MIN` 48 (shortest aimed throw), `COIN_AIM_TIME` 0.6 s (aim distance swing, each way), `COIN_COOLDOWN` 10 frames |
| `scr_audio` (0.5) | `AUDIO_NEAR` 120 / `AUDIO_FAR` 700 / `AUDIO_FAR_GAIN` 0.12 (how sounds fade with distance), `MUSIC_NIGHT_GAIN` 0.35, `MUSIC_DUCK` 0.3 (music under the alarm), `MUSIC_ALARM_GAIN` 0.45, `MUSIC_TENSE_GAIN` 0.4 (tension layer at full tension), `TENSION_SMOOTH` 0.03 (how fast the tension follows), `HEART_START` 0.55 (eye meter share where the heartbeat starts), `HEART_SLOW` 50 / `HEART_FAST` 22 (frames between beats), `HEART_GAIN_MIN` 0.5 / `HEART_GAIN_MAX` 0.9 (heartbeat volume) |
| `scr_security` | `ALARM_TIME` 10 s, `CAMERA_VIEW_HALF` 28, `FUSE_HOLD_TIME` 2 s, `FUSE_NOISE_RADIUS` 200, `LASER_WARN_TIME` 0.3 s |
| `scr_doors` | `DOOR_CREAK_RADIUS` 60, `DOOR_KICK_RADIUS` 400, `DOOR_KICK_LOUD` 1, `LOCK_MISS_RADIUS` 80, `LOCK_MISS_LOUD` 0.35, `SAFE_CRACK_TIME` 3 (seconds per pin to crack a safe by ear with no picks) |
| `scr_score` | `SCORE_SEEN_MIN` 0.02 (how much being seen counts), `SCORE_SPEEDY_SHARE` 0.5 / `SCORE_QUIET_SHARE` 0.25 (loot share the badges need), results panel timings; `house_par()` = par time per house |
| `scr_hideout` | `LOCK_ZONE_MAX` 0.33 (widest lockpick green zone with upgrades), `HIDEOUT_REP_PER_LEVEL` 4 (upgrade prices are in `o_hideout`'s Create event) |
| `scr_style25` | `S25` 2 (pixel size), `S25_WALL_H` 48 (wall height in art pixels), `S25_VIEW_W/H` 960x540 (camera), `S25_AMB_IN` / `S25_AMB_OUT` (the night light inside / outside, scr_night25) |
| `scr_run` | `BOSS_WIN_SHARE` 0.5 (mansion loot needed to win), `run_start()` (lockpicks: 3 + upgrades), `run_fence_cut()` (80% + 5% per upgrade), `run_start()` also sets `coins` (for the gameplay track) |
| `scr_map` | `map_build()` and friends: columns (5-6), stops per column, the stop mix in `map_roll_stop` (45% house / 18% shop / 22% event / 15% den), the rules in `map_kinds_ok` (3-4 houses and a shop on every path), twists in `map_roll_mods`. Change `tools/render_map.py` the same way and run `python3 tools/render_map.py --test 2000` |
| `o_shop` Create | `FENCE_PRICE` 400, `COINS_PRICE` 90, `TOWN_MAP_PRICE` 120 and the other shop prices; event costs are in `o_event`'s Create event |

Per-object settings (a guard's route and waits, a camera's sweep, a laser's on/off times, a door's
pins, a safe's value) are instance variables in the room: change them in the room script (or the
room editor's Variables / Creation Code). Player speed is `move_speed` in `o_player`'s Create
event; the 2.5D values are set in `style25_player_setup()` in `scr_style25`.

## 8. Stealth balance under the 0.5 lighting (worked out on paper)

How fast a person fills the eye meter (`stealth_see_rate` in `scr_stealth`, unchanged numbers):
rate per frame = (0.005 + 0.025 x close) x (0.35 + 0.65 x light) (x 0.35 when sneaking), where
`close` is 1 right in front of them and 0 at the end of the cone (300 px), and `light` comes from
`style25_light_at`. Before the art track (commit 18db042) the base light was 0.25 everywhere
(darkness 0.75) and lamps were centred at bulb height with a plain (1 - d/r)^2 falloff; now the base
is 0.283 indoors and 0.177 outdoors, lamp pools lie on the floor with radii x 0.85 and a brighter
core. The light values below were measured over every walkable floor point (8 px grid) of test25,
h_cottage, h_townhouse, h_apartment and h_mansion, old rooms with old lights vs new rooms with new
lights (dressed rooms have more lamps now). Seconds = time to fill an empty meter while seen:

| Where | light before -> now | 150 px away (walking) | 270 px away | 30 px away | 150 px, sneaking | change |
|---|---|---|---|---|---|---|
| Dark corridor (indoors, no lamp) | 0.250 -> 0.283 | 1.86 -> 1.78 s | 4.3 -> 4.2 s | 1.18 -> 1.14 s | 5.3 -> 5.1 s | 4% faster |
| Outside on the snow | 0.250 -> 0.177 | 1.86 -> 2.05 s | 4.3 -> 4.8 s | 1.18 -> 1.30 s | 5.3 -> 5.9 s | 9% slower |
| Typical lit room (mean of the lit floor) | 0.456 -> 0.436 | 1.47 -> 1.50 s | 3.4 -> 3.5 s | 0.94 -> 0.96 s | 4.2 -> 4.3 s | 2% slower |
| Brightest tenth of the lit floor | 0.663 -> 0.585 | 1.22 -> 1.30 s | 2.8 -> 3.0 s | 0.78 -> 0.83 s | 3.5 -> 3.7 s | 6% slower |
| Right at a floor lamp's foot | 0.478 -> 0.800 | 1.44 -> 1.09 s | 3.4 -> 2.6 s | 0.92 -> 0.70 s | 4.1 -> 3.1 s | 32% faster |
| Power cut, indoors (darkness 0.85) | 0.150 -> 0.170 | 2.13 -> 2.07 s | 5.0 -> 4.8 s | 1.35 -> 1.32 s | 6.1 -> 5.9 s | 3% faster |

("270 px" is close = 0.1, "30 px" is close = 0.9.) Other measures: the lit part of the indoor
floor (more than 0.05 above the base) shrank from 14.8% to 10.0%; indoor median light 0.250 ->
0.283, outdoor median 0.250 -> 0.177. Cameras use 0.6 + 0.4 x light, so they changed even less.

**Verdict: no tuning.** Almost everywhere spotting is within 10% of before (a bit quicker in dark
rooms, a bit slower outside and in lit rooms); only the small bright core at a lamp's foot (about
40 px round it, usually taken by the lamp and its furniture) is clearly quicker, which is what the
art wants (stand in the light = seen). The `STEALTH_*` constants are unchanged. The numbers come
from a throwaway script that copies `style25_light_at` (old and new) and reads the room files.

## 9. Coin aiming and the tension layer (0.6)

**Aiming a coin.** Tap C (shorter than `COIN_TAP_FRAMES`, 15 frames, about 0.25 s) and the coin flies the way you
face, as far as it goes - as before. Hold C and you aim: the burglar stands still (no footsteps,
WASD only turns them in 8 directions), the distance starts at `COIN_RANGE` (160 px), swings in to
`COIN_AIM_MIN` (48 px) and back out in `COIN_AIM_TIME` (0.6 s) each way, stopping 8 px before the
first wall or shut door. Time is NOT slowed down, and people can still spot you (sneaking with
Shift still counts). Let go of C to throw at the white cross. After a throw C rests for
`COIN_COOLDOWN` (10) frames. Hiding, starting to pick a lock, being busted or the results panel
cancel the aim without throwing.

**The earshot ring.** While aiming, 12 gold dots show the arc and a ring shows who would hear the
coin land. The hearing rule (`stealth_npc_would_hear`, also used by every other noise) is: a wall
or shut door on the line halves the reach. So a listener closer than R/2 (90 px) always hears it,
and one between R/2 and R (180 px) only with nothing in between. Along each of 48 directions the
ring therefore sits at max(R/2, how far a ray from the landing point gets before a wall) - which
is exactly where the rule flips. It is solid where it reaches the full 180 px and dashed where a
wall cuts it short. `python3 tools/coin_sim.py <rooms>` compares the ring with the rule on every
walkable 8 px point round 200 random landings per room (100% agreement in the five 2.5D houses).
The one thing the ring does not show is the "Light sleepers" twist (sleepers hear 1.5x as far);
the marks below do include it.

**The marks.** Everyone who would hear the coin gets an extra mark above their normal one: a
pulsing yellow "?" if they are up (they will come and look at the spot), an orange "z!" if they
are asleep (the coin would wake them up, and that costs the GHOST badge).

**The tension layer.** `mus_tense` is a second 48 s loop with the same beat and chords as
`mus_night` (muted bass pulse on every beat, a soft hat on the off-beats, a held high string
chord), started in step with it and mixed in by `global.tension` (0..1, `audio_tension` in
`scr_audio`). Tension aims at the biggest of: the eye meter x 1.4, 0.55 while anyone searches,
0.35 while anyone's "?" is more than half full, 1 while the alarm rings, and follows it by
`TENSION_SMOOTH` (3%) per step: 90% of the way in about 75 frames (1.25 s). The tense layer plays
at `MUSIC_TENSE_GAIN` x tension; the night music dips to (1 - 0.4 x tension) of its volume. During
the alarm the night music is ducked as before while the tense layer plays in full. Both stop when
you are busted, escape, the results panel opens, or in the flat rooms.

**The heartbeat.** Once the eye meter passes `HEART_START` (55%) a heartbeat plays: with
k = (meter - 0.55) / 0.4 (0..1), a beat every lerp(50, 22, k) frames (about 72 to 164 beats per
minute) at volume lerp(0.5, 0.9, k). The first beat comes the moment the meter crosses 55%.
Never while busted or with the results open.

**Check on the first real run:**
- Stem phase: sit in a house for a few minutes with the meter half full and listen for the bass
  pulse drifting off the night music's beat (the two loops are the same length to the sample, and
  the tense one jumps to the night one's position when it starts; Ogg looping may still drift).
- Aim feel: with no slow-down, is 0.6 s per swing too fast to land the cross where you want? Try
  `COIN_AIM_TIME` 0.8-1.0 if it feels twitchy. Is 15 frames (0.25 s) a good tap/hold split, and does the aim starting at full
  distance feel right?
- The heartbeat: too loud or too busy over the music? Lower `HEART_GAIN_MAX` or raise `HEART_FAST`.
- The ring and the marks must agree with what happens: throw at a spot where nobody is marked and
  check that nobody comes to look.

## 10. Crew Kit: run perks (0.7)

**The rules.** After a house's results panel is closed, a separate **CREW KIT** panel offers 2-3
perks for the rest of the run (the results panel is gone by then: the two are never on screen
together). Take one with **1-3** or a **left click**, or skip with **Enter**. Perks are small
changes to one number each; they last until the run ends and are gone when a new run starts
(R anywhere, also on the results or the draft panel, starts a fresh run with no perks). The
route map shows what you own under the cash line ("CREW" and one chip per perk). All of it is
in `scripts/scr_run` (the `perk_*` functions and `PERK_*` macros).

**The 10 perks** (key = the tag on the card and the map chip; blue tags are stealth perks):

| Tag | Name | What it does | Where |
|---|---|---|---|
| SOL | Soft Soles (stealth) | sneak at 60% speed instead of 50% (`PERK_SNEAK_SPEED` 0.6) | `o_player` Step (`perk_sneak_speed`) |
| EYE | Night Eyes (stealth) | people fill the eye meter x0.85 (`PERK_DARK_SEE`) while you stand in the DARK band (light < 0.22: outside on the snow, or a power cut; the shadow gem says DARK). Cameras are not affected | `stealth_see_rate_at` |
| RUB | Rubber Coins | coins fly 200 px (`PERK_COIN_RANGE`, normal 160) and are heard 240 px away (`PERK_COIN_RADIUS`, normal 180); the aim ring and marks follow | `player_coin_step`, `coins_step`, `coin_aim_update`, `coin_aim_draw` |
| PKT | Deep Pockets | +1 coin in every 2.5D house (3 instead of 2) | `perk_house_start` |
| EAR | Safe Ears | crack a safe by ear in 2 s per pin (`PERK_CRACK_TIME`, normal 3); the prompt and bar follow | `safe_crack_step`, `safe_crack_full` |
| STD | Steady Hands | the first missed pin in each house makes no noise (the pick still breaks) | `o_lockpick` Step (`perk_steady_use`) |
| WID | Wide Pick | lockpick green zone +0.04 (`PERK_ZONE_EXTRA`), the 0.33 cap rises by the same | `o_lockpick` Create |
| ROL | Pick Roll (instant) | +2 lockpicks at once (`PERK_PICKS`) | `perk_take` |
| FEN | Fence Friend (instant) | fence cut +5% at once (`PERK_CUT`, never over 100%); not offered once the cut is 100% | `perk_take` |
| FUS | Quick Fuse | a fuse box is cut in 1 s (progress counts `PERK_FUSE_SPEED` 2 per held step); the click noise is the same | `o_fusebox25` End Step |

**The offer.** Rolled the moment you reach a house's exit (`heist_complete`), shown after the
results. Rank S or A: 3 cards; B or C: 2; D (also an empty-handed exit): none. The boss house
never offers (the run ends there), and each map stop rolls at most once (`perk_nodes`). The
candidates are every perk you do not own, minus Fence Friend at a 100% cut, minus both stealth
perks once you own `PERK_STEALTH_MAX` (2) of them; they are shuffled and taken in order with at
most one stealth card per offer. A small pool just gives fewer cards (none = no draft). A house
started on its own (F5 in that room) sits on map stop 0, so it can show one draft.

**Keys and timings.** The draft ignores keys for `PERK_MIN_WAIT` (12) frames, so the key that
closed the results never picks. Enter skips only after `PERK_SKIP_WAIT` (30 frames, 0.5 s: the
"Enter: skip" hint is faint until then). E and Space do nothing on the draft, so mashing
"continue" can never pick or skip. Taking a perk plays the lock-open click and goes to the map.
R and Esc work as everywhere.

**Balance** (`python3 tools/perk_sim.py`): crossing a vision cone fills the eye meter by
(see rate) / (speed) per pixel. Sneaking is the baseline; one perk may not lower it by more than
20%, an allowed combination by more than 30%. 150 px from the watcher (`stealth_see_rate_at`),
move speed 3 px per frame:

| Move | DARK (0.177) meter/px x1000 | vs sneak | spot in | DIM (0.283) meter/px x1000 | vs sneak | spot in |
|---|---|---|---|---|---|---|
| walk | 2.713 | +43% | 2.0 s | 3.115 | +43% | 1.8 s |
| sneak | 1.899 | - | 5.9 s | 2.180 | - | 5.1 s |
| sneak + Soft Soles | 1.582 | -17% | 5.9 s | 1.817 | -17% | 5.1 s |
| sneak + Night Eyes | 1.614 | -15% | 6.9 s | 2.180 | 0% | 5.1 s |
| sneak + both | 1.345 | -29% | 6.9 s | 1.817 | -17% | 5.1 s |

Soft Soles does not change how long you can stand in a cone, only how fast you get across it;
Night Eyes only works in the dark. The sim also rolls 20000 random runs (4 houses, ranks S..D):
every perk is offered about equally (8-10% of the cards; Fence Friend a little less, as it is
dropped at a 100% cut) and no run ever owns more than 2 stealth perks.
`python3 tools/coin_sim.py <houses> --range 200 --radius 240` checks the wider Rubber Coins ring
(100% agreement with the hearing rule in all four houses).

**Check on the first real run:**
- The draft appears after the results panel, not over it, and alone on the screen.
- The key that closed the results does not pick a card; mashing E or Space does nothing.
- Enter skips only after about 0.5 s (the "Enter: skip" hint brightens then).
- 1, 2, 3 (only as many as there are cards) and a click take the card; the hovered card lifts
  and gets a gold frame.
- R on the draft starts a fresh run with no perks (the map shows no CREW chips).
- No draft after the mansion, after an empty-handed exit (rank D), or a second time from the same stop.
- Deep Pockets: the next 2.5D house starts with 3 coins.
- Rubber Coins: the aim ring is wider (240 px) and the coin flies further.
- Quick Fuse: the fuse box bar fills in 1 s.
- Safe Ears: "Hold: crack by ear (N s)" shows 2 s per pin.
- Pick Roll / Fence Friend: lockpicks +2 on the map header at once; the next house sells for 5% more.
- The owned tags show on the route map under the cash line.

## 11. Boons and banes (0.7)

Twists used to be (almost) all upsides, so the route choice was "take the diamond". Now they come
in two colours. A **boon** (gold diamond) helps you; a **bane** (red diamond) makes the house
harder and **pays more**. Every twist uses systems that were already in the game.

**The six twists** (ids in `node.modifier`; where they can appear = `map_mod_valid` in `scr_map`):

| Twist | Kind | What it does | Where |
|---|---|---|---|
| Power cut (`power`) | boon | fuse box already off: cameras, lasers and lamps dead, darker | townhouse, penthouse |
| Big score (`big`) | boon | every item and safe worth 1.5x | cottage, townhouse, penthouse |
| Spare key (`key`) | boon | the locked door with the fewest pins (ties: leftmost, then topmost) is unlocked: no padlock, E opens it with the normal creak. Cottage: bedroom (2 pins); townhouse: bedroom (x 832); penthouse: closet (x 560) | cottage, townhouse, penthouse |
| Light sleepers (`light`) | bane | sleepers hear you from 1.5x as far | cottage, townhouse, penthouse |
| Hair trigger (`trigger`) | bane | the alarm gives `TWIST_TRIGGER_ALARM` = 6 s instead of 10 (5 s from Notoriety N3 on; the N5 Mansion keeps its 12 s floor, see section 15); cameras fill the eye meter x`TWIST_TRIGGER_SEE` = 1.25 faster (25%) | townhouse, penthouse (a camera or a laser) |
| Deadbolts (`bolts`) | bane | every locked door: +1 pin, and a bolt: the first F kick only says BOLTED! (as loud as a kick, shakes, counts as a kick, sets the alarm off in front of a camera), the second kick opens it | cottage, townhouse, penthouse |

Never the tutorial, never the mansion (the boss house is always the same).

**Rolling** (`map_roll_mods`): one roll r per eligible house. From column `TWIST_DOUBLE_COL` (3) on,
r < `TWIST_DOUBLE_CHANCE` (0.15) = a **double**: one boon + one bane (never Power cut + Hair
trigger: the power cut kills the cameras and lasers, so the bane would do nothing; and never Spare
key + Deadbolts in the cottage: its only locked door is the one the key opens, so no door would be
left to bolt - the townhouse and penthouse have 2 locked doors, so the pair is real there. Today the
cottage only stands in column 1, so this is a guard for later maps). Otherwise
r < `TWIST_CHANCE` (0.55) = one twist, boon or bane 50/50. Never two boons, never two banes. On the
very first run (`global.save.runs == 0`) column 1 never gets a bane. `node.modifier` is "" (none)
or an array, boon first: `["big"]`, `["light"]`, `["key", "bolts"]`; everything reads it through
`map_mods_of`. In the house the list is `global.house_mods` (`house_mod_is("bolts")`);
`global.house_mod` (the first id) is only kept for old code.

**The payout** (`house_rate` in `scr_score`): a house with a bane, rated rank B or better
(`TWIST_BANE_RANK` = 2 badges), pays `round(cash x TWIST_BANE_CASH)` (+30%) more and
`TWIST_BANE_REP` (+1) more REP, on top of the rank's own bonus. Below rank B the bane pays nothing
extra. `global.results` gets `bane`, `bane_bonus`, `bane_rep`; the results panel shows
"Bane bonus +$X  +1 REP" (drawn by the results-drama track).

**How it looks.** On the map: one diamond per twist after the name (gold boon, red
`TWIST_BANE_COLOUR` bane). The hover panel has one "Title: text" line per twist (bane titles red)
and, for a bane house, a gold line "Risky: +30% cash, +1 REP at rank B or better"; it grows with
its lines and stays on the screen. In the house: one line per twist under the house name
(y 232, 272), red for a bane, gold for a boon, with the same fade as the name.

**Macros** (top of `scr_map`): `TWIST_CHANCE` 0.55, `TWIST_DOUBLE_CHANCE` 0.15, `TWIST_DOUBLE_COL` 3,
`TWIST_BANE_CASH` 0.3, `TWIST_BANE_REP` 1, `TWIST_BANE_RANK` 2, `TWIST_TRIGGER_ALARM` 6,
`TWIST_TRIGGER_SEE` 1.25, `TWIST_BANE_COLOUR` (235, 64, 52).

**Tools.**
- `python3 tools/render_map.py --test 300` (and `--first-run`): checks every twist is valid for its
  room, nothing on the tutorial or the mansion, doubles only from column 3 and always boon + bane,
  never power + trigger, key + bolts only in a house with 2+ locked doors (not the cottage), no bane
  in column 1 on the first run. 5000 maps: 54.9% of eligible houses
  have a twist, 49.7% of single twists are banes, 15.4% of houses from column 3 are doubles.
  `--render N --scouted --hover K` draws the red diamonds and the multi-line panel.
- `python3 tools/reach.py h_cottage h_townhouse h_apartment --mod key` / `--mod bolts`: the room with
  the twist applied (key: prints the door it unlocks; skipped in the mansion). All OK. Note: with the
  Spare key in the cottage, the Necklace ($250) can be grabbed through the bedroom wall - that was
  already so once the bedroom lock is picked (room layout, printed as a NOTE).
  `--mod key+bolts` applies the double (key first): OK in the townhouse and penthouse (1 door left
  to bolt); a problem in the cottage (nothing left to bolt), which is why it never rolls there.
- `python3 tools/twist_sim.py`: the tables below, the locked doors left after the Spare key per house
  (cottage 1 -> 0, townhouse 2 -> 1, penthouse 2 -> 1; 4000 column-3 doubles each: never key + bolts
  in the cottage), and 20000 rolled maps. Exit 1 on a failure.

Bane payout (extra cash / extra REP):

| Rank | cash $0 | cash $1000 | cash $4000 |
|---|---|---|---|
| S, A, B | +$0 +1 REP | +$300 +1 REP | +$1200 +1 REP |
| C, D | nothing | nothing | nothing |

Hair trigger, seconds for one camera to fill an empty eye meter (`camera_see_rate`):

| light | close 0.1 | close 0.5 | close 0.9 |
|---|---|---|---|
| 0.283 (dark) | 3.12 s -> 2.49 s | 1.34 s -> 1.07 s | 0.85 s -> 0.68 s |
| 0.585 (lit) | 2.66 s -> 2.13 s | 1.14 s -> 0.91 s | 0.73 s -> 0.58 s |

20000 maps: 2.18 bane houses per map; at rank B+ with all the loot a bane house pays about $1390
extra on average (cottage ~$540, townhouse ~$1410, penthouse ~$1690).

**Check on the first real run:**
- [ ] Map: red diamonds for banes, gold for boons, two diamonds only from column 3; the hover panel
      has one line per twist (red bane titles) and the gold "Risky: ..." line on a bane house, and
      never leaves the screen (try a stop on the far right and one at the top).
- [ ] The mansion never has a twist; the tutorial never has one; the first run's first house has
      no red diamond.
- [ ] Spare key: the chosen door has no padlock, E opens it with the normal creak (no lockpick game).
- [ ] Deadbolts: the lockpick game says one pin more ("Pin 1 of 3" on the cottage bedroom). The
      first F says BOLTED!, is loud (sleepers wake up) and shakes the screen; the door stays shut;
      the second F opens it. The results say "You kicked 2 doors in" and SILENT / GHOST are lost.
- [ ] Hair trigger: the alarm panel counts down from 6; cameras fill the meter noticeably faster;
      a bust by the police says "you have 6 s" in the debrief.
- [ ] Results: the bane line "Bane bonus +$X  +1 REP" shows only at rank B or better, and the cash
      and REP really go up by that much.
- [ ] The twist lines under the house name: one per twist, red for a bane, fading with the name.
- [ ] Empty bane house: leave a red-diamond house without taking anything; it is rank D (every
      badge is lost), and the results panel shows no bane line (no bane cash, no bane REP).
- [ ] Balance: is +30% / +1 REP enough to make a red diamond tempting? A bane house left empty is
      rank D (every badge is lost), so it pays no bane bonus and no bane REP.

## 12. Results drama, impact juice and guard tells (0.7)

Three things that make the big moments land. None of them changes what anybody sees or hears,
or how fast anything happens in a house - it is all presentation.

**A. The results panel is now a short show** (about 2.1 s, `scr_score`): the TIME and LOOT numbers
tally up from 0 with rising ticks, the four badges STAMP down one by one (a got badge thumps and
shakes the panel, a missed one lands with a dull thud and its red cross slides in from the right),
then the rank letter falls onto the panel from 3x and slams down: the panel clock holds for 6
frames, a boom, a big shake and a white flash. S rank adds 70 gold and white confetti squares and
a rising fanfare; D rank a sad trombone. Then "+N REP" and the bonus cash count up.
The first E / Space / Enter (after the usual 20 frames) skips straight to the end (no tick or
stamp is played again; the slam is heard once, quieter, if it had not been yet; S still gets its
confetti); the next press goes on. The open jingle `snd_results` is now a 0.4 s cash-drawer
"ching", over before the first stamp lands.

Timeline (from `python3 tools/results_sim.py`; t = the panel's clock, real = game frames):

| part        | t      | real frames | what you see / hear                                   |
|-------------|--------|-------------|-------------------------------------------------------|
| tally       | 0-36   | 0-36        | TIME and LOOT count up, 12 ticks (pitch 0.9 -> 1.3); at 36 TIME turns green + a high tick if within par |
| stamp 1-4   | 40-46, 54-60, 68-74, 82-88 | same | badge lands 1.6x -> 1x; got: thump + 6 px shake, missed: thud + 2 px |
| slam        | 96-104 | 96-104      | rank letter falls 3x -> 1x                             |
| impact hold | 104    | 104-110     | clock holds 6 frames; boom, 14 px shake, white flash 0.35 (12 frames); S confetti + fanfare, D trombone |
| count       | 104-119| 110-125     | "+N REP", "Bonus +$X" (and the bane bonus line, 0.7 twists) count up |
| ALL_SHOWN   | 120    | 126 (2.10 s)| "Press E, Space or Enter to continue"                  |

Macros (top of `scr_score`): `RESULTS_TALLY_TIME` 36, `RESULTS_POP_FIRST` 40, `RESULTS_POP_EVERY` 14,
`RESULTS_STAMP_TIME` 6, `RESULTS_SLAM_TIME` 8, `RESULTS_SLAM_HOLD` 6, `RESULTS_COUNT_TIME` 15,
`RESULTS_FLASH_TIME` 12, `RESULTS_FLASH_ALPHA` 0.35, `RESULTS_MIN_WAIT` 20, `RESULTS_TICK_EVERY` 3,
`RESULTS_TICK_LOW` / `HIGH` / `PAR` 0.9 / 1.3 / 1.6, `RESULTS_SHAKE_GOT` / `MISS` / `SLAM` 6 / 2 / 14,
`RESULTS_SHAKE_DECAY` 0.6, `RESULTS_CROSS_SLIDE` 60, `RESULTS_CONFETTI` 70, `RESULTS_CONFETTI_LIFE` 90,
`RESULTS_CONFETTI_GRAVITY` 0.25, `RESULTS_SKIP_SLAM_GAIN` 0.6.
New sounds (`tools/make_sounds.py`): `snd_tally_tick`, `snd_stamp_good`, `snd_stamp_bad`,
`snd_rank_slam`, `snd_rank_s`, `snd_rank_d`; `snd_results` regenerated shorter.

**B. Impact juice in the houses** (new script `scr_juice`). Big moments add *trauma* (0..1); the
camera shakes by 14 px x trauma squared, in whole art pixels (never blurry), and trauma drains
0.03 per frame (a full 1.0 is gone in 34 frames). Hits far from the burglar are scaled down with
the same distance fall-off as the sounds (full within 120 px, 0.12 at 700 px), so a kick across
the house is only a rumble. A *hitstop* freezes the burglar, the people and the eye meter / alarm
countdown for a few frames - only when the hit is close (distance gain >= 0.5). The speedrun
timer keeps counting during a freeze on purpose (it is never a free pause); cameras and lasers
keep their own clocks (3-5 frames). A *flash* is a full-screen colour fading over 10 frames.

| event                          | trauma | hitstop | flash            | shake next to you |
|--------------------------------|--------|---------|------------------|-------------------|
| door kicked in                 | 0.7    | 4       | -                | 6 px, 23 frames   |
| alarm starts                   | 0.5    | -       | 0.3 laser red    | 4 px, 16 frames   |
| fuse box cut                   | 0.35   | 3       | 0.5 black        | 2 px, 11 frames   |
| safe opened (pick or by ear)   | 0.25   | -       | 0.15 gold        | under 1 art px    |
| locked door picked open        | 0.12   | -       | -                | under 1 art px    |
| first "!" of the house         | 0.3    | 5       | -                | 2 px, 10 frames   |
| BUSTED                         | 1.0    | -       | 0.5 red          | 14 px, 33 frames  |
| anything writing `o_world25.shake = 6` | 0.43 | - | -              | 2 px              |

Macros: `JUICE_SHAKE_MAX` 14, `JUICE_DECAY` 0.03, `JUICE_FLASH_TIME` 10, `JUICE_FREEZE_MIN_GAIN` 0.5.
**Save file:** `screen_shake` (0..1, default 1) multiplies all trauma; `"screen_shake": 0` in
save.json turns shaking off (flashes stay). It is a setting, not progress (an old save without it
is not treated as a new player).

**C. Guard tells** (only drawing and sound - cones, timings, hearing and blind spots are exactly
as before; `python3 tools/search_sim.py <rooms> --timeline` checks the windows and that the tell
code never writes `view_target`):
- *Footfall rings*: the 3 nearest walking people within 420 px of you leave a thin blue ring
  (70 px) every 26 frames, fainter (0.25 instead of 0.5) with a wall between you; the nearest 2
  also play a quiet, lower footstep. Nobody hears these: they are not noises.
- *Talker glance*: 0.6 s before a talker glances, the "..." bubble turns into a yellow arrow
  pointing where they will look; it ends on the frame the glance starts.
- *Patrol turn*: in the last 0.5 s of a wait at a route point, a yellow arrow points to the next
  point; it ends on the frame they walk on.
- *Camera turn*: in the last 0.4 s of a camera's wait at either end (only if it waits longer
  than that), the edges of its cone blink (twice as bright 4 frames, normal 4).
Macros (`scr_juice`): `NPC_STEP_RING_EVERY` 26, `NPC_STEP_RING_R` 70, `NPC_RING_NEAR` 420,
`NPC_RING_MAX` 3, `NPC_STEP_SFX_MAX` 2, `NPC_STEP_PITCH` 0.85, `TELL_TIME` 0.6,
`PATROL_TELL_TIME` 0.5, `CAMERA_TELL_TIME` 0.4.

**Check on the first real run:**
- Results: the whole sequence feels quick (about 2 s), one press skips to the end, the second press
  continues; the confetti stops the moment the panel closes; the stamps are readable while they
  land; the cash "ching" does not clash with the first stamp or the tally ticks.
- Juice: kick, alarm, fuse, safe, first "!" and BUSTED each feel different; a kick far away is a
  small rumble, not a jolt; the shake is always crisp (whole pixels, no blur); during a hitstop
  the eye meter and the alarm countdown never move; `screen_shake: 0` in save.json stops the shake.
- Tells: footfall rings through a wall are fainter; the talker arrow appears about 0.6 s before the
  glance; a camera's edges blink just before it turns; a patrol's arrow shows before it walks on.

## 13. Knuckle knock and guard thoughts (0.8)

**The knuckle knock (Q).** The "pull" half of the coin: a coin sends people AWAY to where it lands,
a knock calls them TO you. Stand next to a wall or a shut door in a house, face it, and press Q:
everyone awake within `KNOCK_RADIUS` (110 px, half of that = 55 px through a wall or shut door)
gets a full "?" at once (`KNOCK_LOUD` 1) and comes to look at the spot where you stood (the normal
search: turn, walk there, look round, walk back). Then slip away into the dark, round a corner or
into a wardrobe and let them walk past. It is free and unlimited, but after a knock Q rests for
`KNOCK_COOLDOWN` (180 frames, 3 s). Sleepers lying down never hear it (`stealth_noise(...,
_awake_only = true)`), so a knock never wakes anyone and never costs the GHOST badge. A sleeper
who is already up does hear it.
- "Next to a wall": a line from the middle of the burglar's feet box the way they face, as long as
  half the feet box in that direction plus `KNOCK_REACH` (18 px), touches a wall (`o_wall25`) or a
  shut door (`o_door25`; open doors have no collision box). Furniture (`o_prop25`) never counts.
- Tap Q (shorter than `KNOCK_TAP_FRAMES` = `COIN_TAP_FRAMES`, 15 frames): the knock happens when
  you let go. Any movement key while Q is held calls the knock off (no knock, no cooldown), so let
  go of the movement keys before you press Q. A Q tapped during a hitstop is kept for the first
  Step after it (`knock_buffer`, like C and E).
- Hold Q (15 frames or more): the preview. The burglar's earshot ring (the same code as the coin's,
  `stealth_earshot_ring_draw`: solid at the full 110 px, dashed where a wall cuts it to 55 px), a
  small white dot where you knock, and a pulsing yellow "?" over everyone who would come
  (`stealth_preview_hears`, the same list the coin uses; never an orange "z!", sleepers cannot hear
  it). Let go to knock. Any movement key while the preview shows calls the knock off (no knock,
  no cooldown) instead of moving.
- No knock: in the hideout, outside a house, during the alarm, while aiming or holding a coin,
  while hiding, and for `KNOCK_LOCK_BLOCK` (10) frames after a lockpick or the hideout menu was
  open - so the Q that gives up the lockpick (or closes the menu) never knocks on the same frame.
- HUD: under the coins panel a 40 x 4 px pip: dim white when Q is ready, gold filling up over the
  3 s cooldown. Hidden during the alarm. The cooldown counts down at the top of o_player's Step,
  before every exit, so it runs on while you hide in a wardrobe, pick a lock or sit in a hitstop.
- First runs (`runs < TIP_RUNS`): a small "Q Knock" prompt over the burglar while a knock is
  possible, the burglar stands still (no movement key held: a movement key calls the knock off,
  so pushing into a wall shows no prompt) and nothing else (loot, door, wardrobe) is in reach, and
  the First Night tip knock: "Stand still by a wall and press Q: knock to call someone over. Then
  slip away or hide." the first time you
  stand at a wall with someone awake who does not see you within 165 px (1.5 x `KNOCK_RADIUS`).
- Sound: `snd_knock` (two dull wood taps 0.11 s apart, 0.25 s), made by `tools/make_sounds.py`,
  which also makes `snd_exhale` (0.45 s breath out) for another 0.8 feature.

| Macro (`scr_stealth`) | Value | What it does |
| --- | --- | --- |
| `KNOCK_RADIUS` | 110 | how far a knock is heard (room px); half through a wall or shut door |
| `KNOCK_LOUD` | 1 | how much a knock fills an awake listener's "?" (1 = full: they come at once) |
| `KNOCK_COOLDOWN` | 180 | frames between two knocks (3 s) |
| `KNOCK_REACH` | 18 | room px past the edge of the feet box (the way you face) the wall may be |
| `KNOCK_TAP_FRAMES` | `COIN_TAP_FRAMES` (15) | a shorter Q press is a tap; longer shows the preview |
| `KNOCK_LOCK_BLOCK` | 10 | frames Q is ignored after a lockpick or the hideout menu was open |

**Guard thoughts (drawing only: nothing people see, hear or do changes).** All three are drawn
by `o_stealth25` (Draw, after the sound rings), and none during the alarm.
- **Last-known ghost:** when someone loses sight of you, a flat orange burglar silhouette (your
  standing frame, facing the way you faced) stays where they last saw you, pulsing between about
  0.25 and 0.45 alpha. It stays while their search of that spot is on ("turn", "go", "look",
  "check"), fades over `GHOST_FADE` (20) frames once it ends or a sound sends them elsewhere, and
  is gone at once when they see you again. Ghosts of several people less than `GHOST_SAME` (8 px)
  apart are drawn once. (`ghost_*` in `o_npc25`, set in its Step; `npc_ghost_draw` in `scr_juice`.)
- **Noise pin:** a 5 x 5 art px yellow diamond (alpha `PIN_ALPHA` 0.6) with a small "?" above it
  on the spot someone heard a sound and is going to check (`search_kind` "noise", while they turn,
  walk there and look round). Searches by sight show the ghost instead. (`npc_noise_pin_draw`.)
- **Intent line:** marching yellow dots (2 x 2 art px, every `INTENT_DOT_GAP` 14 px, moving
  towards the spot at `INTENT_SPEED` 0.5 px per frame) from the feet of a searcher who is turning
  or walking ("turn", "go") to where they are heading. Only for searchers within `NPC_RING_NEAR`
  (420 px) of you. Alpha `INTENT_ALPHA` 0.45, or `INTENT_ALPHA_WALL` 0.2 with a wall or shut door
  between you and them. (`npc_intent_draw`.)

| Macro (`scr_juice`) | Value |
| --- | --- |
| `GHOST_FADE` | 20 frames |
| `GHOST_SAME` | 8 px |
| `INTENT_DOT_GAP` | 14 px |
| `INTENT_SPEED` | 0.5 px per frame |
| `INTENT_ALPHA` / `INTENT_ALPHA_WALL` | 0.45 / 0.2 |
| `PIN_ALPHA` | 0.6 |

**Sim results (0.8).**
- `python3 tools/coin_sim.py h_cottage h_townhouse h_apartment h_mansion test25 --radius 180`: the
  ring agrees with the hearing rule on 100.00% of the points in all five rooms. With `--radius 110`
  (the knock's ring, same code): 100.00% in all five as well.
- `--knock` (every walkable point whose feet box is within 8 px of a wall face; listeners at their
  start spots / anywhere on a patrol's round): average awake people called per knock: cottage 0.00
  (0% of the wall spots reach someone; 4% at some point of the patrol's round), townhouse 0.03 (3%; 9%),
  apartment 0.01 (1%; 9%), mansion 0.00 (0%; 8%), test25 0.01 (1%; 5%). Sleepers counted: 0 everywhere, also with the light-sleeper x1.5 on. The
  check works the GML order (half through a wall, then the awake-only 0, then x1.5) and reports
  what the awake-only rule removed at a light house: cottage 51, townhouse 53, apartment 49,
  mansion 160, test25 7 sleeper hearings, so the rule is doing real work.
  So the knock is a short-range tool: you have to be near someone (one room, about 110 px) to call
  them, which keeps it from pulling the whole house.
- `python3 tools/search_sim.py h_cottage h_townhouse h_apartment h_mansion --timeline`: OK. Its
  read-only check now also covers `npc_ghost_draw`, `npc_noise_pin_draw` and `npc_intent_draw`
  (no writes except locals, no `view_target`), and checks that the ghost lines in `o_npc25` Step
  assign only `ghost_*` names and locals.

**Check on the first real run.**
- The knock is heard through a wall only up to 55 px (half of 110).
- A sleeper never wakes from a knock (the GHOST badge stays).
- The ghost appears where you broke line of sight and disappears the moment they see you again.
- The intent dots are not cluttered in the mansion (several searchers at once).
- Closing the lockpick with Q never knocks, even standing at the locked door.
- No knock (and no pip) during the alarm.
- The orange ghost really is a flat silhouette (`gpu_set_fog`) and not a tinted burglar.

## 14. Fence orders and close calls (0.8)

Two small reasons to play a solved house differently. Neither adds a room, an asset or a sound file.

**A. Fence Orders** (`scr_map`, the section at the end of the file; `house_rate` in `scr_score`)
- About half the route houses (cottage, townhouse, penthouse; never the tutorial or the mansion)
  carry an ORDER: the fence wants one named item that is already in that house. It is rolled with
  the map (`map_roll_orders`, right after the twists) and is ALWAYS shown, Town map or not:
  a small gold crate after the twist diamonds on the stop's label, and a gold line in the hover
  panel: `ORDER: Necklace  +$450 bounty, +1 REP` (the panel now also opens for a house with an
  order and no twist).
- In the house the ordered item glows twice as strong as other loot and sends out a 2 px gold
  ring every 40 frames (20 frames to grow and fade). An ordered safe sends out the ring while it is
  shut; once opened, the dropped loot (same name) glints instead. A 5th HUD chip `OR` (right of SP)
  has a gold frame while the order is open and turns solid gold once the item is in your bag.
  It can never be lost.
- Getting out with it (any item of that name picked up in this house) pays the bounty and
  +1 REP **at any rank** (busting never reaches the results). Bounty = the item's base value,
  at most $800; Big score does not raise it.
- Results panel: `Order filled +$450  +1 REP` under the bane line (counting up with the REP),
  or a dim `Order missed: Necklace`. No line when the house had no order.

Item tables (`map_order_items`; only items the generators in `tools/rooms/*.py` place; things next
to a sleeper are picked twice as often):

| House | Item (weight) | Base value | Bounty |
|-------|---------------|-----------:|-------:|
| Cottage | Watch (2, by the sleeper) | $400 | $400 |
| | Laptop (1) | $600 | $600 |
| | Necklace (1) | $250 | $250 |
| Townhouse | Necklace (2, by the sleeper) | $450 | $450 |
| | Laptop (1) | $700 | $700 |
| | Camera (1) | $250 | $250 |
| | Gold coins (1, safe) | $1,800 | $800 |
| Penthouse | Watch (2, by the sleeper) | $450 | $450 |
| | Necklace (1) | $500 | $500 |
| | Earrings (1) | $250 | $250 |
| | Tablet (1) | $300 | $300 |
| | Cash stash (1, safe) | $2,000 | $800 |

Payout per house (every filled order is +1 REP):

| House | Average bounty of an order | Expected per visit (50% have one) |
|-------|---------------------------:|----------------------------------:|
| Cottage | $413 | ~$206 + 0.5 REP |
| Townhouse | $530 | ~$265 + 0.5 REP |
| Penthouse | $458 | ~$229 + 0.5 REP |

Macros (top of `scr_map`): `ORDER_CHANCE` 0.5, `ORDER_MAX` 800, `ORDER_REP` 1, `ORDER_GLINT_EVERY` 40.

**B. Close calls** (`nerve_step` in `scr_score`, run at the end of `o_stealth25`'s End Step)
- BRUSH: an awake person who does NOT see you passes within 40 px (box centres) with no wall or
  shut door between; or, while you hide in a wardrobe, a searcher (`look` / `check`) comes within
  56 px. A searcher who saw you climb into THAT wardrobe is never a close call (they are coming
  to open it: a bust, not a near miss). A brush pays when you two PART (`global.house.brush_near`
  remembers who is inside the range), and only if that person still does not see you: standing
  next to someone pays nothing until you separate, and someone who walks on into you (a touch
  grab) busts you with no close call first. Once per person per 240 frames (4 s). The cooldown
  lives in `global.house.brush`; the people are only read, never written.
- SHAKE-OFF: the eye meter reaches 0.7 and drains back to 0.1 with no alarm. Not while you hide
  and a searcher is hunting YOUR wardrobe (it saw you climb in; the meter drains in ~217 frames,
  the bust takes 240+): the shake-off waits, armed, and pays only if that searcher gives up while
  the meter is still at 0.1. If it finds you, there is no close call.
- Each close call: a white `CLOSE CALL` popup above the burglar's head (box_y2 - 46 - 20; the
  first-runs `Q Knock` prompt hides while it rises), an exhale (the sneak step until another
  0.8 track adds `snd_exhale`), the tension music dips by up to 0.25 for 1 s (the alarm cancels a
  dip still fading), and a heartbeat cue: if the heart is beating (eye meter above 0.55, usual for
  a brush while someone half-saw you) its next beat is skipped; if it is not (always after a
  shake-off, which ends at 0.1, and after most brushes) ONE soft beat plays at once, then silence
  ("ba-dum ... nothing"). The cue lasts at most 60 frames and never skips a later, unrelated beat.
  At most one popup per 30 frames.
- Pays $25 each, at most 4 per house, at the exit. Past the cap a close call does nothing at all
  (no popup, sound, dip or heartbeat cue), since it pays nothing. Results: `Nerve x3 +$75` in the left column
  under the badges. A brush never touches `house.seen`, so it never costs GHOST. Nothing happens
  while the alarm rings or once you are busted (the alarm also cancels a shake-off in progress).

Macros (`scr_score`, close-calls section): `NERVE_BRUSH_DIST` 40, `NERVE_HIDE_DIST` 56,
`NERVE_COOLDOWN` 240, `NERVE_SHAKE_HI` 0.7, `NERVE_SHAKE_LO` 0.1, `NERVE_MAX` 4, `NERVE_CASH` 25,
`NERVE_RELIEF` 0.25, `NERVE_RELIEF_TIME` 60, `NERVE_POP_GAP` 30.

**Sims and tools**
- `python3 tools/render_map.py --test 2000`: orders on 50.3% of 13,487 eligible houses (45-55%
  asserted), average bounty $475, the per-room picks follow the weights (cottage Watch 48%,
  townhouse Necklace 41%, penthouse Watch 32%); `--first-run` 50.2%. It also fails when the Python
  table, `map_order_items` in scr_map.gml and the room generators disagree (name or value).
- `python3 tools/reach.py <room> --order NAME`: every table entry is reachable; walking distance
  from the start: cottage Watch 1224 px (1 lock), Laptop 1368 (1 lock), Necklace 1144; townhouse
  Necklace 1288, Laptop 1304 (1 lock), Camera 1584, Gold coins 1360 (1 lock); penthouse Watch 1872,
  Necklace 1984, Earrings 936, Tablet 1480, Cash stash 2144.
- `python3 tools/nerve_sim.py`: eye meter 0 -> 0.75 -> 0.05 gives 1, 0 -> 0.65 -> 0 gives 0,
  0.8 -> 0.5 -> 0.8 -> 0.05 gives 1, an alarm half way gives 0; the same person passing 3 times in
  4 s gives 1, 6 people give the cap of 4 (all 6 still pop); while hidden, a searcher whose
  `search_wardrobe` is your wardrobe gives 0 (one checking elsewhere gives 1); nerve_step writes
  nothing on o_npc25; a shake-off 0.75 -> 0.05 while a searcher hunts your wardrobe gives 0, and 1
  once the hunt ends after the drain.
- `python3 tools/results_sim.py`: the right-column lines (500, 550, 596, 636), the nerve line (660)
  and the Press E prompt (py1 + 710) never overlap with the longest texts.

**Check on the first real run:**
- the crate glyph is readable next to the twist diamonds;
- the hover line appears even without a twist;
- the order glint stands out and is not confused with the in-reach glow;
- an order in a safe glints on the safe, then on the dropped loot (the safe's ring is drawn in its
  Draw event, under the night lighting: check it is still visible in a dark room);
- the OR chip fills on pickup;
- the results lines count up;
- a close call pops when a patrol brushes past, and never through a wall;
- the heartbeat cue: after a shake-off (meter back at 0.1) one soft beat, then silence; after a
  brush with the meter above 0.55 the next beat is missed; it never misses a beat seconds later;
- hiding: a searcher opening the wardrobe they saw you enter gives NO close call before the bust
  (neither a brush nor a shake-off as the meter drains); if they give up, the shake-off pays then;
- it never fires during the alarm;
- the nerve cap of 4 holds, and a 5th near miss shows no popup;
- a brush pops as the person moves away from you, not as they come close; walking into someone
  (touch bust) shows no CLOSE CALL first.

## 15. Notoriety and the gentle first nights (0.8)

**A. The notoriety ladder.** After your first win there is something to chase: an opt-in ladder of
harder runs, N0 (the normal game) to N5. Every level keeps the ones below it and pulls a lever that
already exists, so there is no new system to learn - only less slack.

| level | what changes (cumulative) | where (macro / function) |
|---|---|---|
| N0 | the normal game | - |
| N1 | more twists: 75% of the houses instead of 55%, doubles from column 2 instead of 3 | `NOTORIETY_TWIST_CHANCE` 0.75, `NOTORIETY_DOUBLE_COL` 2; `map_twist_chance`, `map_double_col` (scr_map) |
| N2 | one lockpick less at the start (never below 1), one free coin less per house (taken before Deep Pockets adds its coin) | `notoriety_picks` / `run_start`, `perk_house_start` (scr_run) |
| N3 | the alarm gives 8 s instead of 10 (Hair trigger: 5 instead of 6); the Mansion stays at its floor, 12 s at every level (see D) | `NOTORIETY_ALARM_CUT` 2, `NOTORIETY_TRIGGER_CUT` 1, `NOTORIETY_ALARM_FLOOR` 12; `notoriety_alarm_time` (scr_run), read by `security_alarm_time` (scr_security) |
| N4 | the fence pays 10% less (never below 60%); Fence Friend still adds 5% | `NOTORIETY_CUT` 0.1, `NOTORIETY_CUT_FLOOR` 0.6; `run_start_cut` (scr_run) |
| N5 | the Mansion always has the Hair trigger (red diamond on the map; cameras +25%; the bane pays +30% at rank B+). Its alarm stays at the 12 s floor: only the camera rate gets harsher | special case in `map_roll_mods` (scr_map); `map_mod_valid` is unchanged |

- **Unlock**: a won run at your top level unlocks the next one (`notoriety_unlock`, called by
  `run_end`). The first ever win unlocks N1. `global.save.notoriety_max` holds the top level.
- **Choosing**: the planning board shows a `NOTORIETY  < 2 >` row (only once N1 is unlocked).
  Left / Right (or A / D) pick 0 .. the top level, with a pin click; it is saved each time the
  level changes (`hideout_notoriety_step`), so quitting from the hideout keeps it. Under it, in red, what the level changes, e.g.
  "More twists, 1 pick and 1 coin less, alarm 8 s (Mansion 12 s)  |  Win pays +45% and +3 REP". The "Next run:"
  line shows the lower picks and fence cut. `run_start` sets `global.run.notoriety` =
  clamp(`notoriety_pick`, 0, `notoriety_max`); `notoriety()` reads it (0 when there is no run).
- **Payout**: a win pays the cash x (1 + `NOTORIETY_PAY` 0.15 x N): x1.15 at N1 ... x1.75 at N5,
  and +N REP. Giving up and busts keep a quarter, with no bonus.
- **Best per level**: `global.save.best_by_notoriety` = { "2": seconds } keeps the best won time of
  each level (`score_check_best`); `best_time` stays the best of all. The planning board and the
  stash show "Best 3:12.45 (N2)" for the picked level when it has one, else the overall best.
- **Screens**: the route map header has a red "N3" chip after the coins. The end screens stamp
  "NOTORIETY 3  x1.45 payout" in red (just "NOTORIETY 3" when the run was not won), next to
  "NEW BEST!" (or "NEW N3 BEST!"), and after an unlocking win a gold line "Notoriety 4 unlocked!
  Pick it on the planning board". To fit above "Press R" (escaped) and the next-unlock bar
  (BUSTED), the reputation line moves from +44 to +40 and the stamp row from +92 to +76 whenever a
  stamp or the unlock line is shown; the unlock line sits at +106 (`end_screen_stats`).
- **Save**: `notoriety_max: 0, notoriety_pick: 0, best_by_notoriety: {}` are new defaults; old saves
  merge as before and these fields are not part of the old-save "has progress" rule.

**B. Gentle first nights.** `map_gentle_run()` is true while `global.save.runs < TIP_RUNS` (3) at
N0. Then:
- a house rolled in column 2 is always the Townhouse, and the Penthouse only comes from column 3
  (`map_roll_stop`); column 1 is unchanged (the very first run: cottages only);
- no bane in columns 1-2 (`map_roll_mods`; doubles always hold a bane, and at N0 they only start
  at column 3 anyway).
`map_kinds_ok` still wants both middle houses on the map, so this only moves the Penthouse later.

**C. Tool output.**
- `python3 tools/render_map.py --test 2000 --runs K --notoriety N` (new flags; `--first-run` is
  `--runs 0`) checks: the Mansion has no twist except exactly `['trigger']` at N5; gentle maps have
  only the Townhouse in column 2, no Penthouse before column 3 and no bane in columns 1-2; at N1+
  about 75% of the houses have a twist and doubles appear in column 2 (about 400 per 2000 maps).
  All 9 combinations of runs 0 / 1 / 3 and N0 / 1 / 5 pass, 0 seeds need the fixed map.
- Build retries (5-column maps, 2000 seeds): `map_roll_kinds` calls per map 22.6 gentle vs 22.3
  normal (+1.3%), `map_build` tries 1.018 vs 1.015. 6-column maps: 10.6 vs 9.2. No rule had to be
  relaxed.
- `python3 tools/twist_sim.py`: alarm rows per level (houses 10/6 -> 8/5 from N3, Mansion 12 at
  every level; it checks the Mansion alarm never grows from one level to the next) and rolled maps at N0 / N1 / N5 (55.0% / 75.1% twisted, 32% / 44% bane houses).
- `python3 tools/notoriety_sim.py`: the ladder table, the unlock rule, and the Mansion escape check
  on reach.py's walk grid (3 px per frame, doors open, lasers passable). The walk from the vault
  (Diamonds) to the exit is 1592 px = **8.84 s**: 88% of the normal 10 s alarm, 111% of N3's 8 s,
  177% of N3+N5's 5 s. 8.84 / 0.8 = 11.06, so **`NOTORIETY_ALARM_FLOOR` = 12 s**. The floor holds in the
  Mansion at EVERY level, N0 included (max(alarm, 12) = 12 s, 74% walk): the normal 10 s was
  already under the 80% rule (88%), and a floor only from N3 on would have made the harder levels
  give MORE time than N0. So the Mansion alarm is 12 s from N0 to N5 (2 s more than before 0.8);
  the N3 alarm cut only bites in the other houses, and the N5 trigger only makes the Mansion's
  cameras faster. `notoriety_sim.py` fails if the Mansion alarm at level N is longer than at
  N-1. The
  Townhouse safe is 7.45 s from the exit (93% of 8 s), the Penthouse safe 10.83 s (already more
  than the normal 10 s); there is no floor there.

**Check on the first real run:**
- the notoriety selector only appears on the planning board after a win;
- Left / Right never buys an upgrade (and 1-3 still do), the arrows dim at 0 and at the top level;
- an N2 house starts with 1 coin (2 with Deep Pockets), and the run with one lockpick less;
- the alarm panel counts down from 8 (5 with the Hair trigger) at N3+, and from 12 in the Mansion
  at every level (N0 too);
- the N5 Mansion has a red diamond on the map from the start;
- the end screen shows the "NOTORIETY N" stamp and, after a win at your top level, the unlock line,
  all above "Press R" (also with NEW BEST! on the same screen);
- the first three runs never show the Penthouse in column 2;
- the Hair trigger line ("Alarm gives N s") matches the alarm panel: 6 s at N0-N2, 5 s at N3+ in
  the house banner and on the map hover; in the house the banner reads `security_alarm_time()`, so
  the N5 Mansion banner says 12 s. `map_mod_text(_mod, _alarm_s = -1)` works this out when
  `_alarm_s` is left out (in a house: `security_alarm_time()`; on the map: a non-Mansion trigger
  house at this run's level).
- the route-map hover panel on the N5 Mansion says 12 s like the house: `map_draw_mod_panel`
  passes `notoriety_alarm_time(notoriety(), true, _node.room == h_mansion)` to both
  `map_mod_text` calls (fixed in QA 4).

Have fun, and good luck staying unseen!


## 16. Lights Out: lamp switches (0.9)

Light is now something the burglar changes. Killing a lamp gives a dark lane AND sends a
predictable visitor into that light about 1.5 s later (0.75 s before anyone notices, then the walk).
All the code is in the "lamp switches" section of `scr_security`, plus `npc_notice_step` /
`npc_relight_step` in `scr_stealth`.

**The verb.** Stand next to a switchable lamp and the prompt reads **E Lamp off** (or **E Lamp on**
when it is off). Switchable = an `o_prop25` / `o_decor25` floor lamp, table lamp or wall sconce
whose light runs on the mains and does not flicker (`lamp_switchable`). Street lamps, the
Christmas tree, the TV, fires and candles never are. Floor and table lamps are reached like a safe
(the nearest point of their foot box, 52 px); a wall sconce like the fuse box (only from the floor
in front of / below its wall). Off: the pool goes dark at once (intensity and `power_now` 0, so the
light map, the bulb halo and the glowing shade all go out), a soft low click plays (`snd_pin_click`
at pitch 0.7) and a small sound ring shows its reach. On: back to full, a slightly higher click
(pitch 0.8), no noise. A wardrobe you could hide in wins over a lamp unless the lamp is strictly
closer, so a lamp never takes "E Hide" away. A lamp cannot be switched again for `LAMP_SWITCH_GAP` frames (no strobe
spam). The first time, a First Night tip explains the lure.

**The click.** `LAMP_CLICK_RADIUS` 50 px, `LAMP_CLICK_LOUD` 0.25: someone awake standing right
next to the lamp gets a quarter "?", nobody further away hears anything, sleepers never do (it is an
awake-only noise and never wakes anyone).

**Who notices, and when.** Anyone awake with open eyes who is not searching, not staring at the
burglar and not about to react to a full "?" (`npc_notice_step`, run at the end of
`stealth_npc_routine`). The lamp must have been off for more than `LAMP_NOTICE_DELAY` (45 frames,
0.75 s), be within `STEALTH_VIEW_RANGE` (300 px), inside their cone (35 deg each side) and not
behind a wall, shut door or furniture (`lamp_line_blocked`). All of this is measured to the lamp's
**floor point** (`lamp_seen_x` / `lamp_seen_y`): the pool, but never above the front edge of the
lamp's foot or of the nightstand / table it stands on, and pushed out of any wall foot or furniture
it still lies in. Many table lamps stand against a wall and their pool lies inside (or even north
of) that wall's foot; the floor point is in the lamp's own room, so the room on the other side of
the wall never sees it. Walls are never skipped by the sight line (only the lamp's own furniture
and what the eye stands in). The nearest such lamp is theirs: "Hm?", a "lamp" search to that
floor point. Only one person takes a lamp (`noticed`). Sleepers lying down never notice; a
sleeper who got up can, while their eyes are open. During the alarm nobody notices (everyone is
hunting you); a lamp switched off during the alarm is simply noticed later.

**The relight.** At the lamp (within `LAMP_RELIGHT_REACH` 64 px of its floor point, with no wall
or shut door on the line between: nobody relights through a wall) they stand facing
the lamp for `LAMP_RELIGHT_WAIT` (60 frames, 1 s), switch it on, then do the normal 3 s look-around
in the bright pool and walk home. After a relight the lamp is locked for 3 x `LAMP_SWITCH_GAP`
(1.5 s) so you cannot kill it again on the same frame. If they see you on the way, the usual
staring / "sight" search wins and the lamp errand is dropped. A noise (coin, knock) redirects them
and drops the errand too. A dropped errand frees the lamp (`lamp_errand_drop`: `noticed` false,
`dark_t` 0), so after a fresh 0.75 s someone who sees it comes for it again: a coin cannot keep a
reachable lamp dark for good. The same happens if a search ends early with the errand still open.

**Free darkness.** If they cannot get there (a locked door, a wall: they give up on the way, get
stuck, take too long, or stop too far away / behind a wall) or you switched the lamp back on first,
they just look around. Only in these cases the lamp stays "noticed", so it stays dark for free
until you switch it again (switching off resets `noticed`).

**Power cut.** With the fuse box cut (by you or the "Power cut" twist) every mains lamp is out
anyway: no lamp prompt, nobody relights anything (`lamp_power_out`).

**The pin.** A "lamp" search shows the usual yellow diamond on the spot, but with a tiny light bulb
(3 x 3 art px glass on a 1 x 2 stem, dark outline) instead of the "?", so you learn why someone is
walking over.

| macro (scr_security) | value | meaning |
|---|---|---|
| `LAMP_CLICK_RADIUS` | 50 | room px the click reaches (awake people only) |
| `LAMP_CLICK_LOUD` | 0.25 | how much the click fills a listener's "?" |
| `LAMP_NOTICE_DELAY` | 45 | frames a lamp must be dark before someone who sees it notices |
| `LAMP_SWITCH_GAP` | 30 | frames before the same lamp can be switched again (x3 after a relight) |
| `LAMP_RELIGHT_REACH` | 64 | room px from the pool's middle: close enough to switch it on |
| `LAMP_RELIGHT_WAIT` | 60 | frames standing at the lamp before it comes back on |

State lives on the lamp's `o_light25` (Create): `lamp_off`, `dark_t`, `noticed`, `switch_t`,
`lamp_full`; on `o_npc25` (Create): `search_lamp`, `relight_t`. The counters run in `o_light25`
Step (`lamp_step`), paused with the game and during hitstops.

**`python3 tools/light_bands.py --lamps-off`** (every switchable lamp off at once):

```
room         lamps  LIT+BRIGHT before   after    drop
test25           4               4.0%    2.6%   33.4%
h_cottage        5               4.9%    2.7%   44.2%
h_townhouse     12               4.9%    2.3%   53.9%
h_apartment      9               5.3%    2.8%   46.7%
h_mansion       12               5.8%    3.5%   39.6%
```

The brief expected a drop of at least 2/3: it is 33-54%. What stays lit is not switchable on
purpose: fireplaces, the TV, candles, lit outside windows, and the lights placed in the room editor
(e.g. the townhouse hall light and porch light). DARK + DIM goes up by about 1-3 points per house;
the real gain is local: a single floor lamp turns about 310-380 floor cells (8 px) to a darker band,
a table lamp about 70-145, a wall sconce 60-100 (`tools/lamp_sim.py`).

**`python3 tools/lamp_sim.py`** (who notices from their routine, and whether they get there):

```
house        lamps  noticed  relightable
test25           4        3            3
h_cottage        5        0            0
h_townhouse     12        3            3
h_apartment      9        2            2
h_mansion       12        2            2
```

(After the floor-point fix. Before it, four table lamps (two in h_townhouse, two in h_apartment)
were "seen" and relit from the corridor through the wall they stand against; those no longer
count, while lamps on nightstands seen from their own room now do. lamp_sim also fails if a floor point lies inside a
wall: none does.)

Every noticed lamp in these houses is also relit (each search reaches the floor point, 7-12 s there
and home, no wall overlaps). Most noticers are patrols walking towards the lamp, who see it at the
far end of their 300 px range (the mansion's two are table lamps on nightstands seen by the lower
corridor patrols). **The cottage has no lamp that anyone notices from its routine:** its only awake
person patrols a short up/down route far from every lamp. There, switching lamps off is free
darkness unless a woken sleeper or a searcher passes by and sees it. Furniture was not moved (no room changes were in scope).

**Check these first**
- The relight pose next to furniture clusters: people walk to the floor just in front of the lamp
  (or of the nightstand under a table lamp) and relight from there (within 64 px, no wall between). Watch for
  someone facing the lamp from an odd side or standing inside a cluster of chairs.
- The prompt fighting other prompts: a lamp next to a door or a safe competes by distance (the
  closest wins). A wardrobe always beats a lamp unless the lamp is strictly closer:
  player_find_use measures the nearest wardrobe the burglar could hide in (player_find_hide's
  rule) and drops every lamp that is not nearer than it, so "E Hide" is never taken away by a
  lamp standing beside the wardrobe. Check that a lamp on a nightstand next to a wardrobe still
  shows "E Lamp off" from the lamp's own side, and that the swap between the two prompts as you
  walk past does not flicker.
- Repeated luring feeling too strong: off - wait - they come - they relight - off again is a
  reliable way to pull a patrol off its route every ~12 s. If it feels cheap, raise
  `LAMP_NOTICE_DELAY` or make a relit lamp stay locked longer (3 x `LAMP_SWITCH_GAP`).
- The lamp tip shows on the first switch-off; the "They heard something" search tip may follow
  right after, the first time someone comes over for a lamp.

## 17. Close shaves: the slip window and the tumblers (0.9)

Two pieces of feel. **HEY!**: the first time in a house that a person fills the eye meter you get
0.6 s to break line of sight before the bust. **Tumblers**: the lockpick gets a PERFECT band, a
tumbler row, a rising click per pin and a FLAWLESS popup. Code: `slip_*` section in
`scripts/scr_score` (after `nerve_close_call`), `o_npc25` Step (the freeze), `o_stealth25`
Step_2 / Draw / Draw GUI, `audio_heartbeat` / `audio_tension`, `bust_slip_line` in `scr_game`,
`o_lockpick` (all events), `LOCK_*` next to `LOCK_ZONE_MAX` in `scr_hideout`.

### The slip window: who can slip, and when not

| Full eye meter because ...                                      | What happens |
|-----------------------------------------------------------------|--------------|
| a person saw you, first time this house, no camera on you, no alarm | **HEY!** window opens (0.6 s; 0.9 s on a gentle first night) |
| a person, but this house's slip is already used                 | BUSTED at once |
| a security camera filled it                                     | BUSTED at once |
| a person filled it while a camera also sees you that frame      | BUSTED at once |
| the alarm is ringing                                            | BUSTED at once |
| walked into someone awake (touch), seen climbing into a wardrobe, the police | BUSTED as before (other `stealth_bust` calls: never slip) |
| inside the window, you climb into a wardrobe while the frozen watcher or anyone else sees you | no slip: still "in sight" (they saw where you went), BUSTED when the window runs out |
| the meter fills while you are picking a lock                    | the window opens and the lockpick panel closes at once (the pick is lost, as on Q), so you can move; E on the lock does not reopen it until the window is over (`o_lockpick` Create checks `slip_open`, no pick used) |

In the window:
- the watcher (the person seeing you quickest that frame) **freezes**: no routine, no search, no walking,
  eyes locked on you, a pulsing red **"!!"** over the head. Other people keep moving and looking.
- the screen edge glows red, the eye meter bar blinks white / red, a sharp sting (`snd_alert` at pitch
  1.3), a red jolt (no hitstop: every frame counts), the heart races (HEART_FAST = 22 frames, gain 0.9)
  and the tension music goes to full.
- **out of sight** = nobody sees you: no person with `seeing` and no camera with `seeing` (cameras
  still count as sight lines once the window is open). Behind a wall, a shut door, out of range, out
  of the cone, or inside a wardrobe all count (nobody can see a hidden burglar) - except a wardrobe
anyone saw you climb into - the frozen watcher or a second person who is not frozen
(`slip_hide_was_seen` checks every person's `search_wardrobe`): that stays "in sight", or you would
get SLIPPED! and then a hiding bust when they open it. You need
  **6 frames in a row** (SLIP_CLEAR) out of sight.
- slipped: **SLIPPED!** popup (white with a red tint), the eye meter drops to **0.8** (SLIP_RESUME),
  the watcher starts a sight search where it last saw you (orange ghost there) and it is a **close
  call** ($25 through the usual count and the cap of 4; past the cap the popup still shows, no pay).
  The shake-off latch is disarmed and held while the meter drains from 0.8, so the same escape
  never pays twice. Seen again (meter above 0.8) re-arms it: a later drain is a new shake-off.
- not out of sight in time: BUSTED when the window runs out.

| Macro | Value | Meaning |
|---|---|---|
| SLIP_WINDOW | 36 | frames (0.6 s) of the window |
| SLIP_WINDOW_GENTLE | 54 | frames (0.9 s) on a gentle first night (`map_gentle_run`) |
| SLIP_CLEAR | 6 | frames in a row out of every sight line |
| SLIP_RESUME | 0.8 | the eye meter after a slip |

**SLIP pip**: a 10 x 10 diamond at the right end of the eye meter (inside its panel, left of the
lockpicks panel; the meter bar is 30 px shorter in a house to make room), "SLIP" under it at 14 px.
Gold = available, grey with a red slash = used. Not shown outside a house.

**Debrief**: o_game draws exactly two debrief lines, so on a person's "spotted" bust the slip note
goes in front of the "what if" on the gold second line (the advice is kept):
- the window ran out: `You had 0.6 s and stayed in sight.  Sneaking in an unlit spot: 5.1 s`
- the slip was already used: `Your slip was already used.  Sneaking right there: 5.1 s`
(0.9 s on a gentle first night; with no faster "what if" the short `Wait in the dark for a look-away.`
follows the note.) `tools/bust_sim.py` checks every combination fits the panel at 24 px (widest
~910 of 920 px). Camera busts keep their own two lines.

`python3 tools/slip_sim.py` (a port of `slip_step` with a per-frame sight table; real output):

```
== a person fills the meter
   ok      out of sight for 6 frames from frame 20: slipped on frame 25, busted None
   ok      ... the eye meter is 0.800 right after (want 0.8)
   ok      ... the watcher starts a sight search: [('watcher', 'sight')]
   ok      ... and it is one close call: 1
   ok      ... the heart races in the window: every beat 22 frames apart at gain 0.9
   ok      seen for the whole window: busted on frame 36 (want 36)
   ok      out of sight only 5 frames: busted on frame 36
   ok      the latest escape: out of sight from frame 31 slips on frame 36
   ok      ... one frame later (from frame 32) is BUSTED on frame 36
   ok      picking a lock when the window opens: the panel closes at once, so you can walk off (slipped on frame 16)
   ok      climbing into a wardrobe nobody saw counts as out of sight: slipped on frame 16
== no slip
   ok      climbing into a wardrobe while the frozen watcher looks: no slip, busted on frame 36 (want 36), 0 close calls
   ok      climbing into a wardrobe while a second (not frozen) person looks: no slip, busted on frame 36 (want 36), 0 close calls
   ok      ... (asking only the frozen watcher would have shown SLIPPED! on frame 16, then a hiding bust)
   ok      a camera fills the meter: busted on frame 0 (want 0, no window)
   ok      a person fills it with a camera on you too: busted on frame 0
   ok      the alarm rings: busted on frame 0
   ok      a second full meter in the same house: busted on frame 0
   ok      a camera turns onto you inside the window: it counts as sight (busted on frame 36)
== gentle first nights
   ok      gentle run: a 54-frame window, busted on frame 54
== the close call is paid once
   ok      slip, then the meter drains to 0.01 (past NERVE_SHAKE_LO): 1 close call(s), want 1
   ok      without the slip hold the same drain would pay a second one: 2
   ok      slip, a second look (meter climbs past 0.8 but stays below 1) then a drain: 2 close calls, want 2
== how far you get in the window
   normal window 36 frames (0.60 s): walking 108 px (93 px before you must be out of sight), sneaking 54 px (65 px with Soft Soles)
   gentle window 54 frames (0.90 s): walking 162 px (147 px before you must be out of sight), sneaking 81 px (97 px with Soft Soles)
   ok      walking covers ~108 px in the normal window: 108 px
```

So you have about **93 px of walking** (a bit under 3 floor tiles) to reach a corner, a doorway or a
wardrobe; sneaking gets you only half as far. `tools/nerve_sim.py` has the slip rule too (one close
call for slip + drain; a slip past the cap still shows its popup).

### Tumblers (o_lockpick)

Same rules as before (zone, picks, miss noise, Steady Hands); new feel:
- **PERFECT band**: the middle 34 % (LOCK_PERFECT_SHARE) of the green zone, drawn as a gold strip
  4 px tall on the bar's centre line. A perfect hit speeds the needle up x1.1 (LOCK_SPEEDUP_PERFECT)
  instead of x1.2, so perfect play keeps the next pins easier.
- **Tumbler row** above the bar: one 12 x 40 pin per lock pin, 20 px apart. Dark grey until set,
  then it springs up 16 px over 6 frames (ease-out): gold for perfect, white for good.
- **Pitch ladder**: the click rises 0.1 per pin (1.0, 1.1, 1.2 ...); a perfect one +0.05 and a quiet
  high bell (the click at pitch 2.0, gain 0.35), and "PERFECT" pops 22 px above the bar (fades in 20 frames).
- **Miss**: the panel jolts 10 px sideways (x0.6 per frame) and the lockpicks number is red for 20 frames.
- **Last pin**: the lock opens at once, as before. All pins perfect: a gold **FLAWLESS** popup over
  the door / safe. (`lock_open` already plays the door / safe sound, so no extra sound; the
  "hold" beat was dropped so a door never stays shut while people walk: LOCK_OPEN_HOLD is unused.)

`python3 tools/lock_sim.py` (frames the needle spends in the PERFECT band / the whole zone, per pin; real output):

```
== base zone 0.18: PERFECT band 0.0612 of the bar
   4 pin(s)  all-perfect  band/zone frames per pin: 5.1/15.0  4.6/13.6  4.2/12.4  3.8/11.3
             all-good     band/zone frames per pin: 5.1/15.0  4.2/12.5  3.5/10.4  3.0/8.7
   ok      base zone 0.18: the PERFECT band is 3.83 frames at its narrowest (pin 4 of 4, all-perfect; want >= 2)
== widest zone 0.37 (LOCK_ZONE_MAX + Wide Pick): PERFECT band 0.1258 of the bar
   4 pin(s)  all-perfect  band/zone frames per pin: 10.5/30.8  9.5/28.0  8.7/25.5  7.9/23.2
             all-good     band/zone frames per pin: 10.5/30.8  8.7/25.7  7.3/21.4  6.1/17.8
   ok      widest zone 0.37 (LOCK_ZONE_MAX + Wide Pick): the PERFECT band is 7.88 frames at its narrowest (pin 4 of 4, all-perfect; want >= 2)
== the port, played
   ok      ... the speed curve is today's 0.012 x 1.2^n: 0.0120, 0.0144, 0.0173, 0.0207, 0.0249
      speeds: 0.0120, 0.0132, 0.0145, 0.0160, 0.0176
```

### Check these first

1. **Does 0.6 s feel fair or like a free pass?** About 93 px of walking. Try it in a lit room with a
   guard 150 px away and in a corridor next to a door. If it is a free pass, try SLIP_WINDOW 30 or
   SLIP_CLEAR 8; if it never works, 42.
2. **Does the frozen watcher read clearly?** The red "!!" sits 6 px above the head; while the watcher
   still sees you its own single "!" (Draw End) shows between the two. Is it clear WHO froze, and
   that the red screen edge means "move now"?
3. **Can a slip chain into a touch bust?** The watcher is frozen, but other people keep walking. Slip
   past a second person and walk into them: that must still be a touch bust (it is, by design). Also
   check that a frozen watcher you are standing right next to cannot be walked through.
4. **Is the PERFECT band readable at pin 4?** 3.8 frames at the base zone (0.06 s). Is the gold strip
   visible on the green, and does a perfect hit feel different from a good one (click, bell, pin colour)?
5. The meter after a slip is 0.8: one more look of ~0.3 s busts you (the slip is used). Too harsh?

## 18. Out the door and the big score (0.9)

Two small feel passes on the two best moments of a heist: getting out, and taking something big.
Numbers in `scr_run` (`GETAWAY_*`, `BY_A_HAIR_CASH`) and at the end of `scr_juice` (`LOOT_*`).
`tools/getaway_sim.py` checks the timing, the stamps, the tiers and the HUD layout.

**The getaway beat (frame by frame).** Touching a house's exit (not the hideout's front door) calls
`heist_getaway_begin` instead of `heist_complete`:
- frame F (the touch): `global.getaway_t = 40` (`GETAWAY_TIME`, 0.67 s). A small white jolt
  (`juice_hit` trauma 0.3, flash 0.25, **no** hitstop), the siren is cut dead (`music_stop("siren", 0)`),
  `snd_door_slam`, and for BY A HAIR one last heartbeat at `HEART_GAIN_MAX`. The stamp is chosen now.
- frames F+1 .. F+40: o_game's `getaway_step` counts down (not during a hitstop, and not on the touch
  frame itself, so the beat is 40 whole frames). The burglar slides 24 room px (`GETAWAY_SLIDE`) the
  way they faced, easing out, and fades out over the first 20 frames (`GETAWAY_FADE`). The stamp lands
  1.6x -> 1x in 6 frames at the middle of the screen (y 300, 40 px, dark outline) and fades in the
  last 8. The night and tension music fade out (the usual 1.2 s fade), so the slam rings in silence.
- frame F+40: `heist_complete` -> the results panel, the same as before. The Mansion too (then
  `heist_leave` -> the end screen as before).

**What freezes.** `stealth_paused()` is true during the beat, so nobody can see or bust you: the eye
meter, the alarm countdown, people, cameras, lasers, coins and fuse boxes all stop, and the heartbeat /
tension layer stop with it (`audio_tension_allowed`). The o_stealth25 HUD (eye meter, chips, loot bar)
is hidden like on the results panel, except a HOUSE CLEARED / BIG SCORE stamp that was up at the
touch: o_game's Draw GUI keeps it on screen, frozen, until the results (`loot_stamp_draw`). `score_timer_running()` is false, so the run timer stops at the
touch: house_rate's time, par and SPEEDY are judged at the touch (sim: the timer does not move in the
40 frames). The player cannot move, steal, throw or knock (`if (getaway_active()) exit;` right after
the results exit in o_player Step). R or Esc during the beat first finish the house (`heist_complete`:
the loot is sold and banked, the house rated) and then restart / quit as on the results panel, so in the
Mansion they count as won when the big score was taken (`run_boss_won` reads the results). Touching the
exit again does nothing (`heist_getaway_begin` returns while a beat or the results are up). The flat
rooms (`tutorial`, `level1`-`level3`) get no beat: there `heist_getaway_begin` calls `heist_complete`
at once, as before.

**The stamp table** (`getaway_stamp`; seconds rounded down to one decimal):

| seen | alarm at the exit | alarm left | stamp | pays |
|---|---|---|---|---|
| no | no | - | GHOSTED OUT (white) | - |
| yes | no | - | CLEAN GETAWAY (green) | - |
| any | yes | under 1.5 s | BY A HAIR  0.8 s (red) | +$40 |
| any | yes | 1.5 s or more | ESCAPED  4.2 s TO SPARE (red) | - |

1.49 s is BY A HAIR ("1.4 s", +$40), 1.5 s is ESCAPED. "seen" is `global.house.seen` (the GHOST rule).
The **BY A HAIR pay** (`BY_A_HAIR_CASH` = $40) is added in `house_rate` like the close calls, and the
results panel's left column shows "Spare 0.8 s" (red) under the Nerve line whenever the alarm rang,
with "+$40 by a hair" (gold, counting up) when it paid. The Nerve line moved up 12 px (660 -> 648) to
make room; `results_sim.py` checks the lines against the badges and "Press E".

**Loot tiers** (`loot_pickup_fx`, run by o_player instead of the old popup + `snd_pickup`):
- small (under $400): `snd_pickup` at pitch 1.12, the usual 16 px popup;
- mid ($400 - $999): `snd_pickup` at pitch 1.0, a 20 px popup, 3 gold 2x2 art-px sparks;
- big ($1000 and up): a 4-frame hitstop with trauma 0.2 and a faint gold flash, `snd_big_score`,
  a 30 px popup that lives 70 frames, 6 sparks;
- the Fence Order's item: the popup reads "ORDER  +$450" (the bounty), the OR chip slams 1.6x -> 1x
  in a gold ring, and `snd_stamp_good` plays (on top of its value tier).

Per house (room files, before any twist scales the values; `getaway_sim.py`):

| house | small | mid | big | the big ones |
|---|---|---|---|---|
| Cottage | 4 | 2 | 0 | - |
| Townhouse | 4 | 3 | 1 | Gold coins $1800 (safe) |
| Penthouse | 6 | 4 | 1 | Cash stash $2000 (safe) |
| Mansion | 4 | 6 | 4 | Diamonds $10000 (vault), Gold bars $1500, Gold coins $1200, Necklace $1200 |
| Test House | 0 | 3 | 1 | Jewels $2500 (safe) |

**The loot bar.** The fill eases to the new share (1/20 of the way per frame) with a 2 px white
leading edge while it moves. When the share passes half (the SPEEDY tick) the bar flashes white for
8 frames (`LOOT_WIN_FLASH`) with a tally tick at pitch 1.3, once per house. At 100% a gold
**HOUSE CLEARED** stamp lands under the chip message line (x 24, y 290, 60 frames, trauma 0.1). In the
Mansion the half tick is the gold **WIN** tick at `BOSS_WIN_SHARE` (a tiny "WIN" inside the bar);
passing it stamps **BIG SCORE - GET OUT** (gold, 90 frames): from here on getting out is a won run
(`run_boss_won`). The two stamps share one slot: if one pickup crosses both (the Mansion's Diamonds
taken last: everything else is only 47.7%), HOUSE CLEARED waits until BIG SCORE has run its 90 frames
(getaway_sim 5b checks both orders). Its state is in `global.loot_bar`, restarted when the house's start time (or the
HUD instance) changes, so house_start was not touched. `getaway_sim.py` lists every HUD rectangle
(loot panel, bar, WIN label, chips, OR slam ring, chip message, SPEEDY countdown, both stamps at 1.6x,
the getaway stamp) and fails on any overlap.

**Two new sounds** (`tools/make_sounds.py` was rerun; every older wav came out byte-identical):
- `snd_door_slam` (0.35 s): a low-passed noise thump with a 120-140 Hz body, no attack, gone in
  about 60 ms, then a short metallic latch click at 0.18 s;
- `snd_big_score` (0.6 s): six falling bell tones (1568, 1319, 1175, 988, 880, 784 Hz) 70 ms apart,
  each a sine with its 2nd harmonic and an exponential decay.

**Check these first:**
- Does the silence land? The siren is cut on the touch, the music fades over 1.2 s, so the slam
  should be the loudest thing in the room. If the night music's fade feels too slow, the beat may
  need its own shorter fade.
- Can anything bust you during the 0.67 s? It should not (stealth_paused); watch a guard who is
  one frame from a full eye meter, and the alarm at 0.1 s left (BY A HAIR, not BUSTED).
- The double hitstop: a big pickup (4 frames) right as a chip is lost or someone spots you: does
  it feel like one hit or a stutter?
- Is the HUD readable with the stamps: HOUSE CLEARED / BIG SCORE under the chip message, the OR slam
  next to the SP chip and its countdown, the getaway stamp over the room-name banner area.
- The burglar slides the way they FACED at the exit: walking into a side exit looks right, backing
  into one slides the wrong way.

## 19. Big fish and the trophy trail (1.0)

**What it is.** Every map now tries to have one headline decision. On 60% of the maps
(`BIGFISH_CHANCE`) one house is the **BIG FISH**: a hard house that is the only reliable way to grow
your Crew Kit mid-run. It is always opt-in: the route always has a road to the Mansion that skips it,
so it is a real fork (rob it, or play it safe).
- **Where:** a townhouse or a penthouse (never the cottage, never the tutorial), from column 3 on
  (`BIGFISH_COL`), at most one per map. It is picked uniformly among the houses the route can skip
  (`map_big_fish_avoidable`: a road 0 -> Mansion that does not pass it). `map_kinds_ok` already makes
  every road have a shop and 3-4 houses, so the skipping road is a normal, valid road.
- **Never** on the gentle first nights (`map_gentle_run`: the first 3 runs at N0) or the very first run.
- **Always a double twist:** one boon + one bane (`map_roll_double`, so never Power cut + Hair
  trigger), rolled after the normal twists and replacing whatever the house had.
- **Always visible:** a gold fish (16 x 10 px) on its map label, and its twists are shown even
  without the shop's Town map. The label shows the two twist diamonds (gold boon, red bane), then
  the fish, then the Fence Order crate if it has one; it sits a quarter of its glyph width left of
  the stop so it keeps clear of the labels in both neighbouring columns. Hover it for the panel: a first line
  `BIG FISH: 3-card Crew Kit at rank C+, +2 REP at B+`, then the two twists, the Risky line and the
  Fence Order line if it has one (5 lines at most, kept on screen; a tall panel on the top row that
  has no room on the right or above now opens to the LEFT of the stop instead of covering its house).
- **What it pays:** at rank C or better the Crew Kit draft offers **3 cards** (`BIGFISH_CARDS`,
  instead of 2 at B/C) under a gold `BIG FISH: pick 1 of 3` header; at rank B or better **+2 REP**
  (`BIGFISH_REP`) on top of the normal bane pay (+30% cash, +1 REP). The results panel's bane line
  then reads **Big fish** (gold) `bonus +$X  +3 REP` instead of `Bane bonus` (same line, no layout
  change). At rank C the bane pays nothing, so there is no line: the 3-card draft is the reward. At
  rank D: nothing (no draft, as for any house).

**The trophy trail.** Every rated house is logged in `global.run.log` (`{node, rank}`, house_rate).
On the map a robbed stop keeps its rank letter at the end of its label, in the rank colour (S gold,
A green, B blue, C white, D grey). A robbed Big Fish keeps its fish: bright when landed (rank C or
better), dimmed at D. A robbed stop no longer shows its twists and order (they are spent), and labels
with a fish or a rank drop "The " ("Penthouse B") so two labels in a row never run into each other.

**How to test:**
1. Start runs (after the first three, or at N1+) until a gold fish shows on a label; hover it and
   read the panel. Check that a road to the Mansion avoids it.
2. Rob it at rank C (exactly one badge): no results line for the bane, the
   draft shows 3 cards with the gold `BIG FISH: pick 1 of 3` header.
3. Rob it (another run) at rank B or better: the results line says `Big fish bonus +$X  +3 REP`, the
   draft has 3 cards, and the REP at the end of the run includes the +2.
4. Rob it at rank D: no draft, the fish on the map stays dim (including right after the house,
   while it is the current stop).
5. Back on the map after each house: the robbed stop shows its rank letter; the Big Fish shows the
   fish bright (C+) next to it.

Note: house_start uses up `global.house_big_next`, so the next house (or a house launched on its own
from the IDE) is never a Big Fish.

**Tool checks:**
- `python3 tools/render_map.py --test 2000` (and `--notoriety 1..5`, `--first-run`, `--runs 1`): at
  most one Big Fish, column 3+, townhouse / penthouse, a [boon, bane] double obeying the double rules,
  a road that skips it (two ways: the backwards walk and the path list), none on first / gentle runs,
  the share of maps with one (61% at N0 runs 3, 60% at N1-N5, 0% gentle). It also walks one robbed
  road per map and checks that no label overlaps another label unless it did so in 0.8 already.
  `--render S --hover-fish` draws the fish and its panel; `--ranks trail` (or `--ranks 4:A,9:B`)
  draws rank letters; dumps (`map_debug_dump`) now carry `big_fish` and `rank`.
- `python3 tools/perk_sim.py`: Big Fish offers S/A/B/C 3 cards (fewer only from a dry pool), D 0, at
  most one stealth card.
- `python3 tools/results_sim.py`: the worst-case `Big fish bonus +$9,999  +6 REP` line fits the
  panel and overlaps nothing.
- `python3 tools/twist_sim.py`: the Big Fish payout table (bane pay + 2 REP at B+, 3 cards at C+);
  its twist share now leaves the Big Fish out (its double is not map_roll_mods').

## 20. Nervy guards: jumpy levels, barks and holding your breath (1.0)

Guards remember now. Every person has a **jumpy** level (0-3) for this house, shown as 1-3 orange
pips under the head marks while you are within 300 px (not while they lie asleep). Code: the
"nerves" section at the end of `scr_stealth.gml`; the brush rule in `nerve_step` (scr_score).

**What raises it (+1, `jumpy_raise`):**
- a **fruitless search**: the search ends back home and they never saw you during it (no alarm,
  not a lamp errand). Coin lures, knocks and footsteps all count. A search that starts because
  they just lost sight of you ("!" then the orange ghost) is never fruitless: no raise, no
  "start" or "end" bark - also when a noise (your fleeing footsteps) redirects that chase;
- **relighting a lamp** you switched off (instead of the fruitless-search raise for lamp errands).

**What lowers it (-1):** 25 s of calm (`JUMPY_CALM_TIME`: no "?" at all and not searching); then
the timer starts again, so 3 -> 0 takes 75 quiet seconds. On **gentle first nights**
(`map_gentle_run`) it never goes above 1 (`JUMPY_GENTLE_MAX`).

| level | look-around | cone while searching (each side) | glance back | patrol speed | listen at a wardrobe |
|---|---|---|---|---|---|
| 0 | 3 s | +10 deg | - | 1.2 | 1.6 s |
| 1 | 3.75 s | +13 deg | - | 1.2 | 1.8 s |
| 2 | 4.5 s | +16 deg | yes | 1.2 | 2.0 s |
| 3 | 5 s | +20 deg | yes | **1.4** | 2.2 s (= a full breath) |

The **glance back** (level 2+): once per search, when half the breadcrumbs home are walked, they
stop for 0.5 s (30 frames) and look over the shoulder at the spot they searched. The feet never
move during it.

**Barks.** Short speech bubbles (white, like the talker "..."), 1.6 s, fading in over 6 frames and
out over 12. One bark on screen at a time: a new bark replaces it unless the one showing belongs to
someone nearer to you. Each person barks at most once per 4 s, never further than 520 px from you,
never during the alarm. A talker's "..." hides while they bark. The bubble sits above every mark,
so it never covers a "?" or "!". The start line goes by the current level; the end and lamp lines
by the level just BEFORE their raise, so they count the times (the brief said "after the raise",
but then level 0's "Just the house settling." / "Who turned this off?" could never show):

| event | 0 | 1 | 2 | 3 |
|---|---|---|---|---|
| search starts (news, the "Hmm?") | Hm? Who's there? | Again? | I heard that. | THAT'S IT. |
| fruitless search ends | Just the house settling. | Second time tonight... | Somebody's here. I know it. | Next time I'm ready. |
| ... a sleeper | Stupid cat. | That cat again... | ...that's no cat. | ...that's no cat. |
| lamp relit | Who turned this off? | Off AGAIN? | Off AGAIN? | Off AGAIN? |
| starts listening | ...hello? | ...hello? | ...hello? | ...hello? |

**Hold your breath.** A searcher whose look-around ends with your box centre closer than
`listen_dist` (`LISTEN_DIST` 240 px + `LISTEN_DIST_JUMPY` 15 per jumpy level: 240/255/270/285)
with no wall or shut door on the line (the same room), while you hide in a wardrobe they did NOT
see you climb into, does not walk home: they say "...hello?" and **creep over** (1.2 px/step,
dropping breadcrumbs) until their box is within 28 px of yours (`LISTEN_STAND`), then **LISTEN**:
their "?" is drawn at 2x and they face the wardrobe. Stuck on the way (1 s) or creeping longer than
4 s (`LISTEN_CREEP_MAX`), they listen from there if closer than 40 px (`LISTEN_NEAR`, below
`NERVE_HIDE_DIST` 56, so a listen is always a brush), otherwise they give up and walk home.
Nothing is heard and Shift does nothing while they creep (`listen_near` false: `breath_listener`
ignores them) - holding Shift as they come is the same as holding from their first listening frame.
Once per search. While someone listens, the wardrobe prompt always reads "Hold Shift: hold your
breath" (the "breath" tip shows when they arrive, only on the first runs).
- Why the creep (0.5 qa8): with the old rule (listen only if the look ended within 56 px of you)
  the simulated share was **0.0 %** - rooms are 350-900 px across and wardrobes stand against the
  walls, so a look-around (which ends where the noise was, or stuck short of it) is nearly never
  right next to one. Only a noise made right at the wardrobe could start it.
- Hold **Shift** to hold your breath: your eyes squeeze to a slit and a breath bar (12 x 1 art px,
  pale blue, blinking red under 30%) drains over 2.2 s (3.0 s on gentle nights). Holding only
  counts while someone listens at your wardrobe: with nobody listening the bar refills even with
  Shift down, so sneaking in, or keeping Shift down after the listener gives up, never makes you gasp.
- Not holding: the bar refills over 1.5 s, but every listener hears 0.012 per frame. Not holding at
  all gets you found after 84 frames (1.4 s), inside even the shortest listen (1.6 s).
- Out of breath: a **GASP** (exhale at pitch 1.3, a noise of radius 60) - the listener opens the
  wardrobe at once ("Found you hiding in the wardrobe"). Breath restarts at 35%.
- Hold until they give up (1.6 s + 0.2 s per jumpy level) and they shrug and walk home.
- A full breath (2.2 s) always outlasts the listen, even at level 3 (2.2 s, the gasp check comes
  before the drain, so it lands on frame 133 at the earliest). You can start holding about a
  quarter second late at level 0 and still be fine.
- The heartbeat: `global.breath_heart` is 1 while someone listens at your wardrobe (read by the
  heartbeat in scr_audio, track r5c).

**How it pays.** A listener counts as a hidden brush (`nerve_step`: look / check / **listen**, not
hunting your own wardrobe, within NERVE_HIDE_DIST). A look that turns into a listen stays one
brush: ONE close call when they walk away. A gasp or breathing turns it into a "check" of your
wardrobe (search_wardrobe = yours): no pay, and the shake-off stays held. The breath code never
calls nerve_close_call itself.

**Try this:**
- Lure the same guard 3 times with coins (C) and watch: a pip appears after each fruitless lure
  (the raise comes when they are back home). The 2nd lure looks around for 3.75 s; the 3rd looks
  for 4.5 s with a wider cone and glances back half way home; after the 3rd a patrol walks at 1.4.
  Then stay quiet for 25 s and see a pip go.
- Switch off a lamp a talker can see; let them relight it ("Who turned this off?", then "Off AGAIN?").
- Hide in a wardrobe right next to a search spot (make a footstep or two in front of it, then E
  while nobody watches) and hold Shift when the "...hello?" comes. Also: throw a coin somewhere in
  the middle of a room with a wardrobe, hide, and watch the searcher look, turn and creep over. Then try breathing, and try
  holding too long (the gasp gets you found); keep Shift down after they shrug: no gasp.
- Check that a talker's barks do not clash with its "...", that two guards barking at once show
  only the nearer one, and that the bubble never covers a "?" or "!".

**Sims.**
- `python3 tools/search_sim.py h_cottage h_townhouse h_apartment h_mansion test25 --jumpy 3` (and
  0-2): every search at that level's look time and glance still ends home inside 60 s (longest
  14.6 s at level 3), the feet never move during a glance. Also a static check that the copied
  tables match the GML and every bark table has 4 levels of <= 28 characters.
- `... --breath`: listen 96/108/120/132 frames <= a full breath of 132; holding from the first
  frame survives every level (both Step orders), also with Shift kept down 30 frames past the
  shrug (no gasp after they gave up); never holding is found; holding 5-15 frames late
  at level 0 survives; a gasp always leads to the check. Per wardrobe (40 random spots per
  person): of the looks that end in the wardrobe's room (o_floor25), how many come over to listen
  (creep, listen and the walk home are simulated and wall-checked; every listen starts closer than
  NERVE_HIDE_DIST). 4 houses: **23.4 %** at jumpy 0 (36/154; 3.5 % of all search/wardrobe pairs;
  before the fix 0.0 %); with test25: 25.4 / 30.7 / 36.4 / 39.9 % at jumpy 0 / 1 / 2 / 3
  (5.1-8.0 % of all pairs). A noise right in front of a wardrobe: 97 % of searchers sent from
  anywhere in its room listen (945/973), and every person who would hear a coin there (14/14).
  Wardrobes stay mostly safe: most searches end in another room, and a listen is survived by
  holding your breath. Fails if the share is 0, above 50 % in the room / 10 % of all pairs, or a
  noise at the wardrobe brings under half. With no rooms named it reports the 4 houses + test25;
  an empty report fails. (`--jumpy N` sets the level for this report too.)
- `python3 tools/nerve_sim.py`: look -> listen -> back pays exactly 1; look -> listen -> gasp ->
  check pays 0; breathing -> check pays 0; two searchers listening twice each inside the cooldown
  pay one each; static checks that nerve_step counts "listen" and the nerves code never calls
  nerve_close_call.

## 21. Floor talk, creaky boards and the final seconds (1.0)

**Floor talk.** A WALKING footstep now carries as far as the floor under the burglar lets it
(`floor_noise_at` in scr_stealth). The faint sound ring each step leaves on the floor already used
the step's radius, so it now shows the floor: small on a rug, big on tiles. Sneaking stays silent
on every floor, as before.

| floor (o_floor25 style / decor)        | heard up to | fills a "?" by | step pitch |
|----------------------------------------|-------------|----------------|------------|
| carpet, pattern, any rug (rug, rug long, rug oval) | 70 px | 0.15 | 0.85 |
| wood, wood light (and unknown styles)  | 120 px (as before) | 0.25 | 1.0 |
| tiles                                  | 160 px      | 0.30           | 1.2        |
| snow (outside)                         | 100 px      | 0.20           | 0.8        |
| dirt (paths)                           | 110 px      | 0.22           | 0.9        |

Lookup: a flat rug under the feet centre wins; else the o_floor25 drawn on top there (the lowest
depth: indoor 60, dirt 64, snow 65); no floor counts as wood. Walls and shut doors still halve the
reach, and "Light sleepers" still hear 1.5x as far. Every sleeper but the Mansion's guest (wood) lies
on carpet, so Dad in the cottage now only hears walking within 70 px of him (sneak the last steps).

**Creaky boards.** A loose plank (`o_decor25` kind `creak board`, 16 x 3 art px, drawn with boxes: a
seam a shade lighter than the wood, two dark nails) creaks LOUDLY on the step onto it, walking or
sneaking: walking 140 px and half a "?", sneaking 100 px and a quarter (half as loud). It creaks once
per step onto it (standing or walking along it is quiet; step off and back on to creak again). Within
48 px of the burglar a pale pixel blinks on its seam (every 40 frames), so a careful player can spot
it. New sound `snd_board_creak` (0.25 s, a low dry groan with wood snaps; make_sounds.py rerun, every
older wav byte-identical). Where they are (all on wood / wood light, 24+ px off walls, off doorways,
patrol points and loot):
- Cottage (2): left of the TV on the way in from the front door (500,778) - Mum waiting at the sofa
  hears a walking creak there (135 px), not a sneaking one; and by the armchair on the dark way up to
  the locked bedroom door (820,620).
- Townhouse (3): in the hall right in front of the master-bedroom door (864,716) and the study door
  (1792,716) where you stand to pick them, and on the archway -> study diagonal (1660,670).
- Apartment (3): in front of the office door (1732,740), on the hall's approach to it (1640,780),
  and in the entry corridor between the two lasers (700,1140) - right where you stop to wait.
- Mansion (4): the spine from the library door to the gallery archway (1000,990) and (1380,1000)
  (guard 1 waits 110 px away), the spine towards the master suite door (2200,990), and the gallery's
  top row from the last laser gap back to the vault door (1640,548).

**The final seconds.** From 5 s left the alarm counts down in beats (`security_alarm_step` /
`security_alarm_beat` in scr_security): each time the whole seconds left drop to 5, 4, 3, 2, 1 (never
at 0) a big red digit slams in under the HUD (60 px, 1.6x -> 1x in 6 frames, then fades to half over
50 frames), a tally tick plays rising from pitch 1.0 to 1.6, and the screen jolts at the burglar
(trauma 0.08, the last one 0.2). Shorter alarms (Hair trigger 6 s, notoriety cuts) beat the same
5..1 (an alarm of exactly 5 s beats 5 on its first frame); one that starts under 5 s beats its
whole seconds from the first frame (3 s: 3, 2, 1). The digit sits under the
SNEAKING panel's slot (centre 164 px below the alarm panel), not right under the panel, so the two
never overlap. From 3 s left the siren's pitch climbs in a straight line to 1.18 at 0 (set every
step in `audio_step`, back to 1 when it stops). While under 5 s, 4 red bands (16 px each, alpha 0.4
outermost down to 0.12) line every screen edge as nested rings (no overlap, so no bright corners) and pulse full for 8 frames on each heartbeat
(`global.heart_pulse`), 0.4 in between. The heartbeat (`audio_heartbeat`) has a new force: 1 while
the alarm rings (it races at full speed and volume whatever the eye meter says), or
`global.breath_heart` (0..1, written by the wardrobe-hiding feature while someone listens at your
wardrobe; read only if it exists). A BY A HAIR exit goes from all of that to silence: the getaway
beat cuts the siren, and the heartbeat, tint and digit stop with it (stealth_paused).

**What to try:**
- Cottage: walk (no Shift) across the kitchen tiles, then across the living-room rug and the wood
  around it, and watch the ring grow and shrink. Walk up to Dad's bed on the carpet: he should only
  stir in the last ~70 px.
- Step on the board left of the TV while Mum waits at the sofa: walking, she hears it; sneaking, not.
- Townhouse / apartment: pick a lock standing on its board - and notice you can pick from beside it.
- Set off the alarm (a laser in the Mansion's gallery, or kick a door under a camera) and run for the
  exit: do 5..1 feel like a crescendo? Is the digit readable over the room? Is the edge pulse in step
  with the heartbeat, and does escaping at 0.3 s (BY A HAIR) drop to silence?

**Check these first:**
- Can you see the boards at night without the glint? The seam (alpha 0.8) has a dark gap line on
  both sides, and at night `style25_creak_emit` (run from the emissive pass, after the light map)
  puts a faint pale sheen back on the seam and draws the glint at full strength. Too subtle, or too
  obvious? (`render_room.py <house> --night --glint` shows every glint on.)
- Is 160 px on tiles too punishing in the cottage kitchen next to Mum's fridge stop?
- The digit at 1.6x under the alarm panel: does it cover anything in the room you need to see?

**Tools:** `python3 tools/reach.py <houses> --floor` (no overlapping indoor floors; every board on
wood, reachable, off doors / doorway strips / patrol points / wall faces, 24+ px from walls; who hears
each board; floor shares; per sleeper where a walking step is heard now vs before),
`python3 tools/render_room.py . <room> out.png --floor` (floor tinted by footstep reach: carpet blue,
tiles orange; boards framed in yellow), `python3 tools/alarm_sim.py` (beats 5..1 once each for 10 / 6 /
12 / 5.5 / 5 / 4 / 3 s alarms with hitstop gaps, bust frame unchanged, tick and siren pitches, the digit's HUD
rectangle against getaway_sim's HUD list, the alarm panel and SNEAKING), and `tools/search_sim.py`.

## 22. The Bungalow: the bridge house (1.1)

**Why.** On the gentle first nights every column-2 house used to be the Townhouse, so a new player
went straight from the Cottage (one patrol, one sleeper, no security) to a guard loop + 2 talkers +
a camera + a fuse box + 2 locks + a safe. The Bungalow (`rooms/h_bungalow`, built by
`tools/rooms/h_bungalow.py`, only existing art) is the step in between: small, **no patrol guard**,
and it teaches SECURITY (one camera, one fuse box) and TALKERS. Par 95 s (`house_par`), title
"The Bungalow" (`house_title`), loot $2,820.

**The plan** (an L: the back row is wider than the front, the yard sits in the corner):

        +---------------+-------------------------+---------------------+
        | BEDROOM       | KITCHEN (tiles)         | STUDY (carpet)      |
        | SLEEPER, neck-[door] wine, silverware   [LOCKED 2]  rare book, |
        | lace, earrings|                         |  SAFE (jewels)      |
        +---------------+---[cam]--doorway--+---+--[back]-[FUSE]------+
        | LOUNGE (wood) | HALL (wood)       |     YARD (snow, outside)
        | 2 TALKERS,    | camera, wardrobe  |
        | cash, TV      doorway             |
        +---------------+----[front]--------+

**The people and the security.**
- Two talkers at a card table in the lounge under a floor lamp. Both glance DOWN for 2 s: the left
  one (house clothes) after 6 s of chat, the right one (dress) after 8 s. The right one's glance
  fans down across the middle of the lounge, so the way from the hall doorway to the TV and the
  cash crosses it. The cash lies on the right end of the card table: the only spots close enough
  to take it are just below the right talker, inside his glance. Every spot in reach of the TV is
  inside the left one's glance. (Checked with a flood that treats the glances as always on: then
  neither can be taken; with only the facing cones, both can.)
- One sleeper on the bed (carpet: walking is heard only within 70 px; sneak the last steps).
- One camera on the hall's top wall looking down the hall: sweep 235 -> 305 deg (70 deg), 6 s per
  turn, 1 s pause, range 320. The bottom of the hall (the front door) is out of its range, but the
  lounge doorway (y 600-760) and the kitchen doorway can only be reached by crossing the sweep
  (each side of the hall is free while it looks at the other).
- The fuse box is OUTSIDE, on the kitchen's yard wall next to the back doorway: hold E 2 s ->
  the camera and every lamp die and the darkness goes from 0.75 to 0.85, so the whole house goes
  DARK, not just DIM: the indoor floor base in `style25_light_at` drops to 0.283 x 0.6 = 0.17,
  below DARK 0.22. Only the floor near the lounge fireplace (a fire, not on the mains) and spots
  just under a window (moonlight) stay DIM. Measured on the walkable floor: indoor DARK 0% ->
  96% (hall 100%, kitchen 99%, study 100%, lounge 89%, bedroom 91%).
- One locked door (2 pins): kitchen -> study. Two wardrobes: the hall (under the sweep) and the
  bedroom's far corner. No lasers, no patrol. Creaky boards: the hall's left side (690,840) and in
  front of the TV (360,768, the left talker hears a walking creak there).

**Routes.**
1. **Time the camera:** wait at the bottom of the hall (out of range) and watch the sweep, then go
   up the side it is not looking at (or duck into the wardrobe as the cone comes) to the kitchen
   doorway. Wine + silverware, then the study lock, the rare book and the safe.
2. **Round the house:** turn right outside the front door into the yard (DARK snow), cut the fuse
   box, come in through the back doorway with the lamps out (or the front: the camera is dead).
   After the cut the whole house is a DARK route (only the lounge fireplace and the window spots
   stay DIM).
3. **Wait for the glance:** time the camera to the lounge doorway (or cut the fuse first), keep to
   its lower half (the left talker's cone reaches the top), cross the right talker's down glance
   while he chats, and take the cash from just below him once he looks back up; take the TV while
   the left one is NOT glancing down.
4. **The sleeper on carpet:** kitchen -> bedroom door; walk to the earrings on the dresser, sneak to
   the necklace on the nightstand next to the bed.

**What to watch for in a playtest.**
- [ ] Does the camera read? Players should see the cone sweep and wait, rather than walk in and
      get spotted. If most new players are spotted in the hall, slow the sweep (sweep_time 7) or
      shorten the range.
- [ ] Do new players find the outside fuse box without a hint? It is visible from the front yard
      (its wall faces the screen). If nobody finds it, a porch-style sconce next to it would
      draw the eye (but lights the dark route).
- [ ] Do players learn the talkers' glance rhythm at the card table, or give up on the cash?
- [ ] Is 95 s par fair for a clean full-loot run (between the Cottage's 75 and the Townhouse's 120)?

**Map rules** (`map_roll_stop`, `map_roll_double`, `map_mod_valid` in scr_map; mirrored in
`tools/render_map.py`, checked by `--test`):
- Gentle first nights (`map_gentle_run`): a column-2 house is the Townhouse or the Bungalow, 50/50
  (`choose`); never the Penthouse there, as before.
- Otherwise a house stop is the Townhouse (r2 < 0.4), the Penthouse (< 0.8) or the Bungalow
  (`BUNGALOW_SHARE` 0.2). Column 1 (`map_roll_kinds`) and `map_kinds_ok` are unchanged: every map
  still needs a Townhouse and a Penthouse, so run length is unchanged. `render_map.py --test 2000`:
  map_try_build success 98.2 / 98.2 / 98.5 / 98.5 % (first run / gentle / N0 / N3; before: 98.1 /
  98.1 / 98.7 / 98.7 %); the Bungalow is ~20 % of the house stops (gentle column 2: ~50 %).
- All 6 twists: power cut and hair trigger (it has a fuse box and a camera), big score, light
  sleepers, spare key and deadbolts. It is a **one-lock house** like the Cottage: a key + bolts
  double never rolls there (`map_roll_double`), checked by twist_sim.py and reach.py.
- **Never a Big Fish** (`map_roll_big_fish` stays Townhouse / Penthouse only).
- Fence orders (`map_order_items`): Necklace $350 (weight 2, by the sleeper), TV $300,
  Silverware $300, Jewels $900 (in the safe).
- Map icon "bung": a low, wide house (30 x 9 art px walls, roof 5 high, warm brown walls), 3
  window slots (2 shown, the middle one is the door) like the Townhouse.
## 23. Reading danger: cover shadows, edge eyes, first sight and the exit compass (1.1)

Four pieces that only change what is DRAWN and SHOWN. Who sees, hears or catches you is exactly
as before (`tools/search_sim.py`, `coin_sim.py` and `light_bands.py` print the same as before).

**1. Cover shadows (`stealth_cone_draw`, scr_stealth).** People and cameras see by
`stealth_line_blocked`: walls, shut doors, furniture (by its foot box) and safes block the line. The
cones used to be shaped by walls and doors only, so a cone was painted across a sofa you were
actually safe behind. Now the cone's rays stop on the same rule (`stealth_ray_length(..., true)`,
7 halvings, about 2 px), so the dark wedge behind furniture IS the place nobody in that cone sees.
- `COVER_RAYS` 24 evenly spread rays (was 16), plus 2 rays `COVER_EDGE_GAP` 0.4 deg either side of
  every furniture shadow edge inside the cone (`stealth_prop_edge_angles`: the smallest and largest
  corner angle of each o_prop25 / o_safe / o_stash25 within range, the nearest first, furniture the
  eye stands in skipped). The rays are sorted, so the fan of triangles stays watertight.
- Gap fillers: where two neighbouring rays still differ in length by more than `COVER_FILL_GAP`
  16 px (a wall's or a door's end, or a far corner, lies between them), a ray half way between
  them, `COVER_FILL_ROUNDS` 3 times over (down to 1/8 of the gap). Without them a sliver beside a
  wall end or a door frame could be seen but not drawn (up to 3.6% of a cone). Furniture edges
  and fillers share the budget: at most `COVER_EXTRA_MAX` 24 extra rays per cone.
- The shadow lip: between two neighbouring rays both cut short by furniture (shorter than a
  wall-only ray by more than 4 px), a strip `COVER_LIP_LEN` 12 px long fades from
  `COVER_LIP_ALPHA` 0.08 to 0, additive, in the cone's colour - a soft edge, not a hard cut that
  looks like a bug. People only: a cone with `_half == CAMERA_VIEW_HALF` (cameras, scr_security is
  untouched) keeps a clean edge.
- Coins and earshot rings keep the wall-only rule (`_props` false): a coin flies over furniture.
- Cost: a cone whose eye is more than its range + `COVER_CULL` 600 px from the middle of the view
  is skipped (no ray cast). One `collision_rectangle_list` per cone (a static ds_list, reused), then
  per ray 1 collision line test if it is clear, 1 + 7 if something stops it, 1 + 6 more for the lip
  test when furniture stopped it. Counted by `tools/cone_sim.py` (every cone, doors shut), old ->
  new collision line tests per frame with EVERY cone of the house on screen at once (cameras counted
  at both ends of their sweep, so the real number is lower): cottage 184 -> 886, townhouse
  276 -> 1873, apartment 294 -> 1338, Mansion 474 -> 2067. Rays per cone: 25 base + 0..24 extra
  (25-49). A single cone: 25 (open floor, sleeper) to 461 line tests (a person next to furniture).
  Sleepers lying down draw no cone, so the cottage's sleeper (425 in bed) costs nothing until he
  gets up.

`tools/cone_sim.py` compares the drawn cone with the sight rule sampled every 8 px (offset 3.5 px, so
no sample sits exactly on a wall's face): % of samples where "inside the drawn fan" and "visible"
disagree, out of the samples that are either. Mean per house, old -> new:

| house | old (16 wall-only rays) | new | worst new cone |
|---|---|---|---|
| cottage | 0.6% | 0.1% | 0.2% |
| townhouse | 19.5% | 0.3% | 0.6% |
| apartment | 11.4% | 0.2% | 0.5% |
| Mansion | 13.1% | 0.4% | 1.9% |

The big old numbers are talkers chatting across a table (townhouse 50-54%, Mansion 62-64%: the
table hides almost all of their cone - they always were nearly blind below the table, the old
cone lied) and cameras looking over benches and cabinets (apartment 25-41%). Every one of the 33
cones is now under 2% (worst: a Mansion talker at 1.9%, where a table and the wall behind it
leave a narrow slit; without the gap fillers it was 3.5%, and an apartment camera grazing its own
wall 3.6%). What is left is grid noise along the cone's edges.

**2. COVER on the shadow gem (o_stealth25).** `stealth_cover_at` (End Step, `global.in_cover`):
an awake person (`stealth_npc_eyes_open`) - or a working camera - has the burglar within range and
inside their cone, with no wall or shut door in between (`stealth_wall_on_line`), but the full
sight rule blocked (`stealth_line_blocked`): only furniture hides you. Never while anyone is seeing
you (`seeing` on any o_npc25, or a working o_camera25): being spotted by one watcher is not cover
because a sofa hides you from another. The value holds through a hitstop (no flicker, no second
pop when it ends) and is cleared while the game is paused. Then the gem's word is
"COVER" in pale blue (`BREATH_COL`), and getting into cover pops the gem like a band change. HIDDEN
(in a wardrobe) wins. The gem's light value is unchanged. cone_sim checks 6 hand-picked spots in
the cottage: behind the living-room sofa with the patrol walking down at y 600 = COVER; the same
spot with a second watcher beside the sofa who sees you, in front of it, past 300 px, beside the
table and behind the patrol = not COVER.

**3. Edge eyes (`edge_eyes_draw`, scr_juice; o_stealth25 Draw GUI under the panels).** The view is
960 x 540 room px and people see 300 px, so someone 246-300 px below you sees you from off screen.
A 7 x 5 art px chevron (hand-built rows for 8 directions, INK outline, 1 art px = 4 HUD px,
`EDGE_SCALE` 2) sits inside the screen edge on the line from the screen's middle to the watcher
(`edge_place`): `EDGE_GUI_IN` 28 HUD px in at the left and right, `EDGE_GUI_BOTTOM` 100 at the
bottom (above o_game's key bar, not on its key caps) and 28 at the top. If the chevron would sit
on a HUD panel that is drawn after it (`edge_hud_rects`: the top band from the left edge to
`EDGE_HUD_X2` +460 HUD px right of the middle and down to `HUD_STACK_TOP` 96 - o_game's loot panel
and bag slots, the gem, eye meter, lockpick and coin panels; the ALARM / SNEAKING stack under the
meter, `HUD_STACK_HALF` 150 wide either side, down to `hud_stack_bottom()` = 96 + 72 in the alarm
+ 36 while sneaking, which o_stealth25's Draw GUI lays out with the same `HUD_*` macros; the
alarm's slamming final digit; in a house the live-badge block, x 0..`EDGE_LEFT_HUD_X2` 300,
y 96..`EDGE_LEFT_HUD_Y2` 312, and the "badge lost" message; the key bar; a First Night tip's panel
while one is up), it slides along the same line towards the screen's middle, 4 px at a time, until
it is clear by `EDGE_GUI_PAD` 2 px. The exit compass checks its whole row of 3 chevrons. Shown for watchers outside the
view, or within `EDGE_INSET` 24 room px of its edge (just about to leave the screen):
- red while a person sees you, alpha 0.5 + 0.5 x see_rate / `EDGE_SEE_MAX` (0.03, the top rate);
- orange while someone searches ("go" or "look") a spot within `EDGE_SEARCH_NEAR` 120 px of you;
- yellow while someone's "?" is fuller than `EDGE_HEARD` 0.3;
- camera blue while a working camera sees you; during the alarm every hunter is red (pulsing).
At most `EDGE_MAX` 3, nearest first, twice as big within `EDGE_NEAR` 200 px of you (only possible
when the camera is not centred on you: a room edge, or the coin lean).
Coin lean (o_world25 End Step): while aiming a coin the camera's target moves half way from the
burglar to the landing cross, at most `LEAN_MAX` 160 room px, with the same 0.12 easing. No Shift
lean (Shift is sneak / hold breath).

**4. First Sight callouts (`sight_try` / `sight_step` / `sight_draw`, scr_game).** Once ever per
save (`global.save.tips_seen` ids `see_camera`, `see_laser`, `see_fuse`, `see_safe`, `see_vault`),
in EVERY run (not only the first `TIP_RUNS`), in the same queue as the First Night tips (one thing
at a time). o_stealth25's End Step queues the first working camera / laser / uncut fuse box / safe /
the Diamonds (the o_safe or o_item named "Diamonds") that is on screen and within `SIGHT_NEAR`
320 px, never during the alarm. Shown `SIGHT_TIME` 150 frames: a gold ring of 2 px dots pulsing
28 -> 40 px round the thing (every 30 frames) plus the Fence Order's glint ring (`house_order_ring`),
and a gold-bordered label above it (or, if that would cover a HUD panel from `edge_hud_rects` -
the eye meter, gem, ALARM / SNEAKING stack, live badges - below it, else right, else left of it:
`sight_label_spot`), kept on screen:
- CAMERA / sneaking won't fool it. Time the sweep, or cut the fuse box.
- LASER / touch = alarm. Blinking ones have gaps.
- FUSE BOX / hold E 2 s: cameras, lasers, lamps off.
- SAFE / E to pick the lock. A snapped pick is heard nearby.
- THE DIAMONDS / take them or the run doesn't count.
Marked seen only when shown in full. While it is at the front of the queue it is dropped unseen if
its thing goes (a safe opened, a new room), leaves the screen or `SIGHT_NEAR` (it waited behind a
First Night tip while you walked on), or the alarm rings; it is queued again the next time one of
its kind is in view, so a callout is never "seen" without being shown.

**5. Exit compass (`exit_compass_draw`, scr_juice).** Once `EXIT_SHARE` (a quarter) of the house's
loot is taken, or at once when the alarm rings, and the nearest o_exit is off screen: three green
(`UI_GREEN`) chevrons in a row, brightest at the edge, with "EXIT" (16 px) under them (beside them
when they point up or down), placed like the edge eyes. In the alarm's final seconds it pops to
1.25x on every beat, back to 1x over 15 frames (`global.alarm_beat_t`). Hidden in a wardrobe and
whenever the game is paused (results, BUSTED, the getaway).

**What to try:**
- Cottage: crouch behind the living-room sofa while the patrol walks down the hall. Does the cone
  visibly break at the sofa, and does the gem say COVER? Do players now hide behind sofas on purpose?
- Townhouse dining room: walk round the table the two talkers chat across. The cones are now tiny
  wedges above and below the table: too easy now that it is honest?
- Stand where a patrol turns 250-300 px below you: does the red chevron arrive before the eye meter
  does? Are the chevrons help or noise (three yellow ones while you walk on tiles)?
- Take a quarter of the loot: does the compass kill the tension of finding your way out, or just
  save backtracking? Set off the alarm: is the pulsing compass readable over the red edge bands?
- First run on a fresh save: are the callouts read, or skipped while busy? Does one ever cover the
  thing you need to see?

**Check these first:**
- Frame rate in the Mansion with all cones on screen (about 2100 collision line tests per frame in
  the worst case, 4x the old cones; a real frame shows far fewer cones): if it dips, lower
  `COVER_RAYS` to 20, `COVER_EXTRA_MAX` to 16 or `COVER_FILL_ROUNDS` to 2.
- Narrow slits between furniture and a wall (cone_sim: worst cone 1.9%): any spot where you get
  seen with no cone drawn on you?
- The lip on people's cones: visible at all at 0.08? Too bright on light floors?

**Tools:** `python3 tools/cone_sim.py [rooms] [--grid 8] [--quiet]` (old vs new mismatch per
cone, rays and collision line tests per cone, the COVER cases; fails when any single cone is 2%
or more off, or a COVER case fails), `python3 tools/render_room.py . <room> out.png --night --cones`
(every person's and camera's cone by the new rule, with the lip; sleepers dimmer).
## 24. The run arc: casing the Mansion and the finale (1.1)

The run now builds toward the Mansion. Clean houses and filled orders earn **intel**, intel is
spent on the way into the Mansion, and the ESCAPED / BUSTED screens play back the run as a show.

**Intel (house_rate in scr_score, macros in scr_run):**

| Source | Intel |
|---|---|
| A house robbed at rank A or S (3+ badges) | +1 |
| A filled Fence Order (any rank) | +1 |
| The Mansion itself | none (it is spent before you go in) |
| Held at most | 3 (`INTEL_MAX`); what goes over the cap is lost |

The results panel shows a gold `+1 INTEL  (2/3)` line with a 3-pip strip (right column, under the
order line). The Mansion's map label carries 3 pips (gold = held, dim = empty) until it is robbed, and
its hover panel always opens with `INTEL n/3: case the Mansion when you go in` and the card costs.
`global.run.intel_got` counts all intel earned in the run (the end screen shows `INTEL xN` on the
trophy trail row).

**CASE THE MANSION panel (intel_panel_* in scr_run, hosted by o_map):** clicking the Mansion with
intel opens it instead of going in. Nothing on the map changes (trail, node, done) until you go in.

| Key | What it does |
|---|---|
| 1 / 2 / 3 or click (after 12 frames) | buy that card (once each; a soft "no" if you cannot) |
| Enter (after 30 frames without an Enter press, like the draft) | go in: unspent intel pays $150 each (`+$300 for unspent intel` shows for 24 frames), then the Mansion loads |
| R / Esc | untouched: o_game handles them as everywhere else |

With 0 intel the Mansion loads straight away, as before.

| Card | Cost | Twist | Effect in the Mansion |
|---|---|---|---|
| FLOOR PLAN | 1 | `key` (Spare key) | the master suite (2 pins) is unlocked; the vault keeps its 4 pins (`reach.py h_mansion --mod key`) |
| INSIDE MAN | 2 | `insider` (new) | the alarm gives 3 s more (`security_alarm_time` adds `INTEL_INSIDER_TIME` after the floor) |
| FENCE ON STANDBY | 2 | `big` (Big score) | everything inside is worth 1.5x, the Diamonds included |

Bought twists are added to the Mansion's own (`global.house_mod_extra`, merged in `map_enter_go`, no
duplicates) and listed on the house-start banner like any twist ("Inside man: Alarm gives 3 s more").
At N5 the Mansion keeps its forced Hair trigger: trigger + Inside man stack to 12 s (the floor) + 3 =
**15 s**; Inside man gives 15 s at every level (`notoriety_sim.py`). Note that the Hair trigger's own
banner line then reads "Alarm gives 15 s", the real total, and the Inside man line reads "Alarm
gives 3 s more (in the 15 s above)" so the two lines are not read as 18 s. No other house can get `insider` (the
map never rolls it; `notoriety_sim.py` checks the GML pools and 300 N5 maps).

Intel pacing (`notoriety_sim.py`, assumed mix A/S 35%, orders on 50% of houses, filled 50%): 1.73
intel after 3 houses, 2.15 after 4 (aim 1.5-2.5). A new player (15% / 30%) arrives with ~1; a pro
(60% / 75%) is almost always capped at 3.

**Run Finale (end_show_* in scr_score; run_end snapshots the run into `global.end_show`).** Frames of
the show's own clock (it stands still for 6 frames when NEW BEST lands):

| ESCAPED (YOU ESCAPED! / NO BIG SCORE) | Frames (4 houses, N3, NEW BEST) |
|---|---|
| loot rows slide in from the right, one every 4 frames (squeezed into 24 for long bags), rising ticks 0.9 -> 1.3 | 1-35 |
| TROPHY TRAIL: one rank letter per rated house stamps down (1.6x -> 1x) every 10 frames (squeezed into 30 for 5+); S: good stamp + shake, D: bad stamp, A-C: soft stamp; a landed Big Fish gets the fish under its letter | 34-70 |
| TOTAL counts 0 -> loot, ticks every 3 frames | 72-96 |
| won at N1+: red `$cash x1.45 NOTORIETY` slams onto the BANKED row (shake), BANKED counts cash -> cash x pay, ends on snd_results | 98-124 |
| without notoriety (N0, or NO BIG SCORE): snd_results right after TOTAL | - |
| NEW BEST! falls 3x -> 1x, flash 0.35, confetti if the trail has 2+ S | 126-134 (+6 hold) |
| "Press R ..." fades in | 136 (142 real frames, 2.4 s) |

| BUSTED | Frames (3 houses) |
|---|---|
| trail plays the same way from frame 10 | 10-36 |
| the money you keep counts DOWN from the cash to 25%, ticks falling 1.2 -> 0.7 | 38-68 |
| a red strike line crosses the old number, snd_rank_d when it lands | 68-76 |
| the debrief lines and the next-unlock bar fade in; then "R: plan the next heist" | 76-86 |

**Skip rules:** from frame 20 of the show (so the key that closed the Mansion's results never
skips it), the first E / Space / Enter jumps to the end: every number on its final value, no skipped
sound replayed, only the final ching (ESCAPED) or thud (BUSTED) if it had not played, NEW BEST's
confetti still made. R and Esc are never blocked: they work on every frame, as before.
`results_sim.py` tries a skip on every frame of 8 cases.

**What to try:**
- Play a run aiming for A/S ranks and orders. Watch the pips fill on the Mansion label; hover the
  Mansion to read the panel.
- Click the Mansion with 1, 2 and 3 intel. Buy cards with keys and the mouse, try buying one you
  cannot afford, press Enter early (it should wait), then go in and read the banner.
- With Floor plan, walk to the master suite: its door should open without picking. The vault still
  needs 4 pins.
- At N5 buy Inside man and set off the alarm: 15 s.
- Watch the ESCAPED finale at N0 and N3, and with a NEW BEST; get BUSTED after 2-3 houses.
- Mash E through the Mansion's results: the finale must still play (the skip waits 20 frames), and
  the next press skips it. Press R and Esc at random frames of the show.

**Questions for the playtest:**
- Do players chase A ranks and orders for intel, or ignore it? Is the cap of 3 hit too often?
- Is Fence on standby a no-brainer (1.5x on a $10,000 vault is huge next to 3 s of alarm or $300)?
  If everyone always buys it, raise it to 3 or cap the bonus.
- Does the finale feel worth watching (2.4 s), or do people skip it every time? Does skipping always
  work, and do R / Esc always work at once?
- Does the count-down on BUSTED feel like a sting or like a punishment?

**Tools:** `python3 tools/results_sim.py --png DIR` (end-show timeline, skip on every frame, panel
layouts at 1-40 loot rows, mock PNGs `finale_*.png`), `python3 tools/notoriety_sim.py` (Inside man
alarm, insider only in the Mansion, intel pacing), `python3 tools/reach.py h_mansion --mod key`,
`python3 tools/render_map.py --test 300 --notoriety 5` (the Mansion label with its pips stays on the
screen and makes no new overlap).
