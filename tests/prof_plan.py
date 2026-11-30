"""Offline check of the profession leveling plan (Untamed_Professions/Plan.lua with its levels and trainer tables).
    python3 tests/prof_plan.py            (needs: pip install lupa)
"""
import os, sys
from lupa import lua51 as lupa

root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
mod = os.path.join(root, "Untamed_Professions")
lua = lupa.LuaRuntime(encoding="latin-1", unpack_returned_tuples=True)
lua.execute("P = {} ; function LOAD(src, name) local f, err = loadstring(src, name); if not f then error(err) end; return f('Untamed_Professions', P) end")
for f in ("Data/Thresholds.lua", "Data/Trainer.lua", "Data/Vendor.lua", "Plan.lua"):
    lua.globals().LOAD(open(os.path.join(mod, f), encoding="latin-1").read(), "@" + f)
res = lua.execute(r"""
local out, bad = {}, 0
local function check(what, ok) out[#out + 1] = (ok and "ok   " or "FAIL ") .. what; if not ok then bad = bad + 1 end end
-- Tough Scorpid Bracers in this build: learned 195, yellow 215, green 225, grey 235
local th = P.Thresholds[10533]
check("levels of Tough Scorpid Bracers are 195/215/225/235", th[1] == 195 and th[2] == 215 and th[3] == 225 and th[4] == 235)
check("orange at 210, yellow at 215, green at 225, grey at 235", P.ColorAt(th, 210) == 0 and P.ColorAt(th, 215) == 1 and P.ColorAt(th, 225) == 2 and P.ColorAt(th, 235) == 3)
check("a sure point while orange, none once grey, half way at 225", P.ChanceAt(th, 214) == 1 and P.ChanceAt(th, 235) == 0 and P.ChanceAt(th, 225) == 0.5)
check("the game's grey level moves the others with it", P.Levels(10533, { g = 245 })[2] == 225 and P.Levels(10533, { g = 245 })[4] == 245)

-- a leatherworker at 210 of 225: knows three recipes, two more at the trainer, one only from a drop
local recipes = {
  [10533] = { n = "Tough Scorpid Bracers", l = 1, d = 0, g = 235, r = { 4304, 10, 8154, 4, 4291, 2 } },
  [10554] = { n = "Tough Scorpid Boots", l = 1, d = 0, g = 250, r = { 4304, 12, 8154, 12, 4291, 6 } },
  [10487] = { n = "Thick Armor Kit", l = 1, d = 2, g = 215, r = { 4304, 5, 4291, 1 } },
  [19058] = { n = "Rugged Armor Kit", r = { 8170, 5 } },
  [19049] = { n = "Wicked Leather Gauntlets", r = { 8170, 8, 2325, 1, 14341, 1 } },
  [19055] = { n = "Runic Leather Gauntlets", r = { 8170, 10, 14047, 6, 14341, 1 } },
}
local PRICE = { [4304] = 800, [8154] = 1550, [8170] = 1200, [14047] = 1500 }
local args = { skill = 210, cap = 225, recipes = recipes, ranks = P.TrainerRanks[165],
  price = function(id) return P.VendorPrices[id] or PRICE[id] end,
  learn = function(rid) local f = P.TrainerFees[rid]; if rid ~= 19055 and f then return f[2], f[1] end end }
local plan = P.MakePlan(args)
local same, all = P.CheckColors(recipes, 210)
check("the colours of the three known recipes match the game's", same == 3 and all == 3)
local first = plan.steps[1]
check("the next rank comes first (skill 200 is enough for it)", first.kind == "rank" and first.cap == 300 and first.need == 200)
local at, contiguous, greys, lines = 210, true, 0, {}
for _, st in ipairs(plan.steps) do
  if st.kind == "craft" then
    if st.from ~= at then contiguous = false end
    at = st.to
    for s = st.from, st.to - 1 do if P.ChanceAt(st.th, s) < 0.25 then greys = greys + 1 end end
    lines[#lines + 1] = st.from .. "-" .. st.to .. " " .. st.r.n .. " x" .. st.crafts
  elseif st.kind == "stuck" then lines[#lines + 1] = "stuck at " .. st.from end
end
out[#out + 1] = "     " .. table.concat(lines, "; ")
check("the steps join up from 210", contiguous and at == plan.to)
check("nothing is crafted while it is nearly grey", greys == 0)
check("it starts on a recipe already known", plan.steps[2].kind == "craft" and plan.steps[2].learned)
local usedDrop, usedTrainer = false, false
for _, st in ipairs(plan.steps) do if st.kind == "craft" then if st.rid == 19055 then usedDrop = true end if st.rid == 19058 then usedTrainer = true end end end
check("a recipe only a drop teaches is left out, and counted", not usedDrop and plan.skipped >= 1)
check("a trainer's recipe is taken in, with its fee once", usedTrainer and plan.fees == 50000 + P.TrainerFees[19058][1] + (plan.mats[14341] and P.TrainerFees[19049][1] or 0))
local n = 0
for _, st in ipairs(plan.steps) do if st.kind == "craft" and st.rid == 10533 then n = n + st.crafts end end
check("materials add up to the crafts", plan.mats[4304] ~= nil and plan.cost > 0 and n > 0)
-- the same plan every time
local again = P.MakePlan(args)
check("the same plan every time", #again.steps == #plan.steps and again.cost == plan.cost)
-- at the top already
local done = P.MakePlan({ skill = 300, cap = 300, recipes = recipes, ranks = P.TrainerRanks[165], price = args.price, learn = args.learn })
check("nothing to do at 300", #done.steps == 0 and done.crafts == 0)
-- making a material yourself: Thick Leather (4304) bought at 800, or cured... here a made-up "Cured Thick Hide" (77001)
-- that a known recipe makes from two Light Leather (2318, 10 each): the plan should make it rather than buy it
local mk = {
  [9001] = { n = "Cured Thick Hide", l = 1, d = 0, g = 260, o = 77001, q = 1, r = { 2318, 2 } },
  [10533] = { n = "Tough Scorpid Bracers", l = 1, d = 0, g = 235, r = { 77001, 10, 4291, 2 } },
}
local MK = { [77001] = 900, [2318] = 10 }
local mkArgs = { skill = 210, cap = 225, recipes = mk, ranks = {}, target = 220, make = true,
  price = function(id) return P.VendorPrices[id] or MK[id] end, learn = function() end }
local mp = P.MakePlan(mkArgs)
local made = mp.made[77001]
check("a material is made when that's cheaper (and its own materials bought)", made ~= nil and made[1] > 0 and mp.mats[77001] == nil and mp.mats[2318] == made[3] * 2)
mkArgs.make = nil
local bp = P.MakePlan(mkArgs)
check("without making, it's bought", next(bp.made) == nil and (bp.mats[77001] or 0) > 0 and mp.cost < bp.cost)
-- what crafts sell back for: two recipes that cost the same, one sells back for more
local sb = {
  [9101] = { n = "Cheap Belt", l = 1, d = 0, g = 260, o = 88001, r = { 2318, 4 } },
  [9102] = { n = "Fine Belt", l = 1, d = 0, g = 260, o = 88002, r = { 2318, 4 } },
}
local SB = { [2318] = 100 }
P.Thresholds[9101], P.Thresholds[9102] = { 200, 230, 240, 250 }, { 200, 230, 240, 250 }
local sbArgs = { skill = 210, cap = 225, recipes = sb, ranks = {}, target = 215,
  price = function(id) return SB[id] end, learn = function() end, value = function(id) return id == 88002 and 300 or 50 end }
local sp = P.MakePlan(sbArgs)
check("with sell-back counted, the craft that sells for more is picked, and what comes back is added up", sp.steps[1].rid == 9102 and sp.back == 300 * sp.crafts)
-- a dear recipe whose result "sells" for a fortune doesn't beat a cheap one
local dear = {
  [9101] = { n = "Cheap Belt", l = 1, d = 0, g = 260, o = 88001, r = { 2318, 1 } },
  [9102] = { n = "Fancy Belt", l = 1, d = 0, g = 260, o = 88002, r = { 2318, 40 } },
}
local dp = P.MakePlan({ skill = 210, cap = 225, recipes = dear, ranks = {}, target = 215, price = function(id) return SB[id] end,
  learn = function() end, value = function(id) return id == 88002 and 1000000 or 0 end })
check("an item that sells for a fortune doesn't make a dear recipe free", dp.steps[1].rid == 9101)
-- leathers are bought, never made from the leather below (cheap scraps once put thousands on the list)
local lc = {
  [20648] = { n = "Thick Leather", l = 1, d = 0, g = 200, o = 4304, q = 1, r = { 4234, 6 } },
  [20649] = { n = "Heavy Leather", l = 1, d = 0, g = 160, o = 4234, q = 1, r = { 2319, 5 } },
  [20650] = { n = "Medium Leather", l = 1, d = 0, g = 100, o = 2319, q = 1, r = { 2318, 4 } },
  [2881] = { n = "Light Leather", l = 1, d = 0, g = 40, o = 2318, q = 1, r = { 2934, 3 } },
  [9201] = { n = "Thick Belt", l = 1, d = 0, g = 260, o = 88003, r = { 4304, 2 } },
}
P.Thresholds[9201] = { 200, 230, 240, 250 }
P.Thresholds[20648], P.Thresholds[20649], P.Thresholds[20650], P.Thresholds[2881] = { 150, 180, 190, 200 }, { 100, 140, 150, 160 }, { 50, 80, 90, 100 }, { 1, 20, 30, 40 }
local LC = { [4304] = 2000, [4234] = 500, [2319] = 100, [2318] = 20, [2934] = 1 }
local lp = P.MakePlan({ skill = 210, cap = 225, recipes = lc, ranks = {}, target = 215, make = true,
  price = function(id) return LC[id] end, learn = function() end })
check("Thick Leather is bought, not made from Ruined Leather Scraps", next(lp.made) == nil and (lp.mats[4304] or 0) > 0 and lp.mats[2934] == nil)
return table.concat(out, "\n"), bad
""")
print(res[0])
print("FAIL" if res[1] else "PASS")
sys.exit(1 if res[1] else 0)
