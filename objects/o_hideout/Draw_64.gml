/// The planning panel while it is open, otherwise the stash and reputation in the top left
/// corner (see scr_hideout). In HUD pixels (1920 x 1080).
if (menu_open) {
    hideout_draw_menu();
} else {
    hideout_draw_hud();
}
