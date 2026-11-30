#!/usr/bin/env python3
"""Make Data/RunDungeons.lua (the dungeon tracker's bosses) from OneForAll's dungeon data (GPL-3.0-or-later, Smoergi).

  python3 tools/port_ofa_dungeons.py <OneForAll folder>

Only data, never code: for each dungeon its name, key and instance ID; its bosses in order with NPC ID, portrait
(display ID), whether it's rare or optional, and the items it drops (IDs); the game's loading screen picture (file ID
and the part of it to show); and for dungeons that share one instance (Blackrock Spire, Dire Maul, Scarlet Monastery)
which wing each creature lives in. Pictures that are OneForAll's own files are left out. Needs lupa.
"""
import os
import re
import sys
from lupa import lua51

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Data", "RunDungeons.lua")
# Forever's own dungeons have no instance ID in OneForAll's table: from the game (the dungeon maps' data)
EXTRA_IDS = {"hall": 3065, "lordaeron": 2999, "excavation": 2998, "dalaran": 2959, "drowned": 2970, "kroldok": 3039,
             "blackmaw": 2974, "shapers": 3001}

lua = lua51.LuaRuntime(unpack_returned_tuples=True)
lua.execute("FLT = { DUNGEON_REGISTRY = {} }")
load = lua.eval("function(src, name) local f, e = loadstring(src, name); if not f then error(e) end; return f('OneForAll', FLT) end")
data = os.path.join(SRC, "Data")
for f in sorted(os.listdir(os.path.join(data, "Dungeons"))):
    if f.endswith(".lua"):
        load(open(os.path.join(data, "Dungeons", f), encoding="utf-8").read(), f)
for f in ("DungeonLoadscreens.lua", "DungeonWings.lua"):
    load(open(os.path.join(data, f), encoding="utf-8").read(), f)
FLT = lua.globals().FLT

meta = {}
for m in re.finditer(r'\["([^"]+)"\] = \{key="(\w+)"(?:, instanceID=(\d+))?', open(os.path.join(SRC, "DungeonData.lua"), encoding="utf-8").read()):
    meta[m.group(1)] = (m.group(2), int(m.group(3)) if m.group(3) else EXTRA_IDS.get(m.group(2)))


def s(v):
    return '"' + str(v).replace("\\", "\\\\").replace('"', '\\"') + '"'


out = ["local _, ns = ...",
       "-- The dungeon tracker's bosses: made by tools/port_ofa_dungeons.py from OneForAll's dungeon data",
       "-- (GPL-3.0-or-later, by Smoergi): bosses in order, NPC ID, portrait (display ID), rare, the items each drops; the",
       "-- dungeon's loading screen picture; which wing each creature of a shared instance lives in. Regenerate, don't edit.",
       "-- ns.RunDungeons[name] = { key, map, ls = { fileID, left, right, top, bottom },",
       "--   bosses = { { name, npc, display, rare, loot = { item IDs } } }, quests = { { id, name, level, side, class } } }",
       "ns.RunDungeons = {"]
reg = FLT.DUNGEON_REGISTRY
lss = FLT.DUNGEON_LOADSCREENS
count = 0
for name in sorted(meta):
    d = reg[name]
    if d is None:
        continue
    key, mid = meta[name]
    line = ["  [%s] = { key = %s" % (s(name), s(key))]
    if mid:
        line.append("map = %d" % mid)
    ls = lss[key] if lss else None
    if ls is not None and isinstance(ls[1], (int, float)):
        line.append("ls = { %d, %.4f, %.4f, %.4f, %.4f }" % (ls[1], ls[2], ls[3], ls[4], ls[5]))
    out.append(", ".join(line) + ",")
    out.append("    bosses = {")
    for i in range(1, len(d.bosses or {}) + 1):
        b = d.bosses[i]
        loot = []
        if b.loot:
            for k in range(1, len(b.loot) + 1):
                it = b.loot[k]
                if it and it[1]:
                    loot.append(str(int(it[1])))
        parts = ["%s" % s(b.name), str(int(b.npcID or 0)), str(int(b.displayID or 0)), "true" if (b.rare or b.optional) else "false"]
        out.append("      { %s, loot = { %s } }," % (", ".join(parts), ", ".join(loot)))
        count += 1
    out.append("    },")
    # the dungeon's quests: { id, name, level, side ("Alliance", "Horde" or "Both"), class }
    qs = []
    for i in range(1, len(d.quests or {}) + 1):
        q = d.quests[i]
        if q and q.id:
            qs.append("{ %d, %s, %d, %s%s }" % (int(q.id), s(q.name or ""), int(q.level or 0), s(q.faction or "Both"),
                                               (", " + s(str(q["class"] or q.classOnly).upper())) if (q["class"] or q.classOnly) else ""))
    out.append("    quests = { %s } }," % ", ".join(qs))
out.append("}")
out.append("-- ns.RunWings[instance ID][NPC ID] = the wing's key")
out.append("ns.RunWings = {")
w = FLT.DUNGEON_WINGS
for inst in sorted(int(k) for k in w.keys()):
    pairs = w[inst]
    items = ", ".join("[%d]=%s" % (int(n), s(pairs[n])) for n in sorted(int(x) for x in pairs.keys()))
    out.append("  [%d] = { %s }," % (inst, items))
out.append("}")
open(OUT, "w", encoding="utf-8").write("\n".join(out) + "\n")
print("wrote", OUT, len(meta), "dungeons,", count, "bosses")
