/// The top emitter post of a vertical laser (made by o_laser25 in its Create, 2.5D rooms only).
/// It is its own instance so it can be sorted by where IT stands (the top end of the beam):
/// people standing lower on the screen are then drawn in front of it, not behind it.
/// It stands at its own x, y. It does not block anything.
depth = -y;   // sorted with the furniture and people by where it stands
sprite_index = -1;   // no sprite and no collision box: it is only a picture
