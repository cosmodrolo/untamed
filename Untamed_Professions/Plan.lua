-- Untamed Professions: the leveling plan. From your skill now to the top, which recipe to craft over each stretch,
-- about how many times, what it takes and costs, and when to see a trainer.
--
-- What it stands on:
--  * Your recipes, their materials and whether you know them: read from the game (World/ProfRecorder.lua).
--  * The skill at which each recipe turns yellow, green and grey: Data/Thresholds.lua (made from this game build's
--    own tables; SkillUp Forever's, GPL). The grey level the game itself reports for a recipe wins when it differs
--    (the yellow and green move with it), and P.CheckColors counts how many of your recipes show the colour in your
--    game that these numbers say they should: the page says so, so you can see whether to trust it.
--  * What a trainer asks (skill, price): what a trainer you talked to offered, else Data/Trainer.lua.
--  * A skill point: every craft while the recipe is orange; while it is yellow or green the chance falls in a
--    straight line from sure (at yellow) to none (at grey), the classic rule. So counts are averages.
--
-- This file has no game calls: prices, counts and learn rules are handed in, so it runs in the offline tests.
local ADDON, P = ...

-- Colour of a recipe at a skill: 0 orange, 1 yellow, 2 green, 3 grey (the game's own numbering).
function P.ColorAt(th, skill)
  if skill >= th[4] then return 3 end
  if skill >= th[3] then return 2 end
  if skill >= th[2] then return 1 end
  return 0
end

-- chance of a skill point from one craft
function P.ChanceAt(th, skill)
  if skill >= th[4] then return 0 end
  if skill < th[2] then return 1 end
  return (th[4] - skill) / (th[4] - th[2])
end

-- A recipe's levels { learn, yellow, green, grey }: the table's, moved to the grey level the game reports.
function P.Levels(rid, r)
  local th = P.Thresholds and P.Thresholds[rid]
  if not th then return nil end
  local grey = r and r.g
  if type(grey) == "number" and grey > 0 and grey ~= th[4] then
    local d = grey - th[4]
    return { th[1], th[2] + d, th[3] + d, grey, moved = d }
  end
  return th
end

-- How many of the recipes you know have, in your game, the colour these numbers give them at your skill.
-- Returns matched, checked, and a few that differ ({ name, game's colour, the table's colour }).
function P.CheckColors(recipes, skill)
  local same, all, off = 0, 0, {}
  for rid, r in pairs(recipes or {}) do
    if r.l == 1 and r.d then
      local th = P.Levels(rid, r)
      if th then
        all = all + 1
        local want = P.ColorAt(th, skill)
        if want == r.d then same = same + 1 elseif #off < 6 then off[#off + 1] = { r.n, r.d, want } end
      end
    end
  end
  return same, all, off
end

-- args: { skill, cap (the most your rank allows), recipes = { [id] = r }, ranks = { { cap, fee, skill, level } ... },
--   price(itemID) -> copper or nil,
--   learn(rid, r) -> required skill, what it costs, how ("trainer", "vendor", "ah", "bag": a pattern in your bags),
--     the pattern item (nil: nothing you can simply train or buy teaches it: a drop, a quest, a reputation),
--   target (default: the last rank's cap, or 300) }
-- Returns { steps = { ... }, mats = { [item] = count }, crafts, cost, fees, unpriced (materials without a price),
--   skipped (recipes you don't know that no trainer teaches), to = the skill it reaches }
-- A step is { kind = "craft", rid, r, th, from, to, crafts, cost, each, fee, need, learned, unpriced, how, item }
--   or { kind = "rank", cap, fee, need, level } or { kind = "stuck", from } (nothing gives points from there on).
local NOMINAL = 30000    -- copper stood in for a material with no price (3 gold): dear, so a recipe needing one is a
                         -- last resort, but a plan still forms when nothing has a price
local STAY = 1.08        -- a recipe in use is kept unless another is this much cheaper per point
local WORTH = 0.25       -- a recipe this close to grey (a point from fewer than one craft in four) isn't planned with
function P.MakePlan(args)
  local skill, cap = args.skill, args.cap or args.skill
  local ranks = args.ranks or {}
  local target = args.target or (ranks[#ranks] and ranks[#ranks][1]) or 300
  if target < cap then target = cap end
  local cands, skipped = {}, 0
  for rid, r in pairs(args.recipes or {}) do
    local th = P.Levels(rid, r)
    local mats = r.r
    if th and mats and #mats > 0 and th[4] > skill then
      local need, fee, how, item
      if r.l == 1 then need, fee = 0, 0 else need, fee, how, item = args.learn(rid, r) end
      if need then
        local cost, unpriced = 0, 0
        for i = 1, #mats, 2 do
          local p = args.price(mats[i])
          if p then cost = cost + p * mats[i + 1] else cost = cost + NOMINAL * mats[i + 1]; unpriced = unpriced + 1 end
        end
        cands[#cands + 1] = { rid = rid, r = r, th = th, cost = cost, unpriced = unpriced, need = math.max(need, r.l == 1 and 0 or th[1]),
          fee = fee or 0, learned = r.l == 1, how = how, item = item }
      else
        skipped = skipped + 1
      end
    end
  end
  table.sort(cands, function(a, b) return a.rid < b.rid end)     -- (the same plan every time)

  local plan = { steps = {}, mats = {}, crafts = 0, cost = 0, fees = 0, unpriced = 0, skipped = skipped }
  local steps = plan.steps
  local paid = {}          -- recipes whose trainer fee is already in the plan
  local cur, curStep
  local nextRank = 1
  while ranks[nextRank] and ranks[nextRank][1] <= cap do nextRank = nextRank + 1 end
  local s = skill
  local guard = 0
  while s < target and guard < 2000 do
    guard = guard + 1
    -- the next rank, as soon as a trainer will teach it (not only when you hit the cap)
    local rank = ranks[nextRank]
    if rank and s >= rank[3] and cap < rank[1] then
      steps[#steps + 1] = { kind = "rank", cap = rank[1], fee = rank[2], need = rank[3], level = rank[4], at = s }
      plan.fees = plan.fees + rank[2]
      cap = rank[1]
      nextRank = nextRank + 1
      cur, curStep = nil, nil
    elseif s >= cap then
      -- at the cap with no rank to train (none known, or its skill isn't reached: can't happen with real data)
      steps[#steps + 1] = { kind = "stuck", from = s, cap = true }
      break
    else
      local best, bestPer
      local curPer
      for _, c in ipairs(cands) do
        if c.need <= s and c.th[4] > s then
          local chance = P.ChanceAt(c.th, s)
          if chance >= WORTH then
            local per = c.cost / chance
            if not c.learned and not paid[c.rid] then per = per + c.fee / math.max(1, math.min(c.th[2], target) - s) end
            if c == cur then curPer = per end
            -- cheapest per point; a tie goes to the recipe you already know, then to the lower id
            if not bestPer or per < bestPer or (per == bestPer and c.learned and not best.learned) then best, bestPer = c, per end
          end
        end
      end
      if not best then
        -- nothing gives a point here: is there a recipe to learn a little further on?
        local jump
        for _, c in ipairs(cands) do if c.need > s and P.ChanceAt(c.th, c.need) >= WORTH and (not jump or c.need < jump) then jump = c.need end end
        steps[#steps + 1] = { kind = "stuck", from = s, untilSkill = jump }
        break
      end
      if cur and curPer and curPer <= bestPer * STAY then best = cur end
      if best ~= cur then
        cur = best
        curStep = { kind = "craft", rid = best.rid, r = best.r, th = best.th, from = s, to = s, exact = 0, cost = 0, each = best.cost,
          learned = best.learned, need = best.need, fee = 0, unpriced = best.unpriced, how = best.how, item = best.item }
        if not best.learned and not paid[best.rid] then
          paid[best.rid] = true
          curStep.fee = best.fee
          plan.fees = plan.fees + best.fee
        end
        steps[#steps + 1] = curStep
      end
      local n = 1 / P.ChanceAt(best.th, s)
      curStep.exact = curStep.exact + n
      curStep.to = s + 1
      s = s + 1
    end
  end
  -- whole crafts per step, and the materials
  for _, st in ipairs(steps) do
    if st.kind == "craft" then
      st.crafts = math.ceil(st.exact - 0.001)
      st.cost = st.crafts * st.each
      plan.crafts = plan.crafts + st.crafts
      plan.cost = plan.cost + st.cost
      plan.unpriced = plan.unpriced + st.unpriced
      local mats = st.r.r
      for i = 1, #mats, 2 do plan.mats[mats[i]] = (plan.mats[mats[i]] or 0) + mats[i + 1] * st.crafts end
    end
  end
  plan.to = s
  plan.from = skill
  plan.target = target
  return plan
end
