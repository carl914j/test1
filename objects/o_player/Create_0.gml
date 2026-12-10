/// The burglar. Place exactly one in each room; its top-left corner is the start position.
/// The sprite is only the collision box - the character is drawn in the Draw event.
move_speed = 4;      // pixels per frame
pickup_range = 64;   // how close an item must be to steal it
target = noone;      // the item currently in reach
facing = 0;          // direction the character moves in, in degrees
draw_angle = 0;      // direction the character is drawn at (turns smoothly towards facing)
walk_t = 0;          // counts up while walking, for a small walking wobble
depth = -20;         // drawn on top of everything in the room
sneaking = false;    // 2.5D rooms: true while Shift is held (half speed, no footsteps)
step_noise_t = 0;    // counts up while walking; a footstep sound every STEALTH_STEP_EVERY frames
use_target = noone;  // 2.5D rooms: the door or safe in reach (see scr_doors)
dust = [];           // 2.5D rooms: dust puffs of footsteps { x, y, t, snow } (see style25_dust_step)
hidden = false;      // 2.5D houses: true while hiding in a wardrobe (see scr_stealth)
hide_prop = noone;   // the wardrobe (o_prop25) we are hiding in
hide_target = noone; // the wardrobe in reach that E would climb into
breath = 1;          // hiding: 0..1 breath left while holding it (breath_step in scr_stealth)
breath_hold = false; // hiding: true while Shift holds the breath
global.breath_heart = 0;   // 1 while someone listens at our wardrobe (the heartbeat races, scr_audio)
coin_hold = 0;       // 2.5D houses: frames C has been held (0 = not held; see player_coin_step)
coin_aim = false;    // true while aiming a coin (C held COIN_TAP_FRAMES or longer)
coin_aim_t = 0;      // frames spent aiming: swings the distance long-short-long
coin_cd = 0;         // frames until C works again after a throw
coin_hear = [];      // while aiming: the o_npc25 that would hear the coin land (coin_aim_update)
coin_aim_x = 0;      // while aiming: where the coin would land
coin_aim_y = 0;
knock_hold = 0;      // 2.5D houses: frames Q has been held for a knock (0 = not held; see player_knock_step)
knock_aim = false;   // true while the knock preview shows (Q held KNOCK_TAP_FRAMES or longer)
knock_cd = 0;        // frames until Q knocks again (KNOCK_COOLDOWN after a knock)
knock_block = 0;     // frames Q is ignored after a lockpick or the hideout menu was open
knock_hear = [];     // while the preview shows: the o_npc25 that would come (awake ones only)
knock_can = false;   // this Step: a wall or shut door is right in front to knock on
knock_buffer = false;   // a Q tap made during a hitstop, kept for the first Step after it (like coin_buffer)
knock_pressed = false;  // this Step's Q press, with any kept from a hitstop (used by player_knock_step)
// Presses made during a hitstop (juice_frozen skips the Step): kept and used in the first Step
// after it, so a quick tap of C or E is not lost (o_player Step_0).
coin_buffer = false; // C was pressed during the freeze
e_buffer = false;    // E was pressed during the freeze
coin_pressed = false;// this Step: C pressed (or pressed during the freeze just over); player_coin_step
e_pressed = false;   // this Step: E pressed (or pressed during the freeze just over); also player_use_step

// Collision box is always 28x28, whatever size the instance has in the room editor.
image_xscale = 28 / sprite_get_width(sprite_index);
image_yscale = 28 / sprite_get_height(sprite_index);

// Every room needs the game controller (HUD, timer). Create it if it is missing.
if (!instance_exists(o_game)) instance_create_depth(0, 0, 0, o_game);

// 2.5D rooms (with an o_world25) use a smaller collision box: just the feet.
if (style25_active()) style25_player_setup();
