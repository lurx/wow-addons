-- Runs the addon against a small stand-in for the game: lua5.1 tests/run.lua,
-- with 120107 for Retail, or 16001 eui for Forever with EllesmereUI
-- (from beast-talents/). It checks our logic and flow, not the real client.
local realPrint = print
local brokers = {}
local function Broker(name) return name == "LibDataBroker-1.1" and { NewDataObject = function(_, key, object) brokers[key] = object; return object end } or nil end
LibStub = setmetatable({}, { __call = function(_, name) return Broker(name) end })
local fails, count = 0, 0
local function check(what, got, want)
  count = count + 1
  if got ~= want then fails = fails + 1; realPrint("FAIL " .. what .. ": got " .. tostring(got) .. ", want " .. tostring(want)) end
end

-- Frames -----------------------------------------------------------------
local Frame = {}
local function new(kind, name, parent)
  local f = { kind = kind, parent = parent, shown = true, alpha = 1, scripts = {}, attr = {}, kids = {}, enabled = true }
  setmetatable(f, { __index = function(_, k) return Frame[k] or (k:match("^[A-Z]") and k ~= "TitleContainer" and k ~= "PortraitContainer"
    and k ~= "TitleText" and k ~= "CloseButton" and function() end or nil) end })
  if parent and parent.kids then parent.kids[#parent.kids + 1] = f end
  if name then _G[name] = f; f.name = name end
  return f
end
function Frame:CreateTexture() return new("Texture", nil, self) end
function Frame:CreateMaskTexture() return new("MaskTexture", nil, self) end
function Frame:SetAtlas(a) self.atlas = a end
function Frame:CreateFontString() return new("FontString", nil, self) end
function Frame:SetText(t) self.text = t end
function Frame:SetFormattedText(...) self.text = string.format(...) end
function Frame:SetValue(v) self.value = v end
function Frame:GetParent() return self.parent end
function Frame:GetText() return self.text end
function Frame:GetFont() return "font", 12, "" end
function Frame:SetFont(path, size, flags) self.font, self.size, self.flags = path, size, flags end
function Frame:SetTextColor(...) self.textColor = { ... } end
function Frame:SetSize(w, h) self.width, self.height = w, h end
function Frame:GetBottom() return self.bottom end
function Frame:SetHeight(h) self.height = h end
function Frame:GetHeight() return self.height or 0 end
function Frame:GetWidth() return self.width or 0 end
function Frame:GetSize() return self.width, self.height end
function Frame:GetObjectType() return self.kind end
function Frame:SetVerticalScroll(y) self.offset = y end
function Frame:EnableMouseWheel(on) self.wheel = on end
function Frame:SetTexture(t) self.texture = t end
function Frame:SetColorTexture(...) self.color = { ... } end
function Frame:GetStringHeight() return 12 end
function Frame:GetStringWidth()
  local p = self.parent
  while p do if p == GameTooltip then error("the game hides the width of texts in a tooltip") end; p = p.parent end
  return 80
end
-- An icon is 20 wide and a letter 5; spaces take nothing.
function Frame:GetUnboundedStringWidth()
  local text, icons = (self.text or ""):gsub("|[TA].-|[ta]", "")
  return 20 * icons + 5 * #text:gsub(" ", "")
end
function Frame:GetNumLines() return 1 end
function Frame:IsForbidden() return false end
function Frame:GetName() return self.name end
function Frame:GetRegions() return end
function Frame:SetStatusBarColor(...) self.barColor = { ... } end
function Frame:SetMinMaxValues(a, b) self.min, self.max = a, b end
function Frame:GetFrameLevel() return self.level or 1 end
function Frame:GetAttribute(k) return self.attr[k] end
function Frame:GetFrameRef(k) return self.refs[k] end
function SecureHandlerSetFrameRef(f, k, ref) f.refs = f.refs or {}; f.refs[k] = ref end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function Frame:SetFrameLevel(l) self.level = l end
function Frame:GetFrameStrata() return self.strata or "MEDIUM" end
function Frame:SetFrameStrata(s) self.strata = s end
function Frame:GetEffectiveScale() return 1 end
function Frame:GetChildren() return unpack(self.kids) end
function Frame:SetID(i) self.id = i end
function Frame:GetID() return self.id or 0 end
function Frame:SetAlpha(a) self.alpha = a end
function Frame:SetScript(n, fn) self.scripts[n] = fn end
function Frame:GetScript(n) return self.scripts[n] end
function Frame:HookScript(n, fn)
  local old = self.scripts[n]
  self.scripts[n] = function(...) if old then old(...) end; fn(...) end
end
function Frame:SetTabSelected(v) self.isSelected = v; self.enabled = not v end
function Frame:Protected(what) if InCombatLockdown() and self.secure then error("blocked in combat: " .. what) end end
function Frame:Show() self:Protected("Show"); self.shown = true end
function Frame:Hide()
  self:Protected("Hide")
  local was = self.shown
  self.shown = false
  if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Frame:SetShown(v) if v then self:Show() else self:Hide() end end
function Frame:IsShown() return self.shown end
function Frame:IsVisible() return self.shown and (not self.parent or self.parent == UIParent or self.parent:IsVisible()) end
function Frame:SetEnabled(v) self.enabled = v and true or false end
function Frame:Enable() self.enabled = true end
function Frame:Disable() self.enabled = false end
function Frame:IsEnabled() return self.enabled end
function Frame:SetAttribute(k, v) self:Protected("SetAttribute"); self.attr[k] = v end
function Frame:GetLeft() return self.left end
function Frame:GetRight() return self.right end
function Frame:GetTop() return self.top end
function Frame:SetPoint(...)
  self:Protected("SetPoint"); self.point = { ... }
  local corner, to, toCorner, x, y = ...
  if corner == "TOPLEFT" and to == UIParent and toCorner == "BOTTOMLEFT" then self.left, self.top = x, y end
end
function Frame:SetupMenu(fn) self.menu = fn end
function Frame:Click(button)
  if not self.enabled then return end
  button = button or "LeftButton"
  local s = self.scripts
  if s.PreClick then s.PreClick(self, button) end
  if self.attr._onclick then
    local env = setmetatable({ self = self, button = button }, { __index = function() error("not in a snippet") end })
    setfenv(assert(loadstring(self.attr._onclick)), env)()
  end
  if self.secure and self.attr.type == "macro" and self.attr.macrotext then
    assert(#self.attr.macrotext <= 255, "macro too long")
    for name, with in self.attr.macrotext:gmatch("/click (%w+) ?(%w*)") do _G[name]:Click(with ~= "" and with or nil) end
  end
  if self.secure and self.attr.type == "click" and self.attr.clickbutton then self.attr.clickbutton:Click() end
  if s.OnClick then s.OnClick(self, button) end
  if s.PostClick then s.PostClick(self, button) end
end

-- Game -------------------------------------------------------------------
UIParent = new("Frame")
local clock = 100
function GetTime() return clock end
local combat = false
function InCombatLockdown() return combat end
function CreateFrame(kind, name, parent, template)
  local f = new(kind, name, parent or UIParent)
  if template and template:find("MinimalSlider") then
    f.Slider = new("Slider", nil, f)
    f.Slider.SetValue = function(self, v) self.value = v; if f.changed then f.changed(f, v) end end
    f.Init = function(_, v, min, max, steps, labels) f.min, f.max, f.steps, f.labels = min, max, steps, labels; f.Slider:SetValue(v) end
    f.RegisterCallback = function(_, _, fn) f.changed = fn end
  end
  if template and template:find("Secure") then
    f.secure = true
    local p = f.parent -- a secure child locks its parents in combat too
    while p and p ~= UIParent do p.secure = true; p = p.parent end
  end
  return f
end
tinsert = table.insert
MinimalSliderWithSteppersMixin = { Label = { Right = 2 }, Event = { OnValueChanged = "OnValueChanged" } }
RAID_CLASS_COLORS = { HUNTER = { r = 0.67, g = 0.83, b = 0.45 } }
local instance = false
function IsInInstance() return instance end
ColorPickerFrame = { SetupColorPickerAndShow = function(self, info) self.info = info end, GetColorRGB = function(self) return unpack(self.rgb) end }
UISpecialFrames, StaticPopupDialogs, SlashCmdList = {}, {}, {}
OKAY, TRAIN = "Okay", "Train"
local message
UIErrorsFrame = { AddMessage = function(_, t) message = t end }
GameTooltip = new("GameTooltip")
function GameTooltip_Hide() end
local printed = {}
local build = tonumber(arg and arg[1]) or 16001
function GetBuildInfo() return "", "", "", build end
local ticks, delayed = {}, {}
C_Timer = { After = function(_, fn) delayed[#delayed + 1] = fn end, NewTicker = function(_, fn) ticks[#ticks + 1] = fn end }
local function settle()
  while #delayed > 0 do table.remove(delayed, 1)() end
  for _, fn in ipairs(ticks) do fn() end
end

local pet = { family = "Bear", id = 4, level = 20, total = 60, used = 0, knows = {} }
local learned = {}
function UnitExists() return pet ~= nil end
function UnitName() return "Honey" end
local hunterLevel = 20
function UnitLevel(unit) if unit == "player" then return hunterLevel end return pet.level end
C_Map = { GetAreaInfo = function(id) return id ~= 14 and "zone" .. id or nil end } -- 14: a zone this game doesn't have
local zoneText = "zone148"
function GetRealZoneText() return zoneText end
function UnitCreatureFamily() return pet.family, pet.id end
function IsPlayerSpell(id) return learned[id] == true end
C_SpellBook = { IsSpellKnown = function(id, bank) return bank == 1 and pet.knows[id] == true end }
C_PetInfo = { GetPetTrainingPoints = function() return pet.total, pet.used end }
local care = { mood = 3, damage = 125, rate = 1, loyalty = "Best Friend", value = 842, max = 1000 }
C_PetInfo.GetPetHappiness = function() if care then return care.mood, care.damage, care.rate end end
C_PetInfo.GetPetLoyalty = function() return care and care.loyalty end
C_StableInfo = { GetStablePetInfo = function() return { loyaltyName = "Best Friend", loyaltyLevel = 6 } end }
function UnitPower(_, kind) return kind == 27 and care.value or 0 end
function UnitPowerMax(_, kind) return kind == 27 and care.max or 0 end
C_Texture = { GetAtlasInfo = function(name) return { width = 44, height = 44, file = name, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end }
C_Spell = { GetSpellName = function(id) return "spell" .. id end, GetSpellDescription = function() return "desc" end }

-- Blizzard's window: a list of services of which only seven are scrolled into view.
local trainerType, services, scroll = 0, {}, 0
C_Trainer = { GetTrainerType = function() return trainerType end }
function GetNumTrainerServices() return #services end
function GetTrainerServiceInfo(i) local s = services[i]; return "x", s.status, 1, s.level, "" end
function GetTrainerServiceCost(i) return services[i].cost end
C_TooltipInfo = { GetTrainerService = function(i) return { id = services[i].spell } end }
ClassTrainerFrame = new("Frame", nil, UIParent)
ClassTrainerFrame.shown, ClassTrainerFrame.left, ClassTrainerFrame.right, ClassTrainerFrame.top = false, 16, 354, 700
ClassTrainerFrame.ScrollBox = new("Frame", nil, ClassTrainerFrame)
ClassTrainerFrame.ScrollBox.ScrollTarget = new("Frame", nil, ClassTrainerFrame.ScrollBox)
ClassTrainerFrame.CloseButton = new("Button", nil, ClassTrainerFrame)
ClassTrainerTrainButton = new("Button", nil, ClassTrainerFrame)
local drawRows
function drawRows()
  local rows = ClassTrainerFrame.ScrollBox.ScrollTarget.kids
  for n = 1, 60 do
    local b = rows[n] or new("Button", nil, ClassTrainerFrame.ScrollBox.ScrollTarget)
    b.selectedTex = true
    b:SetID(scroll + n)
    b.shown = services[scroll + n] ~= nil and n <= math.floor((ClassTrainerFrame.ScrollBox.height or 330) / 47)
    b.scripts.OnClick = function(self) ClassTrainerFrame.selectedService = self:GetID(); drawRows() end
  end
  local s = services[ClassTrainerFrame.selectedService or 0]
  ClassTrainerTrainButton.enabled = s ~= nil and s.status == "available" and pet.total - pet.used >= s.cost
end
ClassTrainerFrame.ScrollBox.SetHeight = function(self, h) self.height = h; if h > 330 then scroll = 0 end; drawRows() end
local bought
ClassTrainerTrainButton.scripts.OnClick = function()
  local s = services[ClassTrainerFrame.selectedService]
  bought = s.spell
  pet.knows[s.spell] = true
  pet.used = pet.used + s.cost
  s.status = "used"
  drawRows()
end

-- The game's options, and an EllesmereUI that hands out its skin at login.
Settings = {
  RegisterCanvasLayoutCategory = function(page) Settings.main = page; return { page = page, GetID = function() return 1 end } end,
  RegisterCanvasLayoutSubcategory = function(_, page, name) Settings.sub = { page = page, name = name } end,
  RegisterAddOnCategory = function(c) Settings.added = c end,
  OpenToCategory = function(id) Settings.opened = id end,
}
function CreateFont(name)
  local f = new("Font", name)
  f.SetTextColor = function(self, ...) self.textColor = { ... } end
  return f
end
function Frame:SetNormalFontObject(f) self.normalFont = f end
function Frame:SetDisabledFontObject(f) self.disabledFont = f end
local class, loadTalents = "HUNTER", nil
function UnitClass() return "x", class end
function PlaySound() end
SOUNDKIT = {}
EventUtil = { ContinueOnAddOnLoaded = function(_, fn) loadTalents = fn end }
local withEUI = arg and arg[2] == "eui"
local skinCallback, looksChanged, plugin
local skinned = {}
if withEUI then
  local S = setmetatable({ GetAccentColor = function() return 0, 0.8, 0.6 end, OnLooksChanged = function(fn) looksChanged = fn end, GetFont = function() return "euifont", "" end },
    { __index = function(_, k) return function(f) assert(f, k); skinned[k] = (skinned[k] or 0) + 1 end end })
  EllesmereUI = {
    RegisterSkin = function(_, fn) skinCallback = function() fn(S) end end,
    RegisterPlugin = function(_, spec) plugin = spec end,
    OpenPlugin = function() EllesmereUI.opened = true; return true end,
    RefreshPage = function() end,
    Widgets = { Button = function() return nil, 50 end,
      DualRow = function(_, _, _, left, right) assert(left.type and right.type); return nil, 50 end,
      SectionHeader = function() return nil, 30 end, Toggle = function() return nil, 40 end,
      Dropdown = function(_, _, _, _, names, get, _, order) assert(names[get()] and #order == 4); return nil, 40 end },
  }
end

-- Load -------------------------------------------------------------------
print = function(...) printed[#printed + 1] = table.concat({ tostringall and "" or "", tostring((...)) }) end
local ns = {}
for _, file in ipairs({ "Data", "Beasts", "Logic", "Trainer", "UI", "Tab", "Tracker", "Options", "Core" }) do
  assert(loadfile("BeastTalents/" .. file .. ".lua"))("BeastTalents", ns)
end

if build >= 100000 then
  SlashCmdList.BEASTTALENTS("")
  check("retail only prints a line", #printed, 1)
  check("retail builds no window", BeastTalentsFrame, nil)
  realPrint(count .. " checks, " .. fails .. " failed (Retail)")
  os.exit(fails == 0 and 0 or 1)
end

local events
for _, f in ipairs(UIParent.kids) do if f.scripts.OnEvent then events = f end end
local function fire(e, ...) events.scripts.OnEvent(events, e, ...); settle() end
fire("ADDON_LOADED", "BeastTalents")

-- With EllesmereUI: its look is the default, and the switch swaps the window live.
local function trackerOption(text)
  for _, section in ipairs(ns.TRACKER_OPTIONS) do
    for _, o in ipairs(section) do if o.text == text then return o end end
  end
  error("no option " .. text)
end
if withEUI then
  check("not before login", ns.UseEUI(), false)
  skinCallback()
  check("default look", ns.UseEUI(), true)
  SlashCmdList.BEASTTALENTS("")
  check("EllesmereUI window", BeastTalentsFrameEUI:IsShown(), true)
  check("talent window not built", BeastTalentsFrame, nil)
  check("window skinned", skinned.Shell, 1)
  check("buttons in its font", BeastTalentsTrainEUI.normalFont.font .. BeastTalentsTrainEUI.disabledFont.font .. BeastTalentsFrameEUI.track.normalFont.font, "euifonteuifonteuifont")
  check("level in the corner", BeastTalentsTile2EUI.need.text, 1)
  BeastTalentsTile2EUI:Click()
  ns.OPTIONS[3].set(false)
  check("swapped to the talent look", BeastTalentsFrame:IsShown() and not BeastTalentsFrameEUI:IsShown(), true)
  check("still open", ns.IsOpen(), true)
  check("same skill picked", BeastTalentsTile2.sel.shown, true)
  check("saved", BeastTalentsDB.eui, false)
  ns.OpenOptions()
  check("game options", Settings.opened, 1)
  ns.OPTIONS[3].set(true)
  check("and back", BeastTalentsFrameEUI:IsShown() and not BeastTalentsFrame:IsShown(), true)
  check("built only once", skinned.Shell, 1)
  ns.OpenOptions()
  check("EllesmereUI options", EllesmereUI.opened, true)
  check("page height", plugin.modules[1].buildPage("General", UIParent, -10), 240)
  check("tracker page height", plugin.modules[1].buildPage("Zone Tracker", UIParent, -10) > 700, true)
  trackerOption("Track pet abilities in this zone").set(true)
  check("tracker in the EllesmereUI look", BeastTalentsTracker.shown and BeastTalentsTracker.header.line.shown and not BeastTalentsTracker.header.art.shown, true)
  looksChanged()
  -- Switched in combat: the open tree is hidden then, and comes back in the new look.
  fire("PLAYER_REGEN_DISABLED"); combat = true
  ns.OPTIONS[3].set(false)
  check("nothing shows in combat", BeastTalentsFrameEUI:IsShown() or BeastTalentsFrame:IsShown(), false)
  combat = false; fire("PLAYER_REGEN_ENABLED")
  check("back in the new look", BeastTalentsFrame:IsShown() and not BeastTalentsFrameEUI:IsShown(), true)
  -- In Beast Training Blizzard's window stays see-through through a swap.
  SlashCmdList.BEASTTALENTS("")
  trainerType, ClassTrainerFrame.shown = 3, true
  fire("TRAINER_SHOW")
  ns.OPTIONS[3].set(true)
  check("trainer swap", BeastTalentsFrameEUI:IsShown() and ClassTrainerFrame.alpha == 0, true)
  check("in the same place", BeastTalentsFrameEUI.point[4], 16)
  ns.OPTIONS[1].set(false)
  check("tree off", BeastTalentsFrameEUI:IsShown() or ClassTrainerFrame.alpha ~= 1, false)
  ns.OPTIONS[1].set(true)
  check("tree on", BeastTalentsFrameEUI:IsShown() and ClassTrainerFrame.alpha == 0, true)
  realPrint(count .. " checks, " .. fails .. " failed (Forever with EllesmereUI)")
  os.exit(fails == 0 and 0 or 1)
end
check("no EllesmereUI", ns.UseEUI(), false)
-- The options page locks itself in combat.
local page = Settings.main
page.scripts.OnShow(page)
check("options usable", page.kids[1].shown, true)
page.scripts.OnEvent(page, "PLAYER_REGEN_DISABLED")
check("options hidden in combat", page.kids[1].shown, false)
check("options say why", page.kids[2].shown and page.kids[2].text, "Available after combat")
page.scripts.OnEvent(page, "PLAYER_REGEN_ENABLED")

-- Data ---------------------------------------------------------------------
for key, skill in pairs(ns.SKILLS) do
  for i = 2, #skill.ranks do
    check(key .. " levels go up", skill.ranks[i].level >= skill.ranks[i - 1].level, true)
    check(key .. " costs go up", skill.ranks[i].cost >= skill.ranks[i - 1].cost, true)
  end
end
local inTree = {}
check("18 families", #ns.FAMILIES, 18)
for _, f in ipairs(ns.FAMILIES) do
  local has = {}
  for _, b in ipairs(f.tree.branches) do
    for _, key in ipairs(b.lanes) do
      check("known skill " .. f.name .. " " .. key, ns.SKILLS[key] ~= nil, true)
      check("one lane for " .. f.name .. " " .. key, has[key], nil)
      inTree[key], has[key] = true, true
    end
  end
  check(f.name .. " has the shared skills", has.growl and has.cower and has.stamina and (has.claw or has.bite), true)
  check(f.name .. " runs or flies", (has.dash ~= nil) ~= (has.dive ~= nil), true)
end
for key in pairs(ns.SKILLS) do check(key .. " is in a tree", inTree[key], true) end
local spells, learns = {}, {}
for key, skill in pairs(ns.SKILLS) do
  for _, r in ipairs(skill.ranks) do
    check(key .. " spell used once", spells[r.spell] or learns[r.learn or ""], nil)
    spells[r.spell] = key
    if r.learn then learns[r.learn] = key end
  end
end

-- Beasts that teach the ranks learned by taming (made by tools/beasts.py).
for key, skill in pairs(ns.SKILLS) do
  local taught = ns.TAUGHT_BY[key]
  check(key .. " has beasts only if learned by taming", taught ~= nil, skill.wild == true)
  if taught then
    check(key .. " has beasts for every rank", #taught, #skill.ranks)
    for rank, rows in ipairs(taught) do
      for i, r in ipairs(rows) do
        check(r[1] .. " row", type(r[2]) == "string" and r[3] <= r[4] and type(r[5]) == "number", true)
        if i > 1 then check(r[1] .. " sorted by level", r[3] >= rows[i - 1][3], true) end
      end
    end
  end
end
check("trainer skills have no beasts", ns.Beasts(ns.SKILLS.growl, 1), nil)
local clawBeasts = ns.Beasts(ns.SKILLS.claw, 1)
check("beasts of unknown zones are left out", #clawBeasts, #ns.TAUGHT_BY.claw[1] - 3)
check("first claw beast", clawBeasts[1].name .. " " .. clawBeasts[1].levels .. " " .. clawBeasts[1].place, "Scrawny Ursera 3-4 zone16593 37, 25")
check("low beast can be tamed", ns.CanTame(clawBeasts[1]), true)
check("high beast can't", ns.CanTame(ns.Beasts(ns.SKILLS.claw, 8)[1]), false)

local function find(look, key, rank)
  for i = 1, 100 do
    local t = _G["BeastTalentsTile" .. i .. look]
    if t and t.pick and t.pick.key == key and t.pick.rank == rank then return t end
  end
end
local function shownTiles(look)
  local n = 0
  for i = 1, 100 do local t = _G["BeastTalentsTile" .. i .. look]; if t and t:IsShown() then n = n + 1 end end
  return n
end
local function rankCount(f)
  local n = 0
  for _, b in ipairs(f.tree.branches) do for _, key in ipairs(b.lanes) do n = n + #ns.SKILLS[key].ranks end end
  return n
end
local function tile(key, rank) return find("", key, rank or 1) end

-- Browse without a pet: nothing trainable, everything still shows.
-- Squares of the ranks that show for a skill, like "2" or "1 2 3".
local function ranksOf(look, key)
  local t = {}
  for rank in ipairs(ns.SKILLS[key].ranks) do local b = find(look, key, rank); if b and b.shown then t[#t + 1] = rank end end
  return table.concat(t, " ")
end
local function toggle(key)
  for _, b in ipairs(ns.testFrame().kids) do if b.key == key and b.shown then return b end end
end
ns.testFrame = function() return BeastTalentsFrameTab and BeastTalentsFrameTab:IsShown() and BeastTalentsFrameTab or BeastTalentsFrame end
local bear = pet
pet = nil
SlashCmdList.BEASTTALENTS("")
check("browse opens", BeastTalentsFrame:IsShown(), true)
check("one square per bear skill", shownTiles(""), 13)
check("the first rank without a pet", ranksOf("", "growl") .. ranksOf("", "swipe"), "11")
check("no arrow on a lone square", tile("growl").arrow.shown, false)
toggle("growl"):Click()
check("growl expands alone", ranksOf("", "growl") .. "/" .. ranksOf("", "claw"), "1 2 3 4 5 6 7/1")
tile("growl", 5):Click()
toggle("growl"):Click()
check("and collapses", ranksOf("", "growl"), "1")
check("the pick goes to the square left", tile("growl").sel.shown, true)
toggle("claw"):Click()
SlashCmdList.BEASTTALENTS(""); SlashCmdList.BEASTTALENTS("")
check("opens folded again", ranksOf("", "claw"), "1")
-- Remembered views: kept when the tree closes, for each family on its own.
toggle("claw"):Click()
ns.OPTIONS[5].set(true)
SlashCmdList.BEASTTALENTS(""); SlashCmdList.BEASTTALENTS("")
check("view remembered", ranksOf("", "claw"), "1 2 3 4 5 6 7 8")
ns.ShowFamily(ns.familyById[2])
check("not for another family", ranksOf("", "claw"), "1")
ns.ShowFamily(ns.familyById[4])
check("and back", ranksOf("", "claw"), "1 2 3 4 5 6 7 8")
check("saved by family", BeastTalentsDB.views[4].claw, true)
ns.OPTIONS[5].set(false)
check("turning it off keeps the open tree", ranksOf("", "claw") .. tostring(BeastTalentsDB.views), "1 2 3 4 5 6 7 8nil")
SlashCmdList.BEASTTALENTS(""); SlashCmdList.BEASTTALENTS("")
check("but forgets it when closed", ranksOf("", "claw"), "1")
ns.OPTIONS[4].set("trainer")
check("trainer-taught only", ranksOf("", "growl") .. "/" .. ranksOf("", "claw") .. "/" .. ranksOf("", "fire"), "1 2 3 4 5 6 7/1/1 2 3 4")
toggle("growl"):Click()
check("folded by hand", ranksOf("", "growl"), "1")
ns.OPTIONS[4].set("all")
check("a square for every bear rank", shownTiles(""), rankCount(ns.familyById[4]))
-- Growl: a square per rank at its own level, 6 per level, straight below each other.
for rank, level in ipairs({ 1, 10, 20, 30, 40, 50, 60 }) do
  local t = tile("growl", rank)
  check("growl " .. rank .. " at its level", t.need.text .. " " .. t.point[5], level .. " " .. (-82 - (level - 1) * 6))
  check("growl " .. rank .. " in its lane", t.point[4], tile("growl").point[4])
  check("growl " .. rank .. " arrow", t.arrow.shown, rank > 1)
end
check("arrow starts below the rank before", tile("growl", 2).arrow.point[5], tile("growl", 1).point[5] - 26)
check("two ranks for one level don't overlap", tile("shadow", 4).point[5], tile("shadow", 3).point[5] - 26 - 9)
check("no open button without pet", BeastTalentsOpen:IsShown(), false)
SlashCmdList.BEASTTALENTS("")
check("toggle closes", BeastTalentsFrame:IsShown(), false)
SlashCmdList.BEASTTALENTS("")
tile("bite"):Click()
check("the window points to the hover", BeastTalentsFrame.detail.why.text, "You haven't learned this rank. Hover its square to see which beasts teach it.")
SlashCmdList.BEASTTALENTS("")
pet = bear

-- Opens as the tree -----------------------------------------------------------
local S = ns.SKILLS
local function service(key, rank, status, cost)
  local r = S[key].ranks[rank]
  services[#services + 1] = { spell = r.spell, status = status, level = r.level, cost = cost or r.cost }
end
pet.knows[S.claw.ranks[1].spell] = true
service("claw", 1, "used"); service("claw", 2, "available"); service("claw", 3, "available"); service("claw", 4, "unavailable")
service("bite", 1, "available"); service("growl", 1, "available"); service("growl", 2, "available"); service("growl", 3, "available")
service("stamina", 1, "available"); service("stamina", 2, "available"); service("fire", 1, "available")
trainerType, ClassTrainerFrame.shown, ClassTrainerFrame.selectedService = 3, true, 2
drawRows()
fire("TRAINER_SHOW")
check("tree replaces the window", BeastTalentsFrame:IsShown(), true)
check("Blizzard's window is see-through", ClassTrainerFrame.alpha, 0)
check("tree sits on top of it", BeastTalentsFrame.point[4], 16)
local GOLD, GREEN, LOCKED = "talents-node-square-yellow", "talents-node-square-green", "talents-node-square-locked"
check("claw 1 is the pet's", tile("claw", 1).frame.atlas, GOLD)
check("claw 2 and 3 are trainable", tile("claw", 2).frame.atlas == GREEN and tile("claw", 3).frame.atlas == GREEN, true)
check("claw 4 needs a level", tile("claw", 4).frame.atlas, LOCKED)
check("the way to the next rank lights up", tile("claw", 2).arrow.lit and not tile("claw", 3).arrow.lit, true)
check("swipe is locked", tile("swipe").frame.atlas, LOCKED)
check("next is claw 2", ns.NextRank(S.claw, ns.ReadContext(ns.familyById[4])), 2)
ns.OPTIONS[4].set("next")
check("only the next ranks", ranksOf("", "claw") .. ranksOf("", "bite") .. ranksOf("", "growl"), "1 211")
ns.OPTIONS[4].set("ready")
check("expands what can be trained now", ranksOf("", "claw") .. "/" .. ranksOf("", "swipe"), "1 2 3 4 5 6 7 8/1")
ns.OPTIONS[4].set("next")
check("next rank at its own level", tile("claw", 2).point[5], -82 - 7 * 6)
do
  local c = { mine = true, level = 20, petRank = function() return 0 end, learned = function(_, rank) return rank == 3 end }
  check("a trainable rank goes before one never learned", ns.NextRank(S.bite, c), 3)
end
check("swipe is off", ns.RankState(S.swipe, 1, ns.ReadContext(ns.familyById[4])), "unlearned")
check("nothing added yet", BeastTalentsTrain.enabled, false)

-- Like talents: click to add, right-click to take back, then Train.
local points = BeastTalentsFrame.points
local free = points.text
tile("claw", 2):Click()
check("click adds", tile("claw", 2).plus.shown and BeastTalentsTrain.text, "Train (1)")
check("its cost is taken off", points.text, free - ns.RankCost(S.claw, 2, ns.ReadContext(ns.familyById[4])))
check("nothing trained or selected yet", tostring(bought) .. ClassTrainerFrame.selectedService, "nil2")
tile("claw", 2):Click()
check("click again keeps it", tile("claw", 2).plus.shown and BeastTalentsTrain.text, "Train (1)")
tile("claw", 2):Click("RightButton")
check("right-click takes back", tile("claw", 2).plus.shown or BeastTalentsTrain.enabled or points.text ~= free, false)
tile("claw", 2):Click("RightButton")
check("right-click never adds", BeastTalentsTrain.enabled, false)
tile("swipe"):Click()
check("a locked rank can't be added", BeastTalentsTrain.enabled, false)
tile("claw", 2):Click(); BeastTalentsTrain:Click(); settle()
check("trained claw 2", bought, S.claw.ranks[2].spell)
check("claw 3 is next", ranksOf("", "claw"), "1 2 3")
check("with gold and gray arrows", tile("claw", 2).arrow.lit and tile("claw", 3).arrow.shown, true)
check("train off", BeastTalentsTrain.enabled, false)
pet.knows[S.swipe.ranks[4].spell] = true; settle()
check("nothing left to fold", toggle("swipe") == nil, #S.swipe.ranks == 5)
pet.knows[S.swipe.ranks[4].spell] = nil
ns.OPTIONS[4].set("all")

-- A higher rank covers the lower ones, and only one rank per skill is trained.
tile("growl", 3):Click()
check("lower ranks come along", tile("growl", 1).plus.shown and tile("growl", 2).plus.shown and BeastTalentsTrain.text, "Train (1)")
tile("growl", 2):Click()
check("clicking a lower one takes nothing away", tile("growl", 3).plus.shown, true)
tile("growl", 2):Click("RightButton")
check("right-clicking it takes the skill back", tile("growl", 1).plus.shown or tile("growl", 3).plus.shown, false)

-- Several at once, one of them scrolled out of view. Blizzard's list stays hidden.
bought = nil
tile("claw", 3):Click(); tile("stamina", 2):Click()
check("two added", BeastTalentsTrain.text, "Train (2)")
check("Blizzard's list stays away", ClassTrainerFrame.alpha .. " " .. BeastTalentsFrame.point[4], "0 16")
BeastTalentsTrain:Click()
check("both trained", pet.knows[S.claw.ranks[3].spell] and pet.knows[S.stamina.ranks[2].spell], true)
check("the list is back to its size", ClassTrainerFrame.ScrollBox.height, 330)
settle()
check("gold after", tile("claw", 3).frame.atlas == GOLD and not tile("claw", 3).plus.shown, true)
check("nothing left to train", BeastTalentsTrain.enabled, false)

-- If the row can't be selected, Train must not buy what is.
bought = nil
local rowButton = ns.RowButton
ns.RowButton = function() end
ClassTrainerFrame.selectedService = 6; drawRows()
tile("bite"):Click(); BeastTalentsTrain:Click()
check("never trains something else", bought, nil)
settle()
check("still added, and says so", BeastTalentsTrain.text .. BeastTalentsFrame.detail.why.text, "Train (1)Not everything was trained. Press Train again, or use Blizzard's list.")
ns.RowButton = rowButton
function issecurevariable() return false end
BeastTalentsTrain:Click()
check("not with a tainted selection", bought, nil)
issecurevariable = nil
tile("bite"):Click()
check("what's added counts against the rest", ns.RankState(S.fire, 1, { mine = true, level = 20, free = S.growl.ranks[3].cost + S.fire.ranks[1].cost - 1, planned = { growl = 3 },
  petRank = function() return 0 end, learned = function() return true end }), "points")

-- Not enough points.
pet.used = 58; drawRows(); settle()
check("fire needs points", ns.RankState(S.fire, 1, ns.ReadContext(ns.familyById[4])), "points")

-- Combat: hidden, Blizzard's window visible again, back afterwards.
fire("PLAYER_REGEN_DISABLED")
combat = true
check("hidden in combat", BeastTalentsFrame:IsShown(), false)
check("Blizzard's window is back", ClassTrainerFrame.alpha, 1)
message = nil
SlashCmdList.BEASTTALENTS("")
check("combat message", message, "Beast Talents: Available after combat")
settle()
combat = false
fire("PLAYER_REGEN_ENABLED")
check("back after combat", BeastTalentsFrame:IsShown(), true)

-- Closing Blizzard's window closes the tree; other trainers are untouched.
ClassTrainerFrame.shown = false
fire("TRAINER_CLOSED")
check("closes together", BeastTalentsFrame:IsShown(), false)
trainerType, ClassTrainerFrame.shown = 0, true
fire("TRAINER_SHOW")
check("class trainer left alone", BeastTalentsFrame:IsShown() or ClassTrainerFrame.alpha ~= 1, false)

-- A pet without a tree keeps Blizzard's window.
trainerType, pet.family, pet.id = 3, "Core Hound", 45
fire("TRAINER_SHOW")
check("boar keeps Blizzard's window", BeastTalentsFrame:IsShown() or ClassTrainerFrame.alpha ~= 1, false)

-- The Pet tab in Blizzard's Talents window.
SlashCmdList.BEASTTALENTS("debug")
ClassTrainerFrame.shown = false
pet.family, pet.id = "Bear", 4
PlayerSpellsFrame = new("Frame", nil, UIParent)
local talents = new("Frame", nil, PlayerSpellsFrame)
PlayerSpellsFrame.TalentsFrame = talents
talents.ClassBackground = new("Texture", nil, talents)
talents.ClassBackground.left, talents.ClassBackground.top = 300, 900
talents.TabSystem = new("Frame", nil, talents)
talents.ButtonsParent = new("Frame", nil, talents)
talents.ButtonsParent.level = 1130 -- covers the tabs and takes the mouse
local primary, secondary = new("Button", nil, talents.TabSystem), new("Button", nil, talents.TabSystem)
talents.TabSystem.tabs = { primary, secondary }
for _, b in ipairs(talents.TabSystem.tabs) do
  b.Text = new("FontString", nil, b)
  b.scripts.OnClick = function(self) primary:SetTabSelected(self == primary); secondary:SetTabSelected(self == secondary) end
end
primary:SetTabSelected(true)
local before = #talents.kids
class = "MAGE"; loadTalents()
check("no tab for a mage", #talents.kids, before)
class = "HUNTER"; loadTalents()
local beast, back = talents.kids[before + 1], talents.kids[before + 2]
check("tab shows", beast.text .. tostring(beast.shown), "Pettrue")
check("tab is above what takes the mouse", beast.level > 1130 and back.level > 1130, true)
check("nothing of Blizzard's is secure", talents.secure or PlayerSpellsFrame.secure, nil)
beast:Click()
local T = BeastTalentsFrameTab
check("tree fills the tab", T:IsShown() and T.point[4] == 300 and T.point[5] == 900, true)
check("tab selected, Blizzard's not", beast.isSelected and primary.alpha == 0 and back.shown, true)
check("no train button", T.detail.train.shown, false)
find("Tab", "bite", 1):Click()
check("the tab can plan too", find("Tab", "bite", 1).plus.shown, true)
T.detail.open:Click()
talents.scripts.OnHide(talents) -- the game may close the talents for Beast Training
ClassTrainerFrame.shown = true; fire("TRAINER_SHOW")
check("and the plan goes along to Beast Training", BeastTalentsFrame.shown and BeastTalentsTrain.text, "Train (1)")
ClassTrainerFrame.shown = false; fire("TRAINER_CLOSED")
beast:Click()
check("closing forgets it", find("Tab", "bite", 1).plus.shown, false)
check("can open Beast Training", T.detail.open.shown and T.detail.open.attr.type, "spell")
-- Every family's tree, and following the pet.
for _, f in ipairs(ns.FAMILIES) do
  ns.ShowFamily(f)
  check(f.name .. " squares", shownTiles("Tab"), rankCount(f))
  local lowest = 0
  for i = 1, 100 do local t = _G["BeastTalentsTile" .. i .. "Tab"]; if t and t:IsShown() then lowest = math.min(lowest, t.point[5] - 28) end end
  check(f.name .. " fits the tab", lowest >= -525, true)
end
pet.family, pet.id = "Cat", 2
settle()
check("a new pet brings its own tree", find("Tab", "prowl", 1) ~= nil and find("Tab", "swipe", 1) == nil, true)
ns.ShowFamily(ns.familyById[5]); settle()
check("picking another family sticks", find("Tab", "charge", 1) ~= nil, true)
check("browsing hides the pet's care", T.care.body.shown, false)
ns.ShowFamily(ns.familyById[9])
find("Tab", "thunderstomp", 4):Click()
check("says when no beast teaches it", T.detail.why.text, "You haven't learned this rank. The beast list has none that teaches it.")
pet.family, pet.id = "Bear", 4
settle()

-- Happiness and loyalty.
local C = T.care
local function careNow() C.scripts.OnUpdate(C, 2) end
careNow()
check("exact happiness", C.text.text .. " " .. C.bar.value, "Happy  842/1000 842")
check("loyalty with its level", C.loyalty.text, "Best Friend (6/6)")
check("gaining", C.arrow.shown and C.arrow.atlas, "minimal-scrollbar-arrow-top")
care.mood, care.rate, care.value, care.loyalty = 1, -1, 100, "Rebellious"; careNow()
check("unhappy and losing", C.text.text .. C.arrow.atlas, "Unhappy  100/1000minimal-scrollbar-arrow-bottom")
check("no level when the stable doesn't tell", C.loyalty.text, "Rebellious")
care.rate = 0; careNow()
check("steady has no arrow", C.arrow.shown, false)
care.max = 0; careNow()
check("mood alone without a number", C.text.text .. C.bar.value, "Unhappy1")
C.body.scripts.OnEnter(C.body)
local was = care
care = nil; careNow()
check("hidden when the game says nothing", C.body.shown, false)
care = was; care.max = 1000; careNow()
check("back again", C.body.shown, true)
-- Values the game marks secret can be shown, never compared or calculated with.
local secret = setmetatable({}, { __lt = function() error("compared a secret") end, __le = function() error("compared a secret") end })
function issecretvalue(v) return rawequal(v, secret) end
care.value, care.max = secret, secret
C.text.SetFormattedText = function(self, _, _, v) self.text = v end
careNow()
check("secret happiness still shows", rawequal(C.bar.value, secret) and rawequal(C.text.text, secret), true)
care.rate = secret; careNow()
check("secret rate means no arrow", C.arrow.shown, false)
issecretvalue = nil
care.value, care.max, care.rate = 842, 1000, 1
SlashCmdList.BEASTTALENTS("debug")

-- Picking a rank the hunter hasn't learned lists the beasts that teach it.
local function tabTile(key) return find("Tab", key, 1) end
local list = T.detail.beasts
tabTile("dash"):Click()
check("dash lists its beasts", list.shown and list.title.text, "14 beasts teach this rank")
check("seven at a time", list.range.text, "1-7, scroll for more")
check("first dash beast", list.rows[1].name.text, ns.Beasts(S.dash, 1)[1].name)
for _ = 1, 20 do list.scripts.OnMouseWheel(list, -1) end
check("scroll stops at the end", list.range.text, "8-14, scroll for more")
check("last dash beast", list.rows[7].name.text, ns.Beasts(S.dash, 1)[14].name)
settle()
check("a refresh keeps the place", list.range.text, "8-14, scroll for more")
tabTile("swipe"):Click()
check("few beasts", list.range.text .. #ns.Beasts(S.swipe, 1), "4")
check("empty rows are blank", list.rows[5].name.text .. list.rows[5].levels.text .. list.rows[5].place.text, "")
tabTile("fire"):Click()
check("trainer skills show no list", list.shown, false)
-- Hovering: a table inside the game's tooltip, one line per beast.
local tip, lines, owner, minWidth = GameTooltip, {}, nil, 0
function tip:SetOwner(o) owner, lines = o, {}; self:Show() end
function tip:IsOwned(o) return owner == o end
function tip:AddLine(t) lines[#lines + 1] = new("FontString", nil, nil); lines[#lines].text = t end
function tip:NumLines() return #lines end
function tip:GetLeftLine(i) return lines[i] end
function tip:SetMinimumWidth(w) minWidth = w end
local dash = tabTile("dash")
dash.scripts.OnEnter(dash)
local grid = tip.kids[#tip.kids]
local cells = grid.cells
local function shownRows(c) local n = 0; for _, cell in pairs(cells[c]) do if cell.shown then n = n + 1 end end return n end
check("a row per beast and a header", shownRows(1) .. " " .. shownRows(5), "15 15")
check("header", cells[1][0].text .. cells[2][0].text .. cells[3][0].text .. cells[4][0].text .. cells[5][0].text, "BeastLevelFamilyZoneAround")
check("cells sit on their own line", cells[1][14].point[2] == lines[grid.lines] and cells[4][14].point[2] == lines[grid.lines], true)
check("one column, one place", cells[3][0].point[4] == cells[3][7].point[4] and cells[3][7].point[4] == cells[3][14].point[4], true)
check("tooltip is wide enough", minWidth, 5 * 80 + 4 * 14)
lines = { lines[1] }; grid.scripts.OnUpdate(grid)
check("comes back when the game rebuilds the tooltip", #lines > 15 and grid.shown, true)
local swipe = tabTile("swipe")
swipe.scripts.OnEnter(swipe)
check("shorter list hides old rows", shownRows(1), 5)
tabTile("fire").scripts.OnEnter(tabTile("fire"))
check("no table for trainer skills", grid.shown or minWidth ~= 0, false)
dash.scripts.OnEnter(dash)
tip:SetOwner(UIParent); grid.scripts.OnUpdate(grid)
check("gone when something else uses the tooltip", grid.shown or minWidth ~= 0, false)
-- Whatever the game hides or refuses, the tooltip must be fitted after its last line.
local fitted
function tip:Show() self.shown = true; fitted = #lines end
function issecretvalue(v) return v == "font" end
swipe.scripts.OnEnter(swipe)
check("hidden font, still a table", grid.shown and shownRows(1) == 5 and fitted == #lines, true)
issecretvalue = nil
function tip:SetMinimumWidth(w) if w ~= 0 then error("refused") end end
swipe.scripts.OnEnter(swipe)
check("no table, plain lines", lines[#lines - 1].text:find(ns.Beasts(S.swipe, 1)[4].name, 1, true), 1)
check("and the box fits them", fitted == #lines and not grid.shown, true)
function tip:SetMinimumWidth(w) minWidth = w end
ns.tableProblem = nil
tip.Show = nil
talents.ClassBackground.left = 350; T.scripts.OnUpdate(T)
check("follows the window", T.point[4], 350)
PlayerSpellsFrame.strata, PlayerSpellsFrame.level = "DIALOG", 40; T.scripts.OnUpdate(T)
check("stays above a lifted window", T.strata .. T.level, "DIALOG5640")
PlayerSpellsFrame.strata = nil
back:Click()
check("back to the talents", T:IsShown() or primary.alpha ~= 1 or back.shown or beast.isSelected, false)
beast:Click(); secondary:Click()
check("secondary leaves the tab", T:IsShown() or primary.alpha ~= 1, false)
primary:Click(); beast:Click()
fire("PLAYER_REGEN_DISABLED"); combat = true
check("tab hidden in combat", T:IsShown() or primary.alpha ~= 1, false)
message = nil; beast:Click()
check("tab says why", message, "Beast Talents: Available after combat")
combat = false; fire("PLAYER_REGEN_ENABLED")
check("tab back after combat", T:IsShown(), true)
-- Beast Training opened from the tab: the normal tree takes over.
trainerType, ClassTrainerFrame.shown = 3, true
fire("TRAINER_SHOW")
check("training window takes over", BeastTalentsFrame:IsShown() and not T:IsShown() and primary.alpha == 1, true)
beast:Click()
check("tab again uncovers the trainer", T:IsShown() and not BeastTalentsFrame:IsShown() and ClassTrainerFrame.alpha == 1, true)
ClassTrainerFrame.shown = false
settle()
check("tab stays without the trainer", T:IsShown(), true)
talents:Hide()
check("closes with the window", T:IsShown() or ns.IsOpen(), false)
talents:Show()
ns.OPTIONS[2].set(false)
check("tab can be turned off", beast.shown, false)
-- The chat line for a learned rank, on screen for a second.
ERR_LEARN_SPELL_S = "You have learned a new spell: %s."
local function line(id, name, start)
  return (start or "You have learned a new spell: ") .. "|cff71d5ff|Hspell:" .. id .. ":0|h[" .. name .. "]|h|r."
end
fire("CHAT_MSG_SYSTEM", "Honey has gone offline.")
fire("CHAT_MSG_SYSTEM", line(133, "Fireball"))
fire("CHAT_MSG_SYSTEM", line(26185, "Charge", "You have unlearned "))
check("other lines show nothing", BeastTalentsNotice, nil)
fire("PLAYER_REGEN_DISABLED"); combat = true
fire("CHAT_MSG_SYSTEM", line(26185, "Charge"))
local N = BeastTalentsNotice
check("the chat line on screen, in combat", N.shown and N.text.text, line(26185, "Charge"))
fire("CHAT_MSG_SYSTEM", line(1264745, "Pinch (Rank 1)"))
N.scripts.OnUpdate(N, 0.9)
check("stays for a second", N.shown and N.text.text, line(26185, "Charge"))
N.scripts.OnUpdate(N, 0.2)
check("then the next one", N.shown and N.text.text, line(1264745, "Pinch (Rank 1)"))
N.scripts.OnUpdate(N, 1.1)
check("then gone", N.shown, false)
check("learned from chat", ns.IsLearned(ns.byLearnSpell[26185].key, ns.byLearnSpell[26185].rank), true)
-- After the fight both show once more.
combat = false; fire("PLAYER_REGEN_ENABLED")
check("again after the fight", N.shown and N.text.text, line(26185, "Charge"))
N.scripts.OnUpdate(N, 1.1); check("both", N.shown and N.text.text, line(1264745, "Pinch (Rank 1)"))
N.scripts.OnUpdate(N, 1.1); fire("PLAYER_REGEN_ENABLED"); check("only once", N.shown, false)
-- Without a readable chat line, by what the hunter knows.
fire("PLAYER_ENTERING_WORLD")
fire("SPELLS_CHANGED"); check("nothing new at login", N.shown, false)
local hiddenLine = {}
function issecretvalue(v) return rawequal(v, hiddenLine) end
combat = true
learned[S.bite.ranks[2].learn] = true
fire("CHAT_MSG_SYSTEM", hiddenLine)
issecretvalue = nil
check("hidden chat line, still noticed", N.shown and N.text.text, line(S.bite.ranks[2].learn, "spell17253"))
N.scripts.OnUpdate(N, 1.1)
fire("CHAT_MSG_SYSTEM", line(S.bite.ranks[2].learn, "Bite")); check("not twice", N.shown, false)
combat = false; fire("PLAYER_REGEN_ENABLED"); check("after the fight too", N.shown, true)
N.scripts.OnUpdate(N, 1.1)
check("kept for the bug report", BeastTalentsCharDB.log[#BeastTalentsCharDB.log]:find("bite2 from spells, in combat") ~= nil, true)

-- The zone tracker: off at first, then what this zone still teaches.
check("no tracker by default", BeastTalentsTracker, nil)
BeastTalentsCharDB.petFilter = "all"
trackerOption("Track pet abilities in this zone").set(true)
local K = BeastTalentsTracker
local function entries()
  local t = {}
  for _, row in ipairs(K.rows) do if row.shown then t[#t + 1] = row.entry.key .. row.entry.rank end end
  return table.concat(t, " ")
end
do -- A higher rank covers the ones below it, also when the game no longer reports those.
  local realZone, realSeen, realLearned = ns.ZoneName, BeastTalentsCharDB.learned, learned
  local function listed(zone)
    ns.ZoneName = function() return zone end
    local t = {}
    for _, e in ipairs((ns.ZoneAbilities())) do t[e.key .. e.rank] = true end
    return t
  end
  local function zoneOf(key, rank) return ns.Beasts(S[key], rank)[1].zone end
  learned, BeastTalentsCharDB.learned = {}, {}
  local level = hunterLevel; hunterLevel = 60
  for _, key in ipairs({ "bite", "claw" }) do
    local zone, zone2 = zoneOf(key, 1), zoneOf(key, 4)
    check(key .. " 1 listed while unlearned", listed(zone)[key .. 1], true)
    BeastTalentsCharDB.learned[key] = { [2] = true }
    check(key .. " 1 gone with rank 2", listed(zone)[key .. 1], nil)
    check(key .. " 4 still listed", listed(zone2)[key .. 4], true)
  end
  check("web 1 still listed", listed(zoneOf("web", 1)).web1, true)
  hunterLevel = level
  ns.ZoneName, BeastTalentsCharDB.learned, learned = realZone, realSeen, realLearned
end
local list, tooHigh = ns.ZoneAbilities()
check("tracker shows", K.shown and #list > 0, true)
local known = list[1]
for _, e in ipairs(list) do
  check("not learned yet " .. e.key .. e.rank, ns.IsLearned(e.key, e.rank), false)
  check("tameable first " .. e.key .. e.rank, ns.CanTame(e.near[1]), true)
  for _, b in ipairs(e.beasts) do check(b.name .. " is here", b.zone, "zone148") end
end
check("claw 3 in Darkshore, claw 2 is learned", entries():find("claw2") == nil and ns.IsLearned("claw", 2), true)
learned[S[known.key].ranks[known.rank].learn] = true
fire("CHAT_MSG_SYSTEM", "x"); K = BeastTalentsTracker
for _, f in ipairs(UIParent.kids) do if f.scripts.OnEvent and f ~= events then f.scripts.OnEvent(f, "SPELLS_CHANGED") end end
settle()
check("a learned rank leaves the list", entries():find(known.key .. known.rank, 1, true), nil)
K.rows[1].scripts.OnEnter(K.rows[1])
check("ability icon", K.rows[1].icon.texture, S[K.rows[1].entry.key].icon)
check("no background at first", K.back.color[4], 0)
trackerOption("Background opacity").set(60)
check("background", K.back.color[4], 0.6)
K.left, K.top = 500, 600
trackerOption("Lock position").set(true)
K.header.scripts.OnDragStart(K.header); K.header.scripts.OnDragStop(K.header)
check("locked stays put", BeastTalentsDB.trackerSpot, nil)
trackerOption("Lock position").set(false)
K.header.scripts.OnDragStart(K.header); K.header.scripts.OnDragStop(K.header)
check("dragged and saved", BeastTalentsDB.trackerSpot[1] .. " " .. BeastTalentsDB.trackerSpot[2], "500 600")
hunterLevel = 1; ns.UpdateTracker()
check("nothing to tame at level 1", entries(), "")
check("but says there is more", K.shown and K.more.text:find("above your level") ~= nil, true)
hunterLevel = 60; ns.UpdateTracker()
check("all in reach at 60", K.more.text, "")
local count60 = #ns.ZoneAbilities()
trackerOption("Lock position").set(true)
K.header.close:Click()
check("the X hides it, locked or not", K.shown or BeastTalentsDB.tracker, false)
check("without folding it", BeastTalentsDB.trackerFolded, nil)
trackerOption("Lock position").set(false)
SlashCmdList.BEASTTALENTS("")
local track = BeastTalentsFrame.track
check("the window offers it back", track.text, "Show zone tracker")
track:Click()
check("and brings it back", K.shown and track.text, "Hide zone tracker")
local zone = zoneText
zoneText, message = "nowhere", nil
track:Click(); track:Click()
check("stays up with nothing to learn", K.shown and entries() == "" and K.more.text, "Nothing to learn here.")
check("so there's nothing to explain", message, nil)
check("one line high", K.view.height, 12)
trackerOption("Hide when there's nothing to learn").set(true)
check("hidden with the option", K.shown, false)
track:Click(); track:Click()
check("says when there's nothing to show", message, "Zone tracker is on. Nothing to show here right now.")
zoneText = zone; ns.UpdateTracker()
check("back where there is something", K.shown, true)
trackerOption("Hide when there's nothing to learn").set(false)
SlashCmdList.BEASTTALENTS("")
K.header:Click()
check("folds", K.view.shown == false and K.header.text.text, "Pet Abilities (" .. count60 .. ")")
K.header:Click()
combat = true; ns.UpdateTracker(); check("can change in combat", K.shown, true); combat = false
-- Every part of the look, through the controls of the options page.
local spot = BeastTalentsDB.trackerSpot
trackerOption("Border size").set(2)
check("border", K.edges[1].shown and K.edges[1].height, 2)
trackerOption("Ability text size").set(18)
check("text size", K.rows[1].title.size, 18)
trackerOption("Font").set("Morpheus"); trackerOption("Outline").set("outline")
check("font and outline", K.rows[1].text.font .. K.rows[1].text.flags, "Fonts\\MORPHEUS.TTFOUTLINE")
trackerOption("Header color").set("class")
check("class color", K.header.text.textColor[1], 0.67)
trackerOption("Custom header color").set({ 0, 0, 1 })
check("a custom color switches to custom", trackerOption("Header color").get() .. K.header.text.textColor[3], "custom1")
trackerOption("Width").set(300)
check("width", K.header.width, 300)
trackerOption("Max height (a longer list scrolls)").set(100)
check("max height", K.view.height .. " " .. K.height, "100 134")
local all, rowsShown = #ns.ZoneAbilities(), 0
for _, row in ipairs(K.rows) do if row.shown then rowsShown = rowsShown + 1 end end
check("every ability is in the list", rowsShown, all)
check("the rest is a scroll away", K.view.wheel and K.bar.shown and K.listHeight > 100, true)
combat = true
K.view.scripts.OnMouseWheel(K.view, -1)
check("scrolls, in combat too", K.view.offset, 40)
combat = false
ns.UpdateTracker(); check("an update keeps the place", K.view.offset, 40)
for _ = 1, 100 do K.view.scripts.OnMouseWheel(K.view, -1) end
check("stops at the end", K.view.offset, K.listHeight - 100)
for _ = 1, 100 do K.view.scripts.OnMouseWheel(K.view, 1) end
check("and at the top", K.view.offset, 0)
trackerOption("Max height (a longer list scrolls)").set(1000)
check("no scrolling when it all fits", K.view.wheel or K.bar.shown, false)
-- Stable masters: this zone's, else the closest zone with one. In this small world a
-- zone's map is 1000 yards wide and starts at 1000 times its area id.
local tipLines = {}
GameTooltip.SetText = function(_, t) tipLines = { t } end
GameTooltip.AddLine = function(_, t) tipLines[#tipLines + 1] = t end
GameTooltip.AddDoubleLine = function(_, a, b) tipLines[#tipLines + 1] = a .. " " .. b end
local function hoverStable() K.header.stable.scripts.OnEnter(K.header.stable); return table.concat(tipLines, "|") end
local side, playerMap = "Horde", 17
function UnitFactionGroup() return side end
Enum = { UIMapType = { Zone = 3 } }
function CreateVector2D(x, y) return { x = x, y = y, GetXY = function(v) return v.x, v.y end } end
C_Map.GetBestMapForUnit = function() return playerMap end
C_Map.GetMapInfo = function(map) return { parentMapID = map ~= 9999 and 9999 or 0 } end
C_Map.GetMapChildrenInfo = function()
  local list = {}
  for _, m in ipairs(ns.STABLE_MASTERS) do list[#list + 1] = { name = "zone" .. m[1], mapID = m[1] } end
  return list
end
C_Map.GetPlayerMapPosition = function() return CreateVector2D(0.5, 0.3) end
C_Map.GetWorldPosFromMapPos = function(map, v) return map == 331 and 2 or 1, CreateVector2D(map * 1000 + v.x * 1000, v.y * 1000) end
local zoneWas = zoneText
zoneText = "zone17"
check("the Horde's in the Barrens, closest first", hoverStable(), "Stable masters in zone17|Sikwa, zone380 (closest) 51.7, 29.7|Reggifuz, zone392 62.2, 39.2|Kelsuwa, zone378 45.3, 58.7")
local taxi = true
function UnitOnTaxi() return taxi end
check("no highlight on a flight path", hoverStable():find("closest", 1, true), nil)
taxi = false
C_Map.GetPlayerMapPosition = function() return CreateVector2D(0.45, 0.6) end
check("it follows the player", hoverStable():match("|(.-) %(closest%)"), "Kelsuwa, zone378")
C_Map.GetPlayerMapPosition = function() return nil end
check("no highlight without a position", hoverStable():find("closest", 1, true), nil)
C_Map.GetPlayerMapPosition = function() return CreateVector2D(0.5, 0.3) end
side = "Alliance"
check("the Alliance's", hoverStable(), "Stable master in zone17|Reggifuz, zone392 62.2, 39.2")
zoneText, playerMap = "zone16", 16
check("none here: the closest zone", hoverStable(), "No stable master in zone16|The closest is in zone15:|Michael, zone513 66, 45.5")
playerMap = 331
C_Map.GetPlayerMapPosition = function() end
check("no position, no guess", hoverStable(), "No stable master in zone16|Couldn't find a close one from here.")
zoneText, side = zoneWas, "Horde"
GameTooltip.SetText, GameTooltip.AddLine, GameTooltip.AddDoubleLine = nil, nil, nil
Enum = nil
trackerOption("Max height (a longer list scrolls)").set(480)
for _, m in ipairs(ns.STABLE_MASTERS) do -- everyone outside the capitals is in a town
  local city = m[1] == 1657 or m[1] == 1537 or m[1] == 1637 or m[1] == 1519 or m[1] == 1638 or m[1] == 1497
  check(m[2] .. " has a town", m[6] ~= nil, not city)
end
-- The Beast Training icon: a secure button apart from the tracker, only out of combat.
local icon = K.header.train
icon.left, icon.top = 700, 650
icon.scripts.OnEnter(icon)
local cast = BeastTalentsCast
check("hover puts the secure button over the icon", cast.shown and cast.secure and cast.point[4] .. " " .. cast.point[5], "700 650")
check("the tracker isn't locked by it", K.secure or K.header.secure or icon.secure, nil)
check("it casts", cast.attr.type .. " " .. cast.attr.spell, "spell spell5149")
cast.scripts.OnLeave(cast)
check("leaving takes it away", cast.shown, false)
icon.scripts.OnEnter(icon)
local function trackerEvent(e) for _, f in ipairs(UIParent.kids) do if f.scripts.OnEvent and f ~= events then f.scripts.OnEvent(f, e) end end end
trackerEvent("PLAYER_REGEN_DISABLED"); combat, message = true, nil
check("gone in combat", cast.shown, false)
icon.scripts.OnEnter(icon); icon:Click(); ns.UpdateTracker()
check("says so in combat", message, "Beast Talents: Available after combat")
combat = false
local petWas = pet; pet = nil
if ns.IsOpen() then ns.CloseTree() end
icon.scripts.OnEnter(icon); cast:Click()
check("without a pet it browses", cast.attr.type == nil and ns.IsOpen(), true)
ns.CloseTree(); pet = petWas
local autoWas = ns.db.auto; ns.db.auto = false; clock = clock + 10
check("auto off: Blizzard's window", ns.WantsTree(), false)
icon.scripts.OnEnter(icon); cast:Click()
check("but from the icon it's the tree", ns.WantsTree(), true)
clock = clock + 10
check("only that once", ns.WantsTree(), false)
ns.db.auto = autoWas
K.bottom = 100
trackerOption("Grow direction").set("up")
check("grows up from its bottom", K.point[1] .. K.point[5], "BOTTOMLEFT100")
check("the header goes to the bottom right away", K.header.point[1], "BOTTOMLEFT")
check("the list sits on top of it", K.view.point[1] .. K.view.point[3] .. K.view.point[5], "BOTTOMLEFTTOPLEFT8")
K.header:Click()
check("folded, it stays where it was", K.header.point[1] .. K.point[1] .. K.point[5], "BOTTOMLEFTBOTTOMLEFT100")
K.header:Click()
K.bottom = 140
K.header.scripts.OnDragStart(K.header); K.header.scripts.OnDragStop(K.header)
check("dragging saves the bottom", BeastTalentsDB.trackerSpot[2], 140)
K.bottom, K.top = 100, 620
trackerOption("Grow direction").set("down")
check("and back down from the top", K.header.point[1] .. K.point[1] .. K.point[5] .. K.view.point[5], "TOPLEFTTOPLEFT620-8")
instance = true; trackerOption("Hide in dungeons and raids").set(true)
trackerOption("Grow direction").set("up")
check("changed while hidden: the old corner holds", BeastTalentsDB.trackerSpot[2], 620)
instance = false; ns.UpdateTracker()
check("until it shows", K.point[1] .. K.point[5], "BOTTOMLEFT100")
trackerOption("Hide in dungeons and raids").set(false)
trackerOption("Show ability icons").set(false); trackerOption("Show pet types").set(false)
check("no icons or pets", K.rows[1].icon.shown or K.rows[1].pets.shown, false)
trackerOption("Show coordinates").set(false)
check("no coordinates", K.rows[1].text.text:find("|cff"), nil)
hunterLevel = 1; trackerOption("List beasts above my level").set(true)
check("higher beasts in red", K.rows[1].shown and K.rows[1].text.text:find("|cffff5a4d") ~= nil and K.more.text, "")
hunterLevel = 60
trackerOption("Hide in dungeons and raids").set(true); instance = true; ns.UpdateTracker()
check("hidden in a dungeon", K.shown, false)
instance = false; ns.UpdateTracker()
trackerOption("Hide in combat").set(true)
local function trackerEvent(e) for _, f in ipairs(UIParent.kids) do if f.scripts.OnEvent and f ~= events and f ~= Settings.main then f.scripts.OnEvent(f, e) end end end
trackerEvent("PLAYER_REGEN_DISABLED"); check("hidden in combat", K.shown, false)
trackerEvent("PLAYER_REGEN_ENABLED"); check("back after", K.shown, true)
-- The page's own controls.
local sub = Settings.sub.page
sub.scripts.OnShow(sub)
local sliders, swatches = 0, 0
local function visit(f)
  for _, kid in ipairs(f.kids or {}) do
    if kid.Init and kid.Slider and kid.min then
      sliders = sliders + 1
      kid.Slider:SetValue(kid.max)
      check("label", kid.labels[2](kid.max):match("^%d+") ~= nil, true)
    elseif kid.kind == "Button" and kid.width == 40 then
      swatches = swatches + 1
      kid:Click()
      ColorPickerFrame.rgb = { 0.2, 0.4, 0.6 }; ColorPickerFrame.info.swatchFunc()
    elseif kid.kind == "DropdownButton" then
      local root = { SetScrollMode = function() end }
      function root:CreateRadio(name, isOn, set) assert(name); if isOn() then self.on = (self.on or 0) + 1 end; self.last = set end
      kid.menu(kid, root)
      check("one choice is on", root.on, 1)
    end
    visit(kid)
  end
end
visit(sub)
check("sliders and colors", sliders .. " " .. swatches, "11 7")
check("sliders set", trackerOption("Width").get() .. " " .. trackerOption("Background opacity").get(), "500 100")
check("colors set", trackerOption("Ability color").get()[2], 0.4)
ColorPickerFrame.info.cancelFunc()
check("cancel takes it back", trackerOption("Coordinates color").get()[1], 0.6)
trackerOption("Reset look").set()
check("reset", trackerOption("Width").get() .. K.point[1], "260TOPLEFT")
trackerOption("Reset position").set()
check("back beside the quest tracker", K.point[1] .. tostring(BeastTalentsDB.trackerSpot), "TOPRIGHTnil")
BeastTalentsDB.trackerSpot = spot

local most, petsOf = 0, {}
for id in pairs((function() local z = {}; for _, ranks in pairs(ns.TAUGHT_BY) do for _, rows in ipairs(ranks) do for _, b in ipairs(rows) do z[b[5]] = true end end end return z end)()) do
  zoneText = "zone" .. id; ns.UpdateTracker()
  most = math.max(most, K.height)
  for _, row in ipairs(K.rows) do if row.shown then petsOf[row.entry.key] = row.pets.text end end
end
check("never too long", most > 200 and most < 540, true)
check("families that can use it", petsOf.claw, "Bear, Bird of Prey, Carrion Bird, Cat, Crab, Raptor, Scorpid")
check("or the few that can't", petsOf.dash, "All except Bat, Bird of Prey, Carrion Bird, Wind Serpent")
zoneText = "nowhere"; ns.UpdateTracker()
check("still there where nothing is taught", K.shown, true)
zoneText = "zone148"; ns.UpdateTracker(); check("and back", K.shown, true)
trackerOption("Track pet abilities in this zone").set(false)
check("turned off", K.shown, false)
-- Whose abilities: the menu's four choices.
zoneText = "zone148"; hunterLevel = 60
trackerOption("Track pet abilities in this zone").set(true)
local radios
local function Menu(prefix)
  local menu = {}
  function menu:CreateTitle(text) radios[prefix .. text] = {} end
  function menu:CreateButton(text) return Menu(prefix .. text .. " > ") end
  function menu:CreateRadio(text, on, set) radios[prefix .. text] = { on = on, set = set } end
  return menu
end
MenuUtil = { CreateContextMenu = function(owner, fill) radios = {}; fill(owner, Menu("")) end }
local function choose(text) K.header.filter:Click(); radios[text].set() end
local function on() K.header.filter:Click(); local t = {}; for text, r in pairs(radios) do if r.on and r.on() then t[#t + 1] = text end end; table.sort(t); return table.concat(t, ", ") end
local function families()
  local t = {}
  for _, e in ipairs(ns.ZoneAbilities()) do
    for _, f in ipairs(ns.FAMILIES) do for _, b in ipairs(f.tree.branches) do for _, l in ipairs(b.lanes) do if l == e.key then t[f.name] = true end end end end
  end
  return t
end
local everything, stable, atStable, petBefore = #ns.ZoneAbilities(), {}, false, pet
check("all types", on(), "All pet types")
C_StableInfo.GetStabledPetList = function() return stable end
C_StableInfo.IsAtStableMaster = function() return atStable end
local slot1 = { petNumber = 7, name = "Honey", level = 20, familyName = "Bear", icon = 132183, slotID = 1 }
C_StableInfo.GetStablePetInfo = function() return slot1 end
BeastTalentsCharDB.petFilter = nil
pet = { family = "Bear", id = 4, level = 20, total = 60, used = 0, knows = {} }; ns.UpdateTracker()
check("no stabled pets: the current one", on(), "Current pet")
local bearOnly = #ns.ZoneAbilities()
check("fewer than for all", bearOnly < everything, true)
for _, e in ipairs(ns.ZoneAbilities()) do check("a bear can use " .. e.key, families().Bear, true) end
stable = { { petNumber = 8, name = "Whiskers", level = 16, familyName = "chat", icon = 132185, slotID = 2 }, { petNumber = 9, name = "Webby", level = 12, familyName = "Spider", icon = 1, slotID = 3 } }
ns.UpdateTracker()
check("with stabled pets: those", on(), "All stabled pet types")
check("with the current one", #ns.ZoneAbilities() >= bearOnly and families().Bear, true)
check("known by icon in another language", ns.StabledPets()[1].family, 2)
check("the list is kept", #BeastTalentsCharDB.stabled, 2)
stable = {}
check("an empty answer away from a stable isn't believed", #ns.StabledPets(), 2)
atStable = true; check("at a stable master it is", #ns.StabledPets(), 0)
atStable = false
stable = { { petNumber = 9, name = "Webby", level = 12, familyName = "Spider", icon = 132196, slotID = 2 } }
choose("Specific pet > Webby (Spider), level 12")
check("one pet, remembered", on() .. BeastTalentsCharDB.petFilter.number, "Specific pet > Webby (Spider), level 129")
K.header.filter:Click(); check("the current one is there too", radios["Specific pet > Honey (Bear), current"] ~= nil, true)
zoneText = "nowhere"; ns.UpdateTracker()
check("says for whom there's nothing", K.more.text, "Nothing to learn here for Webby (Spider).")
stable = { { petNumber = 8, name = "Whiskers", level = 16, familyName = "Cat", icon = 132185, slotID = 2 } }; ns.UpdateTracker()
check("a pet that's gone", K.more.text, "Webby isn't with you anymore.")
slot1 = { petNumber = 9, name = "Webby", level = 12, familyName = "Spider", icon = 132196, slotID = 1 }; pet = nil; ns.UpdateTracker()
check("taken out of the stable it's still the one", K.more.text, "Nothing to learn here for Webby (Spider).")
choose("Current pet"); check("the current one, dismissed", K.more.text, "Nothing to learn here for Webby (Spider).")
slot1 = nil; ns.UpdateTracker(); check("no current pet", K.more.text, "You have no current pet.")
combat = true; choose("All pet types"); combat = false
check("can change in combat", K.more.text, "Nothing to learn here.")
zoneText = "zone148"; ns.UpdateTracker(); check("everything again", #ns.ZoneAbilities(), everything)
pet, C_StableInfo.GetStabledPetList = petBefore, nil
trackerOption("Track pet abilities in this zone").set(false)

-- The data bar segment, with the tracker off. A bar shows its icon at 980 to 994 and
-- then, from 1000, a text whose icons take 20 each, the first of which is the pet filter.
local broker = brokers["Beast Talents"]
local function icons(s) return select(2, s:gsub("|T", "")) end
trackerEvent("SPELLS_CHANGED"); settle()
check("an icon for the filter, the stables and each ability", icons(broker.text), 2 + #ns.ZoneAbilities())
local bar = CreateFrame("Button", nil, UIParent)
local barIcon, barText = bar:CreateTexture(), bar:CreateFontString()
function bar:GetRegions() return barIcon, barText end
barIcon.left, barIcon.top, barIcon.width, barIcon.height = 980, 30, 14, 14
barText.left, barText.top, barText.width, barText.height = 1000, 30, 20 * icons(broker.text), 14
barText.text, barText.justify = broker.text, "LEFT"
function barText:GetNumLines() return self.lines or 1 end
function barText:GetJustifyH() return self.justify end
local mouse = { 1025, 20 }
function GetCursorPosition() return unpack(mouse) end
local tip
GameTooltip.SetText = function(_, text) tip = text end
GameTooltip.IsOwned = function() return true end
GameTooltip.Hide = function() tip = nil end
broker.OnEnter(bar)
local watch
for _, f in ipairs(UIParent.kids) do if rawget(f, "button") == bar then watch = f end end
local function hover(x, y) mouse = { x, y or 20 }; watch.scripts.OnUpdate(watch); return tip end
check("hover starts watching", watch.shown, true)
check("the stable icon", hover(1025):find("table master") ~= nil, true)
local here = ns.ZoneAbilities()
check("the first ability", hover(1045), ns.SkillName(S[here[1].key]) .. " (Rank " .. here[1].rank .. ")")
check("the second", hover(1065), ns.SkillName(S[here[2].key]) .. " (Rank " .. here[2].rank .. ")")
check("the pet filter", hover(1005), "Abilities for all pet types")
radios = nil; broker.OnClick(bar); check("opens its menu", radios["Current pet"] ~= nil, true)
check("past the end", hover(1000 + 20 * icons(broker.text) + 5), nil)
check("no secure button for those", cast.shown, false)
check("Beast Training", hover(987), "Beast Training")
check("ready to cast, over the icon", cast.shown and cast.point[4] .. " " .. cast.point[5], "980 30")
check("the bar isn't locked by it", bar.secure, nil)
broker.OnLeave(bar); cast.scripts.OnLeave(cast)
check("leaving ends it", watch.shown or cast.shown, false)
-- Wrapped on a vertical bar: two in each line, centered.
barText.justify, barText.width, barText.lines = "CENTER", 40, math.ceil(icons(broker.text) / 2)
barText.height = 14 * barText.lines
broker.OnEnter(bar)
check("second line, first icon", hover(1005, 10), ns.SkillName(S[here[1].key]) .. " (Rank " .. here[1].rank .. ")")
broker.OnLeave(bar)
trackerEvent("PLAYER_REGEN_DISABLED"); combat, message = true, nil
check("dimmed in combat", broker.iconR, 0.4)
broker.OnEnter(bar); hover(987); broker.OnClick(bar)
check("can't cast in combat, and says so", cast.shown or message, "Beast Talents: Available after combat")
hover(1025); broker.OnClick(bar)
combat = false; trackerEvent("PLAYER_REGEN_ENABLED")
hover(987); check("ready again after it", cast.shown and broker.iconR, 1)
cast.under = bar; bar.shown = false; cast.scripts.OnUpdate(cast); watch.scripts.OnUpdate(watch)
check("gone with the bar", cast.shown or watch.shown, false)
-- With the bar's Show Label on.
bar.shown = true
barText.text, barText.justify, barText.lines = "mini tracker: " .. broker.text, "LEFT", 1
barText.width = barText:GetUnboundedStringWidth()
broker.OnEnter(bar); check("a label moves the icons along", hover(1000 + 5 * 12 + 25):find("table master") ~= nil, true)
broker.OnLeave(bar)
-- The pet's status.
local state = brokers["Beast Talents: pet status"]
local foods = { "Meat", "Fish" }
C_PetInfo.GetPetFoodTypes = function() return foods end
C_StableInfo.GetStablePetFoodTypes = function() return { "Fungus" } end
local function refreshStatus() trackerEvent("UNIT_HAPPINESS") end
care = { mood = 3, damage = 125, rate = 1, loyalty = "Best Friend", value = 800, max = 1000 }
local function widths() local a, b = state.text:match("WHITE8X8:%d+:(%d+):.-WHITE8X8:%d+:(%d+):"); return a and a .. "+" .. b end
refreshStatus()
check("bar at 80%", widths(), "47+12")
check("a smile", state.icon, "UI-PetHappiness")
check("loyalty going up, no number", state.text:find("Best Friend |A:minimal-scrollbar-arrow-top", 1, true) ~= nil and state.text:find("800"), nil)
care.mood, care.value, care.rate = 1, 100, -1; refreshStatus()
check("a frown and an arrow down", state.icon .. tostring(state.text:find("arrow-bottom", 1, true) ~= nil), "UI-PetMadtrue")
local secret = setmetatable({}, { __div = function() error("calculated with a secret") end })
issecretvalue = function(v) return rawequal(v, secret) end
care.value = secret; refreshStatus(); check("hidden: the last one known", widths(), "6+53")
care.mood = 3; refreshStatus(); check("but never outside the mood's third", widths(), "39+20")
do -- The same on EllesmereUI's bar: a real status bar takes the hidden number, without a hover.
  local eBar = CreateFrame("Frame", "EllesmereUIDataBarsBar1", UIParent)
  local content = CreateFrame("Frame", nil, CreateFrame("Frame", nil, eBar))
  local other, button = CreateFrame("Button", nil, content), CreateFrame("Button", nil, content)
  local hiddenText, fs = other:CreateFontString(), button:CreateFontString()
  hiddenText.text = secret
  function other:GetRegions() return hiddenText end
  function button:GetRegions() return fs end
  function fs:GetText() return (self.label or "") .. state.text end -- as the bar does
  function fs:GetFont() return "font", 20, "" end
  local function real() for _, k in ipairs(button.kids) do if k.kind == "StatusBar" then return k end end end
  clock = clock + 20; refreshStatus()
  local b = real()
  check("a real bar with the hidden number", b and b.shown and rawequal(b.value, secret) and b.max, 1000)
  check("on an empty space of its size", state.text:match("spacer:(%d+:%d+)"), b.height .. ":" .. b.width)
  check("sized by the text", b.width, 90)
  check("at the start of the text", b.point[1] .. b.point[4], "LEFT0")
  check("the mood's color", b.barColor[2], 0.65)
  fs.label = "Pet: "; refreshStatus(); check("after a label", b.point[4], 20)
  fs.label, fs.GetNumLines, fs.height = nil, function() return 4 end, 80
  refreshStatus(); check("first line on a vertical bar", b.point[1] .. b.point[5], "TOP-3")
  fs.GetNumLines = nil
  fs.GetText = function() return "another source" end; refreshStatus()
  check("not on another source", b.shown, false)
  fs.GetText = function() return state.text end; refreshStatus(); refreshStatus()
  check("back again", b.shown and #button.kids, 2)
  local was = care; care = nil; refreshStatus(); check("gone without a pet", b.shown, false); care = was
  care.value = 500; refreshStatus(); check("a known number is drawn in the text", b.shown == false and widths(), "45+45")
  care.value = secret; refreshStatus(); check("and hidden again", b.shown, true)
  eBar.kids = {}; BeastTalentsDB.barText = nil
end
issecretvalue = nil; care.value, care.rate = 800, 0; refreshStatus()
check("no arrow while nothing changes", state.text:find("|A:", 1, true), nil)
-- Experience.
local petXP = { 1000, 4000 }
function GetPetExperience() return unpack(petXP) end
local function xpBar() return state.text:match("Best Friend (.-) |TInterface.Icons") end
local levelWas = hunterLevel
hunterLevel = pet.level + 1; refreshStatus()
check("a quarter, in purple", (xpBar():gsub("|TInterface.Buttons.WHITE8X8:%d+:(%d+):0:0:8:8:0:8:0:8:([%d:]+)|t", "%1=%2 ")), "15=147:0:140 44=45:45:45 ")
local xpTip = {}
GameTooltip.AddLine = function(_, text) xpTip[#xpTip + 1] = text end
barText.text, barText.width = state.text, 200
state.OnEnter(bar); barText.text = state.text
xpTip = {}; check("exact numbers on hover", hover(1000 + 40 + 50 + 5) .. "|" .. table.concat(xpTip, "|"), "Pet level " .. pet.level .. "|1000 / 4000 XP (25%)|3000 to level " .. pet.level + 1)
state.OnLeave(bar)
hunterLevel = pet.level; refreshStatus(); barText.text = state.text
check("full at the hunter's level", select(2, xpBar():gsub("|T", "")), 1)
state.OnEnter(bar); xpTip = {}; hover(1000 + 40 + 50 + 5); check("and says so", xpTip[1], "Max for your level"); state.OnLeave(bar)
GetPetExperience = nil; hunterLevel = levelWas; refreshStatus(); check("unknown: no bar", xpBar(), nil)
BeastTalentsDB.barText = nil; refreshStatus()
barText.text, barText.width = state.text, 200
local lines = {}
GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
state.OnEnter(bar)
barText.text = state.text -- as the bar does
lines = {}; hover(985); check("smiley", table.concat(lines, "|"):find("Loyalty: Best Friend", 1, true) ~= nil, true)
lines = {}; check("food", hover(1000 + 40 + 5 * 10 + 5) .. " " .. table.concat(lines, ", "), "Honey eats Meat, Fish")
state.OnLeave(bar)
function barText:GetFont() return "font", 26, "" end
state.OnEnter(bar); check("grows with the text", widths(), "94+23"); state.OnLeave(bar)
barText.GetFont, BeastTalentsDB.barText = nil, nil
function UnitIsDead() return true end
refreshStatus(); check("dead", state.text:match("^Pet is dead") and state.icon, nil)
UnitIsDead = nil
local out = pet; pet = nil
slot1 = { petNumber = 7, name = "Honey", level = 20, familyName = "Bear", icon = 132183, slotID = 1 }; refreshStatus()
check("dismissed: says so, and keeps the food", state.text:match("^No pet out |T") ~= nil, true)
slot1 = nil; refreshStatus(); check("no pet at all", state.text, "No pet out")
pet = out; GameTooltip.AddLine = nil
zoneText = "nowhere"; trackerEvent("ZONE_CHANGED_NEW_AREA"); settle()
check("only the filter and stables where nothing is taught", icons(broker.text), 2)
check("the tracker stayed off", K.shown, false)
GameTooltip.SetText, GameTooltip.IsOwned, GameTooltip.Hide = nil, nil, nil
zoneText = "zone148"
combat = false; fire("PLAYER_REGEN_ENABLED")
fire("CHAT_MSG_SYSTEM", line(99999999, ns.SkillName(S.sonicblast) .. " (Rank 2)"))
check("Sonic Blast goes by name", ns.IsLearned("sonicblast", 2), true)
for _ = 1, 5 do N.scripts.OnUpdate(N, 1.1) end
issecretvalue = function() return true end
fire("CHAT_MSG_SYSTEM", line(26185, "Charge"))
check("a hidden line is left alone", N.shown, false)
issecretvalue = nil
SlashCmdList.BEASTTALENTS("test")
check("test line", N.shown and N.text.text, line(17254, ns.SkillName(S.bite)))

realPrint(count .. " checks, " .. fails .. " failed (Forever)")
os.exit(fails == 0 and 0 or 1)
