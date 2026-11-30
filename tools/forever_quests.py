#!/usr/bin/env python3
"""Rewrite ns.HunterQuests in Data/Hunter_Forever.lua from QuestieDB's WoW Forever data only.

usage: forever_quests.py QUESTIEDB_DIR

Hunter-only quests (requiredClasses = hunter) from data/Forever/foreverQuestDB.lua. A quest is kept only when every
NPC it names (who starts it, who ends it) stands somewhere in WoW Forever (foreverNpcDB spawns): Classic quests whose
people aren't in Forever (the Rhok'delar chain) are left out. Needs lupa. The rest of the file is not touched, so the
gear and trainer spell lists stay as emit_forever_gear.py and emit_forever_spells.py wrote them.
"""
import os
import re
import sys
from lupa import LuaRuntime

Q = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Data", "Hunter_Forever.lua")
HUNTER = 4

lua = LuaRuntime(unpack_returned_tuples=True)


def load(name):
    text = open(os.path.join(Q, "data", "Forever", name), encoding="utf-8").read()
    return lua.execute(text[text.index("[[return {") + 2: text.rindex("}]]") + 1])


QD, ND = load("foreverQuestDB.lua"), load("foreverNpcDB.lua")


def pl(t):
    if t is None:
        return []
    return [t[k] for k in sorted(t.keys())]


def stands(npc):
    r = ND[npc]
    return r is not None and r[7] is not None and len(list(r[7].keys())) > 0


def s(v):
    return '"' + str(v).replace("\\", "\\\\").replace('"', '\\"') + '"'


quests, dropped = [], []
for qid in QD.keys():
    r = QD[qid]
    if (r[7] or 0) != HUNTER:
        continue
    name = r[1]
    if not name or "test" in name.lower() or name.startswith("["):
        continue
    sb, fb = r[2], r[3]
    npcS = pl(sb[1]) if sb is not None and sb[1] is not None else []
    objS = pl(sb[2]) if sb is not None and sb[2] is not None else []
    itemS = pl(sb[3]) if sb is not None and sb[3] is not None else []
    npcE = pl(fb[1]) if fb is not None and fb[1] is not None else []
    if not all(stands(n) for n in npcS + npcE):
        dropped.append((int(qid), name))
        continue
    preS, preG = pl(r[13]), pl(r[12])
    quests.append((int(qid), name, r[5] or 0, r[4] or 0, r[6] or 0, npcS[0] if npcS else 0, objS[0] if objS else 0,
                   itemS[0] if itemS else 0, npcE[0] if npcE else 0, (preS or preG or [0])[0], r[22] or 0))
quests.sort(key=lambda q: (q[3], q[2], q[0]))

block = ["-- {questID, name, questLevel, requiredLevel, raceMask, startNpc, startObject, startItem, endNpc, preQuest, nextQuest}",
         "-- WoW Forever's hunter quests (QuestieDB data/Forever, tools/forever_quests.py): only quests whose NPCs are in Forever.",
         "ns.HunterQuests = {"]
for q in quests:
    block.append("{%d,%s,%d,%d,%d,%d,%d,%d,%d,%d,%d}," % (q[0], s(q[1]), q[2], q[3], q[4], q[5], q[6], q[7], q[8], q[9], q[10]))
block.append("}")

text = open(OUT, encoding="utf-8").read()
pat = re.compile(r"(?:-- \{questID[^\n]*\n)(?:-- WoW Forever's hunter quests[^\n]*\n)?ns\.HunterQuests = \{\n.*?\n\}\n", re.S)
assert pat.search(text), "no HunterQuests block"
text = pat.sub(lambda _: "\n".join(block) + "\n", text, count=1)
open(OUT, "w", encoding="utf-8").write(text)
print("hunter quests", len(quests), "left out (NPCs not in Forever):", ", ".join("%d %s" % d for d in sorted(dropped)))
