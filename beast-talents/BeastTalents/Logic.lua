local _, ns = ...

-- What each rank of a skill means for a pet. No game calls in this file, so it
-- can be tested outside the game (see tests/).
--
-- ctx: {
--   mine     = the tree shown is the active pet's family
--   level    = pet level (nil: unknown)
--   free     = unspent training points (nil: unknown)
--   petRank  = function(key) -> highest rank the pet has, 0 if none
--   learned  = function(key, rank) -> has the hunter learned this rank
--   open     = Beast Training is open
--   listed   = rows of Beast Training: [key][rank] = { index, status, cost, level }
-- }

local function Row(ctx, key, rank)
  return ctx.open and ctx.listed and ctx.listed[key] and ctx.listed[key][rank] or nil
end

-- Training points for this rank. While Beast Training is open its own number is
-- used. Otherwise a pet that has a lower rank pays only the difference.
function ns.RankCost(skill, rank, ctx)
  local row = Row(ctx, skill.key, rank)
  if row and row.cost then return row.cost, false end
  local paid = 0
  if ctx.mine then
    local have = ctx.petRank(skill.key)
    if have > 0 and skill.ranks[have] then paid = skill.ranks[have].cost end
  end
  return math.max(skill.ranks[rank].cost - paid, 0), skill.ranks[rank].unsure or false
end

function ns.RankLevel(skill, rank, ctx)
  local row = Row(ctx, skill.key, rank)
  if row and row.level and row.level > 0 then return row.level end
  return skill.ranks[rank].level
end

-- "has"       the pet has this rank (or a higher one)
-- "ok"        can be trained now
-- "unlearned" the hunter hasn't learned it yet
-- "level"     the pet's level is too low
-- "points"    not enough training points
-- "unlisted"  should be trainable, but Beast Training doesn't list it (filters)
-- "blocked"   Beast Training lists it as unavailable for a reason we don't know
-- "browse"    another family's tree: the hunter knows the rank, this pet can't use it
function ns.RankState(skill, rank, ctx)
  local learned = Row(ctx, skill.key, rank) ~= nil or ctx.learned(skill.key, rank)
  if not ctx.mine then return learned and "browse" or "unlearned" end
  if ctx.petRank(skill.key) >= rank then return "has" end
  if not learned then return "unlearned" end
  if ctx.level and ctx.level < ns.RankLevel(skill, rank, ctx) then return "level" end
  if ctx.free and ctx.free < ns.RankCost(skill, rank, ctx) then return "points" end
  if ctx.open then
    local row = Row(ctx, skill.key, rank)
    if not row then return "unlisted" end
    if row.status == "used" then return "has" end
    if row.status ~= "available" then return "blocked" end
  end
  return "ok"
end

-- The whole square: which rank a click picks, and how it's drawn.
-- state is "maxed", "ok", "has" (some ranks, nothing to train now) or "off".
function ns.SkillState(skill, ctx)
  local max = #skill.ranks
  local have = ctx.mine and ctx.petRank(skill.key) or 0
  local out = { have = have, max = max }
  if ctx.mine and have >= max then
    out.state, out.rank, out.why = "maxed", max, "has"
    return out
  end
  -- Pets may skip ranks, so a click goes for the best one within reach.
  for rank = max, have + 1, -1 do
    if ns.RankState(skill, rank, ctx) == "ok" then
      out.state, out.rank, out.why = "ok", rank, "ok"
      return out
    end
  end
  out.state = have > 0 and "has" or "off"
  out.rank = math.min(have + 1, max)
  out.why = ns.RankState(skill, out.rank, ctx)
  return out
end

-- Training points the pet has spent on a branch. A rank's cost covers the ranks below it.
function ns.BranchPoints(branch, ctx)
  local spent = 0
  if not ctx.mine then return spent end
  for _, cell in ipairs(branch.cells) do
    local skill = ns.SKILLS[cell[1]]
    local rank = skill.ranks[ctx.petRank(cell[1])]
    if rank then spent = spent + rank.cost end
  end
  return spent
end

-- A sentence for a rank's state. good: true green, false red, nil neutral.
function ns.Explain(skill, rank, state, ctx)
  if state == "has" then return "Your pet has this rank.", nil end
  if state == "ok" then
    if ctx.open then return "Ready to train.", true end
    return "Your pet can learn this. Open Beast Training to train it.", true
  end
  if state == "unlearned" then
    if skill.wild then
      return "You haven't learned this rank. Tame a beast that has it and fight alongside it.", false
    end
    return "You haven't learned this rank. A pet trainer teaches it.", false
  end
  if state == "level" then return "Needs pet level " .. ns.RankLevel(skill, rank, ctx) .. ".", false end
  if state == "points" then
    local cost = ns.RankCost(skill, rank, ctx)
    return "Needs " .. cost .. " training points, your pet has " .. (ctx.free or 0) .. ".", false
  end
  if state == "unlisted" then
    return "Beast Training isn't listing this rank. Check the Filter in Blizzard's list.", false
  end
  if state == "blocked" then return "Beast Training says this isn't available for your pet.", false end
  return "You know this rank. Call a pet of this family to train it.", nil
end
