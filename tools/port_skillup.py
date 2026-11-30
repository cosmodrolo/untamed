"""Bring the recipe skill levels and trainer tables of SkillUp Forever (GPL-3.0-or-later, by cjber) into
Untamed_Professions, unchanged.

    python3 tools/port_skillup.py "<...>/Interface/AddOns/SkillUpForever"

Copies Data/Thresholds.lua (for every recipe: the skill at which it is learned, turns yellow, green and grey, made
from this game build's own tables), Data/Trainer.lua (trainer fees, the skill a trainer asks, who teaches what,
the profession ranks) and Data/Vendor.lua (the crafting materials vendors always have, with their prices) into
Untamed_Professions/Data/, and writes SOURCE_SKILLUP.txt. Nothing of its code, windows
or planner is taken: the leveling plan (Plan.lua) is Untamed's own, and what the game itself reports (a recipe's
materials, whether you know it, its grey level, what a trainer you talked to offered) is used ahead of these tables.
"""
import os, re, shutil, sys

src = sys.argv[1]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = os.path.join(root, "Untamed_Professions")
NOTE = "-- Untamed_Professions: from SkillUp Forever %s (GPL-3.0-or-later, by cjber), unchanged (tools/port_skillup.py).\n"
toc = open(os.path.join(src, "SkillUpForever.toc"), encoding="utf-8").read()
version = re.search(r"## Version: (\S+)", toc).group(1)
os.makedirs(os.path.join(out, "Data"), exist_ok=True)
for name in ("Thresholds.lua", "Trainer.lua", "Vendor.lua"):
    text = open(os.path.join(src, "Data", name), encoding="utf-8", newline="").read()
    # the note goes last: the first line opens the chunk the file's last line closes
    with open(os.path.join(out, "Data", name), "w", encoding="utf-8", newline="") as f:
        f.write(text.rstrip("\n") + "\n" + NOTE % version)
open(os.path.join(out, "SOURCE_SKILLUP.txt"), "w").write(
    "Data/Thresholds.lua, Data/Trainer.lua and Data/Vendor.lua come from SkillUp Forever %s by cjber\n"
    "(https://github.com/cjber/skillup-forever, GPL-3.0-or-later), made by tools/port_skillup.py.\n"
    "Do not edit them by hand: run the tool again on a newer SkillUp Forever.\n"
    "THIRD_PARTY_SKILLUP.md is its own list of sources for that data.\n" % version)
shutil.copy(os.path.join(src, "THIRD_PARTY.md"), os.path.join(out, "THIRD_PARTY_SKILLUP.md"))
print("SkillUp Forever", version, "->", out)
