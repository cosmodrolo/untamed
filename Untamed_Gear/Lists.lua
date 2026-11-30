-- Made by tools/build_gear_lists.py. Do not edit by hand.
-- Sets: the WoW Forever client's ItemSet and ItemSetSpell tables (wago.tools). Best in slot: ConquestCapped's WoW Forever
-- Hunter pre-raid list (Nov 22 2026), as Untamed's own item IDs.
local ns = _G.UntamedNS
if not ns then return end
ns.GearSets = {
  { id = 186, name = "Beaststalker Armor", group = "dungeon", note = "Tier 0", items = { 16680, 16675, 16681, 16677, 16674, 16678, 16679, 16676 }, bonus = { { 2, 18679 }, { 3, 9336 }, { 4, 1302712 }, { 5, 450577 }, { 6, 18378 } } },
  { id = 515, name = "Beastmaster Armor", group = "dungeon", note = "Tier 0.5", items = { 22010, 22011, 22061, 22013, 22015, 22016, 22017, 22060 }, bonus = { { 2, 18679 }, { 4, 27785 }, { 6, 14049 }, { 8, 14803 } } },
  { id = 2144, name = "Giantstalker Armor", group = "raid", note = "Tier 1, Molten Core", items = { 288871, 288872, 288873, 288874, 288875, 288876, 288877, 288878 }, bonus = { { 3, 23560 }, { 5, 21926 }, { 8, 23566 } } },
  { id = 215, name = "Dragonstalker Armor", group = "raid", note = "Tier 2, Blackwing Lair", items = { 16936, 16935, 16942, 16940, 16941, 16939, 16938, 16937 }, bonus = { { 3, 23559 }, { 5, 21928 }, { 8, 23578 } } },
  { id = 477, name = "Predator's Armor", group = "raid", note = "Zul'Gurub", items = { 19621, 19953, 19833, 19832, 19831 }, bonus = { { 2, 9331 }, { 3, 24465 }, { 5, 24467 } } },
  { id = 509, name = "Striker's Garb", group = "raid", note = "Ruins of Ahn'Qiraj", items = { 21366, 21365, 21370, 21368, 21367 }, bonus = { { 3, 26173 }, { 5, 26174 } } },
  { id = 530, name = "Cryptstalker Armor", group = "raid", note = "Tier 3, Naxxramas", items = { 22440, 22442, 22441, 22438, 22437, 22439, 22436, 22443, 23067 }, bonus = { { 2, 28755 }, { 4, 28756 }, { 6, 28752 }, { 8, 28751 } } },
  { id = 550, name = "Lieutenant Commander's Pursuance", group = "pvp", note = "Honor, rare (Alliance)", items = { 23292, 23293, 23278, 23279, 23306, 23307 }, bonus = { { 2, 14384 }, { 4, 23158 }, { 6, 14467 } } },
  { id = 543, name = "Champion's Pursuance", group = "pvp", note = "Honor, rare (Horde)", items = { 22843, 22862, 23251, 23252, 22874, 22875 }, bonus = { { 2, 14384 }, { 4, 23158 }, { 6, 14467 } } },
  { id = 395, name = "Field Marshal's Pursuit", group = "pvp", note = "Honor, epic (Alliance)", items = { 272772, 272771, 272776, 272775, 272777, 272774 }, bonus = { { 2, 14467 }, { 3, 23158 }, { 6, 14384 } } },
  { id = 396, name = "Warlord's Pursuit", group = "pvp", note = "Honor, epic (Horde)", items = { 272536, 272534, 272532, 272530, 272533, 272531 }, bonus = { { 2, 14467 }, { 3, 23158 }, { 6, 14384 } } },
  { id = 469, name = "The Highlander's Determination", group = "pvp", note = "Arathi Basin (Alliance)", items = { 20043, 20050, 20055 }, bonus = { { 2, 7503 }, { 3, 7597 } } },
  { id = 483, name = "The Defiler's Determination", group = "pvp", note = "Arathi Basin (Horde)", items = { 20158, 20154, 20150 }, bonus = { { 2, 7503 }, { 3, 7597 } } },
  { id = 143, name = "Devilsaur Armor", group = "crafted", note = "Tribal Leatherworking", items = { 15062, 15063 }, bonus = { { 2, 460230 } } },
  { id = 489, name = "Black Dragon Mail", group = "crafted", note = "Dragonscale Leatherworking", items = { 15050, 15052, 15051 }, bonus = { { 2, 15464 }, { 3, 7598 } } },
  { id = 490, name = "Green Dragon Mail", group = "crafted", note = "Dragonscale Leatherworking", items = { 15045, 15046, 20296 }, bonus = { { 2, 21625 }, { 3, 21894 } } },
  { id = 491, name = "Blue Dragon Mail", group = "crafted", note = "Dragonscale Leatherworking", items = { 15048, 20295, 15049 }, bonus = { { 2, 18675 }, { 3, 14127 } } },
  { id = 510, name = "Trappings of the Unseen Path", group = "other", note = "Rhok'delar quest chain", items = { 21403, 21401, 21402 }, bonus = { { 3, 26176 } } },
}
-- { slot, item, item, ... } best first; "A123" / "H123": that side only
ns.GearBiS = {
  { "HEAD", 252605, 22013, 13404, 280019, 16677 },
  { "NECK", 15411, 22340, 22150 },
  { "SHOULDER", 13116, 18742, 12927, 18686, 22016 },
  { "BACK", 13340, "A20073", "H20068" },
  { "CHEST", 252483, 22060, 280084, 18530 },
  { "WRIST", 18375, 22011, 13211 },
  { "HANDS", 15063, 13963, 22015 },
  { "WAIST", 22232, 272397, "A20090", "H20153", 22010 },
  { "LEGS", 15062, "A22748", "H22673", 18736, 22017 },
  { "FEET", 13967, 22061, 16675 },
  { "FINGER", 272408, 18500, 275981, 19325, 17713, 13098 },
  { "TRINKET", 13965, 280071, 280065, 18537, 13213, 272438 },
  { "WEAPON", 280021, 250619, 18520 },
  { "OFFHAND", 12783 },
  { "RANGED", 18680, 280020, 19107, 18388, 2099, 13023 },
}
ns.GearBiSSource = "ConquestCapped, WoW Forever Hunter BiS (pre-raid, Nov 22 2026)"
