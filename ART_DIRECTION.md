# House Heist: Art Direction (v0.5)

Owner reference: `/home/user/gm-tools/reference.png` (a cozy pixel-art base at night, in snow).
This file is the rulebook for every visual change in 0.5. Numbers win over adjectives: if a value
here is wrong once you see it in game, change the value **here** in the same change, so all tracks stay in sync.

Units:
- **art px** = one pixel of the pixel art. `S25 = 2`, so 1 art px = 2 room px. The 960x540 camera
  shows 480x270 art px, drawn on a 1920x1080 screen, so 1 art px = 4 screen (GUI) px.
- Colours are given as `#rrggbb` and `(r, g, b)`. "pre-light" means the colour you paint into a sprite
  (the night light map then multiplies it); "on screen" means what the player sees after lighting.

Mock-ups made for this doc (Python/PIL, not game code; scripts kept next to them):
- `/tmp/claude-0/s/060001722558/scratchpad/05/compare_now_mock_ref.png`: the cottage living room: now (top), with the section 2 changes (middle), the reference (bottom).
- `/tmp/claude-0/s/060001722558/scratchpad/05/mock_h_cottage.png`, `mock_h_townhouse.png`, `mock_hideout.png`, `mock_cottage_view.png`, `mock_town_view.png`: whole rooms and camera-sized views with the new values (made by `mock_render_room.py`, a patched copy of `tools/render_room.py`).
- `/tmp/claude-0/s/060001722558/scratchpad/05/mock_route_map.png`: the target route map (made by `mock_route_map.py`).
- `now_*.png` in the same folder: the current renders. `ref_*.png`: crops of the reference.

---

## 1. Why the reference looks the way it does

### 1.1 Camera and pixel scale
- The reference uses **the same zoom as our game**. Its player is 62 of 707 screen px tall (8.8 %);
  our 23 art px burglar is 46 of 540 room px (8.5 %). **Keep the camera at 960x540 room px and S25 = 2.**
- At that zoom, one room or house section fills the screen. The house sits in a yard with about
  20-40 art px of outdoor space (fence, snow, driveway) around it.
- Straight 3/4 top-down view, no perspective. The camera looks at the house from the south (the
  bottom), so every wall shows its south-facing front.

### 1.2 Tonal range (measured on the whole reference)
| | reference | our cottage now | our cottage with section 2 values |
|---|---|---|---|
| mean luminance (0-255) | **28.5** | 66.9 | 28-36 |
| 10th / 50th / 90th / 99th percentile | 7 / 23 / 55 / 93 | 25 / 77 / 85 / 130 | 9 / 31-37 / 40-50 / 111-123 |

Read this as: **the reference is about 2.3x darker than our game**. About 60 % of the screen is
between lum 5 and 35. Only light sources and their pools go above 90. Contrast comes from
small, bright, warm pools on a very dark scene, not from bright surfaces.

### 1.3 Palette (sampled from the reference, on screen after lighting)
| Role | Hex | Notes |
|---|---|---|
| Night void / tree shadows outside | `#0a0c11` `#0c0e12` `#0f1016` | cold blue-black, the darkest big areas |
| Outdoor ground, unlit | `#161217` `#291e22` | warm-mauve dark dirt |
| Snow, unlit | `#2d2229` `#2f2124` `#3e2b2d` | **snow is not white at night**: dull mauve |
| Snow, moonlit highlight | `#493337` `#a58e91` (brightest edge) | small highlights only |
| Snow, under a warm lamp | `#754b33` `#8d5b3c` | goes orange-brown, not white |
| Wall tops (the thick black cap) | `#141116` `#151116` | near-black, slightly violet |
| Outline / gaps between objects | `#1a0f0d` `#050305` | near-black, warm |
| Interior wall faces | `#201412` `#28100f` `#2e1f1c` `#533427` (lit) | darker than the floor |
| Wood floor, unlit | `#3d221c` `#231512` (dark corners) | |
| Wood floor, lit | `#512c1d` `#784a44` (pool) `#8a524a` (hot spot) | |
| Tile floor (bathroom) | `#453138` | grey-mauve, not white |
| Rugs | `#181312` `#1f1513` | rugs are dark |
| Sofa / bed / wardrobe (green) | `#1e150f` `#221911` `#1a1814` | furniture fabrics are very dark, muted green |
| Fence planks | `#111015` `#121116`, top edge `#392729` | |
| Exterior wall (wood) | `#371d19` `#391e19` | warm brown |
| Exterior stone | `#150f11` | |
| Fire core | `#fbbe54` (`#ffc364` hottest) | yellow-orange |
| Fire / lamp mid glow | `#d0772a` | orange |
| Street lamp bulb | `#ffe1a7` `#dfa665` | |
| Porch light bar | `#fffbec` core, `#fdecce` | almost white, the only near-white |
| Candle / desk lamp | `#cf9269` `#b97d57` | |
| Fairy lights | `#fff2ca` `#e1ffd6` `#ffc9a2` `#d4f8de` | pastel, each 1 art px + a 3 art px glow |
| Player beanie / jacket on screen | `#8a524a` / `#2a2a22` | the player is dim too |
| HUD panel fill | `#07090a` (about 88 % opaque) | neutral, not warm |
| HUD panel border | `#292b2f` | 1 art px (4 GUI px is too thick: use 2 GUI px) |
| HUD text | `#d7d7d9` body, `#e8e8ea` titles | cool light grey pixel font |

### 1.4 Light
- **Warm only inside** (amber `#ffb060`-ish), **cold-neutral outside**. The single cold accent is
  the TV/monitor. There is no blue fill anywhere bright: the blue only shows in the black areas.
- **Pools are small**: in art px, floor lamp pool radius about 30-40, street lamp about 35,
  fireplace about 50, porch light about 25, candle about 12. Many small lights instead of a few big ones:
  the reference living room (about 200x72 art px) has 4 light sources.
- **Falloff shape**: a bright core (about 30 % of the radius) then a long soft tail. The pool sits
  **on the floor around the lamp's base**, while a small halo sits on the bulb itself.
- Light sources themselves are **emissive**: the bulb, the flames, the lit window panes and the fairy
  lights are drawn at full brightness after the darkness, with a small additive halo.
- Street lamp: light pool on the snow below it plus a faint wedge (cone) downwards.

### 1.5 Indoor vs outdoor
- Inside: dark warm brown ambient (floor unlit about `#3d221c`), so rooms read as "inside" even unlit.
- Outside: cold, near black (`#0c0e12`), with dull mauve snow patches. The house reads because it
  is **warmer and brighter than the outside**, never the other way round.
- The roof is removed (cutaway). The outer walls are dark wood on a stone base.

### 1.6 Walls and cutaway
- Wall tops: thick (3-4 art px), near-black `#141116` with a 1 art px lighter line `#3a2a2a`
  along the edge facing the camera. They frame every room like ink lines.
- Wall faces are **short and dark**: 14-22 art px visible face in the reference. Our faces are
  48 art px (doors on the sheet are 46 art px, so we keep 48, see G9). We fake the lower height by darkening the
  upper part of each face.
- The wall face is always darker than the floor in front of it, except where a lamp lights it.

### 1.7 Props, density, clutter
- Rooms are **full**: about 1 object per 1000 art px² of floor, plus things on the walls (shelves,
  pictures, clocks, lamps) every 30-50 art px along each back wall, a rug in nearly every room,
  and small items on every table and counter.
- Furniture fabrics and rugs are dark and muted. The colourful saturated things are the small
  accents: red toolbox, red car, green bottles, presents, fairy lights.
- Outdoors also has props: fence, shed, tyres, barrel fire, mailbox, Christmas tree, street lamp,
  string lights along the fence, pine trees with snow.

### 1.8 Outlines and shadows
- Every object has a **1 art px near-black outline** (`#140c0e` to `#1c1215`). Our sheets use
  brown outlines (`#3e0e0e`, `#4e2d17`, `#633919`, `#4b2a10`, `#3e181b`); in the dark they wash out.
- Contact shadows: soft dark ellipse under each piece of furniture and person, and a dark band
  (3-5 art px) along the base of every wall.

---

## 2. Gap analysis: now vs reference (ranked by visual impact)

Each gap names the code to change and the target values. The mock-up `mock_render_room.py` applies
G1-G6 and the window part of G7. The middle image of `compare_now_mock_ref.png` shows the result.

### G1. The outdoors is bright periwinkle instead of near black (biggest gap)
- Now: snow pre-light `(206,214,232)` times ambient `(94,100,133)` gives `#4b5378` on screen (reference `#0f1016`-`#2d2229`).
- Change **`scripts/scr_style25` `style25_assets()`** (the snow block): base `(196,200,214)`, light
  speck `(226,230,240)` when hash > 0.93, dark speck `(164,170,190)` when hash < 0.06.
  Add drift texture: when `0.5 + 0.5 * sin(x * 0.4) * sin(y * 0.3) > 0.8`, paint `(176,180,198)`, so the
  32x32 tile is not flat. It must still tile.
- Change the lighting, see G2: the outdoor ambient becomes `(46,42,58)`. On screen, snow is then about `(35,33,48)`.
- The area outside every floor (room background) must be `(40,38,50)` pre-light (about `#07060b` on screen).
  In **`o_world25` Draw Begin (`Draw_72.gml`)**, after `style25_assets()`, draw
  `draw_box(cam_x, cam_y, cam_x + S25_VIEW_W, cam_y + S25_VIEW_H, make_color_rgb(40,38,50), 1)`
  using the real view position (`camera_get_view_x/y(view_camera[0])`). Draw Begin runs before every
  Draw. If a room has a Background layer with a colour, set the layer colour to the same value instead.

### G2. One blue ambient for the whole room: use a warm inside and a cold outside
- Now: `o_world25 Create` sets `ambient = merge_color(c_white, S25_NIGHT, darkness)`, which is `(94,100,133)` at
  darkness 0.75, the same blue everywhere.
- Target: two ambients, scaled by the room's `darkness` so the room knob and the fuse box still work:
  ```
  #macro S25_AMB_IN  make_color_rgb(80, 66, 84)    // inside the house, at darkness 0.75
  #macro S25_AMB_OUT make_color_rgb(46, 42, 58)    // outside, at darkness 0.75
  // in o_world25 (Create, and again in fusebox_cut instead of the S25_NIGHT line):
  var _k = night ? (1 - clamp(darkness, 0, 1)) / 0.25 : 255 / 46;  // 1 at darkness 0.75
  amb_in  = make_color_rgb(min(255, 80 * _k), min(255, 66 * _k), min(255, 84 * _k));
  amb_out = make_color_rgb(min(255, 46 * _k), min(255, 42 * _k), min(255, 58 * _k));
  ```
  (Daylight rooms: keep `ambient = c_white` as now. They do not use the light map.)
- **`o_world25 Draw_0.gml`**: replace `draw_clear(ambient)` with:
  1. `draw_clear(amb_out)`;
  2. `with (o_floor25)` whose style has no "snow": `draw_box(bbox_left-_vx, bbox_top-_vy, box_x2()-_vx, box_y2()-_vy, amb_in, 1)`;
  3. `with (o_wall25)` whose `wall_face[0] != global.s25_siding`: the box from `bbox_top - S25_WALL_H*S25`
     to `box_y2()`, in `amb_in` (inner wall faces and caps are inside);
  4. `with (o_wall25)` whose face is siding: the box from `bbox_top - S25_WALL_H*S25` to `box_y2()`, in `amb_out`.
  Draw all of these with `bm_normal`, **before** switching to `bm_add` for the lights.
- **`style25_light_at()`** must keep matching what is drawn. The base becomes the luminance of the local ambient:
  inside `0.283 * _k`, outside `0.177 * _k` (now `0.25` everywhere). "Inside" means the point is in a non-snow o_floor25.
  Tell the gameplay track: indoor base light goes 0.25 to 0.28. That is a small balance change and should be re-checked.

### G3. Lit areas show the art at full daytime colour (orange floors)
- Now: floor under a lamp is `#9e4721` (reference `#784a44`, peak `#8a524a`). The sheets are a bright daytime pack.
- **Grade the TopDownHouse sheets once at load** (runtime, in `style25_assets()`), into new sprites
  `global.s25_sheet[$ "furniture1"]`, `"furniture2"`, `"floors"`, `"doors"`, `"small"`.
  Then use them everywhere instead of the raw sheets: `style25_catalog()` (`_f`), `style25_floor_draw()`,
  `style25_face()`, `style25_wall_draw()` windows, `scr_doors` door drawing, `scr_loot25` `loot25_look`.
  A helper `style25_sheet(_spr)` should return the graded copy, or the raw sheet if grading has not run yet.
  How:
  1. Draw the sheet onto a surface of its size (`draw_clear_alpha(c_black, 0)`, `draw_sprite(spr, 0, 0, 0)`).
  2. `buffer_get_surface(buf, surf, 0)` (buffer of `w*h*4` bytes, `buffer_fixed`, alignment 1).
     **Check the byte order once**: paint pixel (0,0) pure red `(255,0,0)` on a test surface and read the
     first 4 bytes. GameMaker documents surfaces as RGBA; if byte 0 is 0 and byte 2 is 255, it is BGRA. Swap accordingly.
  3. For every pixel with alpha > 0, apply the rules below in this order, then `buffer_set_surface` and
     `sprite_create_from_surface(..., false, false, 0, 0)`. Free the buffer and surface.
     - **Outline remap**: if the RGB is exactly one of `#3e0e0e #4e2d17 #633919 #4b2a10 #3e181b #4f1c16 #47190f #564602`,
       set it to `(28,18,21)` `#1c1215` and skip the other rules.
     - **Window glass** (blue above red+10 and green+10, luminance > 110; that is the lavender `#a79bc7` family):
       set it to `(58,66,96) + (L-150)*0.35` per channel (`L` = luminance), so the glass becomes night glass and keeps its highlight stripe.
     - **Everything else**: desaturate 45 % (`c = c + (L - c) * 0.45`), then multiply by 0.88.
       (Tuned in the art track: 30 % / 0.92 left the floors and fabrics too orange next to the reference.)
  Cost: about 230k pixels, once per game. It runs inside the first Draw Begin, which is fine.
  The sheets have few unique colours (31-178), so you can cache results in a struct keyed by the colour integer.
- Characters (burglar, NPCs) are **not** graded: they keep their own palettes (see 3.3).

### G4. Wall tops are light brown and look like wooden beams
- Now: `S25_CAP (99,57,25)`, `S25_CAP_EDGE (58,32,14)`. On screen `#24160d`, a brown band.
- Target (pre-light), in **`scr_style25` macros + `style25_wall_draw()`** and `scr_doors` (it uses the same macros):
  - `S25_CAP = (52,44,56)` `#342c38`
  - `S25_CAP_EDGE = (16,11,14)` `#100b0e` (outline, 1 art px, same places as now)
  - New `S25_CAP_HI = (78,64,74)` `#4e404a`: a 1 art px line along the **bottom edge of the cap** (the row just above the face,
    `draw_box(_s, _y2 - _h - _e, _t, _y2 - _h, S25_CAP_HI, fade)` for each open run of the bottom edge).
  On screen inside: about `#12 0e 14`, which matches the reference `#141116`.

### G5. Wall faces are bright flat colour slabs (olive, orange, white stripes)
- Now: olive face on screen `#5c3d0a`, the orange band and the white stripe paper are the brightest things in the room.
  Reference walls (`#201412`-`#2e1f1c`) are darker than the floors.
- Target, in **`style25_wall_draw()`** and the door-frame face in **`scr_doors`** (the `draw_sprite_part_ext` of `_face`): draw
  every face (not siding) with colour `make_color_rgb(150,138,150)` instead of `c_white` (multiply = about 0.57 brightness, slightly cool).
- **Fake a shorter wall** (cutaway feel): after drawing each face, darken its top part with flat bands, colour `(20,14,18)`:
  rows 0-15 of the face (art px from the top) alpha `0.45`, rows 16-19 alpha `0.25`, rows 20-23 alpha `0.10`, all times `fade`.
  Then only the lower 24 art px read as wall, like the reference's 14-22 art px.
- **Wall-base shadow on the floor** (replaces the 1 art px `0.6` line at `_y2 - _e`): three 1 art px rows below
  the wall foot (on the floor, `_y2` to `_y2 + 3*S25`), colour `(16,10,14)`, alpha `0.40`, `0.22`, `0.10`.

### G6. Lights: too big, too flat, and centred at bulb height instead of on the floor
- Now: radius `floor_lamp 90`, `table_lamp 60`, `fireplace 110`, `tv 34` (art px). Falloff `(1-d)^2`.
  The lamp's pool is centred 40 art px above the floor, so it lights the wall more than the floor. Glow `0.22` at `0.9 R`.
- Target:
  - **Pool on the floor**: in **`style25_prop_create()`**, create the o_light25 at `_ay - min(_l[1], 6) * S25` (on the floor),
    and pass `bulb_y: _ay - _l[1] * S25` (new o_light25 variable; in `o_light25 Create` default `bulb_y = y` when not given).
    The glow pass in `o_world25 Draw_0.gml` uses `bulb_y`. `style25_light_at` keeps using `x, y`.
  - **Radii**: multiply catalog radii by 0.85: `floor_lamp 76`, `table_lamp 50`, `fireplace 94`, `tv 30`. Placed
    o_light25 in rooms: rooms track scales `radius` by 0.85 too. Use more, smaller lights instead (see 2.G10).
  - **Falloff** (`global.s25_light` in `style25_assets()` and the same formula in `style25_light_at()`), with `t = r / 64`:
    `v = 0.6 * sqr(max(0, 1 - t)) + 0.4 * sqr(max(0, 1 - t / 0.35))`.
  - **Colours** (`style25_light_colour()`): `warm (255,176,96)`, `fire (255,150,64)`, `cool (120,150,230)`,
    `tv (110,150,255)`, `white (255,236,200)`. Porch and entrance lights use `warm`, never `white` or `cool`.
  - **Glow pass** (after the multiply, `bm_add`): size `min(0.3 * radius, 28)` art px radius, alpha `0.30 * power_now`, at `(x, bulb_y)`.
  - Intensity stays 1. The additive light map saturates by itself.
  - Fire flicker: keep it (`0.86 + 0.08 sin + 0.06 random`).
  The mock-up uses exactly these numbers.

### G7. Windows are lavender rectangles; nothing glows from the house
- Now: outer siding windows show lavender glass, slightly darkened. Inner windows on back walls look the same.
- Target:
  - **Outer windows (siding walls)**: paint a runtime sprite `global.s25_window_lit` (26x29 art px, the same frame
    shape as the sheet window at `131,51`), with outline `(28,18,21)`, frame `(92,58,40)`, mullions `(60,38,28)` and four panes
    `(255,196,120)` with a 1 art px top-left highlight `(255,226,170)`. In **`o_world25 Draw_0.gml`** after the multiply
    (emissive pass), `with (o_wall25)` if siding and `windows > 0`: draw it over each window at alpha `0.9 * fade`, then
    `spr_glow` additive at the pane centre, size 40 art px across, colour `(255,170,90)`, alpha `0.25`.
    In the light map pass, also add a warm spill on the snow under each lit window: `global.s25_light` at
    `(window x, wall foot + 10 art px)`, x-scale for 44 art px, y-scale for 20 art px, colour `(255,170,90)`, alpha `0.45`.
  - A window is lit while the power is on (no o_fusebox25 has `cut == true`). When the power is cut: no emissive pass and no spill,
    the window shows the graded dark glass.
  - **Inner windows (any non-siding wall)**: keep the graded glass (night glass from G3). Add moonlight: a light-map
    blob at the wall foot under the window, radius 36 art px, colour `(120,150,230)`, alpha `0.18`.

### G8. Prop and character outlines wash out; contact shadows are weak
- The outline remap in G3 fixes the sheets. Painted art (`style25_pixel_colour("o")` `(35,26,33)`, bed `o`, loot outlines)
  changes to `(28,18,21)`, except the burglar and NPCs, which keep `(35,26,33)` so they stay readable in the dark.
- `style25_prop_draw()` shadow: alpha `0.35` becomes `0.45`, colour `make_color_rgb(10,6,10)` (instead of white tint on the sprite).
  NPC and player shadows: `0.45` becomes `0.5`.

### G9. Walls are 48 art px tall, the reference's are 14-22
- Do **not** change `S25_WALL_H` in 0.5: doors on the sheet are 46 art px, and occlusion, the door code, cameras, lasers and
  every room generator depend on 48. G5's top darkening gives most of the lower-wall look. Revisit in 0.6 together with shorter doors.

### G10. Rooms are empty and the walls are bare
- Now: the cottage living room (about 400x160 art px) has 8 props, 1 rug and 2 lights.
- Target per room (rooms track places, art track provides the kinds, see 4A):
  - at least 1 prop or decor per 2500 art px² of floor (= 1 per 10,000 room px²); at least half of them small (16x16 art px or less);
  - at least 1 wall-hung item per 48 art px of back wall (picture, shelf, clock, sconce, calendar), drawn on the wall face;
  - a rug in every room over 3000 art px²; rugs graded dark (they will be, after G3);
  - at least 2 light sources in every room over 4000 art px² (sconce, table lamp, candle, TV), at least 1 in every other room;
  - small items on top of tables, counters and desks (use `TopDownHouse_SmallItems` pieces as o_decor25 kinds, and loot).
  - Keep the paths the guards walk and the stealth routes clear: clutter goes along the walls and in corners.

### G11. Snowfall is bright and falls inside the house
- Now: flakes are full white, alpha up to 0.85, drawn after the lighting, and they also fall over the rooms.
- Target, in **`o_world25 Step_0`** (part type) + a mask in Draw:
  - `part_type_alpha3(snow_type, 0, 0.55, 0)`, `part_type_colour1(snow_type, make_color_rgb(200,200,215))`, 1-2 flakes per step as now.
  - Mask the rooms out: `part_system_automatic_draw(snow_sys, false)`. In `o_world25`, add a Draw End event (or put it at the end
    of `Draw_0`): draw the system into a view-sized surface, then `gpu_set_blendmode(bm_subtract)` and draw boxes over every
    non-snow o_floor25 and every o_wall25 (from `bbox_top - S25_WALL_H*S25` to `box_y2()`), camera-relative. Then `bm_normal`
    and draw the surface at the view position. Flakes show only over outdoor snow.

### G12. Vision cones are big pale flat wedges
- Now: yellow `0.2`, camera blue `0.18`, normal blend. On the dark scene they read as grey fog (see `now_mansion_view.png`).
- Target (`scr_stealth` `stealth_cone_draw()`, `o_stealth25 Draw_0`, `scr_security` `security_draw_cones()`), see 3.6.

### G13. The route map is circles on a flat background
- See 3.1 and 4B. Mock: `mock_route_map.png`.

### G14. HUD panels are soft and rounded; the reference uses dark square panels with a thin border
- See 3.2.

---

## 3. Style guide for new art

### 3.0 Master palette (use these names in code comments; pre-light unless marked)
| Name | RGB | Use |
|---|---|---|
| INK | (28,18,21) `#1c1215` | outline of all props, map icons, loot |
| INK_CHAR | (35,26,33) `#231a21` | outline of the burglar and NPCs (unchanged) |
| CAP / CAP_HI / CAP_EDGE | (52,44,56) / (78,64,74) / (16,11,14) | wall tops |
| AMB_IN / AMB_OUT | (80,66,84) / (46,42,58) | light map ambients |
| VOID | (40,38,50) | outside everything |
| SNOW / SNOW_HI / SNOW_LO | (196,200,214) / (226,230,240) / (164,170,190) | snow tile |
| WOOD_EXT / WOOD_EXT_HI / WOOD_EXT_LO | (78,52,44) / (96,66,54) / (40,26,26) | siding planks (replace (62,48,46)/(74,58,54)/(44,33,33)) |
| STONE / MORTAR | (62,56,62) / (34,28,34) | siding stone base (replace (78,78,88)/(50,50,58)) |
| PINE / PINE_LO / PINE_SNOW | (24,48,37) / (16,32,25) / (138,131,150) | trees outdoors and on the map |
| LAMP | (255,176,96) | warm light colour |
| FIRE / FIRE_CORE | (255,150,64) / (255,196,84) | flames (emissive) |
| GLASS_LIT / GLASS_LIT_HI | (255,196,120) / (255,226,170) | lit window panes (emissive) |
| GLASS_NIGHT | (58,66,96) | unlit glass (graded sheets) |
| FAIRY | (255,242,202), (225,255,214), (255,201,162), (212,248,222), (255,120,110) | string lights, cycle in this order |
| UI_FILL / UI_BORDER | (7,9,10) at alpha 0.88 / (41,43,47) | HUD and map panels |
| UI_TEXT / UI_TEXT_DIM / UI_TEXT_OFF | (232,232,234) / (168,168,176) / (94,94,104) | text |
| GOLD | (255,214,74) (= HUD_GOLD) | reward, reachable, loot glint |
| GREEN | (110,200,110) `#6ec86e` | "you are here", OK. Replaces the minty HUD_GREEN (46,204,113) in new art |
| RED | (235,64,52) (= STEALTH_RED) | danger, "!", alarm |

### 3.1 Route map screen (`objects/o_map/Draw_64.gml`, map functions in `scripts/scr_run`)
Goal: a cozy snowy night neighbourhood seen from above, in the same pixel scale as the game (1 art px = 4 GUI px, canvas 480x270 art px). See `mock_route_map.png`.

Build it as art, not as GUI primitives:
- Paint the static map (ground, roads, trees, houses, lamps) **once** into a 480x270 surface `map_surf` in o_map (rebuild if `!surface_exists`), then
  `draw_surface_ext(map_surf, 0, 0, 4, 4, 0, c_white, 1)` with `gpu_set_texfilter(false)`. Hover/selection effects, glows, snow and labels are drawn on top each frame.
  Node positions: the GUI coords in `map_build()` divided by 4 (art px). (0.5: the route is generated, see `scripts/scr_map`: columns from x 160 to 1760, lanes y 248 / 420 / 592 / 764, start and boss at y 508.)
- **Ground**: base `#2c2833`. Drift patches `#3a3542` where `(sin(x*0.07+y*0.03)+sin(x*0.023-y*0.09)+sin((x+y)*0.05))/3 > 0.25`.
  Dark bare patches `#141218` below -0.72. Sparkle `#514a5c` on 1.5 % of pixels (`style25_hash(x,y) > 0.985`).
  Paint pixel rows (480x270 = 130k boxes is too slow): paint in 2x2 or 4x4 art px blocks, or use 8 px wide `draw_box` runs of one colour.
- **Roads**: L-shaped streets, not diagonals. For an edge from A to B: horizontal from A to `mx = (A.x+B.x)/2`, vertical to B.y, horizontal to B.
  Road 7 art px wide, fill `#4a4352`, 1 art px border `#16131a` each side, two tyre tracks `#3b3542` at ±2 art px from the centre line.
  Roads already travelled: footprints `#6e6578`, 1 art px dots every 4 art px, alternating ±1 art px from the centre line.
- **Trees**: pine 9x13 art px: 5 tiers, each tier row `PINE_LO` with the row below `PINE`, 1 art px `PINE_SNOW` on the left tip of each tier, trunk 1x3 `#2a1c16`.
  Scatter about 80-140 with a fixed seed (`random_set_seed(4)` before, `randomize()` after), never within 24x22 art px of a node or 6 art px of a road.
- **Street lamps**: 1x8 post `#221c20`, bulb 1 art px `#ffe1a7` (emissive), additive `spr_glow` 32 art px across, colour LAMP, alpha 0.30. One every 100-120 art px of road, alternating sides.
- **Node icons** (bottom-centre at the node, `y + 6` art px; all with INK outline, roof with a 1 art px `#b8b2c4` snow line along both slopes):
  | kind | size (art px, wall part) | walls | roof | detail |
  |---|---|---|---|---|
  | start (hideout) | 22x12, roof +7 | `#5a3a2e` | `#2a2030` | red door `#a02f2a`, garage door 8x6 `#3a3a44` |
  | house (cottage/tutorial) | 20x11, roof +7 | `#6a4834` | `#3a2222` | 2 windows 4x4 |
  | house (townhouse/apartment) | 30x14, roof +10 | `#5a3a2e` | `#2a2030` | 3 windows; apartment: 18x24 tower instead, 2x3 windows |
  | boss (mansion) | 44x18, roof +14 | `#5e5056` | `#221a26` | 5 windows, 2 chimneys 3x5 |
  | shop | 22x11 | `#3e4a5a` | `#2a2a34` | awning 22x3, alternating 2 art px stripes `#b8443a` / `#e8dcc0` |
  | den (dice) | 18x10 | `#3a3028` | `#221c22` | green lantern 2x2 `#7adf7a` (emissive) by the door, a white 3x3 die sign |
  | event (?) | signpost 1x14 post `#3a261c`, board 13x6 `#6a4834` | | | "?" in UI_TEXT on the board |
  Windows are 4x4 art px with INK outline: GLASS_LIT `#ffc46a` when lit, `#2a2a3a` when dark.
- **States**:
  - *can go* (`map_can_go`): windows lit, plus additive glow 20 art px per window (LAMP, 0.35); gold ellipse ring
    34x10 art px (1 art px line, GOLD) around the icon base, alpha `0.6 + 0.4 * sin(current_time / 250)`; label UI_TEXT.
  - *hover* (only nodes you can go to): icon drawn 1 art px higher (4 GUI px), ring solid at alpha 1 and 2 art px thick,
    a 1 art px outline around the icon in `#ffe9a8`, label panel border becomes GOLD.
  - *current* (`global.run.node`): the burglar's front frame (`global.s25_burglar` frame 0, needs `style25_assets()`; o_map can call it once in Draw GUI Begin,
    it is guarded) standing 14 art px right of the icon; label UI_TEXT in GREEN.
  - *done* (visited houses): windows dark, a 5x3 "police tape" strip `#e8c84a`/INK diagonal on the door; label UI_TEXT_DIM.
  - *not reachable yet*: windows dark, whole icon at 60 % (draw it pre-multiplied darker when painting, `merge_colour(col, c_black, 0.4)`); label UI_TEXT_DIM.
- **Labels**: house title (`house_title`) or kind name, LilitaOne, 26 GUI px tall, centred 14 art px below the node, on a panel (3.2) with 14 GUI px side padding.
- **Header**: "Cash $X    Lockpicks N" on a panel at (28,24)-(560,92) GUI px, text 34 GUI px UI_TEXT. Footer hint at (28,1000), 26 GUI px UI_TEXT_DIM: "Click a lit house to go there".
- **Overlays**: falling snow (as in the rooms, flakes 1 art px = 4 GUI px, `(200,200,215)`, alpha 0.5, 1 flake per step, falling 0.5-1 art px per step)
  and a vignette `spr_vignette` multiplied at alpha 0.5 (as o_game does), drawn after the map, before the labels.

### 3.2 HUD panels (`scripts/scr_art` `draw_panel`, used by o_game, o_stealth25, map, shop, den, event)
- Fill UI_FILL `(7,9,10)` alpha **0.88**. Border UI_BORDER `(41,43,47)`, **2 GUI px**. Corner radius **6 GUI px** (now 14-28).
  Implement as `draw_panel_ui(x1,y1,x2,y2)`: outer `draw_panel(..., 6, UI_BORDER, 0.95)` then inner `draw_panel(x1+2, y1+2, x2-2, y2-2, 5, UI_FILL, 0.88)`.
  Keep `draw_panel` itself unchanged for the old flat rooms.
- Padding: 16 GUI px inside. Panels 24 GUI px from the screen edges. Between panels: 12 GUI px.
- Text: UI_TEXT for values, UI_TEXT_DIM for labels ("Lockpicks"), GOLD only for money gained, RED only for danger.
- Meter bars (eye meter): track `(0,0,0)` alpha 0.55 as now, 2 GUI px UI_BORDER frame; fill colour unchanged (yellow to red).
- Key caps ("E", "Shift"): `(232,232,234)` fill, radius 4, text `(7,9,10)`.
- Font: keep LilitaOne in 0.5 (no new downloads). Stretch goal (0.6): a 5x7 pixel font painted from rows at runtime and registered with `font_add_sprite_ext`, drawn at 4x.

### 3.3 NPC outfits (`style25_outfit()`); characters are not graded
Characters keep stronger colours than the set so they read in the dark, but they are 10-15 % more muted than now:
| outfit | hair h/H | clothes c/C | accent a | trousers q/Q | shoes f |
|---|---|---|---|---|---|
| pyjamas | (122,78,48)/(88,54,34) | (132,160,200)/(96,118,166) | (132,160,200) | (124,150,192)/(90,110,156) | (150,58,58) |
| house | (74,48,32)/(52,34,24) | (164,70,62)/(120,48,44) | (164,70,62) | (68,86,130)/(50,64,98) | (60,44,36) |
| dress | (210,172,96)/(166,128,64) | (120,78,138)/(88,54,104) | (210,172,96) | (70,68,80)/(52,50,60) | (60,44,36) |
| guard | (44,40,46)/(28,26,32) | (54,66,108)/(38,46,80) | GOLD (255,214,74) badge | (44,48,64)/(32,34,46) | (26,24,26) |
| butler | (150,150,158)/(112,112,120) | (40,38,48)/(26,24,32) | (226,226,232) | (36,34,42)/(24,22,28) | (20,18,22) |
| maid | (96,60,40)/(70,42,28) | (44,44,64)/(30,30,46) | (226,226,232) | (214,216,226)/(180,184,200) | (26,24,26) |
Skin `s (232,186,148)`, `S (196,142,108)`. Burglar unchanged (it is the hero: red beanie `(184,52,46)` is the one strong red on screen).
New outfits follow the same rule: one main hue, dark value 72-75 % of the light value, no white larger than 6 px.

### 3.4 Loot icons (`scripts/scr_loot25`)
- Max 16x16 art px (LOOT25_CELL), usually 8-12 wide. INK outline `(28,18,21)`, 1 art px.
- At most 3 shades per material plus one 1 art px highlight. Gold `(255,214,74)/(204,150,40)/(150,100,30)` + `(255,244,190)`;
  silver `(200,204,214)/(140,146,160)/(92,96,110)` + white; cash `(120,170,90)/(84,126,64)` + `(196,226,160)`; gems `(120,200,255)` or `(230,80,110)`.
- Loot is drawn before the lighting (so it is dark in dark places). The gold glint (`loot25_draw_glint`) stays: it is the gameplay cue.
  Keep its alpha `0.10 + 0.08 * pulse` out of reach and `0.3` white in reach.

### 3.5 Outdoor and wall decor kinds (new o_decor25 / o_prop25 kinds, painted at runtime into `global.s25_made` or a new `global.s25_decor`)
| kind | size art px (w x h, foot) | palette | light |
|---|---|---|---|
| `wall_sconce` (on a wall face, flat foot 1) | 6x8 | INK, brass `(150,110,60)`, shade `(240,200,140)` emissive | warm, radius 40, height 30 |
| `picture` (wall) | 12x9 / 16x10 | INK, frame `(92,58,40)`, canvas 3 muted colours | none |
| `wall_shelf` (wall) | 24x6 | INK, wood `(110,70,46)`, 3-4 coloured 2x4 books | none |
| `candle` (on tables) | 3x6 | wax `(230,220,200)`, flame 1x2 FIRE_CORE emissive | fire, radius 14, flicker |
| `string_lights` (along a fence or wall top, any width) | w x 3 | wire INK, a bulb every 6 art px cycling FAIRY, emissive + 3x3 glow alpha 0.35 | none (too small) |
| `fence` (o_prop25, tiles horizontally) | 32x20, foot 4 | planks `(52,40,44)`, top edge `(86,64,66)`, gaps INK, snow cap 1 art px SNOW | none |
| `pine` | 22x34, foot 6 | PINE/PINE_LO tiers, PINE_SNOW tips, trunk `(42,28,22)` | none |
| `street_lamp` | 10x40, foot 4 | post `(34,28,32)`, head `(54,46,50)`, bulb 4x2 `(255,225,167)` emissive | warm, radius 46, height 36, plus a light wedge 24 art px wide at the bottom |
| `barrel_fire` | 12x16, foot 8 | barrel `(60,52,56)` bands INK, flames 3 frames FIRE / FIRE_CORE emissive | fire, radius 50, flicker |
| `mailbox` | 8x16, foot 3 | `(50,36,38)`, flag RED, snow cap | none |
| `xmas_tree` | 26x38, foot 8 | PINE, star GOLD emissive, 10-12 FAIRY bulbs emissive, presents 6x5 red/blue/green | warm, radius 40, intensity 0.6 |
| `tyre` | 12x7, foot 5 | `(26,22,26)`, hub `(60,56,62)` | none |
"Emissive" means: drawn again after the light-map multiply. Add an `emissive` rows layer per kind and draw it from `o_world25 Draw_0` after the multiply (`with (o_decor25)` / `with (o_prop25)` when `look.emit` exists), alpha `power_now` of its light when it has one.

### 3.6 VFX colours and alphas
| effect | where | target |
|---|---|---|
| Vision cone (person, idle) | `stealth_cone_draw`, `o_stealth25 Draw_0` | **additive** (`bm_add`), colour `(255,220,140)`, alpha 0.10 at the eye fading to 0.02 at the end; edge lines on both sides 2 room px wide, same colour, alpha 0.30 |
| Vision cone (seeing you) | same | additive `merge_colour(STEALTH_ORANGE, STEALTH_RED, detect)`, alpha 0.20 to 0.04, edges 0.55 |
| Camera cone | `security_draw_cones` | additive `CAMERA_BLUE (90,200,255)`, alpha 0.08 to 0.02, edges 0.30; seeing: RED 0.20, edges 0.55 |
| Noise ring | `o_stealth25 Draw_0` | colour `(255,236,200)`, 2 room px thick (draw two circles r and r-1, or `draw_circle` with precision 32 twice), alpha `0.45 * (1 - t)`. Radius snapped to even room px |
| Laser beam | `scr_security` laser draw | core 2 room px, LASER_RED alpha 0.9; additive halo 6 room px wide alpha 0.25 (draw after the lighting); also a light-map line 16 room px wide, colour (255,40,40) alpha 0.25, so the floor under the beam glows red |
| Alert "!" | `stealth_npc_draw_marks` | pixel glyph 3x9 art px (6x18 room px): RED body, INK_CHAR outline, 1 art px `(255,180,170)` highlight. Pop at 2x scale for 6 frames, then 1x (integer scales only) |
| "?" | same | pixel glyph 5x9 art px, `STEALTH_YELLOW (255,222,96)`, INK_CHAR outline; size grows in whole steps 1x/2x, alpha `0.4 + 0.6 * heard` |
| "z" | same | keep, colour `(200,200,215)`, alpha 0.8 |
| Dust puffs | `style25_dust_draw` | keep the shape. Colour indoors `(150,140,130)` alpha 0.35; on snow `(226,230,240)` alpha 0.5 |
| Footprints in snow (new, optional) | o_player when on a snow floor | 2x1 art px `(150,150,170)` alpha 0.5, every step, fading over 6 s |
| Loot glint | `loot25_draw_glint` | unchanged |
| Alarm tint | `security_draw_alarm_tint` | unchanged (`spr_vignette` RED 0.35-0.70) |
| Popups ("+$650") | o_popup | GOLD text with INK 2 px shadow, unchanged size |

### 3.7 Text colours (everywhere in GUI)
- Body / values UI_TEXT `(232,232,234)`; labels and hints UI_TEXT_DIM `(168,168,176)`; disabled UI_TEXT_OFF `(94,94,104)`.
- Money gained / reward: GOLD. Danger, BUSTED, alarm: RED. Success, "you are here": GREEN `(110,200,110)`.
- Rating letters keep the `SCORE_*_COLOUR` macros.
- Text over the game world always uses `ui_text_shadow` (shadow INK at 50 %).

---

## 4. Prioritised TODO

### (A) Art track: rendering, lighting, environment (in this order)
1. **Two ambients + floor/wall ambient pass** (G2): macros `S25_AMB_IN/OUT`, `amb_in/amb_out` in `o_world25 Create`, the four-step clear in `o_world25 Draw_0`, the same update in `scr_security fusebox_cut`, and `style25_light_at` base 0.283/0.177 times `_k`. Keep `S25_NIGHT` only if something else still uses it.
2. **Snow tile + void colour** (G1): new snow colours and drifts in `style25_assets`; VOID box in `o_world25 Draw_72`.
3. **Light shape** (G6): new `global.s25_light` falloff, the same falloff in `style25_light_at`, new light colours, catalog radii times 0.85, pool on the floor + `bulb_y` (o_light25 Create default, `style25_prop_create`, glow pass), glow size and alpha.
4. **Sheet grading** (G3): `style25_grade_sheets()` called from `style25_assets()`, `style25_sheet()` lookup, replace raw sheet references in scr_style25, scr_doors, scr_loot25 (and o_door25 / o_safe if they draw sheet parts). Log the byte order once with `show_debug_message`.
5. **Wall tops and faces** (G4, G5): cap colours + CAP_HI line; face multiply `(150,138,150)`; top-darkening bands; wall-base shadow rows. Same in the door frame drawing in scr_doors.
6. **Lit windows** (G7): `global.s25_window_lit` sprite, emissive pass, snow spill, power-cut check, moonlight blobs for inner windows.
7. **Siding palette** (3.0 WOOD_EXT/STONE) in `style25_assets`.
8. **Outlines and shadows** (G8): painted-art outline to INK, prop shadow 0.45 `(10,6,10)`, person shadows 0.5.
9. **Snowfall** (G11): colour, alpha, indoor mask.
10. **Emissive layer for props**: fireplace flames (a 3-frame 10x6 art px flame painted at runtime, drawn after the multiply over the fireplace opening), lamp shades (`floor_lamp`/`table_lamp`: redraw the shade part of the sheet additively at alpha 0.5 with LAMP), TV screen (`tv_desk`: 10x6 art px `(110,150,255)` alpha 0.6).
11. **New decor kinds** (3.5): `wall_sconce`, `picture`, `wall_shelf`, `candle`, `string_lights`, `fence`, `pine`, `street_lamp`, `barrel_fire`, `mailbox`, `xmas_tree`, `tyre`. Add them to `style25_catalog` with `light` where listed. Wall kinds need `depth` just in front of the wall they hang on (the wall's `-box_y2() - 1`) and no collision (foot 0). Update `tools/render_room.py` so it knows them (it parses the catalog; painted ones need the same rows).
12. **Dress the hideout like the reference** (with the rooms track): yard fence with `string_lights`, `barrel_fire`, `xmas_tree` and `mailbox` by the entrance, `street_lamp` by the drive, pines in the corners, `tyre`s. The owner's reference **is** a hideout ("Your Base"), so this room should look closest to it.
13. Re-render all 2.5D rooms with `--night` and compare the luminance stats to 1.2 (target mean 26-38, median 20-35, 99th percentile 90-130). Update `tools/render_room.py` to the new lighting (the mock `mock_render_room.py` shows how) so other tracks see the real look.

### (B) Roguelike/map track: route map and UI art
1. **Map surface**: paint ground, roads (L-shaped), trees and lamps once into `map_surf` (480x270), draw at 4x with texfilter off (3.1). Free it in o_map Clean Up.
2. **Node icons** per kind and the house variant per room (cottage, townhouse, apartment tower, mansion), with the five states (can go / hover / current / done / not yet). Hover hit-test: keep the 45 GUI px radius around the node.
3. **Glows and overlays** each frame: window glows, lamp glows, pulsing gold ring, falling snow, vignette.
4. **Labels and header** on the new panels (3.2), text colours from 3.7, footer text "Click a lit house to go there".
5. **New panel style** `draw_panel_ui` (3.2) and switch the 2.5D HUD (`o_game Draw_64`, `o_stealth25 Draw_64`), shop, den, event and results screens to it. Old flat rooms keep `draw_panel`.
6. Replace `HUD_GREEN` with GREEN `(110,200,110)` in new or changed UI only (the old flat HUD may keep it).
7. Shop/den/event screens: use the map ground (or a dark VOID fill `(18,16,22)`) as background instead of flat `(24,26,34)`, so all screens share the night look.
8. (Stretch) runtime 5x7 pixel font with `font_add_sprite_ext`.

### (C) Gameplay track: small VFX tweaks
1. **Cones** to additive light-like wedges with edge lines (3.6). Keep the colour logic (yellow / orange-to-red / camera blue).
2. **Noise rings**: 2 room px thick, `(255,236,200)`, alpha `0.45 * (1 - t)`.
3. **"!" and "?"** as painted pixel glyphs with integer pop scales (3.6); keep their timing and positions.
4. **Lasers**: additive halo after lighting and a red floor glow in the light map.
5. **Dust** colours per floor type; optional snow footprints.
6. After (A)1 and (A)3 land, re-check stealth balance: indoor base light goes from 0.25 to 0.28, lamp radii shrink by 15 %, and the falloff has a brighter core. If guards spot the burglar too easily, adjust `STEALTH_*` constants, not the art.

---

## 5. Rules that do not change
- Pixel art stays crisp: draw at whole art px positions (`round(v / S25) * S25`), integer scales only, `gpu_set_texfilter(false)` in 2.5D rooms.
- No external downloads. New art is code: pixel rows painted on surfaces in `style25_assets()` (or a function it calls), or parts of the existing TopDownHouse sheets.
- Everything in the night is darkened by the light map, except: light sources (emissive), the gold loot glint, cones/rings/lasers, "!"/"?" marks, snowfall, popups and the HUD.
- What the player sees must match what the guards "see": any change to the drawn light (ambient, falloff, radius) must be mirrored in `style25_light_at()`.
- Flat rooms (`tutorial, level1, level2, level3`) are untouched: guard new behaviour with `style25_active()` or keep it inside 2.5D-only objects.
