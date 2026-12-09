/// End Step: Esc or Q closes the planning panel. This is done after every Step event on
/// purpose: o_game's Step quits the game on Esc unless the panel is open, so the panel must
/// still be open when o_game looks. Uses: menu_open.
if (menu_open && (keyboard_check_pressed(vk_escape) || keyboard_check_pressed(ord("Q")))) {
    menu_open = false;
}
