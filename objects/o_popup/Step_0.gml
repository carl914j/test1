/// Float upwards, then disappear. The sparks (if any) fly out and fall.
/// Uses: life, life_max, sparks.
life += 1;
y -= 0.7;
for (var _i = 0; _i < array_length(sparks); _i++) {
    var _s = sparks[_i];
    _s.x += _s.vx;
    _s.y += _s.vy;
    _s.vy += 0.25;   // they fall back down
}
if (life >= life_max) instance_destroy();
