local _, ns = ...

-- Reads the pet and Blizzard's Beast Training window.
--
-- The game refuses BuyTrainerService from addons in that window, and writing to
-- any of the window's fields (or calling its Lua functions) makes its own Train
-- button fail too. So this file only ever reads. The clicks that pick a row and
-- press Train go through secure buttons in UI.lua, which act as the player's own
-- click on Blizzard's buttons.

ns.BEAST_TRAINING = 5149
local PET_TRAINER = Enum and Enum.TrainerType and Enum.TrainerType.Pet or 3
local PET_BANK = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet or 1

-- Calls a game function that may be missing; hidden ("secret") values become nil.
local function Read(fn, ...)
  if type(fn) ~= "function" then return nil end
  local function pack(ok, ...)
    if not ok then return nil end
    local a, b = ...
    if issecretvalue then
      if issecretvalue(a) then a = nil end
      if issecretvalue(b) then b = nil end
    end
    return a, b
  end
  return pack(pcall(fn, ...))
end

function ns.SpellName(id, fallback)
  return Read(C_Spell and C_Spell.GetSpellName, id) or fallback
end

function ns.SpellIcon(id, fallback)
  return Read(C_Spell and C_Spell.GetSpellTexture, id) or fallback
end

function ns.SkillName(skill) return ns.SpellName(skill.ranks[1].spell, skill.name) end

-- The beasts that teach a rank, by level, or nil for skills a pet trainer teaches.
-- Each is a row of Beasts.lua plus its zone's name in the player's language. A
-- zone the game doesn't know isn't in this version of it, and is left out.
local beasts = {}
function ns.Beasts(skill, rank)
  local rows = ns.TAUGHT_BY[skill.key] and ns.TAUGHT_BY[skill.key][rank]
  if not rows then return nil end
  if not beasts[rows] then
    local list = {}
    for _, r in ipairs(rows) do
      local zone = Read(C_Map and C_Map.GetAreaInfo, r[5])
      if zone then
        list[#list + 1] = { name = r[1], family = r[2], low = r[3], kind = r[8],
          levels = r[3] == r[4] and tostring(r[3]) or r[3] .. "-" .. r[4],
          zone = zone, spot = r[6] and r[6] .. ", " .. r[7] or nil,
          place = zone .. (r[6] and " " .. r[6] .. ", " .. r[7] or "") }
      end
    end
    beasts[rows] = list
  end
  return beasts[rows]
end

-- Hunters can't tame a beast above their own level.
function ns.CanTame(beast)
  local level = Read(UnitLevel, "player")
  return not level or level >= beast.low
end

-- The zone the player is in, in the player's language like the zones of ns.Beasts.
function ns.ZoneName()
  local zone = Read(GetRealZoneText)
  return zone ~= "" and zone or nil
end

-- The game's map of a zone, by the zone's name. nil if this version of the game has none.
local zoneMaps
local function ZoneMap(name)
  if not zoneMaps then
    local map = Read(C_Map and C_Map.GetBestMapForUnit, "player")
    local top
    while map and map > 0 do
      top = map
      local info = Read(C_Map.GetMapInfo, map)
      map = info and info.parentMapID
    end
    if not top then return nil end -- not known yet, or in a dungeon without a map
    zoneMaps = {}
    for _, info in ipairs(Read(C_Map.GetMapChildrenInfo, top, Enum.UIMapType.Zone, true) or {}) do
      zoneMaps[info.name] = zoneMaps[info.name] or info.mapID
    end
  end
  return zoneMaps[name]
end

-- A spot on a zone's map as a place in the world: its continent, and x and y in yards.
local function WorldPlace(map, spot)
  local continent, place = Read(C_Map.GetWorldPosFromMapPos, map, spot)
  if not (continent and place) then return nil end
  local x, y = Read(place.GetXY, place)
  if x and y then return continent, x, y end
end

local function PlayerPlace()
  local map = Read(C_Map and C_Map.GetBestMapForUnit, "player")
  local spot = map and Read(C_Map.GetPlayerMapPosition, map, "player")
  if spot then return WorldPlace(map, spot) end
end

-- A pet out of the game's stable list, as { number, name, level, family = our id }.
local function PetRow(info)
  return Read(function()
    for _, key in ipairs({ "petNumber", "name", "level", "familyName", "icon" }) do
      if issecretvalue and issecretvalue(info[key]) then return nil end
    end
    local family
    for _, f in ipairs(ns.FAMILIES) do
      -- The icon is the family's own, and the same in every language.
      if f.name == info.familyName or not family and f.icon == info.icon then family = f.id end
    end
    return { number = info.petNumber, name = info.name, level = info.level, family = family }
  end)
end

-- The pets in the stable. The game tells anywhere, as far as is known; in case it
-- doesn't, the last list is kept for this character. Pets only move at a stable master,
-- so an empty list is only believed there.
function ns.StabledPets()
  local list = {}
  for _, info in ipairs(Read(C_StableInfo and C_StableInfo.GetStabledPetList) or {}) do
    local row = info.slotID ~= 1 and PetRow(info)
    if row then list[#list + 1] = row end
  end
  if #list > 0 or Read(C_StableInfo and C_StableInfo.IsAtStableMaster) == true then ns.charDB.stabled = list end
  return ns.charDB.stabled or {}
end

-- The current pet, also while it's dismissed: the first slot is its own.
function ns.CurrentPet()
  local info = Read(C_StableInfo and C_StableInfo.GetStablePetInfo, 1)
  local pet = type(info) == "table" and info.petNumber and PetRow(info) or nil
  local family = ns.PetFamily()
  if family then -- it's out: the game tells for sure
    pet = pet or { name = Read(UnitName, "pet"), level = Read(UnitLevel, "pet") }
    pet.family = family.id
  end
  return pet
end

-- What the current pet eats, in the player's language, also while it's dismissed. nil if unknown.
function ns.PetDiet()
  local foods
  if ns.HasPet() then foods = Read(C_PetInfo and C_PetInfo.GetPetFoodTypes)
  elseif ns.CurrentPet() then foods = Read(C_StableInfo and C_StableInfo.GetStablePetFoodTypes, 1) end
  return type(foods) == "table" and foods[1] and foods or nil
end

-- The pet's experience: { level, now, need, capped }, or nil if unknown. A pet can't
-- outlevel its hunter: at the same level it gains nothing until the hunter levels up.
function ns.PetXP()
  if not ns.HasPet() then return nil end
  local level, mine = Read(UnitLevel, "pet"), Read(UnitLevel, "player")
  local now, need = Read(GetPetExperience)
  if not (level and now and need) then return nil end
  local capped = mine ~= nil and level >= mine
  if need <= 0 and not capped then return nil end
  return { level = level, now = now, need = need, capped = capped }
end

function ns.PetIsDead() return ns.HasPet() and Read(UnitIsDead, "pet") == true end

function ns.OnFlightPath() return Read(UnitOnTaxi, "player") == true end

-- The stable masters this player can use in the current zone: a list of { zone, name,
-- town, spot, distance }, closest first. If there are none, it's the ones of the zone with the closest
-- one on this continent, and the second return is false.
function ns.StableMasters()
  local here, others = {}, {}
  local zone = ns.ZoneName()
  local side = Read(UnitFactionGroup, "player") == "Horde" and "H" or "A"
  local continent, x, y = PlayerPlace()
  for _, r in ipairs(ns.STABLE_MASTERS) do
    local name = r[5]:find(side) and Read(C_Map and C_Map.GetAreaInfo, r[1])
    if name then
      local s = { zone = name, name = r[2], town = r[6] and Read(C_Map.GetAreaInfo, r[6]), spot = r[3] .. ", " .. r[4], distance = math.huge }
      local map = continent and ZoneMap(name)
      if map then
        local theirs, sx, sy = WorldPlace(map, CreateVector2D(r[3] / 100, r[4] / 100))
        if theirs == continent then s.distance = math.sqrt((sx - x) ^ 2 + (sy - y) ^ 2) end
      end
      if name == zone then here[#here + 1] = s
      elseif s.distance < math.huge then others[#others + 1] = s end
    end
  end
  local function Closer(a, b)
    if a.distance ~= b.distance then return a.distance < b.distance end
    return a.name < b.name
  end
  table.sort(here, Closer)
  if #here > 0 then return here, true end
  table.sort(others, Closer)
  local closest = {}
  for _, s in ipairs(others) do
    if s.zone == others[1].zone then closest[#closest + 1] = s end
  end
  return closest, false
end

-- Whether the hunter has learned a rank. The game tells by the learn spell. Ranks
-- seen in Beast Training or in the chat line are remembered on top of that, because
-- Sonic Blast's learn spells aren't known.
local function KnowsLearnSpell(key, rank)
  local spell = ns.SKILLS[key].ranks[rank].learn
  return spell and Read(IsPlayerSpell, spell) == true or false
end
ns.KnowsLearnSpell = KnowsLearnSpell

function ns.IsLearned(key, rank)
  local seen = ns.charDB.learned[key]
  return seen and seen[rank] or KnowsLearnSpell(key, rank)
end

function ns.RememberLearned(key, rank)
  local seen = ns.charDB.learned
  seen[key] = seen[key] or {}
  seen[key][rank] = true
end

function ns.IsPetTrainerOpen()
  local f = ClassTrainerFrame
  return f ~= nil and f:IsShown() and Read(C_Trainer and C_Trainer.GetTrainerType) == PET_TRAINER
end

function ns.IsHunter() return select(2, UnitClass("player")) == "HUNTER" end

function ns.HasPet() return Read(UnitExists, "pet") and true or false end

-- Tells pets apart. nil without a pet.
function ns.PetKey()
  local family = ns.PetFamily()
  return family and family.id .. " " .. (Read(UnitName, "pet") or "") or nil
end

function ns.PetFamily()
  if not ns.HasPet() then return nil end
  local name, id = Read(UnitCreatureFamily, "pet")
  if id and ns.familyById[id] then return ns.familyById[id], name end
  for _, f in ipairs(ns.FAMILIES) do
    if f.name == name then return f, name end
  end
  return nil, name
end

local function PetKnows(spell)
  if C_SpellBook and C_SpellBook.IsSpellKnown then
    return Read(C_SpellBook.IsSpellKnown, spell, PET_BANK) == true
  end
  return Read(IsSpellKnown, spell, true) == true
end

-- How the pet feels, or nil without a hunter pet.
--   mood    1 unhappy, 2 content, 3 happy
--   value   exact happiness out of max. Only for showing: the game may mark both
--           secret, and then comparing or calculating with them is an error.
--   rate    below 0 losing loyalty, above 0 gaining it
--   level   of loyalty, 1 to 6, if the stable data tells (the pet itself only has a name)
local HAPPINESS = Enum and Enum.PowerType and Enum.PowerType.Happiness or 27
local loyaltyLevels = {}
function ns.PetCare()
  if not (ns.HasPet() and C_PetInfo and C_PetInfo.GetPetHappiness) then return nil end
  local ok, mood, damage, rate = pcall(C_PetInfo.GetPetHappiness)
  local function Hidden(v) return issecretvalue and issecretvalue(v) end
  if not ok or Hidden(mood) or type(mood) ~= "number" or mood < 1 or mood > 3 then return nil end
  local care = { mood = mood, rate = 0 }
  if not Hidden(damage) then care.damage = damage end
  if not Hidden(rate) and type(rate) == "number" then care.rate = rate end
  local gotValue, value = pcall(UnitPower, "pet", HAPPINESS)
  local gotMax, max = pcall(UnitPowerMax, "pet", HAPPINESS)
  if gotValue and gotMax and (Hidden(max) or (type(max) == "number" and max > 0)) then
    care.value, care.max = value, max
  end
  local name = Read(C_PetInfo.GetPetLoyalty)
  if name and name ~= "" then
    care.loyalty = name
    if not loyaltyLevels[name] then
      local info = Read(C_StableInfo and C_StableInfo.GetStablePetInfo, 1) -- 1: the pet that's out
      if type(info) == "table" and Read(function() return info.loyaltyName == name end) then
        loyaltyLevels[name] = info.loyaltyLevel
      end
    end
    care.level = loyaltyLevels[name]
  end
  return care
end

-- The rank number out of "Rank 3", "Rang 3", ...
local function RankNumber(text)
  return type(text) == "string" and tonumber(text:match("%d+")) or nil
end

-- Skill and rank of one trainer row: by the spell in its tooltip, else by name.
local function Identify(index, name, rankText, names)
  local data = Read(C_TooltipInfo and C_TooltipInfo.GetTrainerService, index)
  local id = type(data) == "table" and data.id
  if id and not (issecretvalue and issecretvalue(id)) and ns.bySpell[id] then
    return ns.bySpell[id].key, ns.bySpell[id].rank
  end
  local key = name and names[name]
  if not key then return nil end
  return key, RankNumber(rankText) or (#ns.SKILLS[key].ranks == 1 and 1 or nil)
end

-- Rows of the open window: [key][rank], and by row number.
local function ReadRows()
  local listed, byIndex = {}, {}
  local names = {}
  for key, skill in pairs(ns.SKILLS) do names[ns.SkillName(skill)] = key end
  for i = 1, Read(GetNumTrainerServices) or 0 do
    local ok, name, status, _, level, rankText = pcall(GetTrainerServiceInfo, i)
    if ok and name then
      local key, rank = Identify(i, name, rankText, names)
      if key and rank then
        listed[key] = listed[key] or {}
        listed[key][rank] = { index = i, status = status, level = level, cost = Read(GetTrainerServiceCost, i) }
        byIndex[i] = { key = key, rank = rank }
      end
    end
  end
  return listed, byIndex
end

-- Everything the tree needs to know, for one family's tree.
function ns.ReadContext(family)
  local petFamily = ns.PetFamily()
  local ctx = { family = family, mine = petFamily ~= nil and petFamily == family, listed = {}, byIndex = {} }
  ctx.open = ctx.mine and ns.IsPetTrainerOpen()

  if ctx.open then
    ctx.listed, ctx.byIndex = ReadRows()
    -- Every rank in the list is one the hunter has learned: remember it.
    for key, ranks in pairs(ctx.listed) do
      for rank in pairs(ranks) do ns.RememberLearned(key, rank) end
    end
  end

  if ctx.mine then
    ctx.level = Read(UnitLevel, "pet")
    local total, used = Read(C_PetInfo and C_PetInfo.GetPetTrainingPoints)
    if total and used then ctx.total, ctx.free = total, math.max(total - used, 0) end
  end

  local ranks = {}
  function ctx.petRank(key)
    if not ranks[key] then
      ranks[key] = 0
      for rank, r in ipairs(ns.SKILLS[key].ranks) do
        if PetKnows(r.spell) then ranks[key] = rank end
      end
    end
    return ranks[key]
  end
  ctx.learned = ns.IsLearned
  return ctx
end

-- Blizzard's list button for a row, if it's scrolled into view. The list reuses
-- its buttons, so this is looked up again for every click.
function ns.RowButton(index)
  local box = ClassTrainerFrame and ClassTrainerFrame.ScrollBox
  local target = box and box.ScrollTarget
  if not target then return nil end
  for _, b in ipairs({ target:GetChildren() }) do
    if b.GetID and b:GetID() == index and b.selectedTex and b:IsVisible() then return b end
  end
  return nil
end

-- What Blizzard's own Train button would train right now.
function ns.BlizzardSelection(ctx)
  local f = ClassTrainerFrame
  local shown = f and f.selectedService
  if not shown then return nil end
  return ctx.byIndex[f.displayIndexToSkillIndex and f.displayIndexToSkillIndex[shown] or shown]
end
