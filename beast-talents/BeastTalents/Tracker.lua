local _, ns = ...

-- The zone tracker: the pet abilities the hunter hasn't learned yet and can learn by
-- taming in this zone, in a list like the game's quest tracker. Off by default.
-- It only shows text of our own, so it can stay up and change in combat.

local WIDTH = 260
local BEASTS = 3     -- beasts listed under an ability; its tooltip has them all
local MAX_LINES = 26 -- of text, so a new hunter's list doesn't fill the screen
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

-- Which families can use a skill, for its tooltip.
local function Users(key)
  local names = {}
  for _, family in ipairs(ns.FAMILIES) do
    for _, branch in ipairs(family.tree.branches) do
      for _, lane in ipairs(branch.lanes) do
        if lane == key then names[#names + 1] = family.name end
      end
    end
  end
  return #names == #ns.FAMILIES and "all families" or table.concat(names, ", ")
end

local function RowTooltip(self)
  local entry = self.entry
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:SetText(Title(entry), 1, 0.82, 0)
  GameTooltip:AddLine("Needs pet level " .. ns.SKILLS[entry.key].ranks[entry.rank].level, 1, 1, 1)
  GameTooltip:AddLine("For " .. Users(entry.key), 0.7, 0.7, 0.7, true)
  GameTooltip:AddLine(" ")
  ns.AddBeastTable(self, entry.beasts, RowTooltip)
  GameTooltip:AddLine(ns.BEAST_CREDIT, 0.5, 0.5, 0.5)
  GameTooltip:Show()
end

local function CreateRow(i)
  local row = CreateFrame("Frame", nil, tracker.body)
  tracker.rows[i] = row
  row:SetWidth(WIDTH)
  row.title = row:CreateFontString(nil, "ARTWORK", "ObjectiveTrackerLineFont")
  row.title:SetPoint("TOPLEFT", 10, 0)
  row.title:SetWidth(WIDTH - 10)
  row.text = row:CreateFontString(nil, "ARTWORK", "ObjectiveTrackerLineFont")
  row.text:SetPoint("TOPLEFT", row.title, "BOTTOMLEFT", 0, -2)
  row.text:SetWidth(WIDTH - 10)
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
  header:SetScript("OnDragStart", function() tracker:StartMoving() end)
  header:SetScript("OnDragStop", function()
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
    GameTooltip:AddLine("Click to fold or unfold. Drag to move.", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  header:SetScript("OnLeave", GameTooltip_Hide)

  tracker.body = CreateFrame("Frame", nil, tracker)
  tracker.body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -8)
  tracker.body:SetSize(WIDTH, 1)
  tracker.more = tracker.body:CreateFontString(nil, "ARTWORK", "ObjectiveTrackerLineFont")
  tracker.more:SetWidth(WIDTH - 10)
  tracker.more:SetTextColor(0.6, 0.6, 0.6)
end

-- Its font: EllesmereUI's while that look is on, else the quest tracker's.
local function SetFont(fs, own)
  fs:SetFontObject(own)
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

  local header, folded, skin = tracker.header, ns.db.trackerFolded, ns.UseEUI()
  header.art:SetShown(not skin)
  header.line:SetShown(skin)
  if skin then header.line:SetColorTexture(ns.eui.GetAccentColor()) end
  SetFont(header.text, "ObjectiveTrackerHeaderFont")
  header.text:SetText("Pet Abilities" .. (folded and " (" .. #list .. ")" or ""))
  header.fold:SetAtlas(folded and "ui-questtrackerbutton-secondary-expand" or "ui-questtrackerbutton-secondary-collapse", true)
  tracker.body:SetShown(not folded)

  local shown, lines, y = 0, 0, 0
  for i, entry in ipairs(list) do
    local text = {}
    for n = 1, math.min(#entry.near, BEASTS) do
      local beast = entry.near[n]
      text[n] = "- " .. beast.name .. " (" .. beast.levels .. (beast.kind and ", " .. beast.kind or "") .. ")"
        .. (beast.spot and "  |cff999999" .. beast.spot .. "|r" or "")
    end
    if #entry.near > BEASTS then text[#text + 1] = "|cff999999+" .. #entry.near - BEASTS .. " more|r" end
    lines = lines + 1 + #text
    if lines > MAX_LINES then break end
    shown = i
    local row = tracker.rows[i] or CreateRow(i)
    row.entry = entry
    SetFont(row.title, "ObjectiveTrackerLineFont")
    SetFont(row.text, "ObjectiveTrackerLineFont")
    row.title:SetText(Title(entry))
    row.text:SetText(table.concat(text, "\n"))
    row:SetPoint("TOPLEFT", 0, -y)
    local height = row.title:GetStringHeight() + 2 + row.text:GetStringHeight()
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
  tracker.more:SetPoint("TOPLEFT", 10, -y)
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
