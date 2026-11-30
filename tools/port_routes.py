"""Build Untamed_Routes' engine from an installed copy of Shortest Path Forever (GPL-3.0-or-later, by cjber).

    python3 tools/port_routes.py "<...>/Interface/AddOns/ShortestPathForever"

Copies the walking path finder (Routing/PathCeiling, PathGrid, Path, PathJobs), the baked terrain (Nav/*.lua) and
the road data (Data/RoadCells, RoadEdges) into Untamed_Routes/, and (since Untamed 2.55) the trip planner
(Routing/Planner, Savings, PlanBounds, Transport/Model) with the travel data it plans over (Data/Routes: boats and
zeppelins, Transports: lifts and the tram, Taxi: flight points and paths, Portals, Walks: walks between those places
searched ahead of time, and since 2.59 Teleports: the Hearthstone's and class teleports' spells and landings). All unchanged except for one thing: the global the terrain lives in is renamed
(ShortestPathForeverPathData -> UntamedRoutesNavData), so Untamed's copy and an installed Shortest Path Forever never
share or overwrite each other's data. Writes Untamed_Routes/Files.txt (the TOC's file list) and SOURCE.txt (the
version taken). Nothing of its windows, tracker, settings, timetable watching or journeys is taken: what feeds the
planner and follows its legs is Untamed's own (Travel.lua, Routes.lua).
"""
import os, re, shutil, sys

src = sys.argv[1]
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
out = os.path.join(root, "Untamed_Routes")
OLD, NEW = "ShortestPathForeverPathData", "UntamedRoutesNavData"
NOTE = "-- Untamed_Routes: from Shortest Path Forever %s (GPL-3.0-or-later, by cjber); the terrain global is renamed (tools/port_routes.py).\n"

toc = open(os.path.join(src, "ShortestPathForever.toc"), encoding="utf-8").read()
version = re.search(r"## Version: (\S+)", toc).group(1)

def port(rel, dest):
    text = open(os.path.join(src, rel), encoding="utf-8", newline="").read()
    text = text.replace(OLD, NEW)
    os.makedirs(os.path.dirname(os.path.join(out, dest)), exist_ok=True)
    # the note goes last: the first line opens the chunk the file's last line closes
    with open(os.path.join(out, dest), "w", encoding="utf-8", newline="") as f:
        f.write(text.rstrip("\n") + "\n" + NOTE % version)

# KEEP_NAV=1: the terrain (Nav/) is unchanged and not copied over from the computer; keep the port already here
KEEP_NAV = os.environ.get("KEEP_NAV") == "1"
for d in (("Engine", "Data") if KEEP_NAV else ("Engine", "Nav", "Data")):
    shutil.rmtree(os.path.join(out, d), ignore_errors=True)

files = []
nav = re.findall(r'<Script file="([^"]+)"', open(os.path.join(src, "Nav", "Nav.xml"), encoding="utf-8").read())
for name in nav:
    if KEEP_NAV:
        text = open(os.path.join(out, "Nav", name), encoding="utf-8", newline="").read()
        text = re.sub(r"Shortest Path Forever \S+ \(GPL", "Shortest Path Forever %s (GPL" % version, text)
        open(os.path.join(out, "Nav", name), "w", encoding="utf-8", newline="").write(text)
    else:
        port(os.path.join("Nav", name), os.path.join("Nav", name))
    files.append("Nav\\" + name)
# (Teleports.lua since Untamed 2.59: the Hearthstone and class teleports, with their spells, items and landings)
for name in ("RoadCells.lua", "RoadEdges.lua", "Routes.lua", "Transports.lua", "Taxi.lua", "Portals.lua", "Walks.lua", "Teleports.lua"):
    port(os.path.join("Data", name), os.path.join("Data", name))
    files.append("Data\\" + name)
port(os.path.join("Transport", "Model.lua"), os.path.join("Engine", "Model.lua"))
files.append("Engine\\Model.lua")
for name in ("Savings.lua", "PlanBounds.lua", "Planner.lua", "PathCeiling.lua", "PathGrid.lua", "Path.lua", "PathJobs.lua"):
    port(os.path.join("Routing", name), os.path.join("Engine", name))
    files.append("Engine\\" + name)

# Untamed's flight timer (core, always loaded: World/FlightTimer.lua) needs only where each flight master stands and how
# long each hop takes, so those two are cut out of Taxi.lua into a small core data file.
taxi = open(os.path.join(src, "Data", "Taxi.lua"), encoding="utf-8").read().replace("\r", "")
nodes_src = taxi[taxi.index("ns.TaxiNodes = {"):taxi.index("ns.TaxiPaths = {")]
paths_src = taxi[taxi.index("ns.TaxiPaths = {"):taxi.index("ns.Landmasses = {")]
lines = []
for piece in nodes_src.split("\n\t[")[1:]:
    m = re.match(r"(\d+)\] = \{(.*)", piece, re.S)
    body = m.group(2) + ","
    f = lambda k: re.search(r"\b%s = ([^,\n}]+)" % k, body).group(1).strip()
    name = re.search(r'\bname = ("[^"]*")', body).group(1)
    lines.append('  [%s] = { %s, %s, %s, %s },' % (m.group(1), f("map"), f("x"), f("y"), name))
hops = re.findall(r"from = (\d+),\s*to = (\d+),\s*(?:estimated = true,\s*)?seconds = ([\d.]+)", paths_src)
with open(os.path.join(root, "Data", "FlightTimes_Forever.lua"), "w", encoding="utf-8") as fo:
    fo.write("-- Made by tools/port_routes.py from Shortest Path Forever %s's Data/Taxi.lua (GPL-3.0-or-later, by cjber; its flight times\n"
             "-- are InFlight's measured durations). Do not edit by hand.\n" % version)
    fo.write("local _, ns = ...\n-- [nodeID] = { continent, x, y, name } in the game's world yards\nns.FlightNodes = {\n")
    fo.write("\n".join(lines) + "\n}\n")
    fo.write("-- [\"from:to\"] = seconds, one hop each\nns.FlightHops = {\n")
    fo.write("\n".join('  ["%s:%s"] = %s,' % h for h in hops) + "\n}\n")
print("flight timer data:", len(lines), "flight masters,", len(hops), "hops")

open(os.path.join(out, "Files.txt"), "w").write("\n".join(files) + "\n")
open(os.path.join(out, "SOURCE.txt"), "w").write(
    "Engine/, Nav/ and Data/ come from Shortest Path Forever %s by cjber\n"
    "(https://github.com/cjber/shortest-path-forever, GPL-3.0-or-later), made by tools/port_routes.py.\n"
    "Do not edit them by hand: run the tool again on a newer Shortest Path Forever.\n"
    "THIRD_PARTY_SPF.md is its own list of sources for that data and code.\n" % version)
shutil.copy(os.path.join(src, "THIRD_PARTY.md"), os.path.join(out, "THIRD_PARTY_SPF.md"))
print("Shortest Path Forever", version, "->", out, len(files), "files")
