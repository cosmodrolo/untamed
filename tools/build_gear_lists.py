#!/usr/bin/env python3
"""Make Untamed_Gear/Lists.lua: the hunter's item sets and the pre-raid best-in-slot list, as item IDs.

    python3 tools/build_gear_lists.py <ItemSet.csv> <ItemSetSpell.csv>

Sets come from the WoW Forever client's own ItemSet and ItemSetSpell tables (wago.tools, wow_classic_beta build):
which pieces, and which bonus spell each number of pieces gives. Where Forever has a set twice (its own new version
and the old one), the version whose pieces Untamed's item list knows is taken.
The best-in-slot list is ConquestCapped's WoW Forever Hunter pre-raid list (Marksmanship, Nov 22 2026), by item name;
names are turned into IDs with Untamed's own item list (Data/Search_Forever.lua), so they are Forever's items.
"""
import csv, os, re, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SETS, SPELLS = sys.argv[1], sys.argv[2]

s = open(os.path.join(root, "Data", "Search_Forever.lua"), encoding="utf-8").read()
a = s.index("I={"); b = s.index("\n},C={", a)
names, byname, sourced = {}, {}, set()
lua_line = re.compile(r'^\[(\d+)\]=\{"((?:[^"\\]|\\.)*)",(.*)\},$', re.M)
for m in lua_line.finditer(s[a:b]):
    i, nm = int(m.group(1)), m.group(2).replace('\\"', '"')
    names[i] = nm
    byname.setdefault(nm, []).append(i)
    # (vendors, drops, objects or quest rewards, or crafted: Untamed knows where it comes from)
    f = re.split(r",(?![^{]*\})", m.group(3))
    if any(x not in ("nil", "") for x in (f[4], f[5], f[7], f[8])) or '"' in m.group(3).split('"')[-1:][0] or re.search(r',"[^"]+",', m.group(3)):
        sourced.add(i)

# ------------------------------------------------------------------ sets
# (group, set IDs to try in order: the first one whose pieces are all known wins)
SETLIST = [
    ("dungeon", "Tier 0", [186]),
    ("dungeon", "Tier 0.5", [1669, 515]),
    ("raid", "Tier 1, Molten Core", [2144, 206]),
    ("raid", "Tier 2, Blackwing Lair", [215, 1806, 1805]),
    ("raid", "Zul'Gurub", [477]),
    ("raid", "Ruins of Ahn'Qiraj", [509]),
    ("raid", "Tier 3, Naxxramas", [530, 1899]),
    ("pvp", "Honor, rare (Alliance)", [550]),
    ("pvp", "Honor, rare (Horde)", [543]),
    ("pvp", "Honor, epic (Alliance)", [395]),
    ("pvp", "Honor, epic (Horde)", [396]),
    ("pvp", "Arathi Basin (Alliance)", [469]),
    ("pvp", "Arathi Basin (Horde)", [483]),
    ("crafted", "Tribal Leatherworking", [143]),
    ("crafted", "Dragonscale Leatherworking", [489, 490, 491]),
    ("other", "Rhok'delar quest chain", [510]),
]
sets = {int(r["ID"]): r for r in csv.DictReader(open(SETS, encoding="utf-8"))}
bonus = {}
for r in csv.DictReader(open(SPELLS, encoding="utf-8")):
    bonus.setdefault(int(r["ItemSetID"]), []).append((int(r["Threshold"]), int(r["SpellID"])))
out, used = [], []
def pieces(sid):
    r = sets.get(sid)
    return [int(r["ItemID_%d" % i]) for i in range(17) if int(r["ItemID_%d" % i])] if r else []
for group, note, ids in SETLIST:
    # Forever keeps some sets twice (the old one and its own): the one whose pieces have known sources, then the one
    # whose pieces are known at all. A set none of whose pieces are known yet (raids not out) is left out.
    if group != "crafted":
        ids = sorted(ids, key=lambda x: (-sum(1 for i in pieces(x) if i in sourced), -sum(1 for i in pieces(x) if i in names)))[:1]
    for sid in ids:
        r = sets.get(sid)
        items = pieces(sid)
        if not items or not any(i in names for i in items): continue
        b = sorted(bonus.get(sid, []))
        out.append('  { id = %d, name = "%s", group = "%s", note = "%s", items = { %s }, bonus = { %s } },' % (sid, r["Name_lang"].replace('"', '\\"'), group,
            note.replace('"', '\\"'), ", ".join(str(i) for i in items), ", ".join("{ %d, %d }" % x for x in b)))
        used.append((sid, r["Name_lang"], sum(1 for i in items if i in names), sum(1 for i in items if i in sourced), len(items)))

# ------------------------------------------------------------------ best in slot
# slot, then items best first; "A:"/"H:" before a name: that side only. Source words are ConquestCapped's, shortened.
BIS = [
    ("HEAD", ["Black Dragonscale Helm", "Beastmaster's Cap", "Mask of the Unforgiven", "Dinofrill Casque", "Beaststalker's Cap"]),
    ("NECK", ["Mark of Fordring", "Pendant of Celerity", "Beads of Ogre Might"]),
    ("SHOULDER", ["A:Theramore Epaulets", "H:Darkspear Epaulets", "Spaulders of the Unseen", "Stratholme Militia Shoulderguard", "Truestrike Shoulders", "Bone Golem Shoulders", "Beastmaster's Mantle"]),
    ("BACK", ["Howler's Furs", "Cape of the Black Baron", "A:Cloak of the Honor Guard", "H:Deathguard's Cloak"]),
    ("CHEST", ["Dawn Armor", "Beastmaster's Tunic", "Furbolg Rib Protector", "Ogre Forged Hauberk"]),
    ("WRIST", ["Bracers of the Eclipse", "Beastmaster's Bindings", "Slashclaw Bracers"]),
    ("HANDS", ["Devilsaur Gauntlets", "A:Theramore Gloves", "H:Raider Gloves", "Voone's Vice Grips", "Beastmaster's Gloves"]),
    ("WAIST", ["Marksman's Girdle", "Ranger's Belt", "A:Highlander's Chain Girdle", "H:Defiler's Chain Girdle", "Beastmaster's Belt"]),
    ("LEGS", ["Devilsaur Leggings", "A:Sentinel's Chain Leggings", "H:Outrider's Chain Leggings", "Plaguehound Leggings", "Beastmaster's Pants"]),
    ("FEET", ["Windreaver Greaves", "Beastmaster's Boots", "Beaststalker's Boots"]),
    ("FINGER", ["Cutthroat's Signet", "Tarnished Elven Ring", "Warden's Signet of Ferocity", "Don Julio's Band", "Blackstone Ring", "Painweaver Band"]),
    ("TRINKET", ["Blackhand's Breadth", "Flamebreak Talisman", "Behemoth Bones", "Counterattack Lodestone", "Smolderweb's Eye", "Weakness Analyzer"]),
    ("WEAPON", ["Tooth of the Matriarch", "Beastslayer's Trident", "Legionite Glaive", "Barbarous Blade"]),
    ("OFFHAND", ["Heartseeker"]),
    ("RANGED", ["Ancient Bone Bow", "Deep Jungle Rifle", "Bloodseeker", "Stoneshatter", "Dwarven Hand Cannon", "Eaglehorn Long Bow"]),
]
bis, missing = [], []
for slot, items in BIS:
    ids = []
    for nm in items:
        side = ""
        if nm[:2] in ("A:", "H:"): side, nm = nm[0], nm[2:]
        cand = byname.get(nm)
        if not cand: missing.append(nm); continue
        # (the version Untamed knows a source for, else the highest ID: Forever's own version of an item it remade)
        pick = max(cand, key=lambda i: (i in sourced, i))
        ids.append('"%s%d"' % (side, pick) if side else str(pick))
    bis.append('  { "%s", %s },' % (slot, ", ".join(ids)))

with open(os.path.join(root, "Untamed_Gear", "Lists.lua"), "w", encoding="utf-8") as f:
    f.write("-- Made by tools/build_gear_lists.py. Do not edit by hand.\n")
    f.write("-- Sets: the WoW Forever client's ItemSet and ItemSetSpell tables (wago.tools). Best in slot: ConquestCapped's WoW Forever\n")
    f.write("-- Hunter pre-raid list (Nov 22 2026), as Untamed's own item IDs.\n")
    f.write("local ns = _G.UntamedNS\nif not ns then return end\n")
    f.write("ns.GearSets = {\n" + "\n".join(out) + "\n}\n")
    f.write("-- { slot, item, item, ... } best first; \"A123\" / \"H123\": that side only\n")
    f.write("ns.GearBiS = {\n" + "\n".join(bis) + "\n}\n")
    f.write('ns.GearBiSSource = "ConquestCapped, WoW Forever Hunter BiS (pre-raid, Nov 22 2026)"\n')
for u in used: print("set", u)
print("BiS names not found:", missing)
