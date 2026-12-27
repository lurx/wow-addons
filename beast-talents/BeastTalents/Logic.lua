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

-- The next rank of a skill for the pet, and whether it can be trained now: the
-- lowest one it doesn't have. Pets may skip ranks, so if that one is out of reach
-- (never learned, say) a higher one that can be trained goes first.
function ns.NextRank(skill, ctx)
  local have = ctx.mine and ctx.petRank(skill.key) or 0
  for rank = have + 1, #skill.ranks do
    if ns.RankState(skill, rank, ctx) == "ok" then return rank, true end
  end
  return math.min(have + 1, #skill.ranks), false
end

-- Training points the pet has spent on a branch. A rank's cost covers the ranks below it.
function ns.BranchPoints(branch, ctx)
  local spent = 0
  if not ctx.mine then return spent end
  for _, key in ipairs(branch.lanes) do
    local rank = ns.SKILLS[key].ranks[ctx.petRank(key)]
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
