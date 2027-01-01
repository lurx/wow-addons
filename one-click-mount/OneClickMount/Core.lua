local ADDON, ns = ...

local MACRO_NAME = "OneClickMount"
local BUTTON_NAME = "OneClickMountSecureButton"
local MACRO_LIMIT = 255

ns.MACRO_NAME = MACRO_NAME

-- Which game we're in. Forever (1.6x) and Classic Era (1.15) have no flying,
-- and no Undermine or Vashj'ir; mounts may be bag items there.
local INTERFACE = select(4, GetBuildInfo())
ns.CLASSIC_RULES = INTERFACE < 20000
ns.HAS_FLYING = not ns.CLASSIC_RULES
if INTERFACE >= 100000 then ns.GAME = "Retail"
elseif INTERFACE >= 16000 and INTERFACE < 20000 then ns.GAME = "Forever"
elseif INTERFACE < 20000 then ns.GAME = "Classic Era"
else ns.GAME = "Classic" end
-- Ahn'Qiraj isn't open in Forever yet, so its special-zone row is hidden there
-- and the AQ zone rule never fires. Set this to true for Forever once AQ opens.
ns.HAS_AQ = ns.GAME ~= "Forever"


-- Mount type IDs that can fly (steady flight and skyriding variants).
local FLYING_TYPES = {
  [247] = true, [248] = true, [398] = true, [402] = true, [407] = true,
  [424] = true, [436] = true, [437] = true, [444] = true,
}
-- Underwater-only mounts (Journal: Aquatic).
local AQUATIC_TYPES = { [231] = true, [232] = true, [254] = true }
-- Ground mounts (incl. water striders, AQ bugs, chauffeured).
local GROUND_TYPES = {
  [230] = true, [241] = true, [269] = true, [284] = true, [408] = true, [412] = true,
}
-- Spells allowed in the Flying row: Soar, Travel Form.
local FLIGHT_SPELLS = { [369536] = true, [783] = true }
-- Speed spells that are shapeshift forms (a second cast cancels them).
local FORM_SPELLS = { [2645] = true, [783] = true } -- Ghost Wolf, Travel Form

-- Location presets
local QIRAJI_TYPE = 241       -- Qiraji battle tanks
local AQ_INSTANCE = 531       -- Temple of Ahn'Qiraj
-- Black Qiraji Battle Tank (Resonating Crystal): a normal ground mount by
-- type, so it's allowed in the AQ rule by its spell ID.
local BLACK_QIRAJI_SPELL = 26656
local UNDERMINE_MAP = 2346    -- Undermine (zone map), backup check only
local RANDOM_FAVORITE_SPELL = 150544 -- the Journal's "Summon Random Favorite Mount"
local G99_SPELL = 1215279     -- G-99 Breakneck: Undermine's zone ability
local G99_QUEST = 86618       -- "License Not Required": unlocks it, per character
-- Vashj'ir and its three zones: Kelp'thar Forest, Abyssal Depths, Shimmering Expanse.
local VASHJIR_MAPS = { 203, 201, 204, 205 }
local VASHJIR_SEAHORSE_TYPE = 232
ns.MAX_CUSTOM = 5

-- Candidate spells per class, first known one wins. Both Retail and
-- Forever/Classic-era spell IDs are listed where they differ.
local CLASS_DEFAULTS = {
  SHAMAN      = { combat = { 2645 } },                 -- Ghost Wolf
  HUNTER      = { combat = { 186257, 5118 } },         -- Aspect of the Cheetah
  DRUID       = { combat = { 783 } },                  -- Travel Form
  PALADIN     = { combat = { 190784 } },               -- Divine Steed
  ROGUE       = { combat = { 2983 } },                 -- Sprint
  MONK        = { combat = { 115008, 109132 } },       -- Chi Torpedo / Roll
  MAGE        = { combat = { 212653, 1953 } },         -- Shimmer / Blink
  DEMONHUNTER = { combat = { 195072 } },               -- Fel Rush
  DEATHKNIGHT = { combat = { 48265, 212552 } },        -- Death's Advance / Wraith Walk
  EVOKER      = { combat = { 358267 } },               -- Hover
}

-- Which slots are shared across characters, which are per character.
ns.CHAR_ROWS = { combat = true }

---------------------------------------------------------------------------
-- Saved data
---------------------------------------------------------------------------
-- Where settings live. Shared (account-wide) by default; a character can
-- switch to its own copy ("<Name> only"). Combat / indoors is always per
-- character, since it depends on class.
local function DeepCopy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = DeepCopy(v) end
  return out
end

function ns.UsesOwnSettings()
  return OneClickMountCharDB and OneClickMountCharDB.useOwn == true
end

-- The settings table in use for this character (shared or its own).
function ns.Store()
  if ns.UsesOwnSettings() then
    OneClickMountCharDB.own = OneClickMountCharDB.own or {}
    return OneClickMountCharDB.own
  end
  return OneClickMountDB
end

-- Switch this character between shared settings and its own copy. The first
-- switch copies the shared setup; later switches keep the existing copy.
function ns.SetUseOwnSettings(on)
  if on and not OneClickMountCharDB.own then
    local shared = OneClickMountDB
    OneClickMountCharDB.own = {
      slots = DeepCopy(shared.slots),
      disabled = DeepCopy(shared.disabled),
      locations = DeepCopy(shared.locations),
      flyingDismount = shared.flyingDismount,
    }
  end
  OneClickMountCharDB.useOwn = on and true or false
end

function ns.Slots(key)
  local db = ns.CHAR_ROWS[key] and OneClickMountCharDB or ns.Store()
  db.slots = db.slots or {}
  db.slots[key] = db.slots[key] or {}
  return db.slots[key]
end

local function RowDB(key)
  return ns.CHAR_ROWS[key] and OneClickMountCharDB or ns.Store()
end

-- Option: let a click dismount you while flying (off by default).
function ns.AllowFlyingDismount()
  return OneClickMountDB and ns.Store().flyingDismount == true
end

function ns.SetAllowFlyingDismount(on)
  ns.Store().flyingDismount = on and true or false
end

function ns.IsEnabled(key)
  local db = RowDB(key)
  return not (db.disabled and db.disabled[key])
end

function ns.SetEnabled(key, on)
  local db = RowDB(key)
  db.disabled = db.disabled or {}
  db.disabled[key] = (not on) or nil
end

-- Same mount/spell/item?
local function EntryKey(e) return tostring(e.kind) .. ":" .. tostring(e.id) end

-- Index of an existing copy of e in list (ignoring skipIndex), or nil.
function ns.FindEntry(list, e, skipIndex)
  local k = EntryKey(e)
  for i, x in ipairs(list) do
    if i ~= skipIndex and EntryKey(x) == k then return i end
  end
end

-- Remove repeats from a row, keeping the first copy.
function ns.Dedupe(list)
  local seen, i = {}, 1
  while i <= #list do
    local k = EntryKey(list[i])
    if seen[k] then table.remove(list, i) else seen[k] = true; i = i + 1 end
  end
end

local function DedupeAll()
  for _, key in ipairs({ "flying", "ground", "combat", "shift", "ctrl", "alt" }) do
    ns.Dedupe(ns.Slots(key))
  end
  local L = ns.LocDB and ns.LocDB()
  if L then
    ns.Dedupe(L.presets.aq.slots)
    for _, rule in ipairs(L.custom) do ns.Dedupe(rule.slots or {}) end
  end
end

local function InitDB()
  OneClickMountDB = OneClickMountDB or {}
  OneClickMountCharDB = OneClickMountCharDB or {}
end

---------------------------------------------------------------------------
-- API wrappers (work on both modern Retail and Forever clients)
---------------------------------------------------------------------------
local function SpellName(id)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function SpellIcon(id)
  if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
  if GetSpellTexture then return GetSpellTexture(id) end
end

-- Instant cast (no cast bar) right now, with your talents. Mount spells never
-- count. Used to let modifier spells fire straight from a mount.
local function IsInstantSpell(id)
  if not id then return false end
  if C_MountJournal and C_MountJournal.GetMountFromSpell
      and C_MountJournal.GetMountFromSpell(id) then return false end
  local castTime
  if C_Spell and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(id)
    castTime = info and info.castTime
  elseif GetSpellInfo then
    castTime = select(4, GetSpellInfo(id))
  end
  return castTime == 0
end
ns.IsInstantSpell = IsInstantSpell

local function Known(id)
  if IsPlayerSpell and IsPlayerSpell(id) then return true end
  if IsSpellKnown and IsSpellKnown(id) then return true end
  return false
end

ns.PLAYER_CLASS = select(2, UnitClass("player"))

-- Item API: newer clients moved these into C_Item and dropped the globals.
local IsEquipped = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
local EquipItem = (C_Item and C_Item.EquipItemByName) or EquipItemByName
ns.IsEquipped, ns.EquipItem = IsEquipped, EquipItem

local function HasItem(id)
  local n = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(id))
    or (GetItemCount and GetItemCount(id)) or 0
  if n > 0 then return true end
  if IsEquipped and IsEquipped(id) then return true end
  if PlayerHasToy and PlayerHasToy(id) then return true end
  return false
end

-- Does this character have this entry? Settings are shared across characters,
-- so a row can hold another class's spell (Ghost Wolf, Blink), an item this
-- character doesn't carry, or a mount it can't ride. Those stay saved for the
-- characters that have them, but are hidden here and never go in the macro.
-- A spell counts if it's known, or if a character of this class added it
-- (so Blink stays on a mage whose talents replace it with Shimmer).
function ns.ForChar(e)
  if not e then return false end
  if e.kind == "spell" then
    return Known(e.id) or (e.class ~= nil and e.class == ns.PLAYER_CLASS)
  elseif e.kind == "item" then
    return HasItem(e.id)
  elseif e.kind == "mount" then
    if not (C_MountJournal and C_MountJournal.GetMountInfoByID) then return true end
    return (ns.MountForChar(e.id)) and true or false
  end
  return true
end

function ns.MountInfo(id)
  if not (id and C_MountJournal and C_MountJournal.GetMountInfoByID) then return end
  local name, spellID, icon, _, _, _, isFavorite, _, _, shouldHide, isCollected =
    C_MountJournal.GetMountInfoByID(id)
  return name, spellID, icon, isFavorite, shouldHide, isCollected
end

-- Returns castName, icon, spellID for a stored entry.
function ns.EntryInfo(e)
  if not e then return end
  if e.kind == "mount" then
    local name, spellID, icon = ns.MountInfo(e.id)
    if not name then return end
    return (spellID and SpellName(spellID)) or name, icon, spellID
  elseif e.kind == "spell" then
    local name = SpellName(e.id)
    if not name then return end
    return name, SpellIcon(e.id), e.id
  elseif e.kind == "randomfav" then
    local name = SpellName(RANDOM_FAVORITE_SPELL) or "Random favorite mount"
    return name, SpellIcon(RANDOM_FAVORITE_SPELL) or "Interface\\Icons\\inv_horse3saddle008_brown",
      RANDOM_FAVORITE_SPELL
  elseif e.kind == "item" then
    local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.id))
      or (GetItemIcon and GetItemIcon(e.id))
    return e.name or ("item:" .. e.id), icon
  end
end

---------------------------------------------------------------------------
-- Picking what goes in the macro
---------------------------------------------------------------------------
-- "flying", "ground", "aquatic" or "unknown" (plus the raw type ID).
function ns.MountCategory(id)
  if not (C_MountJournal and C_MountJournal.GetMountInfoExtraByID) then return "unknown" end
  local _, _, _, _, typeID = C_MountJournal.GetMountInfoExtraByID(id)
  if FLYING_TYPES[typeID] then return "flying", typeID end
  if AQUATIC_TYPES[typeID] then return "aquatic", typeID end
  if GROUND_TYPES[typeID] then return "ground", typeID end
  return "unknown", typeID
end

-- Can this character ride it at all? Second value: usable right now.
function ns.MountForChar(id)
  if not (C_MountJournal and C_MountJournal.GetMountInfoByID) then return false end
  local name, _, _, _, isUsable, _, _, isFactionSpecific, faction, shouldHide, isCollected =
    C_MountJournal.GetMountInfoByID(id)
  if not name or not isCollected or shouldHide then return false end
  if isFactionSpecific and faction ~= nil then
    local mine = (UnitFactionGroup("player") == "Horde") and 0 or 1
    if faction ~= mine then return false end
  end
  return true, isUsable and true or false
end

-- Does an entry belong in a row? Returns ok, message.
function ns.IsQirajiTank(id)
  local _, typeID = ns.MountCategory(id)
  if typeID == QIRAJI_TYPE then return true end
  local _, spellID = ns.MountInfo(id)
  return spellID == BLACK_QIRAJI_SPELL
end

function ns.Accepts(rowKey, e)
  if rowKey == "loc:aq" and ns.CLASSIC_RULES and e.kind == "item" then
    return true -- tanks can be bag items (Qiraji Resonating Crystals) there
  end
  if rowKey == "loc:aq" then
    if e.kind == "mount" and ns.IsQirajiTank(e.id) then return true end
    return false, "Only Qiraji battle tanks (and the Black Qiraji) work in AQ."
  end
  if rowKey == "loc:undermine" then
    if e.kind == "mount" then
      local cat, typeID = ns.MountCategory(e.id)
      if cat == "ground" then return true end
      if cat == "unknown" then
        return true, "Couldn't tell this mount's type (" .. tostring(typeID) .. "), so it was accepted."
      end
    end
    return false, "Undermine only takes ground mounts."
  end
  if rowKey == "loc:vashjir" then
    if e.kind == "mount" then
      local cat, typeID = ns.MountCategory(e.id)
      if cat == "aquatic" then return true end
      if cat == "unknown" then
        return true, "Couldn't tell this mount's type (" .. tostring(typeID) .. "), so it was accepted."
      end
    end
    return false, "Only underwater mounts work in Vashj'ir's row."
  end
  if rowKey == "gear" then
    local gear = ns.IsRidingGear(e)
    if gear or gear == nil then return true end -- nil: still loading, judge it later
    return false, "Only gear that raises mount speed goes here."
  end
  if rowKey ~= "flying" and rowKey ~= "ground" then return true end
  if e.kind == "randomfav" then return true end
  if rowKey == "ground" and ns.CLASSIC_RULES and e.kind == "item" then
    return true -- mounts can be bag items there
  end
  if e.kind == "mount" then
    local cat, typeID = ns.MountCategory(e.id)
    if cat == rowKey then return true end
    if cat == "unknown" then
      return true, "Couldn't tell this mount's type (" .. tostring(typeID) .. "), so it was accepted."
    end
    return false, (rowKey == "flying") and "That mount can't fly." or "That's not a ground mount."
  end
  if rowKey == "flying" and e.kind == "spell" and FLIGHT_SPELLS[e.id] then return true end
  return false, (rowKey == "flying") and "Flying only takes flying mounts or flight forms."
    or "Ground only takes ground mounts."
end

-- Random entry from a row, skipping what this character can't use.
-- Prefers what's usable right here; falls back to anything the character
-- can ride, so being indoors at rebuild time never empties a row.
local RandomFavorite, RandomAnyFavorite -- defined below

-- "Random favorite" in a row is resolved to a real mount when the macro is
-- built: a flying favorite in Flying, any favorite elsewhere.
local function Resolve(e, rowKey)
  if e and e.kind == "randomfav" then
    if rowKey == "flying" then return RandomFavorite(true) end
    return RandomAnyFavorite()
  end
  return e
end

local function Pick(list, rowKey)
  local now, ok = {}, {}
  for _, e in ipairs(list) do
    if ns.EntryInfo(e) and (not rowKey or ns.Accepts(rowKey, e))
      and (e.kind == "mount" or ns.ForChar(e))
      and not (e.kind == "item" and ns.IsRidingGear(e)) then -- riding gear is worn, not used
      local valid, usableNow = true, true
      if e.kind == "mount" then valid, usableNow = ns.MountForChar(e.id) end
      if valid then
        ok[#ok + 1] = e
        if usableNow then now[#now + 1] = e end
      end
    end
  end
  local pool = (#now > 0) and now or ok
  if #pool == 0 then return end
  return Resolve(pool[math.random(#pool)], rowKey)
end

RandomAnyFavorite = function()
  if not (C_MountJournal and C_MountJournal.GetMountIDs) then return end
  local now, any = {}, {}
  for _, id in ipairs(C_MountJournal.GetMountIDs()) do
    local name, _, _, isFav = ns.MountInfo(id)
    local valid, usableNow = ns.MountForChar(id)
    if name and isFav and valid then
      any[#any + 1] = id
      if usableNow then now[#now + 1] = id end
    end
  end
  local pool = (#now > 0) and now or any
  if #pool == 0 then return end
  return { kind = "mount", id = pool[math.random(#pool)], auto = true }
end

RandomFavorite = function(wantFlying)
  if not (C_MountJournal and C_MountJournal.GetMountIDs) then return end
  local want = wantFlying and "flying" or "ground"
  local fitsNow, fits, anyNow, any = {}, {}, {}, {}
  for _, id in ipairs(C_MountJournal.GetMountIDs()) do
    local name, _, _, isFav = ns.MountInfo(id)
    local valid, usableNow = ns.MountForChar(id)
    if name and isFav and valid then
      any[#any + 1] = id
      if usableNow then anyNow[#anyNow + 1] = id end
      if ns.MountCategory(id) == want then
        fits[#fits + 1] = id
        if usableNow then fitsNow[#fitsNow + 1] = id end
      end
    end
  end
  local pool = (#fitsNow > 0 and fitsNow) or (#fits > 0 and fits)
  if not pool and not wantFlying then pool = (#anyNow > 0 and anyNow) or (#any > 0 and any) end
  if not pool then return end
  return { kind = "mount", id = pool[math.random(#pool)], auto = true }
end

---------------------------------------------------------------------------
-- Locations
---------------------------------------------------------------------------
function ns.LocDB()
  local store = ns.Store()
  store.locations = store.locations or {}
  local L = store.locations
  L.presets = L.presets or {}
  L.presets.aq = L.presets.aq or { enabled = true, slots = {} }
  L.presets.aq.slots = L.presets.aq.slots or {}
  L.presets.undermine = L.presets.undermine or { enabled = true }
  L.presets.undermine.slots = L.presets.undermine.slots or {}
  L.presets.vashjir = L.presets.vashjir or { enabled = true, slots = {} }
  L.presets.vashjir.slots = L.presets.vashjir.slots or {}
  L.custom = L.custom or {}
  return L
end

-- Set of the current map and all its parents, so a zone rule also applies
-- inside that zone's buildings and caves.
local function MapChain()
  local chain = {}
  local id = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local guard = 0
  while id and id > 0 and guard < 12 do
    chain[id] = true
    local info = C_Map.GetMapInfo(id)
    id = info and info.parentMapID
    guard = guard + 1
  end
  return chain
end

-- The map to store for "Add current zone": climbs out of buildings (micro
-- and orphan maps) up to the zone or dungeon you're in.
function ns.CurrentZone()
  local id = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local guard = 0
  while id and guard < 12 do
    local info = C_Map.GetMapInfo(id)
    if not info then return end
    if (info.mapType or 0) <= 4 or not info.parentMapID or info.parentMapID == 0 then
      return id, info.name
    end
    id = info.parentMapID
    guard = guard + 1
  end
end

-- Name of the special zone you're in, if any.
function ns.SpecialZoneHere()
  local here = ns.LocationHere()
  if here.aq then return "Ahn'Qiraj" end
  if here.undermine then return "Undermine" end
  if here.vashjir then return "Vashj'ir" end
end

-- Does a zone rule cover where you are? A rule is one zone (mapID) or a
-- group of zones (mapIDs, e.g. "Desert zones").
function ns.RuleCovers(rule, chain)
  if rule.mapIDs then
    for _, id in ipairs(rule.mapIDs) do
      if chain[id] then return true end
    end
    return false
  end
  return chain[rule.mapID] and true or false
end

-- Is there already a rule for exactly this zone, or this group?
function ns.HasZoneRule(id, name)
  for _, r in ipairs(ns.LocDB().custom) do
    if id and r.mapID == id then return true end
    if name and r.mapIDs and r.name == name then return true end
  end
  return false
end

-- Add a rule for one zone (ids = { mapID }) or a group of zones.
function ns.AddZoneRule(ids, name)
  local L = ns.LocDB()
  if #ids == 0 then return false, "No zones to add." end
  local single = #ids == 1 and ids[1] or nil
  if ns.HasZoneRule(single, (not single) and name or nil) then
    return false, name .. " already has a rule."
  end
  if #L.custom >= ns.MAX_CUSTOM then
    return false, "You can have up to " .. ns.MAX_CUSTOM .. " zone rules."
  end
  if single then
    table.insert(L.custom, { mapID = single, name = name, enabled = true, slots = {} })
  else
    table.insert(L.custom, { mapIDs = ids, name = name, enabled = true, slots = {} })
  end
  return true
end

function ns.AddCurrentZone()
  local special = ns.SpecialZoneHere()
  if special then return false, special .. " is already a special zone." end
  local id, name = ns.CurrentZone()
  if not id then return false, "Couldn't read your current zone." end
  return ns.AddZoneRule({ id }, name)
end

-- Every continent and its zones, alphabetically (for the Add zone menu).
local function ByName(a, b) return a.name < b.name end
function ns.ContinentZones()
  if not (C_Map and C_Map.GetMapChildrenInfo and Enum and Enum.UIMapType) then return {} end
  -- Climb from where you are to the top map (the world), then list its continents.
  local top = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local guard = 0
  while top and guard < 12 do
    local info = C_Map.GetMapInfo(top)
    if not info or not info.parentMapID or info.parentMapID == 0 then break end
    top = info.parentMapID
    guard = guard + 1
  end
  local out = {}
  if not top then return out end
  local seen = {}
  for _, c in ipairs(C_Map.GetMapChildrenInfo(top, Enum.UIMapType.Continent, true) or {}) do
    if not seen[c.mapID] then
      seen[c.mapID] = true
      local zones = {}
      for _, z in ipairs(C_Map.GetMapChildrenInfo(c.mapID, Enum.UIMapType.Zone) or {}) do
        if z.name and z.name ~= "" then zones[#zones + 1] = { id = z.mapID, name = z.name } end
      end
      if #zones > 0 then
        table.sort(zones, ByName)
        out[#out + 1] = { id = c.mapID, name = c.name, zones = zones }
      end
    end
  end
  table.sort(out, ByName)
  return out
end

-- Zones by biome, from Wowhead's Forever biome guide (open-world zones and
-- cities; dungeons are left out). Matched by English zone name, so zones not
-- in the game you're playing are skipped. Volcanic has no confirmed zones yet.
-- https://www.wowhead.com/forever/guide/biomes-overview-guide
local BIOMES = {
  { "Desert", { "Badlands", "Blasted Lands", "The Barrens", "Desolace", "Durotar", "Gates of Ahn'Qiraj",
    "Orgrimmar", "Silithus", "Tanaris", "Thousand Needles" } },
  { "Forest and Grassland", { "Arathi Highlands", "Booty Bay", "Dun Morogh", "Duskwood",
    "Eastern Plaguelands", "Elwynn Forest", "Hillsbrad Foothills", "The Hinterlands", "Loch Modan",
    "Redridge Mountains", "Riverglades", "Silverpine Forest", "Stormwind City", "Stranglethorn Vale",
    "Swamp of Sorrows", "Tirisfal Glades", "Western Plaguelands", "Westfall", "Wetlands",
    "Ashenvale", "Azshara", "Darkshore", "Darnassus", "Dustwallow Marsh", "Felwood", "Feralas",
    "Moonglade", "Mount Hyjal", "Mulgore", "Shen'dralas", "Stonetalon Mountains", "Teldrassil",
    "Thalanaar", "Un'Goro Crater", "Winterspring", "Zephras Isle", "Darkspear Islands" } },
  { "Marsh and Swamp", { "Riverglades", "Swamp of Sorrows", "Wetlands", "Darkshore",
    "Dustwallow Marsh", "Feralas", "Un'Goro Crater" } },
  { "Wasteland", { "Badlands", "Blasted Lands", "Burning Steppes", "Deadwind Pass",
    "Eastern Plaguelands", "Searing Gorge", "Silverpine Forest", "Tirisfal Glades", "Undercity",
    "Western Plaguelands", "Westfall", "The Barrens", "Desolace", "Durotar", "Felwood", "Orgrimmar",
    "Shen'dralas", "Silithus", "Tanaris" } },
  { "Snowy", { "Alterac Mountains", "Dun Morogh", "Winterspring" } },
  { "Mountainous", { "Alterac Mountains", "Arathi Highlands", "Badlands", "Blackrock Mountain",
    "Burning Steppes", "Deadwind Pass", "Dun Morogh", "Hillsbrad Foothills", "The Hinterlands",
    "Loch Modan", "Redridge Mountains", "Searing Gorge", "Stranglethorn Vale", "Azshara", "The Barrens",
    "Mount Hyjal", "Mulgore", "Stonetalon Mountains", "Thousand Needles", "Thunder Bluff",
    "Winterspring", "Zephras Isle" } },
  { "Haunted", { "Deadwind Pass", "Duskwood", "Eastern Plaguelands", "Silverpine Forest",
    "Swamp of Sorrows", "Tirisfal Glades", "Undercity", "Western Plaguelands", "Felwood",
    "Shen'dralas" } },
  { "Cavernous", { "Ironforge", "Undercity" } },
  { "Stronghold or City", { "Blackrock Mountain", "Booty Bay", "Ironforge", "Stormwind City",
    "Undercity", "Darnassus", "Everlook", "Gadgetzan", "Gates of Ahn'Qiraj", "Orgrimmar",
    "Thunder Bluff" } },
  { "Volcanic", {} },
}
-- Retail adds every expansion's zones on top of the list above. Wowhead has
-- no biome guide for Retail, so these are sorted by how each zone looks.
-- Special zones (Undermine, Vashj'ir, AQ) are left out on purpose.
local RETAIL_BIOMES = {
  ["Desert"] = { "Uldum", "Vol'dun", "K'aresh" },
  ["Forest and Grassland"] = { "Terokkar Forest", "Nagrand", "Grizzly Hills", "Howling Fjord",
    "Sholazar Basin", "Crystalsong Forest", "Twilight Highlands", "The Jade Forest",
    "Valley of the Four Winds", "Krasarang Wilds", "Vale of Eternal Blossoms", "Timeless Isle",
    "Gorgrond", "Talador", "Spires of Arak", "Tanaan Jungle", "Azsuna", "Val'sharah", "Highmountain",
    "Suramar", "Eredath", "Tiragarde Sound", "Drustvar", "Stormsong Valley", "Zuldazar", "Bastion",
    "Ardenweald", "Ohn'ahran Plains", "Emerald Dream", "Isle of Dorn", "Hallowfall",
    "Eversong Woods", "Zul'Aman", "Harandar" },
  ["Marsh and Swamp"] = { "Zangarmarsh", "Sholazar Basin", "Krasarang Wilds", "Dread Wastes",
    "Nazmir", "Tanaan Jungle" },
  ["Wasteland"] = { "Hellfire Peninsula", "Netherstorm", "Shadowmoon Valley", "Blade's Edge Mountains",
    "Dragonblight", "Icecrown", "Dread Wastes", "Townlong Steppes", "Broken Shore", "Krokuun",
    "Antoran Wastes", "Maldraxxus", "The Maw", "Korthia", "Zereth Mortis", "Voidstorm" },
  ["Snowy"] = { "Borean Tundra", "Dragonblight", "Icecrown", "The Storm Peaks", "Wintergrasp",
    "Kun-Lai Summit", "Frostfire Ridge", "Stormheim", "The Azure Span" },
  ["Mountainous"] = { "Blade's Edge Mountains", "The Storm Peaks", "Twilight Highlands",
    "Kun-Lai Summit", "Gorgrond", "Frostfire Ridge", "Highmountain", "Stormheim", "Drustvar",
    "Thaldraszus", "The Waking Shores", "Isle of Dorn", "Zul'Aman" },
  ["Haunted"] = { "Icecrown", "Drustvar", "Revendreth", "Maldraxxus", "The Maw" },
  ["Cavernous"] = { "Deepholm", "Zaralek Cavern", "The Ringing Deeps", "Azj-Kahet" },
  ["Stronghold or City"] = { "Shattrath City", "Dalaran", "Boralus", "Dazar'alor", "Oribos",
    "Valdrakken", "Dornogal", "Silvermoon City" },
  ["Volcanic"] = { "Searing Gorge", "Burning Steppes", "Blackrock Mountain", "Un'Goro Crater",
    "Shadowmoon Valley", "The Waking Shores" },
}

function ns.BiomeZones(continents)
  -- Several zones share a name (Nagrand, Shadowmoon Valley), so keep them all.
  local byName = {}
  for _, c in ipairs(continents or ns.ContinentZones()) do
    for _, z in ipairs(c.zones) do
      byName[z.name] = byName[z.name] or {}
      table.insert(byName[z.name], { id = z.id, name = z.name, continent = c.name })
    end
  end
  local out = {}
  for _, b in ipairs(BIOMES) do
    local names = { unpack(b[2]) }
    if ns.GAME ~= "Forever" then
      for _, n in ipairs(RETAIL_BIOMES[b[1]] or {}) do names[#names + 1] = n end
    end
    local zones, seen = {}, {}
    for _, n in ipairs(names) do
      local list = byName[n] or {}
      for _, z in ipairs(list) do
        if not seen[z.id] then
          seen[z.id] = true
          local label = #list > 1 and (z.name .. " (" .. z.continent .. ")") or z.name
          zones[#zones + 1] = { id = z.id, name = label }
        end
      end
    end
    if #zones > 0 then
      table.sort(zones, ByName)
      out[#out + 1] = { name = b[1], zones = zones }
    end
  end
  return out
end

-- The G-99 is a zone ability in Undermine, not a Journal mount. The rule is
-- on whenever the game says that ability is active.
-- Works anywhere: has this character finished the unlock quest?
-- (The account-wide flag isn't enough; it's per character in practice.)
function ns.G99Unlocked()
  return C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
    and C_QuestLog.IsQuestFlaggedCompleted(G99_QUEST) or false
end

function ns.G99Active()
  if C_ZoneAbility and C_ZoneAbility.GetActiveAbilities then
    for _, a in ipairs(C_ZoneAbility.GetActiveAbilities() or {}) do
      if a.spellID == G99_SPELL then return true end
    end
  end
  return false
end

local function RandomTank()
  if not (C_MountJournal and C_MountJournal.GetMountIDs) then return end
  local pool = {}
  for _, id in ipairs(C_MountJournal.GetMountIDs()) do
    if ns.MountForChar(id) and ns.IsQirajiTank(id) then pool[#pool + 1] = id end
  end
  if #pool == 0 then return end
  return { kind = "mount", id = pool[math.random(#pool)], auto = true }
end

local function InVashjir(chain)
  for _, id in ipairs(VASHJIR_MAPS) do
    if chain[id] then return true end
  end
end

-- Underwater pick for Vashj'ir: prefers the Vashj'ir seahorse, then any
-- underwater mount you own.
local function RandomAquatic()
  if not (C_MountJournal and C_MountJournal.GetMountIDs) then return end
  local seahorse, aquatic = {}, {}
  for _, id in ipairs(C_MountJournal.GetMountIDs()) do
    if ns.MountForChar(id) then
      local cat, typeID = ns.MountCategory(id)
      if typeID == VASHJIR_SEAHORSE_TYPE then seahorse[#seahorse + 1] = id
      elseif cat == "aquatic" then aquatic[#aquatic + 1] = id end
    end
  end
  local pool = (#seahorse > 0) and seahorse or aquatic
  if #pool == 0 then return end
  return { kind = "mount", id = pool[math.random(#pool)], auto = true }
end

-- Swimming-only pick (Vashj'ir). Doesn't replace your normal rules on land.
function ns.SwimPick()
  local L = ns.LocDB()
  if ns.CLASSIC_RULES or not L.presets.vashjir.enabled or not InVashjir(MapChain()) then return end
  return Pick(L.presets.vashjir.slots, "loc:vashjir") or RandomAquatic()
end

-- Which location rule applies right here, and what it picks.
-- Returns entry, ruleKey ("aq", "undermine", "custom:N").
function ns.LocationPick()
  local L = ns.LocDB()
  local instanceID = select(8, GetInstanceInfo())
  if ns.HAS_AQ and L.presets.aq.enabled and instanceID == AQ_INSTANCE then
    local e = Pick(L.presets.aq.slots, "loc:aq") or RandomTank()
    if e then return e, "aq" end
  end
  local chain = MapChain()
  if not ns.CLASSIC_RULES and L.presets.undermine.enabled and (ns.G99Active() or chain[UNDERMINE_MAP]) then
    -- Your own ground mounts here replace the G-99; empty row = G-99.
    local e = Pick(L.presets.undermine.slots, "loc:undermine")
    if e then return e, "undermine" end
    if ns.G99Active() then return { kind = "spell", id = G99_SPELL }, "undermine" end
  end
  for i, rule in ipairs(L.custom) do
    if rule.enabled ~= false and ns.RuleCovers(rule, chain) then
      local e = Pick(rule.slots or {})
      if e then return e, "custom:" .. i end
    end
  end
end

-- Which rule's zone you're standing in, even if it has nothing to pick.
function ns.LocationHere()
  local L = ns.LocDB()
  local here = {}
  if ns.HAS_AQ and select(8, GetInstanceInfo()) == AQ_INSTANCE then here.aq = true end
  local chain = MapChain()
  if not ns.CLASSIC_RULES then
    if chain[UNDERMINE_MAP] or ns.G99Active() then here.undermine = true end
    if InVashjir(chain) then here.vashjir = true end
  end
  for i, rule in ipairs(L.custom) do
    if ns.RuleCovers(rule, chain) then here["custom:" .. i] = true end
  end
  return here
end

function ns.ClassDefault(key)
  local _, class = UnitClass("player")
  local list = CLASS_DEFAULTS[class] and CLASS_DEFAULTS[class][key]
  if not list then return end
  for _, id in ipairs(list) do
    if Known(id) then return { kind = "spell", id = id, auto = true } end
  end
end

-- A clause is { cond, name }; they're joined (and merged) in BuildBody.
local function Clause(cond, e)
  local name = e and ns.EntryInfo(e)
  if not name then return end
  return { cond, name }
end

-- "[a]X;[b]X" -> "[a][b]X": adjacent clauses casting the same thing share one
-- name, which keeps the macro under WoW's 255-character limit. Safe because
-- clauses are tried in order and the merged one sits in the same place.
-- An unconditional clause ("") can't be merged into, since it matches anything.
local function JoinClauses(list)
  local merged = {}
  for _, cl in ipairs(list) do
    local last = merged[#merged]
    if last and last[2] == cl[2] and last[1] ~= "" and cl[1] ~= "" then
      last[1] = last[1] .. cl[1]
    elseif last and last[2] == cl[2] and cl[1] == "" then
      last[1] = "" -- the later unconditional one covers the earlier
    else
      merged[#merged + 1] = { cl[1], cl[2] }
    end
  end
  local out = {}
  for i, cl in ipairs(merged) do out[i] = cl[1] .. cl[2] end
  return table.concat(out, ";")
end

-- True when we're outdoors, not mounted or in combat, and none of the mounts
-- we'd pick can be summoned here. Only judged on real mounts; spells (G-99,
-- Soar) and items are taken as usable.
function ns.NoMountHere(...)
  if InCombatLockdown() or IsMounted() or IsIndoors() then return false end
  if IsSwimming and IsSwimming() then return false end
  local sawMount = false
  for i = 1, select("#", ...) do
    local e = select(i, ...)
    if e then
      if e.kind ~= "mount" then return false end
      local _, usableNow = ns.MountForChar(e.id)
      if usableNow then return false end
      sawMount = true
    end
  end
  return sawMount
end

-- The mount you're riding right now, as an entry (nil if none found).
function ns.ActiveMountEntry()
  if not (C_MountJournal and C_MountJournal.GetMountIDs) then return end
  for _, id in ipairs(C_MountJournal.GetMountIDs()) do
    local _, _, _, isActive = C_MountJournal.GetMountInfoByID(id)
    if isActive then return { kind = "mount", id = id } end
  end
end

-- Can this character ride yet? A known riding skill spell, or (for games
-- whose riding works differently) any collected mount being usable outdoors.
-- Once true it stays true for the session.
local RIDING_SPELLS = { 33388, 33391, 34090, 34091, 90265 } -- Apprentice .. Master Riding
local canRide = false
function ns.CanRide()
  if canRide then return true end
  for _, id in ipairs(RIDING_SPELLS) do
    if IsPlayerSpell and IsPlayerSpell(id) then canRide = true return true end
  end
  if C_MountJournal and C_MountJournal.GetMountIDs and not IsIndoors()
      and not InCombatLockdown() and not IsMounted() then
    for _, id in ipairs(C_MountJournal.GetMountIDs()) do
      local name, _, _, _, isUsable, _, _, _, _, hide, collected = C_MountJournal.GetMountInfoByID(id)
      if name and collected and not hide and isUsable then canRide = true return true end
    end
  end
  return false
end

function ns.BuildBody()
  local clauses = {}
  local function add(c) if c then clauses[#clauses + 1] = c end end

  local on = ns.IsEnabled
  -- Each /cast line starts with an empty "[mounted];" clause: when mounted it
  -- matches first and casts nothing, so no other clause needs "nomounted".
  local speed = on("combat") and (Pick(ns.Slots("combat")) or ns.ClassDefault("combat")) or nil
  -- [form]: already in Ghost Wolf / Travel Form -> casting it again cancels it.
  -- Only for spells that ARE forms: Paladin auras, Warrior stances, Shadowform
  -- etc. also count as [form], and would make the speed spell fire everywhere.
  local COMBAT = "[combat][indoors]"
  if speed and speed.kind == "spell" and FORM_SPELLS[speed.id] then
    COMBAT = "[form][combat][indoors]"
  end
  if speed then add(Clause(COMBAT, speed)) end

  -- Instant modifier spells (Ghost Wolf with talents, Blink...) also work
  -- while mounted: casting one dismounts you and casts it in one click.
  -- Cast-time spells, mounts and items stay blocked while mounted.
  local mountedMods = {}
  for _, m in ipairs({ "shift", "ctrl", "alt" }) do
    if on(m) then
      local e = Pick(ns.Slots(m))
      add(Clause("[mod:" .. m .. "]", e))
      if e and e.kind == "spell" and IsInstantSpell(e.id) then
        mountedMods[#mountedMods + 1] = Clause("[mounted,mod:" .. m .. "]", e)
      end
    end
  end

  -- A location rule replaces Flying/Ground here; modifiers and combat still win.
  -- Vashj'ir: underwater mount while swimming, normal rules otherwise.
  local swim = ns.SwimPick()
  if swim then add(Clause("[swimming]", swim)) end
  ns.swimActive = swim and true or false

  local loc, locKey = ns.LocationPick()
  ns.activeLocation = locKey
  local fly, ground
  local riding = ns.CanRide()
  if not loc and riding then
    fly = ns.HAS_FLYING and on("flying") and (Pick(ns.Slots("flying"), "flying") or RandomFavorite(true)) or nil
    ground = riding and on("ground") and (Pick(ns.Slots("ground"), "ground") or RandomFavorite(false)) or nil
  end

  -- Outdoors but no mounting allowed (the Trading Post, Lorewalking areas...):
  -- there's no macro condition for that, so check whether the mounts we'd use
  -- are usable right here, and use the class speed spell instead if none are.
  ns.noMountHere = speed and ns.NoMountHere(loc, fly, ground) or false
  -- What the watcher below re-tests (same test, same entries).
  ns.watch = { loc or false, fly or false, ground or false }
  ns.hasSpeed = speed and true or false
  if ns.noMountHere then
    add(Clause("", speed))
  elseif loc then
    add(Clause("", loc))
  elseif ground then
    add(Clause("[flyable]", fly))
    add(Clause("", ground))
  elseif fly then
    -- No ground rule: the flying mount is used everywhere (it runs on the ground too).
    add(Clause("", fly))
  elseif speed then
    -- No mount at all (can't ride yet, or every mount row is off/empty): the
    -- speed spell is what the button does, and what its icon shows.
    add(Clause("", speed))
  end

  -- When something is already active, a click ends it:
  --   in a vehicle: leave it (and cast nothing)
  --   flying: nothing at all (no mid-air dismount)
  --   mounted: cast the mount you're riding, which dismounts you (casting a
  --     different mount would swap to it) and shows its icon
  --   in a form (Ghost Wolf, Travel Form...): cast it again, which cancels it
  -- [canexitvehicle]: a bare /leavevehicle says "You can't do that right now"
  -- on Forever when you aren't in a vehicle.
  local lines = { "/leavevehicle [canexitvehicle]" }
  local riding = IsMounted() and ns.ActiveMountEntry() or nil
  local default = riding or loc or ground or fly
  local defaultName = default and ns.EntryInfo(default)
  -- Mid-air clicks do nothing, unless the player allowed dismounting while
  -- flying (glides, fall-damage achievements).
  local airDrop = ns.HAS_FLYING and ns.AllowFlyingDismount()
  local head = airDrop and "" or "[flying];"
  -- Order while mounted: instant modifier spells first, then the plain
  -- "[mounted]" clause that dismounts (or does nothing).
  table.insert(clauses, 1, { "[mounted]", defaultName or "" })
  for i = #mountedMods, 1, -1 do table.insert(clauses, 1, mountedMods[i]) end
  if not defaultName then
    lines[#lines + 1] = airDrop and "/dismount [mounted]" or "/dismount [mounted,noflying]"
  end
  if #clauses > 0 then lines[#lines + 1] = "/cast " .. head .. JoinClauses(clauses) end


  local preview = loc or (IsFlyableArea and IsFlyableArea() and fly) or ground or fly or speed
  local _, icon = ns.EntryInfo(preview)
  return table.concat(lines, "\n"), icon
end

---------------------------------------------------------------------------
-- Writing the macro (never in combat)
---------------------------------------------------------------------------
local secure = CreateFrame("Button", BUTTON_NAME, UIParent, "SecureActionButtonTemplate")
secure:SetAttribute("type", "macro")
secure:RegisterForClicks("AnyUp", "AnyDown")
secure:Hide()

ns.pending = false
ns.macrosReady = false
ns.lastBody = ""
ns.previewIcon = nil

function ns.Rebuild()
  if not ns.macrosReady then return end
  if InCombatLockdown() then
    ns.pending = true
    ns.SetStatus("Changes apply after combat")
    return
  end
  ns.pending = false
  DedupeAll()

  local actions, icon = ns.BuildBody()
  ns.previewIcon = icon
  ns.lastBody = actions

  local body = "#showtooltip\n" .. actions
  local macroIcon = 134400 -- question mark = dynamic icon from #showtooltip
  ns.lastLength = #body
  ns.usedClick = #body > MACRO_LIMIT
  if ns.usedClick then
    -- Too long for a macro: run it from our own secure button instead.
    secure:SetAttribute("macrotext", actions)
    local down = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")
    body = "/click " .. BUTTON_NAME .. " LeftButton" .. (down and " 1" or "")
    macroIcon = icon or "inv_horse3saddle008_brown"
  end

  local idx = GetMacroIndexByName(MACRO_NAME)
  if idx == 0 then
    -- Just try: the character macro limit differs between game versions
    -- (Forever allows more than 18), so counting against a fixed number
    -- wrongly reported "full". Only a failed create means it's really full.
    pcall(CreateMacro, MACRO_NAME, macroIcon, body, true)
    if GetMacroIndexByName(MACRO_NAME) == 0 then
      local msg = "Your character macro slots are full. Free one up and reload."
      -- Say it once per session in chat; the window's status keeps showing it.
      if ns.macroFullWarned then
        ns.statusText, ns.statusError = msg, true
        if ns.UpdateStatus then ns.UpdateStatus() end
      else
        ns.macroFullWarned = true
        ns.SetStatus(msg, true)
      end
      return
    end
  else
    local _, _, current = GetMacroInfo(idx)
    if current ~= body then EditMacro(idx, MACRO_NAME, macroIcon, body) end
  end
  ns.SetStatus("Macro up to date")
  if ns.RefreshUI then ns.RefreshUI() end
end

local queued = false
function ns.QueueRebuild()
  if queued then return end
  queued = true
  C_Timer.After(0.3, function()
    queued = false
    ns.Rebuild()
  end)
end

function ns.PickupButton()
  if InCombatLockdown() then return end
  ns.Rebuild()
  local idx = GetMacroIndexByName(MACRO_NAME)
  if idx > 0 then PickupMacro(idx) end
end

---------------------------------------------------------------------------
-- Status (UI hooks this)
---------------------------------------------------------------------------
function ns.SetStatus(text, isError)
  ns.statusText, ns.statusError = text, isError
  if ns.UpdateStatus then ns.UpdateStatus() end
  if isError then print("|cffff6060One-Click Mount:|r " .. text) end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
local function Reg(name) pcall(ev.RegisterEvent, ev, name) end

for _, name in ipairs({
  "ADDON_LOADED", "PLAYER_ENTERING_WORLD", "UPDATE_MACROS",
  "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
  "SPELLS_CHANGED", "PLAYER_SPECIALIZATION_CHANGED", "PLAYER_TALENT_UPDATE",
  "TRAIT_CONFIG_UPDATED", "NEW_MOUNT_ADDED", "COMPANION_UPDATE",
  "PLAYER_MOUNT_DISPLAY_CHANGED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED",
  "ZONE_CHANGED_INDOORS", "CVAR_UPDATE", "PLAYER_CONTROL_GAINED",
  "MOUNT_JOURNAL_USABILITY_CHANGED", "CHARACTER_POINTS_CHANGED",
}) do Reg(name) end

local function MarkReady()
  if ns.macrosReady then return end
  ns.macrosReady = true
  ns.Rebuild()
end

ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 == ADDON then InitDB() end
  elseif event == "UPDATE_MACROS" then
    MarkReady() -- first fire means the server has sent our macros
  elseif event == "PLAYER_ENTERING_WORLD" then
    C_Timer.After(3, MarkReady)
    ns.QueueRebuild()
  elseif event == "PLAYER_REGEN_DISABLED" then
    if ns.OnCombatStart then ns.OnCombatStart() end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if ns.pending then ns.Rebuild() end
    if ns.OnCombatEnd then ns.OnCombatEnd() end
  elseif event == "PLAYER_MOUNT_DISPLAY_CHANGED" then
    ns.QueueRebuild() -- mounted: learn the ridden mount; dismounted: re-roll random picks
  elseif event == "CVAR_UPDATE" then
    if arg1 == "ActionButtonUseKeyDown" then ns.QueueRebuild() end
  elseif event == "ZONE_CHANGED_NEW_AREA" or event == "ZONE_CHANGED"
      or event == "ZONE_CHANGED_INDOORS" then
    ns.QueueRebuild()
    -- Zone abilities (like the G-99) and mount usability can update a moment
    -- after arriving, so check again shortly.
    C_Timer.After(1.5, ns.QueueRebuild)
  else
    ns.QueueRebuild()
  end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
SLASH_ONECLICKMOUNT1 = "/ocm"
SLASH_ONECLICKMOUNT2 = "/oneclickmount"
SlashCmdList.ONECLICKMOUNT = function(msg)
  msg = (msg or ""):lower()
  if msg == "font" then
    if ns.DebugFont then ns.DebugFont() end
    return
  end
  if msg == "gear" then
    if ns.DebugGear then ns.DebugGear() end
    return
  end
  if msg == "gearlog" or msg:match("^gearlog ") then
    if ns.ShowGearLog then ns.ShowGearLog(msg:match("^gearlog%s+(.+)$")) end
    return
  end
  if msg == "gear trace" then
    ns.gearTrace = not ns.gearTrace
    print("|cff66ccffOne-Click Mount:|r riding gear trace " .. (ns.gearTrace and "on" or "off") .. ".")
    return
  end
  if msg == "eui" then
    if EllesmereUI and EllesmereUI.OpenPlugin and EllesmereUI.OpenPlugin(ADDON) then return end
    print("|cff66ccffOne-Click Mount:|r EllesmereUI isn't loaded.")
    return
  end
  if msg == "debug" then
    print(("|cff66ccffOne-Click Mount macro|r (%d/%d chars%s):"):format(
      ns.lastLength or 0, MACRO_LIMIT, ns.usedClick and ", too long: using /click fallback" or ""))
    for line in (ns.lastBody or ""):gmatch("[^\n]+") do print("  " .. line) end
    if ns.noMountHere then print("  (mounting looks blocked here: using your speed spell)") end
    return
  end
  ns.Toggle()
end

---------------------------------------------------------------------------
-- No-mount areas (the Trading Post, Lorewalking spots) are often invisible
-- boundaries that fire no zone event. So, out of combat, check twice a second
-- whether the mounts the button uses are still usable here, and rebuild
-- only when that answer flips. Up to three lookups per tick, no collection scan.
---------------------------------------------------------------------------
C_Timer.NewTicker(0.5, function()
  if not ns.macrosReady or not ns.hasSpeed or not ns.watch then return end
  if InCombatLockdown() then return end
  local w = ns.watch
  local blocked = ns.NoMountHere(w[1] or nil, w[2] or nil, w[3] or nil) and true or false
  if blocked ~= (ns.noMountHere and true or false) then ns.QueueRebuild() end
end)

---------------------------------------------------------------------------
-- Riding accessories (Forever / Classic Era): gear that raises mount speed
-- (Carrot on a Stick, The Desert Rose, spurred boots, Riding Skill gloves...)
-- is put on as soon as you're on a mount (the game refuses gear changes
-- mid-cast) and taken off when you dismount, and whatever was in those slots
-- goes back. Works however you mount (button, Mount Journal...).
--
-- Which gear: the Riding accessories row on the General tab, plus any riding
-- gear dropped into the zone rule you're standing in. Zone gear goes on first,
-- then the General row fills the slots that are left.
---------------------------------------------------------------------------
local function ItemCount(id)
  if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id) end
  return GetItemCount and GetItemCount(id) or 0
end

-- Tooltip text that marks riding gear (lower case).
local GEAR_TEXT = { "mount speed", "while mounted", "mounted speed", "mounted movement", "riding skill" }

local scanTip
local function TooltipLines(e)
  local out = {}
  if C_TooltipInfo then
    local data = e.link and C_TooltipInfo.GetHyperlink and C_TooltipInfo.GetHyperlink(e.link)
      or C_TooltipInfo.GetItemByID and C_TooltipInfo.GetItemByID(e.id)
    if data and data.lines then
      for _, line in ipairs(data.lines) do
        if line.leftText then out[#out + 1] = line.leftText end
      end
      return out
    end
  end
  scanTip = scanTip or CreateFrame("GameTooltip", "OneClickMountScanTip", nil, "GameTooltipTemplate")
  scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
  scanTip:SetHyperlink(e.link or ("item:" .. e.id))
  for i = 1, scanTip:NumLines() do
    local fs = _G["OneClickMountScanTipTextLeft" .. i]
    local t = fs and fs:GetText()
    if t then out[#out + 1] = t end
  end
  scanTip:Hide()
  return out
end

local gearCache = {}
-- Riding gear we know about, accepted without reading the tooltip.
local KNOWN_GEAR = {
  [11122] = true,  -- Carrot on a Stick
  [25653] = true,  -- Riding Crop
  [274648] = true, -- The Desert Rose
}
-- Is this entry gear that raises mount speed? (Cached once the item loads.)
function ns.IsRidingGear(e)
  if not e or e.kind ~= "item" or not e.id then return false end
  local key = e.link or e.id
  if KNOWN_GEAR[e.id] or gearCache[key] then return true end
  -- Until the game has loaded the item, its tooltip is only "Retrieving item
  -- information". Don't judge (or cache) it yet: ask for it, and say "not yet".
  local loaded = C_Item and C_Item.IsItemDataCachedByID and C_Item.IsItemDataCachedByID(e.id)
  if loaded == nil then loaded = GetItemInfo and GetItemInfo(e.id) ~= nil end
  if not loaded then
    if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(e.id) end
    return nil
  end
  local lines = TooltipLines(e)
  if #lines == 0 then return nil end
  local yes = false
  for _, t in ipairs(lines) do
    local l = t:lower()
    for _, pat in ipairs(GEAR_TEXT) do
      if l:find(pat, 1, true) then yes = true break end
    end
    if yes then break end
  end
  -- Only a "yes" is remembered. Right after login the game can hand back a
  -- tooltip that's still missing its Equip: lines, so a "no" is checked again
  -- next time instead of sticking for the whole session.
  if yes then gearCache[key] = true end
  return yes
end

-- An entry as dropped: keep the exact item link only when the speed comes from
-- this copy (spurs or an enchant), not from the item itself.
function ns.GearEntry(id, link, name)
  local e = { kind = "item", id = id, name = name }
  if ns.IsRidingGear(e) then return e end
  if link then
    local withLink = { kind = "item", id = id, name = name, link = link }
    if ns.IsRidingGear(withLink) then return withLink end
  end
end

function ns.GearEnabled()
  if not OneClickMountDB then return false end
  ns.GearSlots() -- carries over the old Carrot on a Stick switch
  return ns.IsEnabled("gear")
end

-- The General row starts with Carrot on a Stick, as the old switch did.
function ns.GearSlots()
  local db = ns.Store()
  local list = ns.Slots("gear")
  if not db.gearSeeded then
    db.gearSeeded = true
    if #list == 0 then list[1] = { kind = "item", id = 11122, name = "Carrot on a Stick" } end
    if db.carrot == false then ns.SetEnabled("gear", false) end -- the old switch was off
    db.carrot = nil
  end
  return list
end

-- Inventory slots an item can go in (first is preferred).
local SLOTS_FOR = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
  INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 },
  INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
  INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 12, 11 }, INVTYPE_TRINKET = { 14, 13 },
  INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16 }, INVTYPE_2HWEAPON = { 16 },
  INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_SHIELD = { 17 },
  INVTYPE_HOLDABLE = { 17 }, INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 },
}

local function EquipLoc(id)
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if instant then
    local loc = select(4, instant(id))
    if loc and loc ~= "" then return loc end
  end
  if C_Item and C_Item.GetItemInfo then return select(9, C_Item.GetItemInfo(id)) end
  return GetItemInfo and select(9, GetItemInfo(id))
end

-- Is this exact entry worn in that slot?
local function WornIn(e, slot)
  if GetInventoryItemID("player", slot) ~= e.id then return false end
  if not e.link then return true end
  return GetInventoryItemLink("player", slot) == e.link
end

local function Owned(e)
  if e.link then
    for slot = 1, 19 do if WornIn(e, slot) then return true end end
    return ItemCount(e.id) > 0 -- can't see enchants in bags cheaply: trust the id
  end
  return ItemCount(e.id) > 0 or (ns.IsEquipped and ns.IsEquipped(e.id)) or false
end

-- The gear to wear here, in order: this zone's rule first, then General.
function ns.WantedGear()
  local out, seen = {}, {}
  local function addFrom(list)
    for _, e in ipairs(list or {}) do
      local key = e.link or e.id
      if e.kind == "item" and not seen[key] and ns.IsRidingGear(e) and Owned(e) then
        seen[key] = true
        out[#out + 1] = e
      end
    end
  end
  local L = ns.LocDB()
  local here = ns.LocationHere()
  for i, rule in ipairs(L.custom) do
    if rule.enabled ~= false and here["custom:" .. i] then addFrom(rule.slots) end
  end
  if ns.GearEnabled() then addFrom(ns.GearSlots()) end
  return out
end

-- Anything in your bags for the General row? (Locks the row's switch if not.)
function ns.HasCarrot()
  for _, e in ipairs(ns.GearSlots()) do
    if ns.IsRidingGear(e) and Owned(e) then return true end
  end
  return false
end

-- /ocm gear: what the riding gear swap sees (for troubleshooting).
function ns.DebugGear()
  local p = function(...) print("|cff66ccffOCM gear:|r", ...) end
  p("enabled:", tostring(ns.GearEnabled()), " equip API:", ns.EquipItem and "ok" or "MISSING",
    " mount lookup:", (C_MountJournal and C_MountJournal.GetMountFromSpell) and "ok" or "MISSING")
  for i, e in ipairs(ns.GearSlots()) do
    p(i, e.name or e.id, "gear:", tostring(ns.IsRidingGear(e)), "owned:", tostring(Owned(e)),
      "slot type:", tostring(EquipLoc(e.id)))
    if not ns.IsRidingGear(e) then
      for _, t in ipairs(TooltipLines(e)) do p("    tooltip:", t) end
    end
  end
  local wanted = ns.WantedGear()
  p("would wear here:", #wanted)
  for _, e in ipairs(wanted) do p("  ", e.name or e.id) end
end

local function IsMountSpell(spellID)
  return spellID and C_MountJournal and C_MountJournal.GetMountFromSpell
    and C_MountJournal.GetMountFromSpell(spellID) ~= nil
end

-- What we changed: [slot] = { item = id we put on, link = what was there or false }
local function Swaps()
  local db = OneClickMountCharDB
  if db.carrotSwap then -- from the trinket-only version
    db.gearSwap = db.gearSwap or {}
    db.gearSwap[db.carrotSwap.slot] = { item = db.carrotSwap.item or 11122, link = db.carrotSwap.link }
    db.carrotSwap = nil
  end
  db.gearSwap = db.gearSwap or {}
  return db.gearSwap
end

-- Where a piece sits in your bags (bag, slot), so it can go back there.
local function FindInBags(e)
  local C = C_Container
  if not (C and C.GetContainerNumSlots and C.GetContainerItemID) then return end
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for i = 1, C.GetContainerNumSlots(bag) or 0 do
      if C.GetContainerItemID(bag, i) == e.id
        and (not e.link or (C.GetContainerItemLink and C.GetContainerItemLink(bag, i) == e.link)) then
        return bag, i
      end
    end
  end
end

-- A flight path counts as mounted, but riding gear doesn't speed it up.
local function OnTaxi() return UnitOnTaxi and UnitOnTaxi("player") end

---------------------------------------------------------------------------
-- Riding gear log. Every mount, dismount, form change, flight path, combat
-- change and gear swap is written to OneClickMountCharDB.gearLog, so it
-- survives /reload and logout. /ocm gearlog shows it, /ocm gearlog clear
-- empties it. Kept to the newest GEARLOG_MAX lines.
---------------------------------------------------------------------------
local GEARLOG_MAX = 500
local lastGearAction = 0

local function ItemName(idOrLink)
  if not idOrLink then return "empty" end
  local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local name = info and info(idOrLink)
  if not name and C_Item and C_Item.GetItemNameByID and type(idOrLink) == "number" then
    name = C_Item.GetItemNameByID(idOrLink)
  end
  return (name or tostring(idOrLink))
end

local function SlotText(slot)
  return ItemName(GetInventoryItemID("player", slot))
end

-- The state worth knowing at each line: mounted, taxi, form, combat, casting,
-- and what's in both trinket slots plus any slot we swapped.
local function GearState()
  local form = GetShapeshiftForm and GetShapeshiftForm() or 0
  local cast = (UnitCastingInfo and UnitCastingInfo("player")) or (UnitChannelInfo and UnitChannelInfo("player"))
  local parts = {
    "mounted=" .. tostring(IsMounted() and true or false),
    "taxi=" .. tostring(OnTaxi() and true or false),
    "form=" .. tostring(form),
    "combat=" .. tostring(InCombatLockdown() and true or false),
  }
  if UnitAffectingCombat and UnitAffectingCombat("player") then parts[#parts + 1] = "inCombatFlag" end
  if cast then parts[#parts + 1] = "casting=" .. tostring(cast) end
  local slots = { [13] = true, [14] = true }
  local swaps = OneClickMountCharDB and OneClickMountCharDB.gearSwap
  if swaps then for slot in pairs(swaps) do slots[slot] = true end end
  local list = {}
  for slot in pairs(slots) do list[#list + 1] = slot end
  table.sort(list)
  for _, slot in ipairs(list) do parts[#parts + 1] = ("s%d=%s"):format(slot, SlotText(slot)) end
  if swaps and next(swaps) then
    local sw = {}
    for slot, w in pairs(swaps) do
      sw[#sw + 1] = ("%d:%s<-%s"):format(slot, ItemName(w.item), w.link and ItemName(w.link) or "empty")
    end
    table.sort(sw)
    parts[#parts + 1] = "swaps{" .. table.concat(sw, ",") .. "}"
  end
  return table.concat(parts, " ")
end

-- Off by default; the Debug switch on the General tab (or /ocm gearlog on)
-- turns it on for all your characters, and it stays on across reloads.
function ns.GearLogEnabled() return OneClickMountDB and OneClickMountDB.gearLogOn and true or false end
function ns.SetGearLogEnabled(v)
  if not OneClickMountDB then return end
  OneClickMountDB.gearLogOn = v and true or nil
  if v then ns.GearLog("log started") end
end

function ns.GearLog(what, withState)
  if not ns.CLASSIC_RULES or not OneClickMountCharDB then return end
  if not ns.GearLogEnabled() then return end
  local log = OneClickMountCharDB.gearLog
  if type(log) ~= "table" then log = {}; OneClickMountCharDB.gearLog = log end
  local line = ("%s +%.1f %s"):format(date("%m-%d %H:%M:%S"), GetTime() % 1000, what)
  if withState ~= false then line = line .. " | " .. GearState() end
  log[#log + 1] = line
  while #log > GEARLOG_MAX do table.remove(log, 1) end
  if ns.gearTrace then print("|cff66ccffOCM gear:|r " .. line) end
end
local GearLog = ns.GearLog

-- A second later, did the slot end up holding what we asked for?
local function VerifyLater(slot, wantID, why)
  C_Timer.After(1, function()
    local now = GetInventoryItemID("player", slot)
    GearLog(("verify %s slot %d: want %s, has %s -> %s"):format(why, slot, ItemName(wantID), ItemName(now),
      (now == wantID) and "OK" or "MISMATCH"))
  end)
end

function ns.ShowGearLog(arg)
  local log = OneClickMountCharDB and OneClickMountCharDB.gearLog or {}
  if arg == "on" or arg == "off" then
    ns.SetGearLogEnabled(arg == "on")
    print("|cff66ccffOne-Click Mount:|r riding gear log " .. arg .. ".")
    if ns.RefreshUI then ns.RefreshUI() end
    return
  end
  if arg == "clear" then
    if OneClickMountCharDB then OneClickMountCharDB.gearLog = {} end
    print("|cff66ccffOne-Click Mount:|r riding gear log cleared.")
    return
  end
  local n = tonumber(arg) or 40
  print(("|cff66ccffOne-Click Mount:|r riding gear log (%s), last %d of %d lines (all of it is in the SavedVariables file):")
    :format(ns.GearLogEnabled() and "on" or "off: turn it on under Debug, or /ocm gearlog on", math.min(n, #log), #log))
  for i = math.max(1, #log - n + 1), #log do print(log[i]) end
end

local function PutGearOn()
  if not ns.CLASSIC_RULES then return end
  if InCombatLockdown() then GearLog("put on: skipped, in combat") return end
  if OnTaxi() then GearLog("put on: skipped, flight path") return end
  local wanted = ns.WantedGear()
  if #wanted == 0 then GearLog("put on: nothing to wear here") return end
  local swaps = Swaps()
  local used = {}
  -- Gear already worn keeps its slot.
  for _, e in ipairs(wanted) do
    for slot = 1, 19 do
      if WornIn(e, slot) then
        e._worn = slot; used[slot] = true
        if swaps[slot] then swaps[slot].tries = nil end
        GearLog(("put on: %s already worn in slot %d"):format(ItemName(e.id), slot), false)
        break
      end
    end
  end
  for _, e in ipairs(wanted) do
    if e._worn then
      e._worn = nil
    else
      local slots = SLOTS_FOR[EquipLoc(e.id) or ""]
      if not slots then GearLog(("put on: %s has no slot type (%s)"):format(ItemName(e.id), tostring(EquipLoc(e.id))), false) end
      for _, slot in ipairs(slots or {}) do
        if not used[slot] then
          used[slot] = true
          if swaps[slot] then swaps[slot].tries = nil end
          if not swaps[slot] then
            local bag, bagSlot = FindInBags(e)
            swaps[slot] = { item = e.id, link = GetInventoryItemLink("player", slot) or false,
              bag = bag, bagSlot = bagSlot }
          else
            swaps[slot].item = e.id
          end
          GearLog(("put on: %s -> slot %d (was %s, comes back from %s)"):format(ItemName(e.id), slot,
            SlotText(slot), swaps[slot].link and "slot item" or
            (swaps[slot].bag and ("bag %d/%d"):format(swaps[slot].bag, swaps[slot].bagSlot or 0) or "unknown bag")))
          lastGearAction = GetTime()
          ns.EquipItem(e.link or e.id, slot)
          VerifyLater(slot, e.id, "put on")
          break
        end
      end
    end
  end
end

-- Put back what was there (out of combat only; otherwise after combat).
--
-- The game refuses gear changes while you're casting ("You can't do that
-- right now"), and dismounting by casting is common: opening a chest, picking
-- a herb, skinning, pulling with a spell. So:
--   * while a cast is running, wait for it to end, then try;
--   * a swap is only forgotten once the slot really changed, and a refused
--     change is tried again (up to MAX_TRIES per dismount).
local MAX_TRIES = 5
local restorePending, retryQueued, waitingForCast = false, false, false
local TakeGearOff

local function Busy()
  return (UnitCastingInfo and UnitCastingInfo("player")) or (UnitChannelInfo and UnitChannelInfo("player"))
end

local function RetryTakeOff(delay)
  if retryQueued then return end
  retryQueued = true
  C_Timer.After(delay, function()
    retryQueued = false
    TakeGearOff()
  end)
end

-- Your usual gear per slot, learned whenever you equip something that isn't
-- riding gear while on foot. Used to rescue riding gear that was left on
-- with no swap to undo (from the old version, or a lost swap).
local function NormalGear()
  local db = OneClickMountCharDB
  db.normalGear = type(db.normalGear) == "table" and db.normalGear or {}
  return db.normalGear
end

-- true / false, or nil while the item's details are still loading.
local function IsRidingGearIn(slot)
  local id = GetInventoryItemID("player", slot)
  if not id then return false end
  local a = ns.IsRidingGear({ kind = "item", id = id, link = GetInventoryItemLink("player", slot) })
  local b = ns.IsRidingGear({ kind = "item", id = id })
  if a or b then return true end
  if a == nil or b == nil then return nil end
  return false
end

function ns.LearnNormalGear(slot)
  if not OneClickMountCharDB or not ns.CLASSIC_RULES then return end
  if IsMounted() or Swaps()[slot] then return end
  local id = GetInventoryItemID("player", slot)
  if not id or IsRidingGearIn(slot) ~= false then return end -- riding gear, or not sure yet
  local link = GetInventoryItemLink("player", slot)
  if NormalGear()[slot] ~= link then
    NormalGear()[slot] = link
    GearLog(("learned usual gear: slot %d = %s"):format(slot, ItemName(link)), false)
  end
end

-- Riding gear worn on foot with no swap to undo, while your usual piece for
-- that slot is in your bags: treat it as a swap so it comes off.
local function AdoptStranded(swaps)
  local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  for slot, link in pairs(NormalGear()) do
    if not swaps[slot] and IsRidingGearIn(slot) then
      local normalID = instant and instant(link)
      if normalID and normalID ~= GetInventoryItemID("player", slot)
        and ItemCount(normalID) > 0 and not (ns.IsEquipped and ns.IsEquipped(normalID)) then
        swaps[slot] = { item = GetInventoryItemID("player", slot), link = link }
        GearLog(("take off: %s was left on in slot %d: putting %s back"):format(
          SlotText(slot), slot, ItemName(link)), false)
      end
    end
  end
end

-- One second after an attempt: done, or try again?
local function CheckRestore(slot)
  C_Timer.After(1, function()
    local swaps = OneClickMountCharDB and Swaps()
    local swap = swaps and swaps[slot]
    if not swap then return end
    local now = GetInventoryItemID("player", slot)
    if now ~= swap.item then
      swaps[slot] = nil
      GearLog(("verify take off slot %d: now %s -> OK"):format(slot, ItemName(now)))
      return
    end
    if IsMounted() and not OnTaxi() then return end -- mounted again: next dismount
    GearLog(("verify take off slot %d: still %s -> MISMATCH (try %d of %d)"):format(
      slot, ItemName(now), swap.tries or 0, MAX_TRIES))
    if (swap.tries or 0) < MAX_TRIES then
      RetryTakeOff(0.5)
    else
      GearLog(("take off: gave up on slot %d for now; will try again on the next dismount"):format(slot), false)
    end
  end)
end

local function RestoreSlot(slot, swap)
  lastGearAction = GetTime()
  swap.tries = (swap.tries or 0) + 1
  if swap.link then
    GearLog(("take off: slot %d %s -> back to %s (try %d)"):format(slot, ItemName(swap.item),
      ItemName(swap.link), swap.tries), false)
    ns.EquipItem(swap.link, slot)
  else
    GearLog(("take off: slot %d %s -> bag (was empty) (try %d)"):format(slot, ItemName(swap.item), swap.tries), false)
    -- The slot was empty: put the piece back in the bag slot it came
    -- from, or else the first bag with room (the backpack may be full).
    PickupInventoryItem(slot)
    local C = C_Container
    local placed = false
    if swap.bag and swap.bagSlot and C and C.GetContainerItemID and C.PickupContainerItem
      and not C.GetContainerItemID(swap.bag, swap.bagSlot) then
      C.PickupContainerItem(swap.bag, swap.bagSlot)
      placed = true
    end
    for bag = 0, (NUM_BAG_SLOTS or 4) do
      if placed then break end
      local free = C and C.GetContainerNumFreeSlots and C.GetContainerNumFreeSlots(bag)
        or (GetContainerNumFreeSlots and GetContainerNumFreeSlots(bag)) or 0
      if free > 0 then
        if bag == 0 then
          PutItemInBackpack()
        else
          local inv = C and C.ContainerIDToInventoryID and C.ContainerIDToInventoryID(bag)
            or (ContainerIDToInventoryID and ContainerIDToInventoryID(bag))
          if inv then PutItemInBag(inv) end
        end
        placed = true
        break
      end
    end
    if not placed then
      ClearCursor() -- no room anywhere: it stays on
      GearLog(("take off: no bag room for %s, it stays on"):format(ItemName(swap.item)), false)
    end
  end
  CheckRestore(slot)
end

TakeGearOff = function()
  if not OneClickMountCharDB or not ns.CLASSIC_RULES then return end
  if IsMounted() and not OnTaxi() then
    if next(Swaps()) then GearLog("take off: skipped, still mounted") end
    return
  end
  local swaps = Swaps()
  AdoptStranded(swaps)
  if not next(swaps) then return end
  if InCombatLockdown() then
    if not restorePending then GearLog("take off: in combat, waiting for combat to end") end
    restorePending = true
    return
  end
  restorePending = false
  local busy = Busy()
  if busy then
    if not waitingForCast then GearLog(("take off: waiting for %s to finish"):format(tostring(busy))) end
    waitingForCast = true
    RetryTakeOff(0.5) -- also retried as soon as the cast ends (see the events below)
    return
  end
  waitingForCast = false
  GearLog("take off: start")
  for slot, swap in pairs(swaps) do
    local now = GetInventoryItemID("player", slot)
    if now ~= swap.item then
      -- Already back, or you changed that slot yourself while riding: leave it alone.
      swaps[slot] = nil
      GearLog(("take off: slot %d holds %s, not %s: nothing to do"):format(slot, ItemName(now), ItemName(swap.item)), false)
    elseif (swap.tries or 0) < MAX_TRIES then
      RestoreSlot(slot, swap)
    end
  end
end
ns.TakeCarrotOff = TakeGearOff

-- Mounting fires its event more than once, and right after the cast the game
-- can still refuse gear changes ("You can't do that right now"). So wait a
-- moment, try once, and wait again while anything is still being cast.
local gearQueued = false
function ns.QueueGearOn(tries)
  if gearQueued and not tries then return end
  gearQueued = true
  tries = tries or 0
  C_Timer.After(0.4, function()
    local busy = (UnitCastingInfo and UnitCastingInfo("player")) or (UnitChannelInfo and UnitChannelInfo("player"))
    if busy and tries < 5 then
      GearLog(("put on: waiting, casting %s (try %d)"):format(tostring(busy), tries + 1), false)
      return ns.QueueGearOn(tries + 1)
    end
    gearQueued = false
    if not IsMounted() then GearLog("put on: no longer mounted") return end
    PutGearOn()
  end)
end

local gear = CreateFrame("Frame")
gear:RegisterEvent("PLAYER_MOUNT_DISPLAY_CHANGED")
gear:RegisterEvent("PLAYER_REGEN_ENABLED")
gear:RegisterEvent("PLAYER_CONTROL_LOST")
gear:RegisterEvent("PLAYER_CONTROL_GAINED")
gear:RegisterEvent("PLAYER_REGEN_DISABLED")
gear:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
gear:RegisterEvent("UI_ERROR_MESSAGE")
gear:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
gear:RegisterEvent("PLAYER_LOGOUT")
for _, ev in ipairs({ "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED",
  "UNIT_SPELLCAST_INTERRUPTED", "UNIT_SPELLCAST_CHANNEL_STOP" }) do
  if gear.RegisterUnitEvent then gear:RegisterUnitEvent(ev, "player") else gear:RegisterEvent(ev) end
end
gear:RegisterEvent("PLAYER_ENTERING_WORLD")
gear:RegisterEvent("BAG_UPDATE_DELAYED")
gear:RegisterEvent("GET_ITEM_INFO_RECEIVED")
local hadGear, itemRefreshQueued
local lastForm
gear:SetScript("OnEvent", function(_, event, a1, a2)
  if event:find("^UNIT_SPELLCAST") then
    -- A cast ended: if gear was waiting for it, put it back now.
    if waitingForCast and (a1 == nil or a1 == "player") then RetryTakeOff(0.2) end
    return
  elseif event == "UI_ERROR_MESSAGE" then
    -- Only errors right after we tried to swap gear.
    if GetTime() - lastGearAction < 3 then GearLog("game error: " .. tostring(a2 or a1), false) end
    return
  elseif event == "PLAYER_EQUIPMENT_CHANGED" then
    if a1 then C_Timer.After(0.5, function() ns.LearnNormalGear(a1) end) end
    if a1 == 13 or a1 == 14 or (OneClickMountCharDB and OneClickMountCharDB.gearSwap
      and OneClickMountCharDB.gearSwap[a1]) then
      GearLog(("equipment changed: slot %d now %s"):format(a1, SlotText(a1)), false)
    end
    return
  elseif event == "UPDATE_SHAPESHIFT_FORM" then
    local form = GetShapeshiftForm and GetShapeshiftForm() or 0
    if form ~= lastForm then
      lastForm = form
      GearLog("form changed")
    end
    return
  elseif event == "PLAYER_REGEN_DISABLED" then
    GearLog("combat started")
    return
  elseif event == "PLAYER_CONTROL_GAINED" or event == "PLAYER_LOGOUT" then
    GearLog(event == "PLAYER_LOGOUT" and "logout" or "control gained")
    return
  end
  if event == "PLAYER_MOUNT_DISPLAY_CHANGED" then
    GearLog(IsMounted() and "mounted" or "dismounted")
  elseif event == "PLAYER_CONTROL_LOST" then
    GearLog("control lost")
  elseif event == "PLAYER_REGEN_ENABLED" then
    GearLog("combat ended" .. (restorePending and ", gear restore pending" or ""))
  elseif event == "PLAYER_ENTERING_WORLD" then
    GearLog("entering world")
    C_Timer.After(3, function()
      for _, slots in pairs(SLOTS_FOR) do
        for _, slot in ipairs(slots) do ns.LearnNormalGear(slot) end
      end
    end)
  end
  if event == "BAG_UPDATE_DELAYED" or event == "GET_ITEM_INFO_RECEIVED" then
    -- The row's switch locks/unlocks when your riding gear comes or goes.
    local has = ns.HasCarrot()
    if has ~= hadGear then
      hadGear = has
      if ns.RefreshUI then ns.RefreshUI() end
    elseif event == "GET_ITEM_INFO_RECEIVED" and not itemRefreshQueued then
      -- An item in a row may have just loaded: redraw once, shortly after.
      itemRefreshQueued = true
      C_Timer.After(0.3, function()
        itemRefreshQueued = false
        if ns.RefreshUI then ns.RefreshUI() end
      end)
    end
  elseif event == "PLAYER_MOUNT_DISPLAY_CHANGED" then
    -- The game refuses gear changes while you're casting, so the gear goes
    -- on as soon as you're on the mount, and comes off when you get down.
    if IsMounted() then ns.QueueGearOn() else C_Timer.After(0.2, TakeGearOff) end
  elseif event == "PLAYER_CONTROL_LOST" then
    -- Taking off on a flight path: if riding gear went on anyway, take it off.
    C_Timer.After(0.5, function() if OnTaxi() then TakeGearOff() end end)
  elseif event == "PLAYER_REGEN_ENABLED" then
    if restorePending then TakeGearOff() end
  elseif event == "PLAYER_ENTERING_WORLD" then
    -- e.g. logged out while mounted: tidy up once we're on foot.
    C_Timer.After(2, TakeGearOff)
  end
end)
