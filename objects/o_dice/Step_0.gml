/// H or L guesses whether the next card is higher or lower, betting a quarter of the cash
/// (at least $50). Only one bet per visit (see played); a tie (same card) gives the bet back
/// and does not use up that bet. ENTER goes back to the route map.
/// Uses: card, result, bet, played.
if (!played) bet = max(50, round(global.run.cash * 0.25));
var _guess = 0;
if (keyboard_check_pressed(ord("H"))) _guess = 1;
if (keyboard_check_pressed(ord("L"))) _guess = -1;

if (_guess != 0 && !played) {
    if (global.run.cash < bet) {
        result = "You can't cover the bet";
    } else {
        var _next = irandom_range(1, 10);
        if (_next == card) {
            result = "Same card: bet returned - guess again";   // not counted as the bet
        } else if (sign(_next - card) == _guess) {
            played = true;
            global.run.cash += bet;
            result = "You win " + money_string(bet);
        } else {
            played = true;
            global.run.cash -= bet;
            result = "You lose " + money_string(bet);
        }
        card = _next;
    }
}
if (keyboard_check_pressed(vk_enter)) room_goto(map);
