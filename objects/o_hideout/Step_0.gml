/// While the planning panel is open: 1-3 buy upgrades, ENTER starts a fresh run.
/// (Esc / Q close the panel in End Step, see there.) Uses: menu_open, bought_t.
bought_t = max(0, bought_t - 1);
if (!menu_open) exit;

hideout_buy_step();
if (keyboard_check_pressed(vk_enter)) hideout_start_run();   // run_start, then the route map
