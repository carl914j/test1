if (flicker) {
    flicker_t += 1;
    power_now = intensity * (0.86 + 0.08 * sin(flicker_t * 0.21) + random(0.06));
}
