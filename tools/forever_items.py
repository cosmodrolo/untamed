#!/usr/bin/env python3
"""Make Untamed's item list WoW Forever's own: the items, names and numbers of the Forever client.

    python3 tools/forever_items.py <ItemSparse.csv> <Item.csv> [Data/Search_Forever.lua] [QuestieDB classicItemDB.lua]

The CSVs are the Forever client's own item tables from wago.tools (wow_classic_beta, e.g. build 1.60.1.71139):
    https://wago.tools/db2/ItemSparse/csv?build=<build>   https://wago.tools/db2/Item/csv?build=<build>

build_search.py makes Data/Search_Forever.lua from QuestieDB's Forever data, which knows where items come from but
not every item: gear new in Forever (Dawn Armor and some 10,000 others) was missing, and some names and levels were
the old game's. This rewrites the item table (I) of that file:
  * every item the Forever client has is in it, with the client's name, item level, required level, quality,
    slot, binding, class and price;
  * where an item comes from (drops, vendors, quests, objects, crafting, reputation) stays as QuestieDB and the
    recorder have it; an item new in Forever has no source until someone records one;
  * items the Forever client doesn't have (not in its Item table) are taken out;
  * an item the Forever client has but whose ItemSparse row wago.tools can't read, and that QuestieDB's Forever data
    doesn't have either (Ancient Bone Bow, Eaglehorn Long Bow, Tarnished Elven Ring...), gets its name and numbers
    from QuestieDB's Classic data when given (the 4th argument), only so it can be found: the game's own name
    replaces it in play (World/Search.lua).
Run it after build_search.py, every time.
"""
import csv, os, re, sys
from lupa import LuaRuntime

SPARSE, ITEM = sys.argv[1], sys.argv[2]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3] != "-" else os.path.join(root, "Data", "Search_Forever.lua")
CLASSIC = sys.argv[4] if len(sys.argv) > 4 else None

sparse = {int(r["ID"]): r for r in csv.DictReader(open(SPARSE, encoding="utf-8"))}
cls = {int(r["ID"]): (int(r["ClassID"]), int(r["SubclassID"])) for r in csv.DictReader(open(ITEM, encoding="utf-8"))}

text = open(OUT, encoding="utf-8").read()
a = text.index("I={\n") + len("I={\n")
b = text.index("\n},C={", a)
lua = LuaRuntime(unpack_returned_tuples=True)
old = lua.execute("return {" + text[a:b] + "}")

# QuestieDB Classic item rows: {name, npcDrops, objectDrops, itemDrops, startQuest, questRewards, flags, foodType,
# itemLevel, requiredLevel, ammoType, class, subClass, vendors, relatedQuests} (its item keys)
classic = {}
if CLASSIC:
    ct = open(CLASSIC, encoding="utf-8").read()
    for m in re.finditer(r"^\[(\d+)\] = \{'((?:[^'\\]|\\.)*)',(.*)\},?$", ct, re.M):
        f = m.group(3).split(",")
        classic[int(m.group(1))] = m.group(2).replace("\\'", "'")

def s(v): return '"' + str(v).replace("\\", "\\\\").replace('"', '\\"') + '"'
def n(v):
    if v is None: return "0"
    if isinstance(v, float): return ("%.1f" % v).rstrip("0").rstrip(".")
    return str(int(v))
def lst(t):
    if t is None: return None
    return [t[k] for k in sorted(t.keys())]
def arr(a): return "{" + ",".join(n(x) for x in a) + "}" if a else "nil"

JUNK = re.compile(r"^(Monster - |\[PH\]|OLD|zzOLD|Deprecated|TEST |Test |QA |NPC Equip|Unused|DEBUG|zz)|( DEP|\(DEP\)| TEST)$")
def usable(r):
    name = r["Display_lang"]
    return name and not JUNK.search(name) and int(r["OverallQualityID"] or 0) <= 6

lines, kept, added, dropped, renamed = [], 0, 0, 0, 0
nosparse, fromclassic = 0, 0
for k in sorted(set(sparse) | {int(x) for x in old.keys()} | (set(classic) & set(cls))):
    r = sparse.get(k)
    o = old[k]
    if r is None:
        # Not every item of the Forever client has a row in the ItemSparse wago.tools can read (Shadowfang, many
        # old dungeon drops): an item the client's Item table has stays as QuestieDB has it. One the client
        # doesn't have at all goes.
        if o is None and k in cls and k in classic and not JUNK.search(classic[k]):
            c = cls[k]
            lines.append("[%d]={%s,0,0,%d,%d,nil,nil,0,nil,nil,0,0,1,0,0,0,nil,\"\",nil,0,0,nil}," % (k, s(classic[k]), c[0], c[1]))
            fromclassic += 1
            continue
        if o is not None and k in cls:
            lines.append(None); lines[-1] = ("keep", k, o); kept += 1; nosparse += 1
        elif o is not None: dropped += 1
        continue
    if not usable(r):
        if o is not None: dropped += 1
        continue
    v = [o[i] for i in range(1, 23)] if o is not None else \
        [None, 0, 0, 0, 0, None, None, 0, None, None, 0, 0, 1, 0, 0, 0, None, "", None, 0, 0, None]
    if o is not None and v[0] != r["Display_lang"]: renamed += 1
    c = cls.get(k, (v[3] or 0, v[4] or 0))
    v[0], v[1], v[2] = r["Display_lang"], int(r["ItemLevel"] or 0), int(r["RequiredLevel"] or 0)
    v[3], v[4] = c
    v[12], v[13], v[14], v[15] = int(r["OverallQualityID"] or 0), int(r["InventoryType"] or 0), int(r["Bonding"] or 0), int(r["BuyPrice"] or 0)
    if o is None: added += 1
    else: kept += 1
    rep = v[21]
    rep = "{" + ",".join(arr(lst(x)) for x in lst(rep)) + "}" if rep is not None and len(lst(rep)) else "nil"
    lines.append("[%d]={%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s}," % (k, s(v[0]), n(v[1]), n(v[2]), n(v[3]), n(v[4]),
        arr(lst(v[5])), arr(lst(v[6])), n(v[7]), arr(lst(v[8])), arr(lst(v[9])), n(v[10]), n(v[11]), n(v[12]), n(v[13]), n(v[14]), n(v[15]),
        arr(lst(v[16])), s(v[17] or ""), arr(lst(v[18])), n(v[19]), n(v[20]), rep))

def emit_old(k, o):
    v = [o[i] for i in range(1, 23)]
    rep = v[21]
    rep = "{" + ",".join(arr(lst(x)) for x in lst(rep)) + "}" if rep is not None and len(lst(rep)) else "nil"
    return "[%d]={%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s}," % (k, s(v[0]), n(v[1]), n(v[2]), n(v[3]), n(v[4]),
        arr(lst(v[5])), arr(lst(v[6])), n(v[7]), arr(lst(v[8])), arr(lst(v[9])), n(v[10]), n(v[11]), n(v[12]), n(v[13]), n(v[14]), n(v[15]),
        arr(lst(v[16])), s(v[17] or ""), arr(lst(v[18])), n(v[19]), n(v[20]), rep)
lines = [emit_old(x[1], x[2]) if isinstance(x, tuple) else x for x in lines]
body = "\n".join(lines)
assert "]==]" not in body
text = text[:a] + body + text[b:]
note = "-- Items: the WoW Forever client's own (tools/forever_items.py, from wago.tools ItemSparse and Item); where they come from: QuestieDB and the recorder.\n"
if "tools/forever_items.py" not in text:
    text = text.replace("-- Generated by tools/build_search.py", note + "-- Generated by tools/build_search.py", 1)
open(OUT, "w", encoding="utf-8").write(text)
print("items: %d kept (%d renamed to Forever's names, %d without an ItemSparse row kept as they were), %d added (new in Forever), %d taken out (not in the Forever client)" % (kept, renamed, nosparse, added, dropped) + "; %d more found only by their Classic name" % fromclassic)
