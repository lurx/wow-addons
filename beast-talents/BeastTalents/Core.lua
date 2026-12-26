local _, ns = ...

local PREFIX = "|cff66ccffBeast Talents:|r "
local INTERFACE = select(4, GetBuildInfo())
local FOREVER = INTERFACE >= 16000 and INTERFACE < 20000

local function Print(text) print(PREFIX .. text) end

SLASH_BEASTTALENTS1 = "/beast"
SLASH_BEASTTALENTS2 = "/beasttalents"

-- Retail has no Beast Training, so the addon only answers its slash command there.
if not FOREVER then
  SlashCmdList.BEASTTALENTS = function() Print("Beast Training only exists in WoW Forever.") end
  return
end

local function Debug()
  local ctx = ns.ReadContext(ns.PetFamily() or ns.familyById[4])
  local f, name = ns.PetFamily()
  Print("pet family: " .. tostring(name) .. " (" .. tostring(f and f.id) .. "), level " .. tostring(ctx.level)
    .. ", points " .. tostring(ctx.free) .. "/" .. tostring(ctx.total) .. ", Beast Training open: " .. tostring(ctx.open))
  for key, skill in pairs(ns.SKILLS) do
    local parts = {}
    for rank in ipairs(skill.ranks) do
      local row = ctx.listed[key] and ctx.listed[key][rank]
      parts[#parts + 1] = rank .. "=" .. ns.RankState(skill, rank, ctx)
        .. (row and ("[" .. row.index .. "," .. tostring(row.status) .. "," .. tostring(row.cost) .. "]") or "")
    end
    print("  " .. key .. " (pet " .. (ctx.mine and ctx.petRank(key) or "?") .. "): " .. table.concat(parts, " "))
  end
  local care = ns.PetCare()
  if care then
    print(("  happiness: mood %s, exact %s/%s"):format(tostring(care.mood), tostring(care.value), tostring(care.max)))
    print("  loyalty: " .. tostring(care.loyalty) .. ", level " .. tostring(care.level) .. ", rate " .. tostring(care.rate))
  else
    print("  happiness and loyalty: not available")
  end
  local s = ns.BlizzardSelection(ctx)
  print("  Blizzard selection: " .. (s and (s.key .. " " .. s.rank) or "none"))
end

SlashCmdList.BEASTTALENTS = function(msg)
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  if msg == "auto" then
    ns.db.auto = not ns.db.auto
    Print(ns.db.auto and "the tree replaces Beast Training again." or "Beast Training keeps Blizzard's window. /beast still opens the tree.")
    if not ns.db.auto then ns.CloseTree() end
  elseif msg == "options" then
    ns.OpenOptions()
  elseif msg == "debug" then
    Debug()
  else
    ns.Toggle()
  end
end

-- One refresh per burst of events.
local pending = false
local function RefreshSoon()
  if pending or not ns.IsOpen() then return end
  pending = true
  C_Timer.After(0.05, function() pending = false; ns.Refresh() end)
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("ADDON_LOADED")
for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "TRAINER_SHOW", "TRAINER_UPDATE", "TRAINER_CLOSED",
  "UNIT_PET", "UNIT_PET_TRAINING_POINTS", "UNIT_HAPPINESS", "SPELLS_CHANGED", "PET_BAR_UPDATE" }) do
  pcall(frame.RegisterEvent, frame, e)
end

frame:SetScript("OnEvent", function(self, event, arg1)
  if event == "ADDON_LOADED" then
    if arg1 ~= "BeastTalents" then return end
    self:UnregisterEvent("ADDON_LOADED")
    BeastTalentsDB = BeastTalentsDB or {}
    if BeastTalentsDB.auto == nil then BeastTalentsDB.auto = true end
    BeastTalentsCharDB = BeastTalentsCharDB or {}
    BeastTalentsCharDB.learned = BeastTalentsCharDB.learned or {}
    ns.db, ns.charDB = BeastTalentsDB, BeastTalentsCharDB
    if ns.db.eui == nil then ns.db.eui = true end -- only matters while EllesmereUI is loaded
    if ns.db.tab == nil then ns.db.tab = true end
    ns.StartOptions()
    -- The Talents window loads the first time it's opened.
    if EventUtil and EventUtil.ContinueOnAddOnLoaded then
      EventUtil.ContinueOnAddOnLoaded("Blizzard_PlayerSpells", ns.StartTab)
    end
  elseif event == "PLAYER_REGEN_DISABLED" then
    ns.OnCombatStart()
  elseif event == "PLAYER_REGEN_ENABLED" then
    ns.OnCombatEnd()
  elseif event == "TRAINER_SHOW" then
    -- Blizzard shows its window on the same event, so look a moment later. The
    -- list can still be half-loaded then; Tick picks up the rest.
    C_Timer.After(0, function()
      if ns.IsPetTrainerOpen() then
        if ns.IsOpen() and ns.db.auto then ns.CloseTree() end
        ns.OpenTrainer()
      else
        ns.Tick() -- another trainer took over the window: uncover it now
      end
    end)
  elseif event == "TRAINER_CLOSED" then
    C_Timer.After(0, ns.Tick)
  else
    RefreshSoon()
  end
end)

C_Timer.NewTicker(0.25, function() ns.Tick() end)
