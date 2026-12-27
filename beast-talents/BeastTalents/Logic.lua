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
--   planned  = ranks added in the tree but not trained yet: [key] = rank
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

-- Points left for a skill once everything else that's planned is paid for. Without a
-- key: once all of it is.
function ns.PointsLeft(ctx, key)
  local left = ctx.free
  if not left then return nil end
  for other, rank in pairs(ctx.planned or {}) do
    if other ~= key then left = left - ns.RankCost(ns.SKILLS[other], rank, ctx) end
  end
  return math.max(left, 0)
end

-- "has"       the pet has this rank (or a higher one)
-- "planned"   added in the tree, waiting for Train. A rank's cost covers the ranks
--             below it, so those are planned along with it.
-- "ok"        can be trained now
-- "unlearned" the hunter hasn't learned it yet
-- "level"     the pet's level is too low
-- "points"    not enough training points
-- "unlisted"  should be trainable, but Beast Training doesn't list it (filters)
-- "blocked"   Beast Training lists it as unavailable for a reason we don't know
-- "browse"    another family's tree: the hunter knows the rank, this pet can't use it
local function State(skill, rank, ctx)
  local learned = Row(ctx, skill.key, rank) ~= nil or ctx.learned(skill.key, rank)
  if not ctx.mine then return learned and "browse" or "unlearned" end
  if ctx.petRank(skill.key) >= rank then return "has" end
  if not learned then return "unlearned" end
  if ctx.level and ctx.level < ns.RankLevel(skill, rank, ctx) then return "level" end
  local points = ns.PointsLeft(ctx, skill.key)
  if points and points < ns.RankCost(skill, rank, ctx) then return "points" end
  if ctx.open then
    local row = Row(ctx, skill.key, rank)
    if not row then return "unlisted" end
    if row.status == "used" then return "has" end
    if row.status ~= "available" then return "blocked" end
  end
  return "ok"
end

function ns.RankState(skill, rank, ctx)
  local state = State(skill, rank, ctx)
  local planned = ctx.planned and ctx.planned[skill.key]
  if planned and state ~= "has" and (planned == rank or planned > rank and state == "ok") then return "planned" end
  return state
end

-- Whether a click may add this rank. It may replace another planned rank of its skill.
function ns.CanPlan(skill, rank, ctx) return State(skill, rank, ctx) == "ok" end

-- The next rank of a skill for the pet, and whether it can be trained now: the
-- lowest one it doesn't have. Pets may skip ranks, so if that one is out of reach
-- (never learned, say) a higher one that can be trained goes first.
function ns.NextRank(skill, ctx)
  local have = ctx.mine and ctx.petRank(skill.key) or 0
  for rank = have + 1, #skill.ranks do
    local state = ns.RankState(skill, rank, ctx)
    if state == "ok" or state == "planned" then return rank, true end
  end
  return math.min(have + 1, #skill.ranks), false
end

-- Training points the pet has spent on a branch, with what's planned. A rank's cost covers the ranks below it.
function ns.BranchPoints(branch, ctx)
  local spent = 0
  if not ctx.mine then return spent end
  for _, key in ipairs(branch.lanes) do
    local rank = ns.SKILLS[key].ranks[math.max(ctx.petRank(key), ctx.planned and ctx.planned[key] or 0)]
    if rank then spent = spent + rank.cost end
  end
  return spent
end

-- A sentence for a rank's state. good: true green, false red, nil neutral.
function ns.Explain(skill, rank, state, ctx)
  if state == "has" then return "Your pet has this rank.", nil end
  if state == "ok" then
    return "Click to add this rank.", true
  end
  if state == "planned" then
    local text = ctx.planned[skill.key] == rank and "Added." or "Comes with the higher rank you added."
    return text .. " Right-click to take it back." .. (ctx.open and " Train teaches it." or " Open Beast Training to train it."), true
  end
  if state == "unlearned" then
    if skill.wild then
      return "You haven't learned this rank. Tame a beast that has it and fight alongside it.", false
    end
    return "You haven't learned this rank. A pet trainer teaches it.", false
  end
  if state == "level" then return "Needs pet level " .. ns.RankLevel(skill, rank, ctx) .. ".", false end
  if state == "points" then
    return "Needs " .. ns.RankCost(skill, rank, ctx) .. " training points, your pet has "
      .. (ns.PointsLeft(ctx, skill.key) or 0) .. " left.", false
  end
  if state == "unlisted" then
    return "Beast Training isn't listing this rank. Check the Filter in Blizzard's list.", false
  end
  if state == "blocked" then return "Beast Training says this isn't available for your pet.", false end
  return "You know this rank. Call a pet of this family to train it.", nil
end
