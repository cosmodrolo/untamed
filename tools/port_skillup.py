"""Bring the recipe skill levels and trainer tables of SkillUp Forever (GPL-3.0-or-later, by cjber) into
Untamed_Professions, unchanged.

    python3 tools/port_skillup.py "<...>/Interface/AddOns/SkillUpForever"

Copies Data/Thresholds.lua (for every recipe: the skill at which it is learned, turns yellow, green and grey, made
from this game build's own tables), Data/Trainer.lua (trainer fees, the skill a trainer asks, who teaches what,
the profession ranks), Data/Vendor.lua (the crafting materials vendors always have, with their prices) and, cut out
of Data/Recipes.lua, the table of which pattern or recipe item teaches which recipe (Data/Scrolls.lua) into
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
# The pattern or recipe item that teaches each recipe, and the skill it asks: one table cut out of Data/Recipes.lua,
# unchanged (the rest of that big file isn't carried: the game itself gives a recipe's materials).
text = open(os.path.join(src, "Data", "Recipes.lua"), encoding="utf-8").read()
start = text.index("ns.RecipeScrolls = {")
start = text.rfind("\n\n", 0, start) + 2          # with its comment
end = text.index("\n}\n", start) + 3
with open(os.path.join(out, "Data", "Scrolls.lua"), "w", encoding="utf-8", newline="") as f:
    f.write("-- Untamed_Professions: the RecipeScrolls table of SkillUp Forever %s's Data/Recipes.lua (GPL-3.0-or-later, by cjber),\n"
            "-- cut out unchanged by tools/port_skillup.py. Source of the table: wago.tools DB2 (ItemEffect, ItemSparse),\n"
            "-- wow_classic_beta, as that file's header says.\n"
            "local _, ns = ...\n\n" % version)
    f.write(text[start:end])

open(os.path.join(out, "SOURCE_SKILLUP.txt"), "w").write(
    "Data/Thresholds.lua, Data/Trainer.lua, Data/Vendor.lua and Data/Scrolls.lua (one table of its Data/Recipes.lua)\n"
    "come from SkillUp Forever %s by cjber\n"
    "(https://github.com/cjber/skillup-forever, GPL-3.0-or-later), made by tools/port_skillup.py.\n"
    "Do not edit them by hand: run the tool again on a newer SkillUp Forever.\n"
    "THIRD_PARTY_SKILLUP.md is its own list of sources for that data.\n" % version)
shutil.copy(os.path.join(src, "THIRD_PARTY.md"), os.path.join(out, "THIRD_PARTY_SKILLUP.md"))
print("SkillUp Forever", version, "->", out)
