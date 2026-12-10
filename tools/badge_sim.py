#!/usr/bin/env python3
"""badge_sim.py - checks the house badge rules (scr_score) without GameMaker.

    python3 tools/badge_sim.py

Two Python copies of the GML:
  - old_rate(): the badge part of house_rate as it was BEFORE the live-badge HUD (0.5, commit
    ed1f858), copied line by line.
  - badges_now(final): the new house_badges_now(_final) of scr_score, copied line by line.

Every combination of seen x alarm x kicks{0,1,2} x wakes{0,1} x flat{T,F} x empty{T,F}
x share{0.1,0.3,0.6,1.0} x time{under, over par} is tried, and three things must hold:
  (a) the final badges (got and why) are exactly what old_rate gave,
  (b) a chip the HUD shows as lost (live) is never got at the exit: the HUD never shows a chip
      as possible that the results panel will deny, except for the loot shares and the
      empty-handed rule (the HUD's loot bar shows those),
  (c) the rank (number of badges got) is unchanged.
Prints the number of cases; exits with 1 if anything fails. No dependencies.
"""
import itertools
import sys

SCORE_SPEEDY_SHARE = 0.5
SCORE_QUIET_SHARE = 0.25
FPS = 60


def money_string(v):
    return "${:,}".format(int(round(v)))


def score_time_text(sec, hundredths=True):
    hund = int((max(0, sec) * 100 + 0.001) // 1)
    m = hund // 6000
    s = (hund // 100) % 60
    t = "%d:%02d" % (m, s)
    if hundredths:
        t += ".%02d" % (hund % 100)
    return t


def badge(name, got, why, lost=False):
    return {"name": name, "got": got, "lost": lost, "why": why}


# ------------------------------------------------------------------ the old house_rate (before)
def old_rate(g):
    """g: dict with house (seen, wakes, loot_start, loot_total, par, start_time), run_alarm,
    run_kicks, loot_value, time_frames, style25. Returns the 4 badges as (name, got, why)."""
    h = dict(g["house"])
    h["alarm"] = g["run_alarm"]
    h["kicks"] = g["run_kicks"]
    h["loot_taken"] = g["loot_value"] - h["loot_start"]
    time = (g["time_frames"] - h["start_time"]) / FPS
    empty = h["loot_taken"] <= 0 and h["loot_total"] > 0

    ghost_why = "Nobody saw or heard you"
    if h["wakes"] > 0: ghost_why = "You woke someone up"
    if h["kicks"] > 0: ghost_why = "You kicked a door in"
    if h["alarm"]: ghost_why = "The alarm went off"
    if h["seen"]: ghost_why = "Someone saw you"
    ghost = (not h["seen"]) and (not h["alarm"]) and h["kicks"] == 0 and h["wakes"] == 0

    silent_why = "No alarm, no doors kicked in"
    if h["kicks"] == 1: silent_why = "You kicked a door in"
    if h["kicks"] > 1: silent_why = "You kicked " + str(h["kicks"]) + " doors in"
    if h["alarm"]: silent_why = "The alarm went off"
    silent = (not h["alarm"]) and h["kicks"] == 0

    clean = h["loot_taken"] >= h["loot_total"]
    clean_why = "You took every last thing"
    if not clean: clean_why = "You left " + money_string(h["loot_total"] - h["loot_taken"]) + " behind"

    speedy = time <= h["par"]
    speedy_why = "Out within par " + score_time_text(h["par"], False)
    if not speedy: speedy_why = "Slower than par " + score_time_text(h["par"], False)

    if not g["style25"]:
        ghost = False
        silent = False
        ghost_why = "Nobody here to sneak past"
        silent_why = "No alarm here to beat"

    share = 1
    if h["loot_total"] > 0: share = h["loot_taken"] / h["loot_total"]
    if speedy and share < SCORE_SPEEDY_SHARE:
        speedy = False
        speedy_why = "Fast, but less than half the loot"
    if ghost and share < SCORE_QUIET_SHARE:
        ghost = False
        ghost_why = "Unseen, but less than a quarter of the loot"
    if silent and share < SCORE_QUIET_SHARE:
        silent = False
        silent_why = "Quiet, but less than a quarter of the loot"

    if empty:
        ghost = silent = clean = speedy = False
        ghost_why = silent_why = clean_why = speedy_why = "You left empty-handed"

    return [("GHOST", ghost, ghost_why), ("SILENT", silent, silent_why),
            ("CLEAN", clean, clean_why), ("SPEEDY", speedy, speedy_why)]


# ------------------------------------------------------------------ the new house_badges_now
def badges_now(g, final):
    h = g["house"]
    alarm = g["run_alarm"]
    kicks = g["run_kicks"]
    taken = g["loot_value"] - h["loot_start"]
    time = (g["time_frames"] - h["start_time"]) / FPS
    empty = taken <= 0 and h["loot_total"] > 0

    ghost_why = "Nobody saw or heard you"
    if h["wakes"] > 0: ghost_why = "You woke someone up"
    if kicks > 0: ghost_why = "You kicked a door in"
    if alarm: ghost_why = "The alarm went off"
    if h["seen"]: ghost_why = "Someone saw you"
    ghost = (not h["seen"]) and (not alarm) and kicks == 0 and h["wakes"] == 0

    silent_why = "No alarm, no doors kicked in"
    if kicks == 1: silent_why = "You kicked a door in"
    if kicks > 1: silent_why = "You kicked " + str(kicks) + " doors in"
    if alarm: silent_why = "The alarm went off"
    silent = (not alarm) and kicks == 0

    clean = taken >= h["loot_total"]
    clean_why = "You took every last thing"
    if not clean: clean_why = "You left " + money_string(h["loot_total"] - taken) + " behind"

    speedy = time <= h["par"]
    speedy_why = "Out within par " + score_time_text(h["par"], False)
    if not speedy: speedy_why = "Slower than par " + score_time_text(h["par"], False)

    if not g["style25"]:
        ghost = False
        silent = False
        ghost_why = "Nobody here to sneak past"
        silent_why = "No alarm here to beat"

    if not final:
        return [badge("GHOST", ghost, ghost_why, not ghost),
                badge("SILENT", silent, silent_why, not silent),
                badge("CLEAN", clean, clean_why, False),
                badge("SPEEDY", speedy, speedy_why, not speedy)]

    share = 1
    if h["loot_total"] > 0: share = taken / h["loot_total"]
    if speedy and share < SCORE_SPEEDY_SHARE:
        speedy = False
        speedy_why = "Fast, but less than half the loot"
    if ghost and share < SCORE_QUIET_SHARE:
        ghost = False
        ghost_why = "Unseen, but less than a quarter of the loot"
    if silent and share < SCORE_QUIET_SHARE:
        silent = False
        silent_why = "Quiet, but less than a quarter of the loot"

    if empty:
        ghost = silent = clean = speedy = False
        ghost_why = silent_why = clean_why = speedy_why = "You left empty-handed"

    return [badge("GHOST", ghost, ghost_why, not ghost),
            badge("SILENT", silent, silent_why, not silent),
            badge("CLEAN", clean, clean_why, not clean),
            badge("SPEEDY", speedy, speedy_why, not speedy)]


def lost_text(b):
    why = b["why"]
    if why:
        why = why[0].lower() + why[1:]
    return b["name"] + " lost: " + why


# ------------------------------------------------------------------ all the cases
def main():
    fails = []
    cases = 0
    total = 1000
    par = 75
    start = 600
    for seen, alarm, kicks, wakes, flat, empty, share, slow in itertools.product(
            [False, True], [False, True], [0, 1, 2], [0, 1], [True, False], [True, False],
            [0.1, 0.3, 0.6, 1.0], [False, True]):
        cases += 1
        taken = 0 if empty else round(total * share)
        frames = start + (par + (5 if slow else -5)) * FPS
        g = {
            "house": {"seen": seen, "wakes": wakes, "loot_start": 500, "loot_total": total,
                      "par": par, "start_time": start},
            "run_alarm": alarm, "run_kicks": kicks, "loot_value": 500 + taken,
            "time_frames": frames, "style25": not flat,
        }
        old = old_rate(g)
        fin = badges_now(g, True)
        live = badges_now(g, False)
        label = dict(seen=seen, alarm=alarm, kicks=kicks, wakes=wakes, flat=flat, empty=empty,
                     share=share, slow=slow)
        # (a) final == old
        for o, f in zip(old, fin):
            if (o[0], o[1], o[2]) != (f["name"], f["got"], f["why"]):
                fails.append(("a", label, o, f))
        # (b) live lost => final not got
        for l, f in zip(live, fin):
            if l["lost"] and f["got"]:
                fails.append(("b", label, l, f))
            if not l["why"]:
                fails.append(("why empty", label, l))
            lost_text(l)   # never crashes
        # (c) rank unchanged
        if sum(1 for o in old if o[1]) != sum(1 for f in fin if f["got"]):
            fails.append(("c", label))

    print("badge_sim: %d cases, %d failures" % (cases, len(fails)))
    for f in fails[:20]:
        print("  FAIL", f)
    # an example of the toast lines
    g = {"house": {"seen": True, "wakes": 0, "loot_start": 0, "loot_total": 100, "par": 75,
                   "start_time": 0}, "run_alarm": False, "run_kicks": 2, "loot_value": 0,
         "time_frames": 90 * FPS, "style25": True}
    for b in badges_now(g, False):
        if b["lost"]:
            print("  toast:", lost_text(b))
    sys.exit(1 if fails else 0)


if __name__ == "__main__":
    main()
