local _, ns = ...

-- The zone tracker: the pet abilities the hunter hasn't learned yet and can learn by
-- taming in this zone, in a list like the game's quest tracker. Off by default.
-- It only shows text of our own, so it can stay up and change in combat.

local WIDTH = 260
local ICON, TEXT = 26, 36  -- size of an ability's icon, and where the text next to it starts
local BEASTS = 3           -- beasts listed under an ability; its tooltip has them all
local MAX_HEIGHT = 480     -- so a new hunter's list doesn't fill the screen
local BACKGROUND = { none = 0, light = 0.3, dark = 0.6, solid = 0.95 }
local tracker

-- What can be learned here: { key, rank, beasts = all in this zone, near = those the
-- hunter can tame } in order of pet level. And how many ranks are only taught by
-- beasts of a higher level than the hunter.
function ns.ZoneAbilities()
  local list, tooHigh = {}, 0
  local zone = ns.ZoneName()
  if not zone then return list, tooHigh end
  for key, skill in pairs(ns.SKILLS) do
    for rank in ipairs(skill.ranks) do
      local here, near = {}, {}
      for _, beast in ipairs(ns.Beasts(skill, rank) or {}) do
        if beast.zone == zone then
          here[#here + 1] = beast
          if ns.CanTame(beast) then near[#near + 1] = beast end
        end
      end
      if #here > 0 and not ns.IsLearned(key, rank) then
        if #near > 0 then
          list[#list + 1] = { key = key, rank = rank, beasts = here, near = near }
        else
          tooHigh = tooHigh + 1
        end
      end
    end
  end
  table.sort(list, function(a, b)
    local x, y = ns.SKILLS[a.key].ranks[a.rank].level, ns.SKILLS[b.key].ranks[b.rank].level
    if x ~= y then return x < y end
    if a.key ~= b.key then return a.key < b.key end
    return a.rank < b.rank
  end)
  return list, tooHigh
end

local function Title(entry) return ns.SkillName(ns.SKILLS[entry.key]) .. " (Rank " .. entry.rank .. ")" end

-- Which families can use a skill, in as few words as that takes.
local function Users(key)
  local can, cannot = {}, {}
  for _, family in ipairs(ns.FAMILIES) do
    local list = cannot
    for _, branch in ipairs(family.tree.branches) do
      for _, lane in ipairs(branch.lanes) do
        if lane == key then list = can end
      end
    end
    list[#list + 1] = family.name
  end
  if #cannot == 0 then return "All families" end
  if #cannot < #can then return "All except " .. table.concat(cannot, ", ") end
  return table.concat(can, ", ")
end

local function RowTooltip(self)
  local entry = self.entry
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:SetText(Title(entry), 1, 0.82, 0)
  GameTooltip:AddLine("Needs pet level " .. ns.SKILLS[entry.key].ranks[entry.rank].level, 1, 1, 1)
  GameTooltip:AddLine("Pets: " .. Users(entry.key), 0.7, 0.7, 0.7, true)
  GameTooltip:AddLine(" ")
  ns.AddBeastTable(self, entry.beasts, RowTooltip)
  GameTooltip:AddLine(ns.BEAST_CREDIT, 0.5, 0.5, 0.5)
  GameTooltip:Show()
end

local function CreateRow(i)
  local row = CreateFrame("Frame", nil, tracker.body)
  tracker.rows[i] = row
  row:SetWidth(WIDTH)
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetPoint("TOPLEFT", 4, 0)
  row.icon:SetSize(ICON, ICON)
  row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local above
  for _, part in ipairs({ "title", "pets", "text" }) do
    local fs = row:CreateFontString(nil, "ARTWORK", "ObjectiveTrackerLineFont")
    row[part] = fs
    if above then fs:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -2) else fs:SetPoint("TOPLEFT", TEXT, 0) end
    fs:SetWidth(WIDTH - TEXT)
    above = fs
  end
  row.pets:SetTextColor(0.45, 0.7, 0.9)
  row.text:SetTextColor(0.8, 0.8, 0.8)
  row:EnableMouse(true)
  row:SetMouseClickEnabled(false) -- clicks go through to the world
  row:SetScript("OnEnter", function(self) self.title:SetTextColor(1, 0.82, 0); RowTooltip(self) end)
  row:SetScript("OnLeave", function(self) self.title:SetTextColor(0.75, 0.61, 0); GameTooltip_Hide() end)
  row.title:SetTextColor(0.75, 0.61, 0)
  return row
end

local function Place()
  local spot = ns.db.trackerSpot
  tracker:ClearAllPoints()
  if spot then tracker:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", spot[1], spot[2])
  else tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -320, -260) end -- left of the quest tracker
end

local function CreateTracker()
  tracker = CreateFrame("Frame", "BeastTalentsTracker", UIParent)
  tracker.rows = {}
  tracker:SetSize(WIDTH, 26)
  tracker:SetFrameStrata("LOW")
  tracker:SetClampedToScreen(true)
  tracker:SetMovable(true)
  tracker:SetDontSavePosition(true) -- saved with our own settings
  Place()
  tracker.back = tracker:CreateTexture(nil, "BACKGROUND")
  tracker.back:SetPoint("TOPLEFT", -8, 6)
  tracker.back:SetPoint("BOTTOMRIGHT", 8, -8)

  local header = CreateFrame("Button", nil, tracker)
  tracker.header = header
  header:SetPoint("TOPLEFT")
  header:SetSize(WIDTH, 26)
  header.art = header:CreateTexture(nil, "BACKGROUND")
  header.art:SetPoint("CENTER")
  header.art:SetAtlas("UI-QuestTracker-Secondary-Objective-Header", true)
  header.line = header:CreateTexture(nil, "BACKGROUND")
  header.line:SetHeight(1)
  header.line:SetPoint("BOTTOMLEFT")
  header.line:SetPoint("BOTTOMRIGHT")
  header.text = header:CreateFontString(nil, "ARTWORK", "ObjectiveTrackerHeaderFont")
  header.text:SetPoint("LEFT", 7, 0)
  header.fold = header:CreateTexture(nil, "ARTWORK")
  header.fold:SetPoint("RIGHT", 1, 0)
  header:RegisterForDrag("LeftButton")
  header:SetScript("OnDragStart", function()
    if ns.db.trackerLocked then return end
    tracker.moving = true
    tracker:StartMoving()
  end)
  header:SetScript("OnDragStop", function()
    if not tracker.moving then return end
    tracker.moving = nil
    tracker:StopMovingOrSizing()
    ns.db.trackerSpot = { tracker:GetLeft(), tracker:GetTop() }
    Place()
  end)
  header:SetScript("OnClick", function()
    ns.db.trackerFolded = not ns.db.trackerFolded
    ns.UpdateTracker()
  end)
  header:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Pet abilities to learn in " .. (ns.ZoneName() or "this zone"), 1, 0.82, 0)
    GameTooltip:AddLine(ns.db.trackerLocked and "Click to fold or unfold." or "Click to fold or unfold. Drag to move.", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  header:SetScript("OnLeave", GameTooltip_Hide)

  tracker.body = CreateFrame("Frame", nil, tracker)
  tracker.body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -8)
  tracker.body:SetSize(WIDTH, 1)
  tracker.more = tracker.body:CreateFontString(nil, "ARTWORK", "ObjectiveTrackerLineFont")
  tracker.more:SetWidth(WIDTH - TEXT)
  tracker.more:SetTextColor(0.6, 0.6, 0.6)
end

-- Its font: EllesmereUI's while that look is on, else the quest tracker's.
local function SetFont(fs, own)
  local r, g, b = fs:GetTextColor() -- a font object brings its own color
  fs:SetFontObject(own)
  if r then fs:SetTextColor(r, g, b) end
  fs:SetJustifyH("LEFT")
  if ns.UseEUI() then ns.eui.Font(fs) end
end

function ns.UpdateTracker()
  local list, tooHigh = {}, 0
  if ns.db.tracker then list, tooHigh = ns.ZoneAbilities() end
  if #list + tooHigh == 0 then
    if tracker then tracker:Hide() end
    return
  end
  if not tracker then CreateTracker() end

  tracker.back:SetColorTexture(0, 0, 0, BACKGROUND[ns.db.trackerBack] or 0)
  local header, folded, skin = tracker.header, ns.db.trackerFolded, ns.UseEUI()
  header.art:SetShown(not skin)
  header.line:SetShown(skin)
  if skin then header.line:SetColorTexture(ns.eui.GetAccentColor()) end
  SetFont(header.text, "ObjectiveTrackerHeaderFont")
  header.text:SetText("Pet Abilities" .. (folded and " (" .. #list .. ")" or ""))
  header.fold:SetAtlas(folded and "ui-questtrackerbutton-secondary-expand" or "ui-questtrackerbutton-secondary-collapse", true)
  tracker.body:SetShown(not folded)

  local shown, y = 0, 0
  for i, entry in ipairs(list) do
    local text = {}
    for n = 1, math.min(#entry.near, BEASTS) do
      local beast = entry.near[n]
      text[n] = "- " .. beast.name .. " (" .. beast.levels .. (beast.kind and ", " .. beast.kind or "") .. ")"
        .. (beast.spot and "  |cff999999" .. beast.spot .. "|r" or "")
    end
    if #entry.near > BEASTS then text[#text + 1] = "|cff999999+" .. #entry.near - BEASTS .. " more|r" end
    local row = tracker.rows[i] or CreateRow(i)
    row.entry = entry
    for _, fs in ipairs({ row.title, row.pets, row.text }) do SetFont(fs, "ObjectiveTrackerLineFont") end
    row.icon:SetTexture(ns.SKILLS[entry.key].icon)
    row.title:SetText(Title(entry))
    row.pets:SetText(Users(entry.key))
    row.text:SetText(table.concat(text, "\n"))
    local height = row.title:GetStringHeight() + 2 + row.pets:GetStringHeight() + 2 + row.text:GetStringHeight()
    if y + height > MAX_HEIGHT then break end
    shown = i
    row:SetPoint("TOPLEFT", 0, -y)
    row:SetHeight(height)
    row:Show()
    y = y + height + 10
  end
  for i = shown + 1, #tracker.rows do tracker.rows[i]:Hide() end

  local more = {}
  if #list > shown then more[1] = "+" .. #list - shown .. " more to learn here" end
  if tooHigh > 0 then more[#more + 1] = "+" .. tooHigh .. " from beasts above your level" end
  SetFont(tracker.more, "ObjectiveTrackerLineFont")
  tracker.more:SetText(table.concat(more, "\n"))
  tracker.more:SetPoint("TOPLEFT", TEXT, -y)
  -- The background covers what shows.
  local height = #more > 0 and y + tracker.more:GetStringHeight() or y - 10
  tracker:SetHeight(folded and 26 or 26 + 8 + height)
  tracker:Show()
end

-- One update per burst of events. New levels and spells take a moment to show up.
local pending = false
local function UpdateSoon()
  if pending or not ns.db.tracker then return end
  pending = true
  C_Timer.After(0.5, function() pending = false; ns.UpdateTracker() end)
end

-- Called at login, for hunters.
function ns.StartTracker()
  local frame = CreateFrame("Frame")
  for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "CHAT_MSG_SYSTEM" }) do
    frame:RegisterEvent(event)
  end
  frame:SetScript("OnEvent", UpdateSoon)
  UpdateSoon()
end
