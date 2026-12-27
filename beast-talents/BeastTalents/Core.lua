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

-- When the hunter picks up a pet ability, the game only says so in chat: "You have
-- learned a new spell: [Bite]." The same line is shown on screen for a second, and
-- once more after the fight if it came during one.
local NOTICE_TIME = 1
local notice, waiting = nil, {}

local function ShowNotice(text)
  if not notice then
    notice = CreateFrame("Frame", "BeastTalentsNotice", UIParent)
    notice:SetSize(1, 1)
    notice:SetPoint("CENTER", 0, 220)
    notice:SetFrameStrata("DIALOG") -- above other addons' bars and frames
    notice:Hide()
    notice.text = notice:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    notice.text:SetPoint("CENTER")
    notice:SetScript("OnUpdate", function(self, elapsed)
      self.left = self.left - elapsed
      if self.left > 0 then return end
      self:Hide()
      if waiting[1] then ShowNotice(table.remove(waiting, 1)) end
    end)
  end
  if notice:IsShown() then waiting[#waiting + 1] = text return end -- one after the other
  if ns.UseEUI() then ns.eui.Font(notice.text) end
  notice.text:SetText(text)
  notice.left = NOTICE_TIME
  notice:Show()
end

-- Is this the game's "you have learned" line, in the player's language?
local function IsLearnLine(text)
  local known = false
  for _, key in ipairs({ "ERR_LEARN_SPELL_S", "ERR_LEARN_ABILITY_S", "ERR_LEARN_PASSIVE_S" }) do
    local before = type(_G[key]) == "string" and _G[key]:match("^(.-)%%s")
    if before then
      known = true
      if text:sub(1, #before) == before then return true end
    end
  end
  return not known
end

local function LearnLine(id, name)
  local line = type(ERR_LEARN_SPELL_S) == "string" and ERR_LEARN_SPELL_S or "You have learned a new spell: %s."
  return (line:gsub("%%s", function() return ("|cff71d5ff|Hspell:%d:0|h[%s]|h|r"):format(id, name) end))
end

-- A rank the hunter just learned: remember it and say so, once. The last few are kept
-- for /beast debug.
local announced, afterFight = {}, {}
local function Learned(key, rank, text, source)
  local id = key .. (rank or "")
  if rank and announced[id] then return end
  announced[id] = true
  if rank then ns.RememberLearned(key, rank) end
  local log = ns.charDB.log or {}
  ns.charDB.log = log
  log[#log + 1] = (date and date("%m-%d %H:%M:%S ") or "") .. id .. " from " .. source .. (InCombatLockdown() and ", in combat" or "")
  if #log > 10 then table.remove(log, 1) end
  if InCombatLockdown() then afterFight[#afterFight + 1] = text end
  ShowNotice(text)
end

-- The game can hide chat text from addons, so what the hunter knows is compared with
-- before as well. known: the ranks at login, nil until those are in.
local known
local function CheckLearned()
  if not known then return end
  for id, r in pairs(ns.byLearnSpell) do
    if not known[id] and ns.KnowsLearnSpell(r.key, r.rank) then
      known[id] = true
      Learned(r.key, r.rank, LearnLine(id, ns.SkillName(ns.SKILLS[r.key])), "spells")
    end
  end
end

local function StartLearned()
  if known then return end
  known = {}
  for id, r in pairs(ns.byLearnSpell) do known[id] = ns.KnowsLearnSpell(r.key, r.rank) or nil end
end

local function OnSystemMessage(text)
  C_Timer.After(0.5, CheckLearned)
  if (issecretvalue and issecretvalue(text)) or type(text) ~= "string" then return end
  local id, name = text:match("|Hspell:(%d+)[^|]*|h%[(.-)%]|h")
  if not id or not IsLearnLine(text) then return end
  local r = ns.byLearnSpell[tonumber(id)]
  if r then Learned(r.key, r.rank, text, "chat") return end
  -- Sonic Blast's learn spells aren't known, so go by its name.
  local sonic = ns.SkillName(ns.SKILLS.sonicblast)
  if name:sub(1, #sonic) == sonic then Learned("sonicblast", tonumber(name:match("(%d+)%D*$")), text, "chat") end
end

local function AfterFight()
  CheckLearned()
  for _, text in ipairs(afterFight) do ShowNotice(text) end
  afterFight = {}
end

-- A made-up line, to see the notice without learning anything.
local function TestNotice()
  ShowNotice(LearnLine(ns.SKILLS.bite.ranks[1].learn, ns.SkillName(ns.SKILLS.bite)))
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
    print(("  happiness: mood %s, exact %s/%s"):format(tostring(care.mood), tostring(care.value), tostring(care.max))
      .. (issecretvalue and issecretvalue(care.value) and " (hidden from addons)" or ""))
    print("  loyalty: " .. tostring(care.loyalty) .. ", level " .. tostring(care.level) .. ", rate " .. tostring(care.rate))
  else
    print("  happiness and loyalty: not available")
  end
  local s = ns.BlizzardSelection(ctx)
  for _, line in ipairs(ns.charDB.log or {}) do print("  learned: " .. line) end
  for _, step in ipairs(ns.trainSteps) do print("  last training: " .. step) end
  if ns.tableProblem then print("  beast table: " .. ns.tableProblem) end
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
  elseif msg == "test" then
    TestNotice()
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
  "UNIT_PET", "UNIT_PET_TRAINING_POINTS", "UNIT_HAPPINESS", "SPELLS_CHANGED", "PET_BAR_UPDATE", "CHAT_MSG_SYSTEM",
  "PLAYER_ENTERING_WORLD" }) do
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
    if ns.db.tracker == nil then ns.db.tracker = false end
    ns.db.look = ns.db.look or {}
    if ns.db.trackerBack then -- 0.11.0 only had four backgrounds
      ns.db.look.back = ({ light = 30, dark = 60, solid = 95 })[ns.db.trackerBack]
      ns.db.trackerBack = nil
    end
    if ns.db.expand == nil then ns.db.expand = "next" end
    ns.StartOptions()
    if ns.IsHunter() then ns.StartTracker() end
    -- The Talents window loads the first time it's opened.
    if EventUtil and EventUtil.ContinueOnAddOnLoaded then
      EventUtil.ContinueOnAddOnLoaded("Blizzard_PlayerSpells", ns.StartTab)
    end
  elseif event == "CHAT_MSG_SYSTEM" then
    OnSystemMessage(arg1)
  elseif event == "PLAYER_ENTERING_WORLD" then
    C_Timer.After(5, StartLearned) -- the spells are in by then
  elseif event == "PLAYER_REGEN_DISABLED" then
    ns.OnCombatStart()
  elseif event == "PLAYER_REGEN_ENABLED" then
    ns.OnCombatEnd()
    C_Timer.After(1, AfterFight) -- the screen is calmer then
  elseif event == "TRAINER_SHOW" then
    -- Blizzard shows its window on the same event, so look a moment later. The
    -- list can still be half-loaded then; Tick picks up the rest.
    C_Timer.After(0, function()
      if ns.IsPetTrainerOpen() then
        if ns.IsOpen() and ns.WantsTree() then ns.CloseTree() end
        ns.OpenTrainer()
      else
        ns.Tick() -- another trainer took over the window: uncover it now
      end
    end)
  elseif event == "TRAINER_CLOSED" then
    C_Timer.After(0, ns.Tick)
  else
    if event == "SPELLS_CHANGED" then C_Timer.After(0.5, CheckLearned) end
    RefreshSoon()
  end
end)

C_Timer.NewTicker(0.25, function() ns.Tick() end)
