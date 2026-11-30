#!/usr/bin/env python3
"""Make Untamed_Dungeons/Data/Pictures.lua from an OpenMap install (MIT License, OpenMap contributors).

  python3 tools/port_openmap_dungeons.py <OpenMap folder>

Two kinds of picture maps, both in the classic world map layout (4 x 3 tiles of 256 px, the picture 1002 x 668):
- Blackfathom Deeps: Blizzard's own map of the dungeon, three floors, as game file IDs (OpenMap's
  Data/Forever/DungeonMaps.lua), with the boss places from OpenMap's Data/Forever/DungeonBosses.lua.
- WoW Forever's own dungeons: maps drawn by hand by Santiago Reyes for OpenMap (Data/Forever/DungeonDrawn.lua).
  Their art is not copied: Untamed shows OpenMap's own texture files when OpenMap is installed.
Only the numbers and names are taken; regenerate rather than edit.
"""
import re
import sys
from pathlib import Path

DRAWN_PATH = "Interface\\\\AddOns\\\\OpenMap\\\\Media\\\\Textures\\\\Forever\\\\MapDungeonDrawn\\\\"
# instance map ID -> the name the page lists (the game's own name for the dungeon)
WANT_BLIZZ = {48: "Blackfathom Deeps"}
WANT_DRAWN = {2970: "The Drowned City", 2974: "Blackmaw Hold", 3001: "The Shaper's Terrace", 3039: "Krol'dok Stronghold"}
# Blizzard UiMap IDs of Blackfathom Deeps' floors (Classic): the game may still know where they lie
BLIZZ_UI = {48: [221, 222, 223]}
# the order you meet the bosses in (numbers on the pins)
ORDER = {48: ["Ghamoo-ra", "Lady Sarevess", "Gelihast", "Twilight Lord Kelris", "Old Serra'kis", "Aku'mai"]}


def blocks(text):
    """[id] = { ... } blocks at the top level of the table, by instance map ID."""
    out = {}
    for m in re.finditer(r"^\t\[(\d+)\] = \{[^\n]*\n(.*?)^\t\},", text, re.S | re.M):
        out[int(m.group(1))] = m.group(2)
    return out


def floors(body):
    res = []
    for line in body.splitlines():
        if "tiles" not in line:
            continue
        tiles = re.search(r"tiles = \{([^}]*)\}", line).group(1)
        name = re.search(r'name = "([^"]*)"', line)
        credit = re.search(r'credit = "([^"]*)"', line)
        subs = re.search(r"subzones = \{([^}]*)\}", line)
        if "P .." in tiles:
            items = ['"%s%s"' % (DRAWN_PATH, t) for t in re.findall(r'P \.\. "([^"]+)"', tiles)]
        else:
            items = re.findall(r"\d+", tiles)
        assert len(items) == 12, line
        res.append({"tiles": items, "name": name and name.group(1), "credit": credit and credit.group(1),
                    "subzones": subs and subs.group(1).strip()})
    return res


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    root = Path(sys.argv[1]) / "Data" / "Forever"
    blizz = blocks((root / "DungeonMaps.lua").read_text(encoding="utf-8"))
    drawn = blocks((root / "DungeonDrawn.lua").read_text(encoding="utf-8"))
    bosses = blocks((root / "DungeonBosses.lua").read_text(encoding="utf-8"))
    out = ["local _, D = ...",
           "-- Picture maps (the classic world map layout: 4 x 3 tiles of 256 px, the picture 1002 x 668), made by",
           "-- tools/port_openmap_dungeons.py from OpenMap (MIT License, OpenMap contributors); regenerate rather than edit.",
           "-- Blackfathom Deeps is Blizzard's own map (game file IDs) with OpenMap's boss places (from Blizzard's journal).",
           "-- The Forever dungeons were drawn by hand by Santiago Reyes for OpenMap: these lines only point at OpenMap's",
           "-- own texture files, which show while OpenMap is installed (needs = \"OpenMap\").",
           "-- PICTURES[name] = { map = instance map ID, floors = { { name, tiles = { 12 }, ui = UiMap ID, subzones } },",
           "--   bosses = { { name, floor, x, y } } (0..1 on the picture), credit, needs }",
           "D.PICTURES = {"]
    for mid, name in sorted(list(WANT_BLIZZ.items()) + list(WANT_DRAWN.items())):
        src = blizz if mid in WANT_BLIZZ else drawn
        if mid not in src:
            print("missing", mid, name)
            continue
        fl = floors(src[mid])
        out.append("  [%s] = { map = %d," % (lua_str(name), mid))
        if mid in WANT_DRAWN:
            credit = fl[0]["credit"] or "OpenMap"
            out.append("    credit = %s, needs = \"OpenMap\"," % lua_str("Map drawn by %s for OpenMap" % credit))
        else:
            out.append("    credit = \"Map: Blizzard's own. Boss places: OpenMap (MIT).\",")
        out.append("    floors = {")
        for i, f in enumerate(fl):
            parts = []
            if f["name"]:
                parts.append("name = %s" % lua_str(f["name"]))
            ui = BLIZZ_UI.get(mid)
            if ui and i < len(ui):
                parts.append("ui = %d" % ui[i])
            if f["subzones"]:
                parts.append("subzones = { %s }" % f["subzones"])
            parts.append("tiles = { %s }" % ", ".join(f["tiles"]))
            out.append("      { %s }," % ", ".join(parts))
        out.append("    },")
        b = bosses.get(mid)
        if b:
            out.append("    bosses = {")
            rows = re.findall(r'\["([^"]+)"\] = \{ (\d+), ([\d.]+), ([\d.]+) \}', b)
            order = ORDER.get(mid, [])
            rows.sort(key=lambda r: order.index(r[0]) if r[0] in order else 99)
            for bn, fi, x, y in rows:
                out.append("      { %s, %s, %s, %s }," % (lua_str(bn), fi, x, y))
            out.append("    },")
        out.append("  },")
    out.append("}")
    dest = Path(__file__).resolve().parent.parent / "Untamed_Dungeons" / "Data" / "Pictures.lua"
    dest.write_text("\n".join(out) + "\n", encoding="utf-8")
    print("wrote", dest)


if __name__ == "__main__":
    main()
