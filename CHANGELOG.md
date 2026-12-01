# Changelog

## v2.75.3
- /ut marker also shows the marker's and your own position in the world, and the route's state (searching, a line, or why there's none), to find why a route to a marker in Eastern Plaguelands said "no way there on foot".

## v2.75.2
- /ut marker: shows what Untamed sees of the game's map marker (where it is, whether it can be placed in the world, what the arrow follows and any error), to find why the arrow didn't go to a marker.

## v2.75.1
- The map marker is followed: place the game's map marker (OpenMap's Marker button, the left stick on the controller map, or Blizzard's map) and Untamed's arrow points there with a route, flights and boats included. A new marker takes over from a RestedXP step; taking the marker off clears that arrow and RestedXP comes back. Clearing the arrow yourself leaves that marker alone until you move it. Settings (the cog) > Features and alerts > Routes and travel > "Follow the map marker".

## v2.75.0
- The window is laid out by what things are for:
  - New **Bags** tab: Supplies (ammo, quivers, pet food; was on the Gear tab), Restock list and Leftover quest items (were in Settings: they're tools, not switches).
  - New **Professions** tab: the Professions page (was on the World tab).
  - Gear: the "Gear" page is called **Upgrades** now (it was easy to mix up with the tab and the Gear Plan), and "Dungeons" is **Dungeon loot** (so it isn't confused with World > Dungeon Map).
  - World: Dungeon Map, Library books, Search.
  - Settings (the cog) holds only settings now: Features and alerts, Window and info bar, Graphics, Loot roll window, Damage meter.
- Features and alerts, regrouped: "Map and minimap" is only what's drawn on the maps; the route, flight, boat, Hearthstone, RestedXP, flight timer and walk recorder switches have their own **Routes and travel** group. "Pet care" is only the pet; ammo, pet food, restocking and the marks on bag items (upgrade arrows, locks, coins) are a new **Bags and supplies** group, with a new switch for buying your own restock list at merchants (it had none).

## v2.74.6
- The quest XP marker on the experience bar: no error if the bar it found isn't ready yet. (Found by firing 25 everyday events, merchant, flight map, quest, loot, combat, bags, trainer, auction house, mail, bank and more, for an Alliance and a Horde hunter with every module loaded; nothing else came up.)

## v2.74.5
- Every /ut command run once in the test setup: /ut doctor no longer stops with an error when the game gives no minimap marks list.
- /ut help no longer lists /ut runs (the dungeon tracker was removed in 2.71.0); /ut help all now lists /ut move, /ut record, /ut gearcheck and /ut tour. The Kit's leftover /ofa tracker and /ofa share commands are gone, and /ofa mem reads Untamed's memory (it asked for an add-on that no longer exists).

## v2.74.4
- Full check: every page of every tab (33) opened with all modules loaded, no errors; your in-game error logs have no Untamed errors from current versions (the last ones, the damage meter's at 17:00 and older, are all fixed).
- Restock: a long buy no longer counts on money the game hasn't taken yet (the money shown only drops once the purchases arrive), so it stops at what you can really pay for.
- Hunter's Mark reminder and the beast-hunting "is it here?" check: a target whose state comes back secret in a fight is skipped instead of risking an error.
- Profession cooldowns: no longer read in a fight (read again when it ends).
- Walk recorder: the "Recording your walk" note shows once a session, not every time you step into a building in a new zone.
- Free bag slots on the backpack button: no error if the game hasn't made the button yet.

## v2.74.3
- Flight timer: a /reload (or logging back in) in the air keeps the timer. The flight, its destination and when it took off are kept with the character, and the bar picks up where it was, Stop button and all. A flight saved longer ago than it could last is ignored.

## v2.74.2
- Trips: the Hearthstone no longer sends you the long way round. Bound in Ironforge at Cenarion Hold, going to Winterspring, the trip said "Hearthstone to Ironforge" then the boat from Menethil, because the walk from Ironforge to Menethil Harbor was never measured and counted as a straight 1.2k yd line through the mountain. Now the walks out of your Hearthstone's landing are measured like any other; landing in Ironforge or Undercity (built under the ground, where the walking terrain is the mountain or the field above), only the city's own flight master and the tram are walked to.
- Trips: the Hearthstone (an hour's cooldown) is only used when it gets you there at least 3 minutes and a quarter of the trip sooner than the best trip without it. The Winterspring trip is the flight to Everlook again.

## v2.74.1
- "Unexplored parts of the map" does nothing while OpenMap is loaded. OpenMap draws its own stitched map over the game's, so Untamed's layer was hidden under it or in the wrong place; OpenMap has its own setting for this (its menu, Look: darken or hide unexplored areas).

## v2.74.0
- Info bar: new element "Profession cooldowns" (right-click the bar to add it). Transmutes, Mooncloth, the Salt Shaker and the Snowmaster 9000 for all your characters: how many are ready, or how long until the next one; the tooltip lists each character's cooldowns. Each character is added the first time it logs in with this version.
- World map: unexplored parts of the map can be shown, plain or with a colour tint so you can see where you haven't been (Settings > Map and minimap > "Unexplored parts of the map"; off by default). The overlay pictures are OneForAll's list from the Forever client. Drawn on Untamed's own layer, nothing inside the game's map.
- Dungeon map: the way through each dungeon as a line (gold the main way, blue a side way), from Forever Dungeon Routes by Checkov23 (MIT), as OneForAll 6.6.0 converted it. "Path" on the map's toolbar turns it off. Hall of Thanes, Ruins of Lordaeron, Excavation Site and City of Dalaran paths are approximate. Blackfathom Deeps and the drawn Forever maps have no path (their pictures use other coordinates).
- (OneForAll's fix for your position in dungeons high above the flight masters, like Hall of Thanes, was already in Untamed: it tries starting heights above and below.)

## v2.73.0
- Flight timer: a Stop button on the bar lands you at the next flight master on the way (the game's own "Request Stop"; the idea from OneForAll).
- Restock your own list: Settings > Restock list. Any items this character keeps in its bags (food, drink, potions, reagents...) with the amount to keep; "Add something from your bags" picks them. At every merchant that sells one for gold, Untamed buys what's missing when the window opens (hold Shift to skip), or press Restock. Works on every class, not only hunters. Ammo and pet food stay as before.
- The Restock button is now Untamed's own button beside the merchant window instead of one made inside it (which the gamepad UI doesn't forgive).
- New: Settings > Leftover quest items. Quest items in your bags that no quest in your log needs any more (the game's own tooltip says which quest an item is for), with a Delete button that asks a second press. Something you're collecting for a quest you haven't picked up yet shows there too, so look before you delete.

## v2.72.0
- Damage meter: fixed an error in fights ("attempt to perform arithmetic on a secret number value", Meter/Window.lua:654). The live damage-taken text is secret during a fight and so is its width; measuring it stopped the window's refresh, which also left the window too short for its rows after the fight. The hawks are one line on Last fight, whether the game named one "Hawk" or they were added up as "Hawks".
- New: the walk recorder. The route finder knows only the outdoor ground, so inside Ironforge, Undercity and caves its line crosses walls (in Ironforge it runs over the mountain above the city). While you walk indoors (not in dungeons), Untamed now writes down where you go, so those places can get real paths in a later version. On by default (Settings > Map and minimap > "Record my walks indoors"). `/ut record` shows what's kept; `/ut record on` records everywhere until `/ut record off`; `/ut record clear` forgets it.
- Following RestedXP: an arrow title without a word in it (RestedXP gives some spots the title "~") shows the zone's name instead.
- Button bag: "Bar closes after" 5, 10 or 15 seconds, or never (Quality of Life > Minimap).
- Buff reminder: "none in bags" counts your bags with the client's current item count (the old one gives 0 on WoW Forever; found by OneForAll 6.5.0).

## v2.71.5
- Weapons are compared hand by hand. A two-hander against what both hands hold now. A one-hander against your main hand only (before, your off-hand was taken off it too), or, while you hold a two-hander, together with the best item you carry for the other hand: an off-hand item, or a second one-hander once you can dual wield. An off-hand item while you hold a two-hander counts together with the best one-hander you carry (no one-hander: the tooltip says it needs one). The tooltip names the item it was counted with. Bag upgrade arrows and quest reward advice use the same comparison.
- Professions, "make materials": leathers are always bought, never made from the leather below. With cheap Ruined Leather Scraps the plan could make Thick Leather from Heavy, Heavy from Medium and so on down, 360 scraps for each Thick Leather.

## v2.71.4
- Following RestedXP: quest lines count too. "Accept ..." leads to the quest's giver (and "Turn in ..." to the giver, as a last try), from Untamed's quest data. A step like "Talk to Mux Manascrambler / Turn in A Supernatural Device / Accept The Ectoplasmic Distiller" now points at Mux in Gadgetzan instead of the next zone in the guide.

## v2.71.3
- Following RestedXP: "Talk to <someone>" steps now count. The arrow heads for that person (from Untamed's creature data), so "Travel to Gadgetzan" then "Talk to Mux Manascrambler" leads to Mux in Gadgetzan instead of skipping ahead to a later step (it was sending you to Morgan's Vigil in Burning Steppes).
- When the step you're on gives no place at all, the next steps are tried one by one the same way (a spot, then the people or creatures they name, then their zone), and the first that gives a place wins.

## v2.71.2
- Damage meter, Last fight: one line each for you, your pet (by name) and the hawks, each the sum of all its damage (or healing) in the fight, with its share and per second. Hover a line for its skills. During the fight itself the list stays skill by skill, because the game keeps the numbers secret until the fight ends. Settings > Damage meter > "Last fight shows" switches back to every skill.

## v2.71.1
- The button bag (Untamed's minimap button that holds the other addons' buttons) closes by itself 10 seconds after you open it. Pointing at it or at the button starts the 10 seconds again.
- Damage meter, Last fight: during a fight the bottom line now adds up the fight you're in, live (your damage, damage per second and damage taken), instead of still showing the fight before.

## v2.71.0
- Removed: the dungeon tracker (the window in dungeons, World > Dungeon runs, `/ut runs`) and the dungeon quest share window. Dungeon Journal does both, with controller support. Their saved runs and settings are cleared once. The dungeon map stays.
- Removed: the leftover "Dungeons & Raids" switch on the Quality of Life page (it belonged to OneForAll's own tracker, which Untamed never had).

## v2.70.1
- Following RestedXP: when its step has no spot to point at ("Travel to Winterspring", "Kill Shardtooth Bears and Frostsabers"), the arrow now heads for the nearest of the creatures the step names (on the step's zone first), or else the middle of the zone it sends you to, and plans the trip there (flights, boats). It only looks at later steps when the current one gives nothing at all. Before, it skipped straight to the next step with a spot, which could be back in the city you were standing in.

## v2.70.0
- New: move any Untamed window. Settings (the cog) > Window > "Move Untamed's windows", or `/ut move`: a blue box covers every Untamed window on the screen (the arrow, the dungeon tracker, the quest share window, the small dungeon map, the damage and pet meters, the hunter display, the flight timer, the loot card, the Need and rare alerts, the loot feed, the buff reminder, the bags full warning), shown or not. Drag a box to move its window, use the mouse wheel on it to make it bigger or smaller, right-click it to give it back its own place. "Done" ends it. `/ut move reset` puts them all back. Places are kept in screen pixels, so changing the UI scale doesn't move them.
- New: upgrades on the Auction House. On the Gear Plan, "Where it comes from" has three new choices: "On the Auction House now", "Auction House, under 20g" and "under 100g". They list the upgrades for each slot that Auctionator saw for sale in its scans of the last two weeks, with the lowest price on the row and on the item's page (and how many days ago it was seen). A full scan at the Auction House keeps it current.

## v2.69.3
- Gear for other classes only no longer counts: Untamed now reads the tooltip's "Classes:" line (Ironweave Bracers say "Classes: Priest, Mage, Warlock"). Such an item scores 0 in your bags and tooltips, and once after this update the item list is checked in the background (a few minutes) so the Gear Plan, Best in Slot and the slot rankings drop them too.

## v2.69.2
- Gear scores fixed: the game reports crit and hit on an item as ratings (14 for 1% crit, 10 for 1% hit on WoW Forever), and Untamed weighed them as if they were percent. Every item scored from the game itself (the new Forever items, and the ones learned in the background) with crit or hit counted 10 to 14 times too much: Sentimental Locket scored 180 instead of 18, Ironweave Bracers 103 instead of 22 (so they showed as an upgrade). Learned scores are worked out again once after this update.
- Gear you wear or carry is now scored from the game's own stats for that exact item (suffix included, enchant not), the same way for every piece, instead of the shipped number. That fixes Blademaster Leggings (62, now 74) and Blade of Reckoning (46, now 19).
- `/ut gearcheck` skips things that aren't gear.

## v2.69.1
- New: `/ut gearcheck` writes down what the game says about every piece of gear you wear and carry (its stats, its tooltip with enchants, suffixes and "Use:" effects) next to Untamed's score for it, so the scoring can be checked by hand. Type `/reload` after it so it's saved. Nothing in your bags is moved or changed.

## v2.69.0
- Dungeon tracker, OneForAll's look: the same dark rounded window with the bronze frame, gold buttons and the dungeon's picture across the top, Time / Mobs / XP (Gold at your level cap) in three columns under the name, and a grid of round boss portraits with a gold ring (rare bosses smaller, silver ring, under "Rare"). A dead boss gets a red X and greys out. Drag the corner to make it bigger or smaller (it remembers); `/ut runs reset` puts it back.
- Dungeon quests on the tracker, like Dungeon Journal: under the bosses, this dungeon's quests in your log with each goal's progress, finished goals dimmed and finished quests in green. The quest button at the top turns the list on or off; hover it for the quests you could still pick up there and how many you've done.
- New: sharing dungeon quests. When a run starts in a group (or someone joins during one), a small window lists this dungeon's quests in your log that a party member doesn't have yet and could take, with a Share button for each (the game allows one quest per press, never in combat). The game's answers show under each quest (accepted, already done, not eligible, too far away...), and someone who has already done a quest stops being counted. Close it and it stays closed until something changes. `/ut runs share` or right-click the tracker's quest button opens it any time. Switch: Settings (the cog) > Map and minimap > Offer to share dungeon quests.
- Routes: Shortest Path Forever 1.51.4 brought in: its planner fixes, and the portal to Shaper's Terrace. Walks are now timed at the fastest speed you can reach (your riding skill or travel form), not just how fast you happen to be moving, so a route planned while you stand still on foot no longer overrates flights and boats.

## v2.68.1
- Dungeon tracker, a new look like OneForAll's and Dungeon Journal's: the dungeon's loading screen picture behind it, and a round portrait for each boss in order (rare ones smaller, in their own row). A dead boss gets a tick and the time it died; a live one a green arrow when it drops an upgrade for you, a star for your wishlist, "!" when a quest needs it.
- Hover a boss: when it died against your best run, the exact items that are upgrades for you (how much better than what you wear, and the slot), your wishlist items, the quest, and the rest of what it drops.
- The bosses, their portraits and loot come from OneForAll's dungeon data (made by tools/port_ofa_dungeons.py), checked against WoW Forever, so the new Forever dungeons (Alcaz Prison too) and rare bosses are there.
- Lower and Upper Blackrock Spire: told apart from the start (the small dungeon map's wing, or the first creature you fight), not only after the first boss.
- Loaded mid-run (a /reload, an update): the clock starts from when you entered (the damage meter's record) instead of from the reload.

## v2.68.0
- New: the dungeon tracker, Untamed's own (the idea follows OneForAll's). In a dungeon or raid a small window shows:
  - the run's clock, your best time there, and how far ahead or behind your best run you are at the last boss;
  - each boss in order, crossed off with the moment it died and the gap to your best run's time for it (green ahead, red behind); a green arrow on bosses that drop an upgrade for you, a star for your wishlist, "!" when a quest in your log needs it (hover a boss for which);
  - mobs, XP (or gold at level 60), deaths and items looted, and the dungeons you've entered this hour (the game allows five) with when the next one frees up.
  - Lower and Upper Blackrock Spire (and the other shared dungeons) are told apart by the first boss that dies. A corpse run or a hearth goes on with the same run; a reset dungeon starts a new one.
  - Drag it to move, "-" folds it to one line, "x" hides it until the next dungeon. `/ut runs` shows it again (or opens your runs outside).
- World > Dungeon runs: your last 50 runs, by dungeon, each with its time against your best, every boss's time, mobs, XP, gold, reputation gained, deaths, loot and your damage there (from the damage meter).
- Switch: Settings (the cog) > Map and minimap > Dungeon tracker.

## v2.67.5
- Dungeon map: hovering a boss's number keeps its name up. The map no longer slides to follow you while the mouse is on it, a pin is only moved when it really moves, and the name shows in a small box of the map's own.

## v2.67.4
- Routes on the minimap: the way ahead is a trail of dots now, like OpenMap's controller map, evenly spaced from you to the minimap's edge. Settings (the cog) > Map and minimap > "Dots instead of a line on the minimap" switches back to the solid line.

## v2.67.3
- Boats and zeppelins: departures stay right over time. The game's tables give each boat's loop to the millisecond, but the real loop can be a tiny bit longer or shorter, and after a week that adds up to about a minute (the Stormwind to Auberdine boat left while the arrow still said 70 seconds). Each ride is timed again, and from two timings far apart Untamed now works out the boat's real loop and counts with that. The boat you just rode is already corrected; the others correct themselves the next time you ride them.

## v2.67.2
- Routes: the line is smooth now. The path finder walks a grid, so its line came in small stair steps; they're straightened and the corners rounded, staying within a couple of yards of the way it found. The arrow follows the smoother line too.

## v2.67.1
- Following RestedXP: when the guide's step has no spot of its own (a "Travel to Winterspring" step, so RestedXP shows no arrow), Untamed's arrow already heads for the first spot in the guide's next few steps ("RestedXP: ahead: ..."), with the route there across the sea.

## v2.67.0
- The arrow follows RestedXP: while a RestedXP guide shows its arrow, Untamed's arrow points at the same spot, plans a route there (flights, boats, your Hearthstone) and moves on when the guide's step does. Something you send the arrow to yourself (a beast, a search, a trainer) comes first; clear it (right-click the arrow) and RestedXP's spot comes back. Clearing the arrow while it's on RestedXP's spot leaves it off until the guide moves on. Switch: Settings (the cog) > Map and minimap > "Follow RestedXP's arrow", or `/ut rxp`.

## v2.66.0
- New: Untamed's own damage meter (`/ut dmg`), built on the game's own meter, to replace Skill Damage Meter.
  - Tabs: Damage, Taken, Heal, Group and PvP, each with Total (until you reset) or Last fight. Columns: skill, amount, per second and %. All ranks of a skill are one row.
  - Your pet and hawks: in the list with their name, in a section of their own, added to your skills, or hidden. Shields can count as healing.
  - Taken lists every hit with who dealt it. The bottom bar shows your total and rate on the left and damage taken on the right; hover it to see who hit you, biggest first.
  - In a fight, Last fight and Group update live every half second, straight from the game. Totals are added up once the fight is over (the game keeps the numbers secret to add-ons until then).
  - The open world and dungeons are counted apart. A dungeon run goes on if you re-enter within 15 minutes. Click the place name to see the other place's totals. The open world starts fresh at each login (or keeps adding up, your choice).
  - History (the H button, or the Damage history page in the Hunter section): this dungeon run and your last 20, this login and your last 20, each skill by skill, by attacker, healing and each group member's share.
  - PvP: fights with enemy players (the last 5 in the open world, the last 10 battleground and arena matches) with kills, deaths, your damage, each player's damage to you and your healing. This login's kills and deaths are at the top.
  - Reset button (open world, dungeon or everything, with a second click to be sure), or `/ut dmg reset world|dungeon|all`.
  - Compact mode (bars only: right-click for the next tab, Shift + right-click for Total / Last fight, hover for the buttons), fading out of combat, mouse click-through in combat.
  - Settings under the cog, Damage meter: scale, opacity, bar height and spacing, text size, most bars, icons, short or full numbers, when it hides (alone, in combat, in battlegrounds, resting, per place) and the tab to switch to when you enter the open world or a dungeon. Drag the title bar to move it and the corner to make it wider.

## v2.65.1
- Professions: hovering the Sell-back box (and the floor box on the Dungeon Map) caused an error. Fixed.
- Professions, sell-back: a crafted item with a sky-high Auction House price (a rare listing) no longer makes a dear recipe look free. What a craft sells back for is counted off, but every craft still costs at least a quarter of its materials, and Auction House prices count after the 5% the Auction House keeps.

## v2.65.0
- Professions plan: "Make materials" (on by default). Cured hides, bolts of cloth and the like are made from their own materials when that's cheaper than buying them, with a recipe you know or one a trainer teaches you now. The Shopping list then shows what to buy for them, and a "Make on the way" part lists what to craft first.
- Professions plan: what your crafts sell back for is counted off the cost, so a recipe whose results sell well wins over one that costs the same. Pick vendor price (the default), Auction House price (Auctionator's, else the vendor's), or not counted, in the box under the views. The whole plan says roughly what selling the crafts brings back.
- Professions, Shopping list: a "To Auctionator" button puts everything you're still short of into an Auctionator shopping list called "Untamed: <profession>", with how many of each. Sending it again replaces that list.
- Class quests: built only from WoW Forever's own quest data, and only quests whose people are in Forever. The Rhok'delar chain (no longer in the game) is gone. Trainer spells were already Forever's own.
- Quality of Life: the page now says Untamed where it still said OneForAll. The info bar no longer offers the Library Books, Gear Value spec and Guild Games elements (those features aren't in Untamed).

## v2.64.0
- Quality of Life > Interface: "Sort bags when they open". The moment you open your bags, the game's own Clean Up Bags tidies them (the same sort as the clean up in the bag menu on the controller). Bags you set to be ignored by clean up are left alone. It doesn't sort in combat or while you hold an item, and holding Shift as you open your bags skips it. Off until you switch it on.

## v2.63.0
- Dungeon Map: Blackfathom Deeps has a map now (Blizzard's own, three floors) with its bosses, and your arrow when the game still knows where its floors lie.
- Dungeon Map: The Drowned City, Blackmaw Hold, The Shaper's Terrace and Krol'dok Stronghold show the maps Santiago Reyes drew by hand for OpenMap. Untamed shows OpenMap's own pictures, so they need OpenMap installed. These maps have no boss places or arrow yet. Alcaz Prison still has no map.
- Maps with more than one floor have a floor list on the page (second row) and a floor button on the small window. The floor follows the one you're on until you pick one yourself.

## v2.62.0
- Gear: the older items still in WoW Forever that Untamed couldn't score (Shadowfang and some 3,800 more: their numbers aren't in the item table Untamed is built from) are scored now. A while after you log in, Untamed scores them in the background from the game's own numbers for each item, a few a second, and keeps the scores; from then on the Gear Plan, Best in Slot, the rankings and tooltips all count them. It runs once (and again after an update brings new items). `/ut gearscan` shows how far it is, or starts it again.
- OpenMap: the route line now runs across OpenMap's stitched map (past the edges of the zone underneath), and on OpenMap's controller view it shows as a trail of dots from where you are to where you're going. Nothing of OpenMap's is changed: the dots are handed over the same way as Untamed's map icons.

## v2.61.1
- Routes, boats and zeppelins: the arrow counts down to the real departure ("leaves in 3 min") at the dock, and once you're aboard, to the arrival ("arrives in 1 min"). Six boats are timed from the start (from your own Shortest Path Forever rides); every other one is timed the first time you ride it with Untamed, and until then the arrow says so ("not timed yet: ride it once").
- Best in Slot: the list starts at the top (no empty strip above it).

## v2.61.0
- Gear: two new pages.
  - **Best in Slot**: the pre-raid list for each slot (ConquestCapped's WoW Forever hunter list, Nov 22 2026), best first and then the next options, with what you wear, what you already have, and where each comes from. Your side's reputation items only. The raid list comes once the raids are out and tested.
  - **Sets**: every hunter set in WoW Forever: dungeon (Tier 0 and 0.5), raid (Tier 1, Zul'Gurub, Ruins of Ahn'Qiraj, Naxxramas), PvP and crafted (Devilsaur, the dragonscale sets), with the pieces you have, where to get the rest, and what each number of pieces gives (green once you have them). Taken from the Forever client's own set tables, so where Forever remade a set (Tier 1) it's Forever's version. Tier 2 shows once Blackwing Lair's pieces are known.
- Items: about 1,700 more items the Forever client has but no data source named (Ancient Bone Bow, Tarnished Elven Ring, Eaglehorn Long Bow...) can now be found.

## v2.60.0
- Items are WoW Forever's own now. Untamed's item list is rebuilt from the Forever client's item tables (build 1.60.1.71139): about 8,800 items new in Forever are in it (Dawn Armor among them), 93 items carry their Forever names, and item levels, required levels, quality and prices are Forever's. Where items come from is still QuestieDB's Forever data plus what Untamed records as you play; an item new in Forever says so until someone records where it drops. Items the Forever client doesn't have are gone.
- Professions: the plan no longer sends you to a trainer who can't teach the next rank. A trainer's title says less than it seems (Telonis, "Artisan Leatherworker", teaches up to Expert), so Untamed now goes by what the trainer's own window showed you, else by the recipes the trainer tables have it teach, and only then by the title. For Artisan Leatherworking it points at a trainer who teaches Artisan.

## v2.59.3
- The items 2.59.2 added to search (no known source) stay out of the Gear Plan, the Gear page and the upgrade rankings, so they don't show up as upgrades you can't place. They're only there so search finds them.

## v2.59.2
- Search finds gear new in WoW Forever. Untamed's item list came from the old game's data, so about 1,800 items it scores as gear (like Dawn Armor) weren't in it. They're added now, with their names from the game (filled in over the first minutes, then kept). Any item you see in a tooltip or that someone links in chat is added too, so the next search finds it. Items without a known source say so on their page.

## v2.59.1
- Professions: the plan no longer sends you to a specialty trainer (Dragonscale, Elemental or Tribal Leatherworking, the Armorsmith and Weaponsmith masters, Gnomish and Goblin Engineering) unless you've learned that specialty. Those trainers only teach their own specialty, which takes a quest. Recipes and "See a trainer" steps now point at a regular trainer, and a specialty trainer's window you opened no longer counts as a place to learn. The trainers list marks them "(specialty only)".

## v2.59.0
- Routes: your **Hearthstone**. When hearthing gets you there sooner, the trip starts with "Hearthstone to <your inn>" (and says so if it's still on cooldown). Untamed learns where your Hearthstone takes you when you set it at an inn or use it once; until then it isn't used. A mage's or druid's teleports count too. Off: Settings, Map and minimap, "Hearthstone and teleports on routes".
- Routes: **boat, zeppelin, lift and tram timetables**. Once you've ridden a route, Untamed knows its schedule (a chat line says so), and trips wait for its real next departure: "Take the boat to Theramore, 2 min (leaves in 4 min)", with the arrow counting down "leaves in ...". Untimed routes still count half their loop. If Shortest Path Forever is on, its timings are used too.
- **Flight timer**: while you're on a flight path, a small bar near the top of the screen says where you're flying and how long is left, with a progress line. Times start from measured flight times and every flight you finish is timed, so the next one between the same two flight masters is exact. Off: Settings, Map and minimap, "Flight timer".
- Routes data updated to Shortest Path Forever 1.51.2.

## v2.58.2
- Items Untamed recorded at a vendor or from a drop before the game had their name (shown as "item 17714" on the Gear Plan) now show their real name as soon as the game has it, on the Gear Plan, the Gear page and the item page.

## v2.58.1
- Gear Plan: the menus fit on two rows again ("On your own" is the short name now; its tooltip says what it covers), and the "Top 3" menu no longer hides behind the character view. The character view and the list always start below the menus.

## v2.58.0
- Gear Plan: a **character view** (the page now opens on it). Your gear laid out like the character window, with you in the middle: each slot shows what you wear, its quality as the edge, and a green +N when there's an upgrade to get. Pick a slot (click, or Cross on the controller) and its upgrades are listed beside it, best first, with where they come from; the item page on the right follows the list as before. "Every slot" in the first menu brings back the long list. The off hand is shown but not ranked.

## v2.57.0
- Talents: endgame builds from the current WoW Forever guides, as buttons on the Talents page (the next talent still glows in your talent window):
  - **Endgame Beast Mastery** 31/20/0: the build Icy Veins, Warcraft Tavern and RankedBoost agree on. All the pet damage and Bestial Wrath, then Lethal Attacks, Careful Aim, Improved Stings, Rapid Killing and Mortal Shots. Compared with the leveling build: Deadly Aspects 5 and Endurance Training 3, and Mortal Shots instead of Efficiency.
  - **Endgame Marksmanship** 5/41/5 (RankedBoost Nov 21, game build 70862): Lone Wolf (no pet out), Trueshot Aura, Sniper Shot, Ranged Weapon Specialization, plus Deadly Aspects and Improved Tracking. Characters that had "Raid (Marksmanship)" picked are moved to this one.
  - **Marksmanship with a pet** 7/32/12: the old raid pick (Feor's guide), for keeping your pet.
  - Leveling (Beast Mastery) is unchanged.

## v2.56.4
- From the second look at every page:
  - Spells: when everything for your level is trained, the right side explains how to see all spells instead of a bare "The spell guide", and the list's text is no longer cut off.
  - Rotation: the last tip fits on its line.
  - Settings > Window and info bar: the line about a Discord and a bug button (from the add-on the window came from) is gone.
  - Settings > Look of the window: the "Kit" look is now called "Dusk (slate and gold)".
  - Quality of Life > Social: its description no longer mentions recipe sharing.
  - `/ut tour` labels the Quality of Life pages by their names.
  - Professions: material names the game only gives while the profession window is open (one showed as "item 8154") are now kept. Open the profession window once to fill them in.

## v2.56.3
- Layout cleanup after a look at every page (`/ut tour`):
  - Pages that ran off the bottom of the window (Abilities' "Good to know", the Pet Care zone list) now scroll, and open at the top when you pick something else.
  - The feed button on Pet Care is in Untamed's look instead of the game's red button.
  - The "Click a beast..." hint along the bottom shows on the Bestiary only.
  - Spells at level 60 no longer opens empty: it says you know every spell for your level and how to see them all.
  - Gear Plan opens on your first upgrade, not on an item you already wear with empty fields.
  - Library: the header is no longer cut off (the count in your bags moved to the right side).
  - Professions: shorter subtitle, and the view menu shows the view you picked.
  - Quality of Life has a solid page behind its switches (the game showed through), and switches for features that aren't in Untamed are gone (dungeon tracker, cheap upgrade scan, best sell price, quest marks on nameplates, boss drops, Gear Value, disenchant value, recipe sharing and "who knows it", quests on NPCs, Library Book alerts, pet ability alerts, quest share popup, flight times), with the Guild, Map and Spells sections that had nothing left.
  - Settings > Window: the dungeon section, "Tell me about new versions", "Noteworthy changes" and "Welcome setup" are gone (nothing behind them any more).

## v2.56.2
- Every tab is the same size now: Quality of Life no longer opens smaller than the others.
- `/ut tour`: takes a screenshot of every page of the window, one after the other (about a minute and a half; each picture says at the top which page it is). For checking the layout of the whole add-on in one go. `/ut tour stop` ends it.

## v2.56.1
- Leveling plan: it stopped short (261 for Leatherworking) because it only used recipes a trainer teaches, and past about 250 nearly every recipe is taught by a pattern. It now also plans with patterns you already carry, patterns a vendor of your side sells (not reputation quartermasters) and patterns Auctionator has a price for, with the pattern's own price and skill counted. The recipe's page says how to learn it and has a "Find the pattern" button. If it still stops before the top, the whole-plan page says where and why.
- A recipe that needs a material with no known price is now a last resort, not a bargain.
- New view, "Shopping list for the plan": every material as its own row (what you have of how many, what the rest costs, dearest first), which the controller can scroll. Picking one shows which steps use it and how many.
- Text no longer cut off: the list is wider on this page, prices in the list drop the copper once there's gold, the notes in the list are short, and the right side has a smaller picture so its text fits.

## v2.56.0
- Professions: a **Leveling plan** (the page now opens on it). From your skill now to the top it lists, stretch by stretch, which recipe to craft, about how many times and what that costs, with the trainer visits in the right place ("See a trainer: Artisan" as soon as your skill allows it, recipes to learn first shown in orange). The first row is the whole plan: every material for all of it, how many you already have, what is still to buy and what that costs.
- How it stays accurate: your recipes, their materials and which ones you know are read from your game; the skill at which each recipe turns yellow, green and grey comes from this game build's own tables (WoW Forever moved many of them from the old Classic numbers, which is why older guides send you wrong); and the page tells you how many of your known recipes show, in your game, the colour those numbers say they should. What a trainer you've talked to offered (skill, price) is used over any table.
- Every recipe's page now shows its levels: "orange to 214, yellow to 224, green to 234, grey from 235".
- Prices: materials vendors always stock (thread, dye, vials, flux) at the vendor's price, everything else at Auctionator's last price. Leather, cloth and ore are no longer priced from a vendor who only has a few.
- Recipes you don't know that come from drops, vendors, quests or reputation aren't planned with (the page says how many); learn one and it is taken in. Counts are averages: a yellow or green recipe doesn't give a point every time.
- The recipe levels, trainer tables and vendor material list are SkillUp Forever's data by cjber (GPL), carried unchanged; the plan and the page are Untamed's own.

## v2.55.2
- Fixed: Window and info bar (under the cog, top right) was still an empty page. The page was being built hidden and never shown.
- The Quality of Life tab has no star in front of it any more; like the other tabs it is just its name. Only the settings cog keeps its picture.
- Item names that Untamed's own list doesn't have (items new in WoW Forever, like Shapeshifter's Helm, and a few materials like Scorpid Scale) now come from the game, so "item 270117" and "item 8154" show their real names a moment after the page opens.

## v2.55.1
- Fixed: several things added since 2.52 were shipped but never loaded, because the list of files the game loads (the TOC) on your computers had stopped being updated. Now loading for the first time: the Loot roll window page under the gear (and /rm), the profession recorder (so the Professions page works: open each profession once to fill it), the 47 beasts new in WoW Forever (Ta'shkal among them), the flight point recorder for routes, and the one-time takeover of the old Roll Mover and Forever Vista settings.
- Routes: a place no path reaches (a cliff top, an island, somewhere past a teleporter) no longer sits on "finding a way ..." forever. The search is run once, not over and over, and the trip takes you to your flight point nearest to it, with the arrow pointing straight for the last stretch.
- The minimap button bag wears Untamed's shield, not OneForAll's "1"; the logo color setting is gone with that art. Where the window's own texts said OneForAll, they say Untamed.
- For us: `tools/ship.sh` copies a release into the shipping repo the same way every time and proves the copy (every file equal, every TOC entry present).

## v2.55.0
- Routes now work out how to travel, not only where to walk. When a flight path, a boat, a zeppelin, the Deeprun Tram, a lift or a city portal gets you there sooner, or there's a sea in between, the route takes it: Auberdine to Ironforge is the boat to Menethil Harbor and a flight; Darnassus to Stormwind is the portal, a flight, the boat. The arrow leads you one leg at a time ("To the boat (Auberdine)", "Take the boat to Menethil Harbor", "To the flight master", "Fly to Ironforge"), with the next leg and the time left under it, and the walking parts still follow the real ground on your minimap and map. Targets on another continent now get a route instead of "travel to that continent first".
- The steps are listed in chat once when a route uses a ride, and on the arrow's tooltip. `/ut route` shows them any time, `/ut route again` works the trip out again from where you stand, `/ut route on` and `off` switch routes.
- Untamed learns your flight points whenever you open a flight master's map. Until it has seen one on a continent it plans as if you have every flight point there (a setting; turn it off to only use flights it has seen).
- If you end up somewhere else (a different flight, the wrong boat), the trip is worked out again from there.
- Settings, under Map and minimap: "Flights, boats and the tram on routes", "Assume flight points I haven't shown Untamed", "Say the trip's steps in chat".
- Not in yet: boat and zeppelin timetables (a wait is counted as half a round trip, and the arrow says how often one leaves), the Hearthstone, and the flight's own line on the map.
- The trip planner and its travel data (boats, zeppelins, lifts, the tram, flight points and times, portals) are Shortest Path Forever's by cjber (GPL), carried unchanged like its path finder; what measures your walks, feeds the planner and follows the legs is Untamed's own.

## v2.54.2
- Graphics (under the gear) is rebuilt as a real Untamed page: Untamed's own panels, buttons and colors, the full width of the page, the open page lit along the top (Looks, World, Light, Picture, Clarity, Camera), your frame rate at the top right. Its second title, blue frame and its own row of controller hints are gone; the window's controller support reaches every look, arrow and button. It follows whichever look you chose for Untamed.
- Window and info bar (under the gear): the page sits at the top of its space and is scaled to fit, so its right column isn't cut off.
- Graphics' chat lines now come from Untamed ("Graphics: ...").

## v2.54.1
- Fixed: 2.54.0 broke the window. One misplaced line stopped the window's own file from loading, so Untamed fell back to its old plain window: the Quality of Life tab was gone, Window and info bar was an empty page, and the loot roll window page was missing. All three are back.
- Fixed: the first time after logging in, opening a specific page (/rm, /vista, a button that leads to a page) could land on another page of that tab.
- For us: `python3 tools/check_globals.py` now catches this kind of mistake (a name used outside the block that defines it) before a release.

## v2.54.0
- New Professions page (World tab), from the new Untamed Professions module. It shows what the game itself says, read when you open a profession window or talk to a profession trainer: the cheapest skill-ups right now (orange first, then yellow, then green, each sorted by what a craft costs), everything you know, what is still to learn, and where the trainers are. Each recipe lists its materials with how many you have, the price each (a vendor's when vendors sell it, else Auctionator's) and the total; a trainer you have talked to lists what they offered you, with the skill and level each needs and its price. Open each profession once to fill it in.
- One place for settings: the gear at the top right. It holds Untamed's own settings (Features and alerts), the window and info bar settings, Graphics and the loot roll window. The Today tab's Settings entry is gone.
- Graphics (Vista) now opens inside Untamed's window, on its own page under the gear, and the window's controller support moves between its buttons. /vista opens that page.
- The loot roll window's settings are a page under the gear too (/rm opens it).
- The window shows Untamed's own mark and name; the OneForAll logo, the "made by" line and the second version number are gone (the credit for the window's origin is on the version line's tooltip), and the bug report and Discord buttons, which led to OneForAll's Discord, are gone.
- Bestiary: 47 beasts new in WoW Forever added (Ta'shkal in Mount Hyjal among them), with where they live and what they teach where known.
- Supplies: ammo that vendors don't sell is listed too (Thorium Headed Arrows, Thorium Shells and the like), with how to get it.
- "Show on map" on the controller map (OpenMap): the beast you're hunting now shows in every zone it lives in, not only the zone you are in.

## v2.53.0
- Routes that follow the ground (the new Untamed Routes module). Whenever Untamed's arrow points somewhere on your continent, Untamed finds a way there on foot over the game's real terrain: around mountains, through passes, along roads. The arrow leads you along it and counts the yards left "on foot"; the way ahead is a line on your minimap, and the whole way a line on the world map. Leave the line and it finds a new one from where you are.
- The path finder and its terrain data are Shortest Path Forever's (by cjber, GPL), carried inside the module, so Shortest Path Forever itself isn't needed. Nothing is added to Blizzard's Settings or quest tracker; the line is drawn on Untamed's own frames.
- The module is big (every continent's terrain), so it loads with your first route, not at login: expect a short pause the first time the arrow is used in a session.
- Settings, under Map and minimap: routes on or off, the minimap line, the world map line. /ut route switches routes on or off. With no way found (or another continent) the arrow points straight there, as before.
- Not yet: flights, boats and the tram as part of a route, and the line on OpenMap's controller map.

## v2.52.1
- With OneForAll still turned on, Untamed says so at login: its window stays in the old look until OneForAll is off (the tabs, info bar and everyday extras come with OneForAll off; settings carry over).

## v2.52.0
- Roll Mover is part of Untamed: where the controller's loot roll window appears, and its size. Open it from the Today tab ("Loot roll window"), /rm or /ut rolls. Its own minimap button is gone.
- Forever Vista is an Untamed module (Untamed_Vista): graphics settings in plain words, loaded the first time you open it from the Today tab ("Graphics"), /vista, /fv or /ut vista.
- Your settings from the two standalone add-ons are copied the first time you log in with both installed (Vista's "your original settings" included), and the old add-ons are turned off from the next /reload.

## v2.51.0
- New Dungeon Map page (World tab), from the new Untamed Dungeons module: the rooms of each dungeon drawn from the game's own minimap pictures, numbered bosses with their names, and the entrance. Zoom, move and "Follow me" work with buttons (controller) or the mouse.
- Where you are: inside a dungeon an arrow shows your spot, found the way OneForAll 6.5 does it (the game's navigation arrow measures the distance to a few flight masters in turn). It only runs while one of Untamed's dungeon maps of your dungeon is on screen, pauses while the world map is open or you're in combat, and puts back whatever you had tracked. /ut dmap pos turns it off.
- Small dungeon map window: opens by itself when you enter a dungeon (zoomed in, following you; drag its top bar to move it, the corner to size it). /ut dmap opens or closes it (also a key binding), /ut dmap auto stops it opening by itself. In Dire Maul, Scarlet Monastery and Blackrock Spire it switches to the wing you're in.
- Blackfathom Deeps and the new Forever dungeons (The Drowned City, Blackmaw Hold, Alcaz Prison, The Shaper's Terrace, Krol'dok Stronghold) have no room map yet: their layouts are only in "All Rights Reserved" versions of Forever Simple World Map. Untamed will draw its own.

## v2.50.0
- New Gear Plan page (Gear tab, first in the list), from the new Untamed Gear module. For every slot: what you wear, how close it is to the best you can get there (as a %), and the next upgrades with where each comes from (Raid, Dungeon, Quest, Vendor, Rep, Crafted, PvP, Drop). A total at the top shows how your whole set compares. Pick an item for its sources, map arrow and wishlist button.
- Filters: everything but raids (the default), everything, dungeons, raids, on your own (quests, vendors, crafting, Auction House), reputation, PvP rewards; best only, top 3 or top 5; one slot or all.
- Items for other classes (tier sets and other "Classes:" items) are left out, read from the item's own tooltip.
- Modules: Untamed's bigger pages now come as their own add-ons next to Untamed (Untamed_Gear first), loaded the first time you open one of their pages. If a module is missing or turned off, its page says so and the rest of Untamed runs on.

## v2.49.0
- Untamed stands on its own. The window keeps the look you liked (banner, tab bar, side lists), but its tabs are now Untamed's sections: Today, Bestiary, My Pets, Hunter, Gear and World, each with its pages in the side list, plus Quality of Life and the settings gear. Untamed's own settings are under Today.
- OneForAll's Armory, Dungeons & Raids, Professions, Talent Trees, Library Books, Hunter Pets and map extras are gone; Untamed's own Gear, Talents, Spells, Hunter Quests, Dungeons and Library Books pages are back, with their tooltips, alerts and map pins at their defaults. New Gear, Dungeons and Professions modules replace them step by step.
- The info bar, Quality of Life extras, loot rolls and minimap tools stay (now Untamed's own code, no longer synced with OneForAll).
- Modules that load on demand can add their own tab (ns.Shell.AddTab).

## v2.48.2
- Kit: no more "A newer version (6.2.17) is available" at every login. The Kit's guild version check and "what's new" compared OneForAll's releases with Untamed's version; they now use the OneForAll release inside the Kit. The window's footer shows both (Untamed's, then OneForAll's).

## v2.48.1
- Untamed tab: no empty band under the Kit's tabs (it sits as high as the Kit's own pages); the window gets wider on this tab (1200) so the right-hand details and buttons are no longer cut off, and goes back to the Kit's width on its tabs; the hint line no longer runs into the page; the version shows once, at the bottom of the Kit's window.

## v2.48.0
- Untamed tab in the Kit's look: the Kit's side list on the left (Untamed's emblem and title, every page with its icon, a line between sections) like Armory and the other tabs, in place of Untamed's section bar and page list.

## v2.47.4
- /rl reloads the interface.

## v2.47.3
- Kit window: its own height is put back to normal once (it had been stretched to make room for Untamed's pages); the Untamed tab keeps its taller height.
- The version shown in the Kit window and /ut is the real one in Alejandro's copy.

## v2.47.2
- Kit window: each side keeps its own height. The Untamed tab opens taller (830, or whatever you drag it to while on that tab) and the Kit's tabs go back to the Kit's own height, so Armory and the rest no longer sit in a half-empty window.

## v2.47.1
- Kit: Library Books now show on OpenMap's controller map from further out (zone and continent views), like dungeon entrances; ships, flight masters and the rest still need a zoomed-in view.
- Kit: its controller messages say "Untamed Kit" instead of "OneForAll Pad".

## v2.47.0
- With the Kit on, Untamed leaves to it what it also does. Gone from Untamed: the Gear, Talents, Library books, Spells, Hunter Quests and Dungeons pages, and the upgrade tooltips and alerts, bag upgrade arrows, quest reward advice, boss loot card, Need alert, training reminder, talent glow and talent chat line, and the library book pins and alerts (their settings are off and hidden).
- Today's cards and links for gear, talents and books open the Kit's Armory, Talent Trees and Library Books.
- Without the Kit (OneForAll enabled instead) everything is back as before.

## v2.46.0
- One window: with the Kit on, Untamed is the "Untamed" tab of the Kit's window, next to Armory, Professions and Books, with its sections (Today, Bestiary, My Pets, Hunter, Gear, World) inside. /ut, the minimap button and every "open this page" go there.
- The Kit's controller support drives the whole window, Untamed's tab and its menus included.
- New look, Kit (dark slate and gold), to match the Kit's window; picked once when Untamed first opens in it. Settings can change it.
- OneForAll's Hunter Pets tab is hidden once per character (Untamed's pages cover it); the Kit's settings can show it again.
- The Kit's controller support now finds its window (it looked for OneForAll's).

## v2.45.0
- New: the Kit. OneForAll (by Smoergi, GPL-3.0-or-later) now lives inside Untamed as the Kit, with the controller support and OpenMap map icons of OneForAll Pad: the armory, professions and Skill-Up planner, Library Books, the info bar and the everyday extras (sell junk, repair, quick loot, loot sparkles, loot feed and more). /ut kit or /ofa opens its window.
- The Kit stays off while OneForAll or OneForAll Pad is enabled, and copies their settings each session; turn OneForAll off and the Kit takes over with the same settings, books and plans.
- tools/port_kit.py brings a new OneForAll version in.

## v2.44.2
- Arrow: a beast with only one known spot (like Old Cliff Jumper) no longer repeats "Checked every known spot" every few seconds while you camp it. The arrow stays on the spot and says to wait there; with several spots, the "starting over" line shows once.

## v2.44.1
- Pack damage window: the session line is small (plain, no outline, dots between parts) and has a Reset button at its end (or /ut meter new) that starts a new session for this window. Blizzard's own meter keeps its numbers.
- Pack damage window: live rows would be colored by who did the damage when the game lets addons read the creature's name in a fight. It doesn't on Forever, so instead the pet's name on each live row (Zabu, Hawk) is shown in orange.
- Pack damage window: hold Alt and drag it to move it any time, and drag the grip in its bottom right corner to resize it (it keeps its top left corner in place). /ut meter reset puts it back.
- Pack damage window: larger, outlined text on darker bars; percentages in gold and the session line brighter.
- Pet damage window is now titled "Pack damage" (it's you, your pet and your hawks). Your pet's row shows its own portrait, and the hawks show Summon Hawk's icon.
- Pet damage window: the session split fits on one line.
- Pet damage window: spell names and icons show during a fight too (they read "?" before).

## v2.44.0
- New: pet damage window. It reads the game's damage meter and shows how much of your damage your pet and hawks do. During a fight it mirrors your spell rows live (the game keeps the numbers secret from addons in combat, so they can be shown but not added up); when the fight ends it shows the split, you / pet / hawks with percentages, and the same split for the whole session. Summon Hawk's damage counts for the hawks.
- /ut meter shows or hides it; /ut meter move, lock, size 120, reset, off, on. A switch in Settings, In a fight.
- /ut doctor reports whether the damage meter answers and whether live numbers work.

## v2.43.0
Release polish.
- Talents: the page says where each build comes from (the leveling build is Untamed's pick from wowhead.com's Forever talent numbers; the raid build is Feor's guide on mobalytics.gg) and that it's a suggestion, with where to turn off the talent glow and the level-up tip.
- /ut talents opens the Talents page again (a debug print had taken the command; it's now /ut talents debug).
- An unknown /ut command says so and points to /ut help, instead of opening the window.
- The help lines can be translated.
- Recorder wording: it stays on your computer and fills gaps in your own lists and map (nothing is sent anywhere).
- Data: QuestieDB (Nov 19). Two more tameable beasts with spots the recorder saw: Skullsplitter Panther (Stranglethorn) and Wayward Buzzard (Badlands).

## v2.42.2
- /ut help ends with where to report something wrong or missing (CurseForge comments or GitHub issues).
- The recorder keeps its saved file small: each list keeps only its newest entries (for example 1,500 loot sources and 600 beasts), trimmed at login, and each loot source keeps at most 60 items. It never sends anything anywhere.

## v2.42.1
Data update (Nov 18).
- QuestieDB 1.1.3 (Nov 18 scan): about 68 beasts got fresher spawn points, and Search was rebuilt with its newest Forever NPCs, objects, items and quests plus your latest recordings.
- Bloodscalp Tiger (Stranglethorn) is back in the Bestiary: it's tameable, but Questie's Forever data has no spawns for it yet, so its spots come from where the recorder saw it. Beasts the recorder sees now fill in spots this way whenever Questie has none.
- Game build 1.60.1.70959 (Nov 17) changed the stats on two items in the gear list (Blessed Band of Light lost its hit, Souvenir Sea Shell lost a little stamina); their scores follow.

## v2.42.0
Gear scores now count what your pet gets from you.
- On WoW Forever a hunter's pet shares the hunter's stats (per Wowhead's Beast Mastery guide): all of your crit chance, 30% of your armor, 10% of your attack power, and 2 health per point of stamina. The score now reflects that: crit 20 to 28 per 1%, agility 2.4 to 2.6, attack power 1 to 1.05, stamina 0.5 to 0.6, and armor counts for the first time at 0.02 per point.
- Armor is a tiebreaker on purpose. A full move from leather to mail is worth about 12 points in total, enough to pick mail when the stats are close and never enough to give up real agility for it.
- Every item in the gear list was rescored (about 4,700), so upgrade numbers and ranks shift a little everywhere. Items new in Forever that are scored in game use the same weights, with armor read from the item.

## v2.41.3
- Blizzard look: the "Viewing" picker at the top right is a dark box like the other dropdowns, not a red button.

## v2.41.2
- Data update from QuestieDB 1.1.2 (Nov 16): 62 beasts got more or corrected spawn points, and Search was rebuilt with its newest Forever items, NPCs, objects and quests plus your latest vendor and drop recordings (about 40 more entries, many corrected). Ghostmaw in the Riverglades is in Search now.

## v2.41.1
- Gear: "Weakest slot" said "Nothing worn" when the item you wear isn't in Untamed's item data (items new in Forever, such as Replica Crescent Necklace). It now names the item from the game.
- Blizzard look: dropdowns are dark boxes again instead of red buttons, the dark red box behind each button is gone, and checkboxes use the game's own box and tick.

## v2.41.0
Six looks for the window, and the Blizzard look goes further.
- Settings, Basics, "Look of the window" now offers six: Savage Land (green and amber, still the default), Blizzard, Midnight (navy and ice blue), Ember (charcoal and orange), Slate (grey and hunter green) and Twilight (purple and lilac). Type /reload after switching.
- Blizzard look: buttons are the game's red buttons (the one to press glows gold), the section tabs are grey plates with the current one in gold, and panels wear the game's inner border.
- The four new color looks keep Untamed's flat shapes and only change the colors.
- Chests: a chest you open where no spot was known becomes a spot on your map and minimap from then on (it is read from the recorder's notes, so chests you already found count). This covers the new Forever zones, which the chest data has nothing for.
- Chests: the first Riverglades spot ships with the addon (Solid Chest at 18.6, 70.7).

## v2.40.1
- Talents: in a large window the trees stayed small in a corner of an empty panel. The icons now grow with the window (up to about one and a half times bigger) and the picture sits lower when there is height to spare.
- Talents: three lines in the order list were cut off. The heading now shows the build's short name and its split, the note under the next talent is gone (it's in the tooltip), and the closing note is short with the full text in its tooltip.

## v2.40.0
A second look for the window: Blizzard.
- Settings, Basics, "Look of the window": Savage Land (the green one, still the default) or Blizzard. Type /reload after switching.
- The Blizzard look gives the window the game's own metal frame, stone backing and close button, with dark panels, bronze lines and the game's gold in place of the green and amber.
- This is the frame only, a first step: buttons, tabs, lists, dropdowns and scroll bars keep Untamed's shapes in the new colors.
- Only the art is borrowed. The window is still Untamed's own frame, not one of the game's panels, so the controller is handled exactly as before.

## v2.39.1
- Talents: the names in the order list were cut to two letters ("1. En..."). The level now sits at the right of each row and the names have the room.
- Talents: the tree picture is bigger. The list takes less width and the trees are packed closer.
- Talents: the arrow from Ferocity to Frenzy was missing (seen in the game's talent window). It is drawn, and builds are checked against it.

## v2.39.0
The Talents page shows the talent trees.
- Next to the order list there is now a picture of all three trees, laid out like the game's talent window: every talent's icon in its own row and column, with the arrows between talents that need another one first.
- Each talent in your build carries a number: its place in the order. The list on the left is numbered the same way, so "7." in the list is the icon marked 7.
- Colors: gold is where your next point goes, green is done, pale is still to come, orange has more points than the build, and talents the build skips are dimmed. Each icon shows your points in it ("2/5"), and each tree's heading shows the points you've spent there.
- Point at an icon (or move to it with the D-pad) for what the talent does, which step and levels the build takes it at, and what it needs first.
- The picture sizes itself to the window.

## v2.38.4
A sweep of everywhere gear is scored, after the suffix fix.
- Need alert on loot rolls: it scored the rolled item by its number alone, so a suffixed green ("of the Monkey") that was an upgrade got no alert. It reads the rolled item's own tooltip now.
- Suffixes that give attack power ("of Power", "of Marksmanship") are read too: their bonus is an "Equip: +14 Attack Power" line, which the first pass didn't count. Attack power that only works in a druid form or against one kind of creature is left out.
- /ut worn lists every item you wear with its score and rank, so a wrong score is easy to spot.
- Checked and already right: item tooltips, bag arrows, what you wear, ranks, the weakest slot, quest reward advice. Unchanged on purpose: the Gear, Dungeons and Reputation lists, which show items with fixed stats. Greens whose stats come only from a random suffix aren't listed there, since which suffix drops is luck.

## v2.38.3
- Gear scores missed random suffixes after all: Archer's Shoulderpads of the Beast (+5 Agility, +8 Stamina, all from its suffix) scored 0 and read as "-2 vs what you wear, rank 80 of 80". The game's stats call doesn't report a suffix on WoW Forever, which the first version (2.32.0) relied on. Untamed now also reads the "+N Stat" lines of the item's own tooltip, which is what you see, and counts whichever finds more. This covers item tooltips, bag arrows, what you wear, ranks, the weakest slot and quest reward advice.

## v2.38.2
Housekeeping. Nothing changes in game.
- The code is sorted into folders: Core, Map, Pets, Hunter, World and UI, with the generated data in Data (Foods.lua moved there too). The load order is the same.
- README rewritten for what Untamed is today: the six sections, what runs outside the window, how it stays safe on the gamepad UI, and where everything lives in the repository.
- tools/README rewritten: which script builds which data file, with the commands.
- Removed a stray compiled Python file and added a .gitignore. The addon's description in the game's AddOns list is up to date.

## v2.38.1
The hunter display is now just the range meter and one warning.
- Gone: the Serpent Sting and Hunter's Mark timers, the hawk tracker (and /ut hawks), the pet watch (pet health, distance, the "ran off" and "fighting a different mob" warnings, /ut range pet and leash), and the Food and Pet reminders. The aspect icon no longer shows your current aspect.
- Kept: the range meter, and the Hawk warning. A red Hawk icon shows under the range meter while you're in a fight with Aspect of the Cheetah (or Pack) still on, and goes when you switch. The sound and on-screen line at the start of such a fight stay too. The "No aspect is active" chat line is gone.
- Cleaned up: Hawks.lua is deleted, their switches are off the Settings page, their saved settings are removed at login, and the display no longer runs a timer five times a second: it only wakes when you cast something or a fight starts or ends.
- Not touched: the Feign Death check, the Growl warning and the Hunter's Mark reminder on bosses, which are alerts rather than parts of the display.

## v2.38.0
Two features removed, now that the game's own cooldown manager does the job.
- Gone: the cooldown rows on the hunter display (Summon Hawk, Aimed Shot, Multi-Shot, Rapid Fire, Bestial Wrath, Concussive Shot, and the Feign Death, trap and Disengage row), with their "keep on screen outside fights" switch and /ut hud always.
- Gone: the Auto Shot timer bar and its switch.
- Cleaned up after them: their code, events, saved settings (removed from your saved data at login), the self-check line for cooldown timers, and the help text.
- Staying on the hunter display: the range meter and pet watch, the Serpent Sting and Hunter's Mark timers, the hawk tracker, and the Food, aspect and Pet reminders.

## v2.37.6
- Quest reward advice: the box sat beside the quest window, right where the item tooltips open, so they covered it. It now sits under the quest window, below the controller's button prompts (beside the window only when there's no room underneath).

## v2.37.5
- Talents: the leveling build could not reach Bestial Wrath. Bestial Wrath needs Intimidation, and Intimidation needs Bestial Swiftness (the arrows in the talent window), and the build skipped both. The build now takes Bestial Swiftness and Intimidation on the way and leaves out Spirit Bond, so Bestial Wrath is the 31st point at level 40.
- Every build is now checked against the talent window's rules (points needed per tier, and the arrows) whenever Untamed is tested, so a build that can't be followed can't ship again.

## v2.37.4
- Fixed an "Untamed tried to call a protected function" error when a rare was spotted with "Put a skull on rares" on. WoW Forever doesn't let addons place raid markers, so the option is removed. The rare alert itself (sound, banner, chat line) is unchanged.

## v2.37.3
- Weakest slot: a slot is no longer called weakest when Untamed can't score what you wear there (an item new in Forever whose stats aren't in its data). Before, such an item counted as zero and came out last.
- Gear: the "For you" line was empty on the item the weakest slot points at. It shows the slot and the gain now.

## v2.37.2
- Quest reward advice: the box could stay on screen after the quest window was gone. It now also closes when a reward is taken, when a quest is accepted or handed in, when the quest window is no longer up, and after two minutes whatever happens.
- When an addon takes a quest reward for you, Untamed says which one in chat ("RXPGuides picked quest reward 2 of 3 for you."). /ut advice lists the last things the box saw: quests offered, handed in, who took each reward, and what closed the box.

## v2.37.1
- Chests: Untamed now notices when you open one. The spot you opened comes off your map, your minimap and the "chest spot nearby" alert for 30 minutes, until a chest could be back, and a chat line says so. It's remembered per character, so it survives a /reload.
- (Books already worked this way: a book in your bags or handed in is off the map and out of the alerts.)

## v2.37.0
- Gear: the list now opens with your weakest slot: the slot where what you wear ranks lowest among everything you could wear at your level, what you wear there and its rank, and the item to go and get for it (one you can buy or quest for when there is one). Rings count by the weaker of the two; trinkets are left out, since their effects don't show up in a score.

## v2.36.1
- Restock: "Ammo to carry" has a new choice, Fill my quiver, and it is the default. Untamed reads the quiver or ammo pouch you wear and buys exactly what still fits in it (a 14 slot quiver holds 2,800), in whole stacks so nothing spills into your bags. Slots holding a different kind of ammo are left alone. With no quiver worn it tops up to 1,000 as before.
- If your amount was still the old default of 1,000 it moves to Fill my quiver once; an amount you picked yourself stays.

## v2.36.0
Two steps toward not needing a second gear addon.
- Rank: every piece of hunter gear now has a place among everything you can wear in its slot at your level. Item tooltips get a line ("rank 3 of 41 for shoulders"), and an item's page in Gear says it in full under Good to know, with the name of the best one.
- Quest reward advice: when a quest lets you pick a reward, a small box beside the quest window lists the choices and marks the one to take: the biggest upgrade over what you wear (with its rank), or, when nothing is an upgrade, the one that sells for most. It shows when you read the quest and again when you hand it in. Switch: Settings, Gear, spells and talents.
- How the box stays safe on a controller: it is Untamed's own frame with no buttons, made at login. Nothing is drawn on, attached to or written to the quest window; Untamed only reads where that window is, to stand beside it.

## v2.35.0
- Gear and Search: items dropped by more than ten creatures were all called "World drop", even when nearly all of those creatures live in one dungeon. 330 such items now say which dungeon instead (Flintrock Shoulders: the ordinary mobs of Scarlet Monastery, not a boss), count as a dungeon source in the "Dungeons only" and "No dungeons" filters, and "Go get it" points at the dungeon. True world drops are unchanged.

## v2.34.6
- Looks: the size correction from 2.34.3 made the models less even, not more (the model view already allows for a display's size), so it's gone: every look is drawn from the same distance again.
- Looks: a wide window now uses its width (the same tile size in fewer rows), and at the smallest window the note under the tiles is one line instead of being cut in half.

## v2.34.5
- Looks: at a small window the tiles ran out of the bottom and right of the window. The gallery now works out the largest tile that fits the space it has (trying every number of columns), shrinks the tiles as far as needed, lays them out again when you resize the window, and can no longer draw outside the window.

## v2.34.4
- The window can no longer be made bigger than the screen (which put the resize corner out of reach), and a window saved too big is brought back inside the screen when you log in.
- /ut window reset puts the window back to its starting size in the middle of the screen. Settings, Basics has a button for it too.

## v2.34.3
- Looks: every look now fills its tile alike. The game draws some skins bigger than others (a look worn only by large beasts), so the camera stands back by the same amount, using each display's size from Blizzard's own tables. The models are also turned a little less to the side, so they sit nearer the middle.
- Looks: beasts the game gives more than one skin are filed under each of them. Checked against Blizzard's display table, only one of the six candidates really has different skins (Riding Wolf, which adds three wolf looks); for the other five the extra displays are the same skin at another size.

## v2.34.2
- Looks: the tiles are bigger. They take the largest size (up to 120) that still fits the family's looks in the space the window has, and the models stand a little further back so they sit inside the tile.

## v2.34.1
- Looks: the models in the gallery tiles are drawn closer, so they fill the tile instead of sitting small in the middle.

## v2.34.0
Looks: every skin a family comes in.
- A beast's page in the Bestiary has a new Looks button. It swaps the lower half of the page for a gallery: one small 3D model per look in that beast's family (16 for cats, 11 for wolves, 13 for spiders...), each with how many beasts wear it and their level range.
- The look of the beast you're on is lit. Pick another look and the page jumps to a beast with it: the highest one you can tame right now out in the world. Press the lit look again to step through the other beasts that wear it.
- Under the gallery: the names and levels of every beast with the current look. Details brings the normal page back.
- Good to know now says when other beasts share a beast's exact look.
- Where the looks come from: which display each beast uses (cmangos classic-db) and Blizzard's own display table for WoW Forever, which says which displays share a model and colors. 564 beasts are sorted; the 77 beasts new in Forever aren't in that data yet and the gallery says so.

## v2.33.0
One button for your pet: the Care macro.
- Make it on the Hunter section's Rotation page (the macro list, under "Your pet": click "Care"), then put it on your bars from /macro like the others.
- What a press does: your pet is dead, Revive Pet. Not out, Call Pet. In a fight, Mend Pet. Outside a fight, it feeds your pet when it isn't happy (your lowest food that still gives the most happiness), and mends it otherwise.
- A hurt pet (under 70% health) is mended before it's fed, and after a feed the button goes back to Mend Pet for 20 seconds so a second press doesn't waste food.
- If your pet died and its body is gone, the first press tries Call Pet, the game says it's dead, and the button switches to Revive Pet for the next press.
- The game doesn't let addons change a button during a fight, so the feed part is only brought up to date outside fights. In a fight the button is always Revive, Call or Mend, which the game picks by itself.

## v2.32.4
- Aspect icon, the real cause: in a fight the game answers "no such buff" for every buff, and Untamed took that as "no aspect", wiping the Hawk it had just seen you cast. It no longer reads buffs during a fight, and outside fights it looks first for the exact aspect it saw you cast.

## v2.32.3
- Aspect icon: switching to Aspect of the Hawk in the middle of a fight left the red "Hawk!" warning up. Untamed now recognises aspects by name as well as by spell number (Forever's ranks don't all carry the old numbers). /ut doctor has an Aspect line showing what it saw.

## v2.32.2
- Hunter display: more room between the Food, aspect and Pet icons, so their names no longer run together.

## v2.32.1
- The aspect icon on the hunter display now always shows the aspect you have on (Hawk, Cheetah, Monkey...) with its name. Start a fight without Aspect of the Hawk and it turns into a red "Hawk!" warning. With no aspect at all it shows a dim "No aspect". It hides while mounted. In a fight the game hides your buffs from addons, so there it goes by the last aspect it saw you cast. Switch: Settings, Under your character, "Show the aspect I have on".
- Bag coins only mark things worth selling: unbound gear, bags, gems, trade goods and recipes. Ammo, food, drink, potions, reagents, quest items and keys no longer get one.

## v2.32.0
Marks on the items in your bags, built so they can't break the controller.
- A green arrow on gear that beats what you wear, a small lock on soulbound items, and a small coin on items that aren't bound yet (so they can be traded or put on the Auction House). Grey junk and quest items get no coin.
- Each has its own switch in Settings, Gear, spells and talents (or /ut bags arrows, /ut bags locks, /ut bags coins).
- How it stays safe: the marks are pictures on Untamed's own sheet over the screen. Nothing is created inside or attached to Blizzard's bags; Untamed only reads where each slot is. The marks hide in a fight.
- Gear scores now count random suffixes ("of the Monkey", "of the Eagle") on what you wear and what's in your bags. Before, two items with the same base name scored the same whatever their suffix, which made upgrade numbers wrong for most green drops.

## v2.31.1
- Settings: the line under the page title now says how the page works instead of the old "Alerts, pins and data sharing".

## v2.31.0
Cleanup, and a Settings page a new player can read. Untamed is for WoW Forever only.
- Settings: sections down the left (Basics, Under your character, Beasts and rares, In a fight, Map and minimap, Treasure and books, Pet care and supplies, Gear, spells and talents, Your data), the section's switches on the right, each with a line saying what it does in plain words. Basics holds the few things most people change. Switches that used to exist only as chat commands are here now: the hunter display, range meter, pet watch, hawk timers, Feign Death check, the controller, chest spots and alerts, library book alerts and map marks, the loot card and Need alert. "Move the display" and "Put it back" are buttons.
- Removed, because they can't work on WoW Forever: the Auction House helper (it was written for the old auction window) and the resist alerts (Forever gives addons no combat log). Their switches are gone from Settings.
- Removed what was left from Classic Era: the old talent-window glow, the old Beast Training (craft window) reader, the Era family list, and the Era-or-Forever checks around them. The /psf command (from when the addon was called PetSkillFinder) is gone; /ut and /untamed stay.
- /ut help is eight lines now: the commands worth knowing. /ut help all lists every one (they all still work).

## v2.30.1
- Checkboxes show their mark again (since 2.30.0 a ticked box looked empty; the settings themselves were never changed).

## v2.30.0
- The last stock pieces get the Savage Land look: scroll bars are a thin dark track with an amber thumb (drag it, or use the mouse wheel; it hides when everything fits), checkboxes are a dark box with an amber square (the label is clickable too), and search boxes are flat.
- Hunter Quests: a quest that isn't part of a chain no longer shows its name twice. Spells: the page no longer repeats the cost under the description.

## v2.29.1
- Spells: a spell's page shows the game's own description of it (what the rank does), and a row keeps its status ("needs talent") instead of showing the level.
- Search: the checkboxes wrap inside the left column (one sat on top of the page), and the hints are on the empty page instead of cut-off rows.
- Library books: the heading and long book titles are no longer squeezed by notes on the right (the distance is on the book's page).
- Pages built from a picture (items, spells, abilities, quests, books) use a smaller box, so the facts sit next to it instead of under a big empty square; the "Click for ..." hints are gone from pages that have a button for it.

## v2.29.0
More pages in the journal style.
- Hunter > Spells: the spells on the left (train now, later, optional), the spell's page on the right with its cost, the trainer level and why it's marked the way it is, and an Arrow to trainer button.
- Hunter > Hunter Quests: the quest chains on the left, the quest's page on the right (levels, who starts it and where, who to turn it in to), and an Arrow to it button.
- World > Library books: the books on the left, the book's page on the right (where it is, how far, what's special about it), and an Arrow to it button. Square (or right-click) still marks a book handed in.
- World > Search: results on the left; picking an item opens the same item page as Gear and Wishlist.
- Talents, Rotation, Builds, the Planner and Settings stay as they are: they're things you work through or tick, not things you look up.

## v2.28.1
- Dungeons, Reputation, Supplies: headings keep their whole name ("Razorfen Downs", "Quivers" were cut short), and the page's "For you" line says what it is ("Drops from ...", "Needs Honored ...").

## v2.28.0
The rest of the Gear section in the journal style: Dungeons, Reputation and Supplies.
- Each keeps its list and filters on the left; picking an item opens its page on the right (icon, how to get it, every source with distance, Go get it / Wishlist / Item details). What used to stand at the end of the row (the boss that drops it, the standing it needs, the vendor that sells it) is the page's "For you" line.
- Dungeons: the dungeon's own row still gives the arrow to its entrance, and the beasts inside are still listed.
- On a controller: Cross on an item does what clicking it did (the arrow to it), Square puts it on the wishlist.

## v2.27.1
- Gear: each row names its slot again, the "For you" line no longer runs off the page, and item and ability pictures are shown at their real size (they went soft when blown up).

## v2.27.0
Gear and Wishlist in the journal style.
- Gear: your next upgrades on the left, grouped Now / Soon / Later with how much better each is; the item's page on the right: its icon, how to get it, which slot it's for and how much it beats what you wear, every source with its distance, and three buttons: Go get it, Wishlist, Item details (hover it, or move the controller onto it, for the real item tooltip).
- Wishlist: your wished beasts and items on the left, the same item page on the right. A wished beast shows its model and the basics; click it again for its full page in the Bestiary.
- On a controller: Cross on an item starts the arrow to it, Square puts it on (or takes it off) the wishlist.

## v2.26.1
- The look gets some depth: panels, buttons and the window shade from top to bottom instead of sitting flat, list headings are an amber band that fades out, model boxes have a lit floor and amber corner brackets, page titles get an amber stroke, and the title bar carries Untamed's mark.
- /ut mem says how much memory Untamed is using (also a line in /ut doctor).

## v2.26.0
A look of its own: "Savage Land".
- The window drops Blizzard's stock frame, red buttons and gold bands for deep jungle green panels with thin moss lines and amber for what's selected or the thing to press. Its own title bar and close button; flat buttons (the main one on each page is amber); flat menus; green model boxes, pages and cards.
- The look lives in one place (the colors at the top of UI.lua), so it can be tuned or swapped without touching the pages.
- Not restyled yet: checkboxes, scroll bars, the Feed button and tooltips (those are the game's own pieces).

## v2.25.0
The rest of My Pets.
- Abilities is a journal: what the pet you're viewing can learn on the left (with "teach 5" in green when you already know a rank it can use, "tame 6" when the next rank needs a beast), the ability's page on the right: the rank it has, what's next, which families can learn it, every rank ahead with its pet level and training point cost and whether to teach it or which beasts to tame, and three buttons: Hunt the next rank, Teachers on map, In the Bestiary.
- Pet Care is one page: your pet's model, happiness and what it does to damage, experience and how fast it's coming, training points, diet, the Feed button, the food in your bags it will eat (the one fed first marked), and where to level it.
- Builds is unchanged: it's a planner you tick ranks in, and a list suits that.

## v2.24.1
- The window can't be made narrower than the journal pages need (about 1160 wide, less only on a screen that small), so nothing runs off the page. A window saved smaller than that opens at the new smallest size.

## v2.24.0
The rest of the Bestiary section, in the journal style.
- Find a Pet: pick what you want the pet for (Tank, Damage, Leveling, PvP, Utility); every family is ranked on the left, and the family's page on the right shows a model, its damage, armor and health, why it suits that role, what it can learn, and the best ones to tame now. Buttons: Plan for this family, See them all (the Bestiary on that family, fastest first), Starting build.
- Rares: the rares on the left (tameable ones in green, "seen" on those you've met), the rare's page on the right: model, level, where it is and how far, when and where you last saw it, and what it is as a pet if you can tame it. Buttons: Go to it, Show on map, Its beast page.
- Today: your pet at a glance under the cards (its model, happiness, free training points, attack speed, what you can teach it now and what to tame next for it). The text in each card sits in the middle now.

## v2.23.0
- Today is a handful of cards instead of a long list: each card is something worth doing now (train spells, spend talent points, teach or feed your pet, the next beast to tame, upgrades within reach, low ammo, library books to hand in), and a click or Cross goes to the page for it. With nothing to do there's one green card saying so. The tips moved behind a "Good to know" button (hover or move onto it to read them; click to print them in chat).

## v2.22.1
- Stable page: a pet's attack speed is also read from its Faster Attack or Slower Attack passive, so renamed pets show it too (Untamed learns which speed each tier means from pets whose beast it knows). "Knows" lists its abilities only, not the pet bar's commands.
- /ut tamedfrom <beast's name> tells Untamed which beast the pet that's out was tamed from (for pets you renamed before Untamed kept track).

## v2.22.0
My Pets > Stable is a journal too.
- Your pets on the left, the pet's page on the right: its model (the real one for the pet that's out; for the others the beast it was tamed from), which beast it was tamed from and that beast's attack speed, its family's damage, armor and health, what you can teach it right now, what to tame next for it (the next rank of each ability you don't know, with the nearest beast that teaches it), a faster beast of its family if one is within reach, and what it knows.
- Three buttons: Plan for this pet (the Abilities, Builds and Planner pages switch to it), Beasts for it (opens the Bestiary on its family, on beasts that teach something new), and Forget.
- Untamed now notes which beast you tame a pet from. Pets you already have are matched by name if they kept the beast's name; renamed ones show a beast of their family as a stand-in until you tame something new.

## v2.21.2
- Bestiary: a beast's model shows the first time you open its page (the game is still fetching it then; Untamed now asks again until it's there).

## v2.21.1
- Bestiary page: the family icon no longer sits behind the model (it only stands in when the game has no model to show), the model stands back a little so long beasts fit, the switches show their whole label, the sort dropdown shares a row with the family one, and the mouse tooltip that covered the page is gone.

## v2.21.0
The Bestiary is a journal now (the second step of the overhaul). It replaces All Beasts.
- A list of beasts on the left, the beast's page on the right: its 3D model (it turns slowly), family, level, attack speed, where it's found and the nearest spot, what it teaches and whether each rank is new to you (and whether the pet you're viewing can use it), the family's damage, armor and health, its look, when you last saw it if it's a rare, and three buttons: Hunt it, Show on map, Wishlist.
- The search box reads plain words: "fast cat", "bite 6", "rare badlands", "furious howl wolves", "new" (teaches a rank you don't know), "30-40" or a single level. The Family and Teaches dropdowns and four switches (This zone, Tame now, Rare, New) do the same without typing, for the controller.
- On a controller, moving through the list turns the pages; D-pad right goes to the page's buttons and left comes back to the same beast. Cross on a beast starts the hunt, Square shows it on the map. With a mouse: click a beast to open its page, click it again for the arrow, right-click for the map.
- In the list: rares in orange, a star for wishlist beasts, "new" in green when it teaches something you don't know, the level in red when it's too high to tame.

## v2.20.1
- L1 and R1 reach Settings too: it's the stop after World.
- The Home page describes the new sections.

## v2.20.0
The first step of the overhaul: a tidier window, and the controller works in it.
- Six sections along the top instead of one long list of 21 pages: Today, Bestiary, My Pets, Hunter, Gear, World. The list on the left shows only the pages of the section you're in, and each section remembers the page you were on. Settings is the gear at the right end. The pages themselves are unchanged for now.
- The controller works in the window: D-pad moves a gold frame to the nearest button, row, dropdown or checkbox in that direction (lists scroll as you move through them, and the thing under the frame shows its tooltip), Cross selects, Square is the second action (what right-click does), Circle goes back (closes a menu, then to the list of pages, then closes the window), L1 and R1 change sections. The buttons are taken only while the window is open and you're not in a fight, and only once you've let go of every button; they go back to the game the moment a fight starts or the window closes. /ut pad off leaves the controller alone. /ut doctor says whether the buttons came through.

## v2.19.22
- The pet buff icons (for Frenzy) are taken out. Forever doesn't let addons read buffs during a fight in any form: asking errors with "Auras cannot be accessed", and the game's own notices about new buffs arrive as hidden tables that can't be opened. Frenzy still shows on Blizzard's target frame when you target your pet.

## v2.19.21
- Pet buff notices: the list of new buffs arrives hidden and can't be walked, so its entries are asked for one by one. /ut doctor says more about what came through.

## v2.19.20
- Pet buff icons in fights, second try. /ut doctor showed that Forever refuses addons every question about buffs during a fight. What still arrives is the game's notice that something was put on your pet, so in fights the icons are now fed from those notices: the newest buff or debuff on Zabu shows first (Frenzy when it procs), and goes when the game says it ended. An experiment: the game may hide parts of those notices too, and /ut doctor's "Pet buff notices" line says what came through.

## v2.19.19
- Pet buff icons: each step of drawing an icon now stands on its own, so if the game refuses one in a fight (the picture or the timer) the icon still shows, with a claw picture when the real one is refused. /ut doctor says what each step answered the last time the icons were drawn.

## v2.19.18
- The hunter display sits a bit lower so it doesn't cover your character when you zoom in (if you moved it yourself it stays where you put it; /ut hud reset goes to the new spot).
- /ut doctor shows how many points you have in Frenzy and lists your pet's buffs.

## v2.19.17
- Untamed's map icons show on OpenMap's controller view (its Gamepad UI mode). That view is OpenMap's own map drawn over Blizzard's, which hides everything Untamed drew on Blizzard's map. OpenMap puts other addons' HereBeDragons map icons on its view, so Untamed now hands it its icons in that shape: chests, books, rares, wishlist, the beast you're hunting and beasts your pet can learn from. They appear once you zoom in to zone level (the beast you're hunting shows from further out), for the zone the map is on and the zone you're in. Put the controller's cursor on an icon for its info box. The switches in OpenMap's menu turn each group off or on.

## v2.19.16
- Your pet's buffs now show as small icons with timers next to its health bar under your character, the one running out soonest first. Frenzy appears there the moment it starts and counts down. In a fight Forever hides which buff is which from addons, so Untamed shows them all (up to four) instead of picking out Frenzy; when the game does give the name, Frenzy gets a gold edge. /ut range buffs turns the icons off or on.

## v2.19.15
- Range meter: still said "Melee 5 yd" on a far target. On Forever both the spell check and the action bar say "yes" for Raptor Strike at any distance. Now a shot with a minimum range (Auto Shot) that says "in range" wins over a melee "yes", so a target you can shoot shows "In range".
- /ut doctor prints the raw range answers (Auto Shot, Raptor Strike, Wing Clip, your melee bar slot) and no longer marks the pet distance red when the game hides it in a fight.

## v2.19.14
- Full check of the addon against Forever's current game functions. Three quiet problems fixed:
  - "Do you know this spell" now goes through one shared check that asks the newer game functions first. The Spells page, the Rotation page and the cooldown icons under your character each asked on their own, and on a client without the older functions could hide spells you know.
  - Wishlist "you have it" used an older item count function that may be gone on Forever; it now uses the same count as the rest of Untamed.
  - Feed Pet picks food by how much it helps: food within 5 levels of your pet gives full happiness, within 10 half, within 14 a quarter. It picks the lowest level food inside the best group you carry, so cheap food is used first without wasting a feeding.
- New: /ut doctor. A self-check that prints what the game answers for each part of Untamed (pet spellbook, range checks, cooldowns, chest spots, books, OpenMap, the Open macro's pet bar slot). Green is fine, red is a part to report.

## v2.19.13
- Range meter: no more "Melee 5 yd" stuck on a far target. For melee abilities Forever's spell range check answers "yes" at any distance, so melee is now read from your action bar instead (the button with Raptor Strike, Wing Clip or Mongoose Bite, or a macro that shows one, like Rapt). If none of them is on your bars, point-blank shows "Too close" instead of guessing.
- Abilities page with "Hide ranks above my pet's level" checked: an ability your pet has at the best rank for its level said "nothing usable yet"; it now says "pet has Rank 5, best for its level".

## v2.19.12
- Untamed reads your pet's own abilities again. On Forever the number of spells on the pet's spellbook page comes from a newer game function; Untamed asked the old one, got nothing, and so every ability said "pet does not know it" and the plan started from rank 1. The pet's ranks are now read from its spellbook (with the rank text asked for again if it hasn't arrived yet), so the Abilities page, the plan, zone alerts and the training point math all start from what your pet really has.

## v2.19.11
- No more "go learn Bite 1" when you already know Bite 5: ranks below one you know and your pet can use now are left off the plan, the map, the zone alerts and the tame hints. Lower ranks still show for a pet that's too low for the rank you know.

## v2.19.10
- Eye macro chains now: "!" keeps a second press from ending the view (Alejandro's find), and [@cursor] places it without a click, so it works from a controller button.

## v2.19.9
- Range meter: Melee works now. Melee spells report no range of their own, and the meter skipped them, so point-blank showed "Dead zone". If the game ever won't say whether melee reaches, it shows "Too close" instead of guessing.
- Eye macro: casts Eagle Eye where the middle of your screen points ([@cursor]) instead of waiting for a click, so pressing it again while looking jumps further instead of dropping back to you.

## v2.19.8
- New macro Eye (Eagle Eye) in the Rotation tab under Scouting: press it again while you're looking to jump further from where your view is now.

## v2.19.7
- Chest alerts that work on Forever. The game doesn't mark chests on the minimap (the recorder saw none), so the old alert never fired. Now: "Chest spot nearby" when you come within 60 yards of a spot a chest can appear at, with the distance and direction (once per spot every 20 minutes, not in fights or on flights; /ut chests near turns it off, /ut chests radius 80 changes the distance), and "Chest right here" with a sound when a chest becomes your interact target (the thing Square would use), which is certain.

## v2.19.6
- Open really sets your pet back to Defensive now. Forever has no working slash command for it (/petdefensive does nothing with its Passive, Defensive and Assist modes, and there is no /petdefensiveassist), so the macro clicks the Defensive button of the pet bar instead; Untamed reads which slot that is from your pet bar and keeps the macro's text right.

## v2.19.5
- Open didn't put your pet back to defensive after Back: Forever's pet modes are Passive, Defensive (assist) and Assist, and the plain /petdefensive does nothing there. Open now uses /petdefensiveassist (the Defensive button on Forever's pet flyout). The macro updates itself after login.

## v2.19.4
- Macros Untamed made update themselves: when a macro's text changes in an update (like Open, which now sets your pet back to defensive), it's rewritten where it is a few seconds after login, so you don't have to press "Make the macros" again. Macros you wrote yourself are left alone.

## v2.19.3
- The loot card said "nothing for you" on every boss in the City of Dalaran (and would in the other new Forever dungeons): the shipped gear list was built from an older game build and didn't know those items. Gear the list doesn't know is now scored in game from the item itself (same weights), so the loot card, the Need alert, tooltips and the score of what you're wearing all cover new items, including ones added in future patches.

## v2.19.2
- Library books you handed in before are counted now: a few seconds after login Untamed goes through the quests the game says you've completed and marks the books among them. "Find handed-in books" on the Library books tab (or /ut books scan) runs it again and says what it found.

## v2.19.1
- Fixed an error flood from the pet watch in fights (Range.lua:327): Forever hides whether your pet's target is your target during combat, and the check compared that hidden answer. Hidden answers are now skipped everywhere in the range meter and hunter display, and if the display ever errors again it reports once and rests 10 seconds instead of flooding.

## v2.19.0
- Library books (replaces the Library Books addon): a Library books tab with every book, where it is and whether it's in your bags or handed in, your count toward the 10, 20 and 25 book rewards, and an arrow to any of them (or to your librarian). Books you still need are on the world map, OpenMap and the minimap (purple). When you come within 300 yards of one you still need, you get a heads-up with the distance and direction. Picking one up and handing it in are noted automatically; right-click a book to mark one you handed in before. /ut books, /ut book (arrow to the nearest), /ut librarian.
- Treasure chests (replaces RareScanner's chest part): every spot a Battered, Solid or other random world chest or footlocker can appear, on the world map, OpenMap and the minimap (small orange icons; a chest is up at only some of them at a time). If the game marks a chest on your minimap, you get a heads-up. /ut chests off hides the spots, /ut chests minimap toggles them on the minimap, /ut scan lists what the game marks around you.
- Rares on the map: every rare in the zone you're looking at (red, tameable ones green), at the spot you last saw it if you have.
- OpenMap: Untamed's icons show on its stitched map, and OpenMap's menu gets switches for library books, chest spots, rares and wishlist.
- The recorder notes more for future data updates: beasts and rares you see (level, family, where), every spot you open a chest at, what the game marks on your minimap, and library books (where you found each, its item and quest IDs). /ut recorded shows the counts.

## v2.18.0
- The hunter display: everything you need in a fight in one block under your character, so you can turn ForeverAuras off for your hunter. Top to bottom: the range meter and pet watch; Serpent Sting timer, hawk tracker and Hunter's Mark (a red ! when your target has no Mark in a fight); your fight cooldowns (Summon Hawk, Aimed Shot, Multi-Shot, Rapid Fire, Bestial Wrath, Concussive Shot) and escapes (Feign Death, Frost Trap, Freezing Trap, Disengage), only the ones you know, with the seconds left on each; and reminders that pop in to the right only when something's missing (Well Fed food out of fights, Aspect of the Hawk in a fight, your pet). Cooldowns use the game's own timers, so they keep working with Forever's hidden combat numbers.
- One command moves it all: /ut hud move, then /ut hud lock. Also /ut hud scale 1.2, reset, off, on, and always (cooldowns outside fights too). /ut range move and /ut hawks move now move the whole display.

## v2.17.0
- Range meter above your character while you target an enemy: Melee (red), Dead zone (orange, too close for Auto Shot: step back or Disengage), In range (green) or Too far (grey), with the distance in yards as a band (for example 15-35 yd). WoW doesn't tell addons the exact distance to an enemy, so the band comes from the game's own range checks on every hunter spell you know, plus the 10, 11 and 28 yard checks outside combat. /ut range move, lock, reset, off, on; /ut range alerts shows it only when you're too close or too far.
- Pet watch under it in fights: your pet's health bar (works with Forever's hidden combat numbers) with "Mend Pet" when it's low, the exact distance to your pet, a warning with sound when it's more than 30 yards away (it ran off chasing something; /ut range leash 25 to change), and a note when it fights a different mob than your target. /ut range pet off turns it off.
- New macro Back (Rotation tab, "Make the macros"): calls your pet off a chase (passive and follow). Open now sets it back to defensive before sending it in.
- Feign Death says whether it dropped you out of combat.

## v2.16.0
- Feed Pet button (and the "your pet is not happy" note) now suggests your lowest level food that still makes your pet fully happy (food under 10 levels below your pet), so your best food and buff food stay in your bags. If you have nothing that close to your pet's level, it picks your highest level food as before.
- Beasts on your wishlist: type /ut want and a beast's name (for example /ut want broken tooth), or Alt-click a beast in the beast list. It shows at the top of the Wishlist tab (click for an arrow, right-click to remove), its spots are on your world map with a gold border, chat tells you when you enter its zone and when you reach the level to tame it, and the rare finder adds "On your wishlist!" when it spots it. /ut wishlist opens the tab.

## v2.15.1
- Hawk tracker keeps a hawk's time when you leave a fight and start another (it used to clear both slots at the end of every fight). Hawks still out after a fight stay on the tracker until their 18 seconds run out.
- Pet families from Blizzard's Nov 9 hotfix: Vulgara the Insatiable is now a Fox (was Wolf) and Shriekling Fledgling and Shriekling Matriarch are Birds of Prey (were Raptors).
- Data update: beast spawn points refreshed from QuestieDB's newest Forever recordings (46 beasts got more or corrected spots, for example the Gloomrise spiders, Highland Spider and Marsh and Elder Crocolisk), and the item, NPC and quest search rebuilt with QuestieDB's latest data and your newest vendor and drop recordings (about 1,500 more entries).
- 18 new beasts from beastmaster.io (now 641), most of them in the Riverglades: Ombassa (elite cat, Dash 2), the Wildplains cats (Cower 4), Plains Coyote and Plains Prowler (Bite 5), the Paletusk boars (Charge 4, Bite 5), Freshwater Crocolisk (Dismember 3), Sand and Shore Crawler (Pinch 3 and 4), Venomweb Spitter (Web 3), the Plains Buzzards (Claw 5) and Roving Tallstrider (Dust Cloud 3); plus Crazed Sandstrider in Desolace (Dust Cloud 3) and Riding Wolf.
- Higher ranks of the new family abilities now have teachers: Swipe 3 (Ironfur Bears), Pinch 3 (Silt Crawler), Dismember 2 and 3 (Saltwater and Young Sawtooth Crocolisk, Drywallow Vicejaw), Tendon Rip 2 and 3 (Steelsnap, Blisterpaw Hyena), Mine! 3 (Marsh Owl), Savage Rend 3 (Jungle Stalkers, Highland Fleshstalker, the Bloodfen raptors) and Web 3 (Darkmist and Darkfang spiders, Sorrow Spinner). King Bangalash teaches Prowl 2, not Dash 2.
- Rotation tab: Volley's note says moving stops it (Nov 11 hotfix).
- Checked game builds 70888 and 70938 in Blizzard's own tables: hunter talents unchanged; Arcane Shot and Summon Hawk cost 11% of base mana (Nov 10 hotfix); Volley no longer procs; pet Great Stamina now adds health directly (30 to 400) instead of stamina, about the same total.

## v2.15.0
- Hawk tracker: two slots under your character for your Summon Hawk hawks, each with its seconds left (red in the last 3), a sweep and a bar. Shown in a fight, empty slots dimmed so a missing hawk stands out; a third hawk replaces the oldest; cleared when the fight ends. /ut hawks move, lock, reset, off, on.

## v2.14.2
- Macro names are 4 letters or less so they read on the controller layout: Open, Hawk, Serp, Aim, Mult, Arc, Conc, Brst, Vol, Mend, Rev, Call, Feed, Rapt, Mong, Wing, Dis, FD, Frst, Frz, Imm, Expl, Scar, AspH, AspC, AspM, AspP, AspW, TSA. Macros made with the old "UT ..." names are renamed in place the next time you press Make the macros, so they stay on your bars.

## v2.14.1
- Macros for every ability you put on a bar (29, in groups: the fight, your pet, up close, traps and escapes, aspects and buffs). "/cast" with no rank always casts your best rank, so they upgrade themselves when you train a new one. The controller layout now uses them and covers L2 + D-pad too.

## v2.14.0
- New leveling build, Untamed's own pick for the strongest pet (31/20/0): Endurance Training 5, Focused Fire 2, Deadly Aspects 3, Unleashed Fury 5, Summon Hawk, Ferocity 5, Bestial Discipline 2, Spirit Bond 2, Frenzy 5, Bestial Wrath, then Lethal Attacks 5, Efficiency 5, Careful Aim 5, Improved Stings 3, Rapid Killing 2. Worked out from the Forever talent numbers and the Nov 10 hotfixes (pet health back to 115%, hawks +80% melee damage, Summon Hawk and Arcane Shot 11% of base mana).
- Rotation tab: what to press in a fight (pull, packs, keeping your pet up, between fights), spells you don't have yet dimmed with their level; macros UT Open (pet attack, Hunter's Mark, Auto Shot), UT Hawk (hawk, hawk, Arcane Shot), UT Mend (Mend Pet on your pet), UT Burst (Rapid Fire and Bestial Wrath), made per character with one click (a macro of yours with the same name is left alone); and where each goes on the controller.

## v2.13.0
- New leveling talent build: Wowhead's Beast Mastery leveling build for Forever (Docoda, updated Nov 4 2026), 31/16/4, one point per level from 10 to 60. Pathfinding and Improved Revive Pet count for the 3 Endurance Training points, so the old build's picks aren't flagged.
- The Talents tab now shows, for every step, the talent window's own text for those ranks and a line on why it's in the build (hover a step); the next one has its reason right under it.
- Off the build: a talent with more points than the build has at your level shows at the top of the Talents tab and once in chat (at login and when you spend a point).
- Each level from 10, chat says where your talent point goes.
- Dungeon loot card (from Paladin Path): entering a dungeon shows each boss and the hunter gear it drops for you, upgrades marked with their gain, gear you already own greyed with a check. Fades after 45 sec or at the first pull; /ut loot keeps it up, /ut loot move places it, /ut loot size 80, /ut loot reset, /ut loot stay, /ut loot off. Needs Dungeon Journal (ForeverDungeonJournal).
- Need alert: when an upgrade from your list comes up for a roll, a NEED banner, a sound and a chat line (/ut loot need turns it off).

## v2.12.1
- Hunter trainer prices are now the full prices. The list came from a trainer whose city you were Honored with, so every spell showed 10% less than most trainers charge (Beast Lore 64.8s instead of 72s). Untamed now ships full prices, and a cheaper price it sees at a trainer where you have a discount no longer lowers the list.
- Data update: the item, NPC and quest search rebuilt with QuestieDB's latest Forever fixes and your newest vendor and drop recordings. No beast spawns changed; beastmaster.io and the game build (1.60.1.70862) have nothing new.

## v2.12.0
- Controller fix (found with GamepadGuard): world map pins are rebuilt so they can't poison the face buttons. Before, Untamed added its pins through a map data provider that made pin frames inside the open map, so Blizzard's controller navigation rebuilt itself inside Untamed's code and closing the map with the controller blocked "SetPreferredGamepadInteractTarget" and killed the face buttons until /reload. Now the pins are plain images on one overlay made at login, with no hooks or data providers on the map.
- Hover a pin with the controller crosshair (or the mouse) to see Untamed's info box: beast, level, what it teaches and what your pet needs. Clicking a map pin to set the arrow is gone; set it from Untamed's window instead.
- With the controller UI on, Untamed never opens the map or changes its zone itself; it tells you which zone to open.
- Removed Untamed's page from Blizzard's Settings window (an addon page there poisons the face buttons when Settings closes). All settings are on Untamed's own Settings tab.
- Data update: beast spawn points refreshed from the latest QuestieDB update for Forever (47 beasts moved, none added or removed), and the item, NPC and quest search rebuilt with your latest vendor and drop recordings. Checked beastmaster.io (no new pet data) and the new game build 1.60.1.70862 (no hunter spell or pet family changes).

## v2.11.8
- Fixed the next-talent glow staying on screen as a small green square after closing the talent window. It now hides itself whenever its talent button isn't visible.

## v2.11.7
- Every dropdown sizes itself to its longest choice, and labels never wrap onto two lines. If a toolbar row runs out of room, the next control moves to a new row. Buttons grow to fit their text too.
- The Feed button grows to fit the food's name (out of combat, since it's a secure button).

## v2.11.6
- Gamepad taint fix: Untamed no longer writes its own fields onto Blizzard frames (the unit tooltip and the talent window), and the next-talent glow is no longer parented inside the talent window. One of these could get Untamed blamed for "SetPreferredGamepadInteractTarget()" when opening a controller radial menu.
- Unit tooltips skip beasts whose identity is hidden in combat on WoW Forever.

## v2.11.5
- Spells page uses a real WoW Forever hunter trainer list (recorded in game): 124 spells, every one with its Forever price and level. Forever reworked trainer prices (everything at a level costs the same, for example 67s 50c at 28 and 3g 78s at 60).
- Multi-Shot and Scorpid Sting are a single rank in Forever, and the trainer doesn't sell Lacerate, so those old ranks are gone from the list. Aspect of the Beast now has ranks 1 to 4.

## v2.11.4
- Visiting a hunter trainer saves what each spell rank costs and fills in the "?" costs on the Spells page (and the level, if Forever moved it).
- 56 more Forever beasts from beastmaster.io (now 623). Includes the Gloomrise spiders and Broodmother Valraxx in Mulgore, the Ruins of Lordaeron spiders (Spider and Deep Widow teach Web 1), the Excavation Site: Wetlands beasts (Dismember 2 and Savage Rend 2 teachers), Ghostfang, Matriarch Bristlefur, Slydris, Chakuyak, Carnage, and Classic beasts like Echeyakee, Ishamuhale, Arikara, Shy-Rotam, Deathmaw and Enraged Stanley.
- Beasts with only a known zone or dungeon (no exact spots yet) are now listed instead of skipped. Elite and rare tags carry over from beastmaster.io.

## v2.11.3
- Fixed training point costs read from Beast Training. The game shows what it costs to upgrade from your pet's current rank, not the full cost; Untamed now adds the current rank's cost back. Forever's training point costs match Classic, so the earlier "Natural Armor rank 2 costs 4" change is undone (it costs 5; your pet only needed 4 more).
- Fixed trainer entries with no readable rank being saved as rank 1 (Growl rank 1 showed level 20). Old scans are cleared once so they're read again correctly.

## v2.11.2
- Fixed a login warning ("Couldn't open embeds.xml"). Untamed no longer lists optional libraries it doesn't ship; the minimap button still uses LibDBIcon when another addon provides it.
- Find a Pet uses family damage, armor and health bonuses again, now read from WoW Forever's own client data (each family's passive spell). Forever kept the Classic values, added Bird of Prey (same as the old Owl) and Fox (same as Wolf). The old "based on abilities only" note is gone.
- Checked against Forever's client tables: which families learn each ability and the pet level for every rank (including Swipe, Pinch, Dismember, Web, Mine! and Thunderstomp rank 4) already matched Forever.
- Tank preset on the Builds tab includes Forever's new defensive abilities, Dust Cloud and Trickster's Dance.

## v2.11.1
- Talents page uses WoW Forever's real talent trees (checked against wowhead's Forever talent calculator), all three trees, including the new talents like Focused Fire, Summon Hawk, Careful Aim, Rapid Killing, Lone Wolf, Improved Stings, Predator's Edge, Expose Prey and Strider Kick.
- New Forever builds: Leveling (Beast Mastery, 31/20/0) from Kargoz's 1-60 leveling guide, and Raid (Marksmanship, 7/32/12) from Feor's Marksmanship guide (both on mobalytics.gg).
- Spells page fixes from the same check: Aimed Shot rank 1 (level 20) and Lacerate rank 1 (level 30) are trainer spells in Forever. Summon Hawk, Trueshot Aura, Counterattack and Sniper Shot ranks show "needs talent" until you have the talent. Wyvern Sting and Strider Kick are no longer listed as trainer spells.

## v2.11.0
- Spells page works on WoW Forever. It uses Forever's own trainer data, including the new spells: Summon Hawk (ranks 1 to 4 at 25, 36, 48 and 60), Aspect of the Beast ranks 2 to 4, Strider Kick, and the extra ranks of Trueshot Aura, Counterattack, Lacerate and Sniper Shot. Costs for Forever-only spells show "?" until we know them.
- Higher ranks of talent spells (Aimed Shot, Trueshot Aura, Lacerate and others) show "needs talent" and are not counted as "train now" unless you have the talent.
- Gear page, gear upgrade alerts, the gear line on item tooltips, and dungeon and reputation gear lists work on WoW Forever. Scores use Forever's own item stats (2,646 items Forever changed or added), and Classic values for items Forever left alone.
- Classic Era support is removed. Untamed is now a WoW Forever addon only. If your Forever AddOns\Untamed folder still has Untamed.toc, Untamed_Vanilla.toc or Data\*_Era.lua files, you can delete them.

## v2.10.0
- All Beasts: new attack speed filter (fast, faster than normal, normal, slow). Forever beasts now have real attack speeds (field-confirmed from beastmaster.io, 2.0 s for the rest), shown on each row in green (faster) or orange (slower), and sorting by attack speed works on Forever.
- Find a Pet prefers faster beasts for damage on Forever too, now that the speeds are known.
- Talents on Forever: Untamed now finds your talent tree the same way Forever's own talent window does. If the page is still empty, it shows why, and /ut talents prints what it can see.
- Search includes your latest recordings (72 vendor and 46 drop links).

## v2.9.3
- Fixed: recording loot in combat errored ("attempt to compare a secret string value") when Forever hid your target's ID. The recorder now checks before comparing.
- Gamepad: with Forever's gamepad UI on, Untamed no longer opens the world map itself (that could pass taint into the gamepad bars and block "SetPreferredGamepadInteractTarget"). It sets the pins, tells you to open your map, and jumps to the zone when you do. Mouse and keyboard work as before.
- The rare scanner skips hidden (secret) IDs and levels instead of risking an error in combat.
- Forever data: Prairie Wolf Alpha teaches only Bite 2 (beastmaster.io). Search includes your latest recordings.

## v2.9.2 (Forever)
- Uses QuestieDB 1.0.11's live Forever traces (data gathered from players since launch). Search now knows 1,241 more Forever NPCs and 107 objects with their real spots, 785 new Forever items, and about 4,600 more "drops from" links.
- 28 tameable beasts now use live spawn spots instead of database guesses, including Gray Fox, Maddened Rotclaw, Vuldren Alpha and the Zephras Isle beasts.
- Your own recordings are built in: 58 vendor and 27 drop links found while playing (for example Nordun Steadysight's ammo in Goldshire).
- From now on Untamed is developed for WoW Forever only.

## v2.9.1
- The arrow now hops between spawn spots. When you reach a spot and the beast isn't your target, under your mouse or on a nameplate, it shows a short countdown, then points to the next closest spot you haven't checked (right away if you walk off). Once it sees the beast it stays put and says "Found it". When every spot is checked it starts over from the nearest.
- Skip ahead any time: Shift-right-click the arrow, type /ut spot, or bind a key (Key Bindings > AddOns > Arrow: next spawn spot). The arrow's tooltip shows how many spots are left.
- New setting: "Arrow moves on to the next spawn spot" (on by default).

## v2.9.0
- Roomier, easier to follow layout on every page: taller rows with larger text and icons, bigger section headings with a gold rule and space above them, wider columns, more space between toolbar controls, and a divider under the toolbar.
- Page titles are larger, with the description on its own line under the title.
- Wider sidebar with larger buttons and group headings. It now fits itself to the window height, so Settings never runs off the bottom on a short window.
- The window opens larger by default (up to 1000 x 800, never bigger than your screen). Sizes saved by older versions are reset once so you get the new size.
- Forever data from beastmaster.io: Strider Clutchmother (Darkshore, rare) teaches Bite 3 and Dust Cloud 1; Highlands Ursera teaches Claw 1, not Claw 2.

## v2.8.7
- Fixed: world map pins could still trigger a blocked SetPassThroughButtons call (seen after a Beast Training scan). Untamed's pins now skip that call, like TomTom and HandyNotes do.
- Forever: Natural Armor rank 2 costs 4 training points (read from the Beast Training window), not 5.

## v2.8.6
- Fixed: the rare pop-up couldn't hide itself in combat ("UntamedRareToast:Hide() blocked"), because its Target button was anchored to it. The button now sits at the pop-up's screen position without being attached.
- Fixed: refreshing Untamed's world map pins during combat was blocked on Forever. Pin updates now wait until combat ends.

## v2.8.5
- Fixed: a rare spotted during combat (like Mother Fang) caused an "action blocked" error from the rare pop-up's Target button. The pop-up is now built at login, and its Target button is kept apart from it so the pop-up can show in combat. The button appears as soon as combat ends.

## v2.8.4
- Fixed on Forever: the Auto Shot bar threw errors every shot in combat. Forever hides your ranged attack speed and movement speed during combat, so Untamed now remembers your speed from out of combat, measures the time between shots, and checks movement with a function Forever doesn't hide.
- The Hunter's Mark boss check and aspect reminder no longer error when Forever hides your target's level or ID in combat.

## v2.8.3
- Talents now work on WoW Forever. Untamed reads Forever's talent tree, shows your progress through the leveling or raid build with Forever's talent names (Deadly Aspects, Lethal Attacks), counts your unspent points, and the next talent glows green in Forever's talent window.
- Home's "Spend talent points" reminder works on Forever too.

## v2.8.2
- Forever pet data now includes beastmaster.io's field-confirmed "comes with" abilities: 61 more beasts that teach (first known sources for Sonic Blast, Tendon Rip, Pinch, Dismember, Mine!, Web 2, Swipe 2 and Dust Cloud 2), 13 corrections (Vuldren Alpha teaches Bite 2, Gray Fox teaches Trickster's Dance, Mystmane teaches Swipe), and three Zephras Isle beasts with empty spellbooks removed.
- Forever beasts that Questie doesn't place yet get map spots from beastmaster.io, so the arrow and map pins work for them (29 beasts, including Gray Fox, Maddened Rotclaw and the Zephras Isle bears).
- Checked against Blizzard's Forever client tables (build 1.60.1.70790): every pet ability rank, its level, and each family's diet match.

## v2.8.1
- Checked against WoW Forever build 1.60.1 (70790), today's launch update: every game function and event Untamed uses exists, or Untamed already falls back safely.
- Forever: reputation names and standings now come from C_Reputation.GetFactionDataByID (Forever doesn't have GetFactionInfoByID), so the Reputation page and vendor reputation tags show real names and your standing.

## v2.8.0
- New Home page, shown when you open Untamed (you can turn that off): a live "Right now" checklist (open Beast Training, feed your pet, spells to train and their cost, talent points to spend, ranks ready to teach, the next beast to tame, easy gear upgrades, low ammo), each a click away from the right page, plus a short guide to how Untamed is organized and handy tricks.
- Fixed: pet food on Supplies found nothing, because most food items had no food type in the item data. Food types now come from the game database.
- Fixed: choosing your own pet in the Stable showed "Viewing: Rake" and "Back to my pet". It's simply "My pet" now.
- Fixed: the Reputation page listed the other faction's battleground rewards too.
- Hunter Quests: quests given by several trainers (like The Hunter's Path) show once, from the nearest trainer, and disappear once you've done any version or moved past it.
- Supplies: quivers and pouches with no known source are no longer listed.
- Shorter text in the right-hand column on Gear and Wishlist, so it isn't cut off (full details stay in the tooltip).
- The Beast Training tip only shows on the My Pet pages.
- Proper singular and plural ("1 item", "1 spell", "1 point to spend").

## v2.7.1
- Layout pass: every page now has the same kind of toolbar along the top (dropdowns, checkboxes, buttons), and every control updates when the page does.
- Abilities: show every rank, only ranks still to learn, only beasts you can tame now, or only ranks ready to teach your pet; hide ranks above your pet's level; collapse or expand all.
- "Browser" is now "All Beasts", with dropdowns for family, the ability a beast teaches (for example every beast that teaches Bite 6), where it is (this zone, or your continent nearest first) and sort order.
- Rares: a "Tameable only" filter.
- Search: tidier two-row toolbar and a Reset button.
- Dungeons: filter loot by slot and show only upgrades.
- Spells: a dropdown for What's next or Every level, and an arrow to the nearest hunter trainer.
- Reputation: pick a faction.
- Hunter Quests: show not done, available now, or all.
- Wishlist: sort by newest, nearest source or level.
- The Taming group now flows Find a Pet, All Beasts, Planner, Rares. Clearer descriptions under every page title.

## v2.7.0
- Beast abilities now come from Blizzard's own Classic Era client data (CreatureSpellData), linked to beasts through cmangos. The old data from shagu's pet list is gone. Every beast it listed matched Blizzard's data exactly.
- Rare finder: alerts for every rare, not just tameable ones, with a pop-up that has a Target button and an Arrow button, an optional skull marker, and map vignettes where the game shows them. New Rares page lists every rare in your zone, near your level, or ones you've seen, with when you saw them.
- Restock: a button beside the vendor window tops up ammo and pet food to amounts you choose (or automatically). It buys the best ammo for your weapon and the best food your pet eats from that vendor.
- Wishlist: Alt-click any item in Untamed to add it. Its sources show on the world map, its tooltip says it's on your wishlist, and you get a note when you enter a zone where you can get it.
- Dungeons page: each dungeon's level range and entrance, the best hunter loot for you with who drops it, the creatures that drop gear, and tameable beasts inside.
- Reputation page: every faction with hunter rewards, your standing and progress, what each rank unlocks, and how to earn it.
- Auction House: wishlist items glow gold and gear upgrades glow green with the score gain in Browse results.
- The sidebar has four groups now: My Pet, Taming, Gear and Hunter.

## v2.6.2
- Reputation: vendor items show the exact reputation they need (for example "Revered, Silverwing Sentinels"), in green when you already have it and orange when you don't, with your current standing in the tooltip. When a vendor accepts either faction's reputation, your side's is shown.
- Gear: new "Dungeons only" and "Reputation rewards" filters.
- Search: new "Reputation vendor" source filter.

## v2.6.1
- Every vendor is now kept for each item. Before, only the first 8 were, which could leave out your faction's vendors entirely (for example Jin'sora's quivers in Orgrimmar for Horde).
- Supplies shows the quiver or ammo pouch you have on, and only lists better ones, with the price and nearest vendor.
- New recorder: Untamed notes vendors (what they sell, where, and the price) and loot (what dropped from which creature or chest) as you play, and uses it right away to fill gaps. Type /ut recorded to see the totals. You can turn it off in Settings > Share data.
- tools/build_search.py can merge players' recordings into the shipped data.

## v2.6.0
- Spells: "What's next" shows only what you can train now plus your next two trainer visits; "Every level" shows the whole list. Optional spells you skipped are listed on their own.
- Search: new filters for type (items, NPCs, tameable beasts, vendors), item kind (armor slot, ranged, melee, ammo, quivers, pet food, bags, potions, recipes), source (vendor, quest, open-world drop, dungeon, chest, world drop, inside another item, crafted, fishing, Auction House), quality, Usable by me and Near me. Filters work with an empty search box.
- Search results show where the nearest source is right in the row, including chests and nodes.
- New item sources: found inside other items (clams, lockboxes), crafted (with the profession when known) and fishing zones. Chests that spawn in many spots say so.
- Quest rewards only count when the quest is available to your race and faction. Items only sold by quartermasters are marked as needing reputation.
- Gear: an upgrade path with Now, Soon (next 5 levels) and Later sections, the best upgrade per slot in each, and how to get it (price and vendor, quest, dungeon, Auction House). Filter by slot, by how you get it (buy or quest only, no dungeons) and Near me.
- Gear alerts: a chat note when you level up into a new easy upgrade, and when you enter a zone where a vendor sells one.

## v2.5.0
- Auto Shot timer: a bar that shows the reload (move freely) and the aim window (stand still). Shift-drag to move it.
- Growl warning when Growl is on autocast in a group, and a note when it's off while solo.
- Combat reminders: Aspect of the Cheetah or Pack on in combat, no aspect at all, and no Hunter's Mark on a boss.
- Resist alerts for Feign Death, traps, Scatter Shot, Scare Beast, Wyvern Sting and Tranquilizing Shot.
- New Search page: any item, NPC or beast, with every place to get an item (vendors for your faction, drops, quests, containers) and an arrow to the nearest. Also /ut s <text>.
- New Supplies page: the best ammo for your weapon and who sells it, quivers or ammo pouches near your level, and food your pet eats with the nearest vendor.
- Settings are grouped into sections and scroll.
- New Spells page: every trainer spell by level with its cost, what you can train now and the gold you need, with spells many hunters skip while leveling marked optional.
- New Talents page: a Beast Mastery leveling build (Icy Veins) and a Marksmanship raid build, your progress through it, and a green glow on the next talent in the game's talent window.
- New Gear page: the best items for your level in every slot by a simple hunter score, where to get them, and an "upgrade for you" line on item tooltips.
- New Hunter Quests page: every hunter-only quest for your race, grouped into chains, with done, in your log and available status and arrows to the quest givers.
- The Spells, Talents and Gear pages use Classic Era data; on Forever they say so until Forever's data is available.

## v2.4.0
- Redesigned window: tabs moved to a sidebar grouped into My Pet and Taming, with Settings at the bottom.
- New header with your pet's portrait, happiness, experience and training point bars, and one "Viewing" menu to switch between your pet, any stabled pet, or a family.
- Each page has a title and short description, sunken Blizzard panels, section headings, real expand and collapse buttons, a level column and striped rows.
- Tips and the current map focus moved to a status bar at the bottom.
- The window can be resized from the bottom-right corner and remembers its size and position.
- Layout and event names are no longer marked for translation.

## v2.3.1
- New smooth navigation arrow, drawn for Untamed, that turns from green to yellow to red the further you are facing away from the target.
- Tab buttons now size themselves to fit the window, so Settings no longer runs off the edge.

## v2.3.0
- New Find a Pet tab: pick Tank, Damage, Leveling, PvP or Utility and get the best families for it (from Classic family stat bonuses and abilities), the best beasts of each family you can tame now (fastest attack, highest level, closest), and a one-click starting build.
- Beast, stable master, flight master, vendor and trainer names now show in your game language (9 languages, from QuestieDB).
- Ability and family names show in your game language, and family names are matched through the game itself so every language works.
- Translation framework: all window text can be translated on CurseForge.

## v2.2.0
- Trip planner now starts at the best stable master when you have a pet out and ends by bringing you back for it. The route moves on by itself when you stable your pet and when you learn each ability. New Next Stop button and key binding.
- Stable manager: remembers every pet you own and shows which ranks you already know that each can use. Click a pet to plan for it.
- Training point builds: Damage, Tank and PvP presets, rank-by-rank editing, and shareable build strings.
- Rare beast scanner: alerts when a rare tameable is near you (nameplates, target, mouseover). /untamed rare points the arrow at it.
- Hunter essentials: low ammo warning with the nearest ammo vendor, new spell ranks reminder with the nearest hunter trainer, Mend Pet and Revive Pet alerts. /untamed ammo, trainer, pettrainer, stable.
- Pet leveling helper: zones where your pet earns experience, plus XP per hour and time to level.
- Export and import of tame recordings to share data corrections.
- Localization groundwork: ability, family and diet names from German, French and Spanish clients are mapped to the addon's data. Zone names show in your language.
- Settings page under Options > AddOns, key bindings, and data broker support for minimap button collectors.

## v2.1.0
- Renamed from PetSkillFinder to Untamed. Slash commands: /untamed or /ut (/psf still works).

- Pet food is now accurate for every item: food types come from the game database (Classic Era) or the game itself (Forever).
- One download works in both Classic Era and WoW Forever.

## v2.0.0
- Trip planner, navigation arrow, stable and flight master advice, pet browser, pet care tab, minimap pins, tooltip and target alerts, tame recorder.
- WoW Forever support.

## v1.0.0
- First version: abilities your pet can learn, which beasts teach them, world map pins, zone alerts.
