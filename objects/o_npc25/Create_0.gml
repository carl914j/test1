/// A person living in the house (2.5D rooms only, see scr_stealth).
/// Place a block where they STAND: the middle of the block's bottom edge is their feet.
/// Variables (double-click the instance in the room editor):
///   kind       - "sleeper": lies asleep, cannot see, but hears footsteps. A "?" grows with
///                           every sound; when it is full they get up and look at the sound.
///                "talker":  stands facing `facing` and chats. Every `look_every` seconds they
///                           glance towards `look_dir` for 2 seconds.
///                "patrol":  walks along `route`, waiting at each point.
///   facing     - "down", "up", "left" or "right"
///   route      - patrol only: "x,y,wait;x,y,wait;..." where the feet go (room pixels) and how
///                long to wait there (seconds). The patrol starts on the first point and walks
///                in straight lines, so leave a clear path between the points.
///   look_every - talker only: seconds of chatting between two glances
///   look_dir   - talker only: where they glance: "down", "up", "left" or "right"
///   outfit     - "pyjamas", "house", "dress", "guard", "butler" or "maid". Empty: pyjamas for sleepers,
///                guard for patrols, house for talkers.

// The collision box becomes the feet (22 x 12), where the block's bottom middle was.
var _fx = box_cx();
var _fy = box_y2();
image_xscale = 22 / sprite_get_width(sprite_index);
image_yscale = 12 / sprite_get_height(sprite_index);
x += (_fx - 11) - bbox_left;
y += (_fy - 12) - bbox_top;

kind = string_lower(string_trim(kind));
outfit_name = string_lower(string_trim(outfit));
if (outfit_name == "") {
    outfit_name = "house";
    if (kind == "sleeper") outfit_name = "pyjamas";
    if (kind == "patrol") outfit_name = "guard";
}

// Where they look (degrees). view_dir turns smoothly towards view_target.
base_dir = stealth_dir_angle(facing);
view_dir = base_dir;
view_target = base_dir;

// Sleepers: "sleep" -> "wake" (getting up) -> "awake" -> "sleep". Others are always "awake".
state = (kind == "sleeper") ? "sleep" : "awake";
state_t = 0;          // frames left of getting up
quiet_t = 0;          // frames since an awake sleeper last heard or saw something

// Hearing
heard = 0;            // 0..1, the "?" over their head; full = they react
heard_x = box_cx();   // where the last sound came from
heard_y = box_cy();
look_x = box_cx();    // what they are looking at when something caught their attention
look_y = box_cy();
alert_t = 0;          // talkers and patrols: frames left of looking at a sound / the burglar

// Seeing
seeing = false;       // true while they can see the burglar
was_seeing = false;   // seeing in the step before (to notice the moment they spot the burglar)
seen_pop = 0;         // 1 the moment they spot the burglar, back to 0 quickly: the "!" pops in
see_rate = 0;         // how much they fill the eye meter this step
see_close = 0;        // how close the burglar was in their cone this step (0..1), for the BUSTED debrief

// Talkers
routine_t = 0;        // counts through one chat + glance cycle
glancing = false;

// Patrols
points = [];          // the route, from stealth_read_route
goal = 0;             // which point they are walking to
wait_t = 0;           // frames left of waiting at a point
walk_speed = 1.2;     // room pixels per step
walk_base = walk_speed;  // their normal speed (jumpy patrols walk JUMPY_PATROL_SPEED, jumpy_step)
walking = false;
walk_t = 0;           // for the walking animation
step_ring_t = 0;      // frames since their last footfall ring (npc_footfall_step in scr_juice)
if (kind == "patrol") {
    points = stealth_read_route(route);
    if (array_length(points) > 0) {
        x += points[0].x - box_cx();
        y += points[0].y - box_cy();
        wait_t = points[0].wait;
        goal = 1 mod array_length(points);
    }
}

// Searching (see "searching" in scr_stealth): walking to a noise or to where they last saw
// the burglar, looking around, and walking back. home_x, home_y: where they stand (feet centre).
search = "";             // "", "turn", "go", "look", "check" or "back"
search_t = 0;            // frames into the current part of the search
search_x = box_cx();     // the spot they are going to look at
search_y = box_cy();
search_dir = base_dir;   // which way they look around at the spot
search_wardrobe = noone; // the wardrobe they saw the burglar climb into (they open it), or noone
search_ignore = [];      // furniture they stood in when the search started (a bed): never blocks them
trail = [];              // breadcrumbs { x, y } of the way there, walked backwards to get home
stuck_t = 0;             // frames they have been blocked in a row
go_t = 0;                // frames walking to the spot so far
home_x = box_cx();
home_y = box_cy();
q_pop = 0;               // 1 when a search starts, back to 0 quickly: the "?" bounces in
alert_sfx_t = 0;         // frames until the "!" sting may play again (no sting spam at a cone's edge)
search_kind = "";        // "noise", "sight" or "lamp": why the search started (stealth_search_start)
search_lamp = noone;     // the dark o_light25 they are going to switch back on (npc_notice_step), or noone
relight_t = 0;           // frames standing at that lamp so far (npc_relight_step, LAMP_RELIGHT_WAIT)
trail_start_len = 0;     // breadcrumbs left when the walk back started (the jumpy glance comes half way)

// Nerves (end of scr_stealth): jumpy guards, barks, listening at wardrobes.
jumpy = 0;               // 0..JUMPY_MAX: how jumpy they are this house (fruitless searches, relit lamps)
calm_t = 0;              // frames of calm (nothing heard, not searching); JUMPY_CALM_TIME s = one level down
search_saw = false;      // this search saw the burglar (then it was not fruitless)
glance_state = 0;        // the glance back on the way home: 0 not yet, 1 glancing, 2 done
glance_t = 0;            // frames left of that glance
listen_prop = noone;     // the wardrobe they listen at (search "listen")
listen_heard = 0;        // 0..1 what they heard from it (breath_step); 1 = they open it
listened = false;        // listened once this search already
listen_near = false;     // "listen": false while still creeping over to the wardrobe (npc_listen_step)
bark_gap = 0;            // frames before they may bark again (BARK_GAP)

// The last-known-position ghost (npc_ghost_draw in scr_juice, drawing only): an orange burglar
// silhouette where they last saw the burglar, while they search there.
ghost_x = box_cx();      // where they last saw the burglar (the burglar's feet-box middle)
ghost_y = box_cy();
ghost_a = 0;             // 0..1 how strong the ghost is (fades out over GHOST_FADE frames)
ghost_frame = 0;         // the burglar's standing frame then (0 front, 3 back, 6 side)
ghost_flip = 1;          // -1: facing left

// Sleepers on a bed (an o_prop25 "bed single" / "bed double" under their feet) are drawn
// just in front of it. The bed is looked up on the first End Step, once every prop exists.
on_bed = noone;       // the bed they lie on, or noone
bed_looked = false;   // true once on_bed has been looked up

depth = -box_y2();   // sorted with the furniture and the player
