local _, ns = ...

-- The zone tracker: the pet abilities the hunter hasn't learned yet and can learn by
-- taming in this zone, in a list like the game's quest tracker. Off by default.
-- It only shows text of our own, so it can stay up and change in combat. The one
-- secure button, for Beast Training, is kept apart from it (see ArmCaster).

local tracker, caster, UpdateMini
local FILTER_ICON = "Interface\\Icons\\Ability_Hunter_BeastTaming"
local inCombat = false

-- How it looks: only what the player changed is saved, in ns.db.look.
local DEFAULTS = {
  hideEmpty = false, hideCombat = false, hideInstance = false,
  back = 0, backColor = { 0, 0, 0 }, border = 0, borderColor = { 0.4, 0.4, 0.4 }, -- back: percent
  headerStyle = "auto", headerSize = 14, headerMode = "auto", headerColor = { 1, 0.82, 0 },
  font = "auto", outline = "auto", titleSize = 12, textSize = 12,
  titleColor = { 0.75, 0.61, 0 }, petsColor = { 0.45, 0.7, 0.9 }, textColor = { 0.8, 0.8, 0.8 }, spotColor = { 0.6, 0.6, 0.6 },
  icons = true, pets = true, spots = true, beasts = 3, above = false, count = true,
  width = 260, maxHeight = 480, grow = "down", iconSize = 26, gap = 10, lineGap = 2,
}

local function Look(key)
  local value = ns.db.look[key]
  if value == nil then return DEFAULTS[key] end
  return value
end

local function SetLook(key, value)
  ns.db.look[key] = value
  ns.UpdateTracker()
  UpdateMini()
end

---------------------------------------------------------------------------
-- Which pets' abilities to show
---------------------------------------------------------------------------

-- Saved per character in charDB.petFilter: "all", "stabled", "current" or one pet as
-- { number, name, family }. Until the player picks, it's the stabled pets, or the
-- current pet if there are none.

local function PetText(pet)
  local family = pet.family and ns.familyById[pet.family]
  return (pet.name or "Your pet") .. (family and family.name ~= pet.name and " (" .. family.name .. ")" or "")
end

-- Returns the families to show, as { [id] = true } or nil for all, then the kind of
-- filter, what to call it, and a line for when it has no pet to go by.
local function Filter()
  local choice, stabled, current = ns.charDB.petFilter, ns.StabledPets(), ns.CurrentPet()
  if not choice then choice = #stabled > 0 and "stabled" or current and "current" or "all" end
  local families = {}
  if choice == "all" then return nil, "all", "all pet types" end
  if choice == "current" then
    if not current then return families, "current", "your current pet", "You have no current pet." end
    if current.family then families[current.family] = true end
    return families, "current", PetText(current)
  end
  if choice == "stabled" then
    -- The current pet belongs to them: it only left the stable to come along.
    for _, pet in ipairs(stabled) do if pet.family then families[pet.family] = true end end
    if current and current.family then families[current.family] = true end
    return families, "stabled", "your pets", not next(families) and "You have no pets." or nil
  end
  local known = current ~= nil or #stabled > 0
  for i = 0, #stabled do
    local pet = i == 0 and current or stabled[i]
    if pet and pet.number == choice.number then choice, known = pet, false break end
  end
  if known then return families, "pet", choice.name, (choice.name or "That pet") .. " isn't with you anymore." end
  if choice.family then families[choice.family] = true end
  return families, "pet", PetText(choice)
end

local function Uses(families, key)
  if not families then return true end
  for id in pairs(families) do
    for _, branch in ipairs(ns.familyById[id].tree.branches) do
      for _, lane in ipairs(branch.lanes) do
        if lane == key then return true end
      end
    end
  end
  return false
end

local function SetFilter(choice)
  ns.charDB.petFilter = choice
  ns.UpdateTracker()
  UpdateMini()
end

local function FilterMenu(owner)
  GameTooltip:Hide()
  if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
  MenuUtil.CreateContextMenu(owner, function(_, root)
    local function Radio(menu, text, kind, pet)
      menu:CreateRadio(text, function()
        local _, now = Filter()
        local choice = ns.charDB.petFilter
        return now == kind and (not pet or type(choice) == "table" and choice.number == pet.number)
      end, function()
        SetFilter(pet and { number = pet.number, name = pet.name, family = pet.family } or kind)
        return MenuResponse and MenuResponse.CloseAll
      end)
    end
    root:CreateTitle("Show abilities for")
    Radio(root, "All pet types", "all")
    Radio(root, "All stabled pet types", "stabled")
    local pets, stabled, current = root:CreateButton("Specific pet"), ns.StabledPets(), ns.CurrentPet()
    if current and current.number then Radio(pets, PetText(current) .. ", current", "pet", current) end
    for _, pet in ipairs(stabled) do
      Radio(pets, PetText(pet) .. (pet.level and ", level " .. pet.level or ""), "pet", pet)
    end
    if #stabled == 0 and not (current and current.number) then pets:CreateTitle("No pets found") end
    Radio(root, "Current pet", "current")
  end)
end

-- What can be learned here: { key, rank, beasts = all in this zone, near = those to
-- list } in order of pet level. Beasts above the hunter's level are only listed with
-- that option on; otherwise it also returns how many ranks only they teach.
-- Is this rank, or a better one of the same ability, learned? The game stops
-- reporting a rank once a higher one replaces it, and nobody needs to tame for it.
local function Outranked(key, rank)
  for r = rank, #ns.SKILLS[key].ranks do
    if ns.IsLearned(key, r) then return true end
  end
  return false
end

function ns.ZoneAbilities()
  local list, tooHigh = {}, 0
  local zone = ns.ZoneName()
  if not zone then return list, tooHigh end
  local families = Filter()
  for key, skill in pairs(ns.SKILLS) do
    for rank in ipairs(Uses(families, key) and skill.ranks or {}) do
      local here, near = {}, {}
      for _, beast in ipairs(ns.Beasts(skill, rank) or {}) do
        if beast.zone == zone then
          here[#here + 1] = beast
          if Look("above") or ns.CanTame(beast) then near[#near + 1] = beast end
        end
      end
      if #here > 0 and not Outranked(key, rank) then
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

-- Next to the tracker, or for an icon on a data bar on the side away from the screen's edge.
local function Own(self)
  if not self.onBar then GameTooltip:SetOwner(self, "ANCHOR_LEFT") return end
  GameTooltip:SetOwner(self, "ANCHOR_NONE")
  GameTooltip:ClearAllPoints()
  local below = (self:GetTop() or 0) > UIParent:GetHeight() / 2
  GameTooltip:SetPoint(below and "TOP" or "BOTTOM", self, below and "BOTTOM" or "TOP", 0, below and -6 or 6)
end

local function RowTooltip(self)
  local entry = self.entry
  Own(self)
  GameTooltip:SetText(Title(entry), 1, 0.82, 0)
  GameTooltip:AddLine("Needs pet level " .. ns.SKILLS[entry.key].ranks[entry.rank].level, 1, 1, 1)
  GameTooltip:AddLine("Pets: " .. Users(entry.key), 0.7, 0.7, 0.7, true)
  GameTooltip:AddLine(" ")
  ns.AddBeastTable(self, entry.beasts, RowTooltip)
  GameTooltip:AddLine(ns.BEAST_CREDIT, 0.5, 0.5, 0.5)
  GameTooltip:Show()
end

local function Hex(color) return ("|cff%02x%02x%02x"):format(color[1] * 255 + 0.5, color[2] * 255 + 0.5, color[3] * 255 + 0.5) end

local function CreateRow(i)
  local row = CreateFrame("Frame", nil, tracker.body)
  tracker.rows[i] = row
  row.icon = row:CreateTexture(nil, "ARTWORK")
  row.icon:SetPoint("TOPLEFT", 4, 0)
  row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  for _, part in ipairs({ "title", "pets", "text" }) do
    row[part] = row:CreateFontString(nil, "ARTWORK", "ObjectiveTrackerLineFont")
  end
  row:EnableMouse(true)
  row:SetMouseClickEnabled(false) -- clicks go through to the world
  row:SetScript("OnEnter", function(self) self.title:SetTextColor(1, 0.82, 0); RowTooltip(self) end)
  row:SetScript("OnLeave", function(self) self.title:SetTextColor(unpack(Look("titleColor"))); GameTooltip_Hide() end)
  return row
end

-- The list grows down from the header, or up from it.
local function GrowsUp() return Look("grow") == "up" end

-- The saved spot is the header's outer left corner, which stays put: { x, y, whether
-- that's the bottom one }. If the direction changed since, UpdateTracker saves the
-- other corner once the tracker has its size.
local function Place()
  local spot, up = ns.db.trackerSpot, GrowsUp()
  if spot and spot[3] ~= nil then up = spot[3] end
  tracker.up = up
  tracker:ClearAllPoints()
  if spot then tracker:SetPoint(up and "BOTTOMLEFT" or "TOPLEFT", UIParent, "BOTTOMLEFT", spot[1], spot[2])
  elseif up then tracker:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -320, 260)
  else tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -320, -260) end -- left of the quest tracker
end

local function SaveSpot()
  local left, up = tracker:GetLeft(), GrowsUp()
  local y = up and tracker:GetBottom() or not up and tracker:GetTop()
  if left and y then ns.db.trackerSpot = { left, y, up } end
  Place()
end

local function StableTooltip(self)
  local zone, list, inZone = ns.ZoneName() or "this zone", ns.StableMasters()
  Own(self)
  if inZone then
    GameTooltip:SetText((#list == 1 and "Stable master in " or "Stable masters in ") .. zone, 1, 0.82, 0)
  else
    GameTooltip:SetText("No stable master in " .. zone, 1, 0.82, 0)
    GameTooltip:AddLine(list[1] and "The closest is in " .. list[1].zone .. ":" or "Couldn't find a close one from here.", 0.7, 0.7, 0.7)
  end
  -- Of several, the closest stands out, unless a flight path is carrying the player past.
  local mark = #list > 1 and list[1].distance < math.huge and not ns.OnFlightPath()
  for i, s in ipairs(list) do
    local text = s.town and s.name .. ", " .. s.town or s.name
    if mark and i == 1 then GameTooltip:AddDoubleLine(text .. " (closest)", s.spot, 0.1, 1, 0.1, 0.1, 1, 0.1)
    else GameTooltip:AddDoubleLine(text, s.spot, 1, 1, 1, 0.7, 0.7, 0.7) end
  end
  GameTooltip:Show()
end

local function FilterTooltip(self)
  local _, _, name, problem = Filter()
  Own(self)
  GameTooltip:SetText("Abilities for " .. name, 1, 0.82, 0)
  if problem then GameTooltip:AddLine(problem, 1, 0.35, 0.3, true) end
  GameTooltip:AddLine("Click to choose other pets.", 0.7, 0.7, 0.7)
  GameTooltip:Show()
end

local function TrainTooltip(self)
  Own(self)
  GameTooltip:SetText("Beast Training", 1, 0.82, 0)
  GameTooltip:AddLine(InCombatLockdown() and "Available after combat" or ns.PetFamily() and "Click to open the tree and train your pet."
    or "Click to browse the trees. Training needs your pet out.", 0.7, 0.7, 0.7, true)
  GameTooltip:Show()
end

-- Only a secure button can cast Beast Training, and one inside the tracker, or anchored
-- to it, would lock the tracker in combat. So it's a separate, invisible button that is
-- put over the icon while the mouse is on it, and never in combat.
local function DisarmCaster()
  if caster and not InCombatLockdown() then caster:Hide() end
end

local function ArmCaster(icon)
  if InCombatLockdown() then return end
  if not caster then
    caster = ns.SecureClicker("BeastTalentsCast", UIParent)
    caster:SetAttribute("spell", ns.SpellName(ns.BEAST_TRAINING, "Beast Training"))
    caster:SetScript("PostClick", function(self)
      if self:GetAttribute("type") then ns.AskForTree() else ns.OpenBrowser() end
    end)
    caster:SetScript("OnEnter", TrainTooltip)
    caster:SetScript("OnLeave", function() GameTooltip_Hide(); DisarmCaster() end)
    caster:SetScript("OnUpdate", function(self) -- never outlives the icon it covers
      if not self.under:IsVisible() then DisarmCaster() end
    end)
  end
  local left, top = icon:GetLeft(), icon:GetTop()
  if not (left and top) then return end
  caster:SetAttribute("type", ns.PetFamily() and "spell" or nil) -- without a pet there's nothing to train
  caster.onBar, caster.under = icon.onBar, icon.onBar or icon
  caster:SetFrameStrata(icon:GetFrameStrata())
  caster:SetFrameLevel(icon:GetFrameLevel() + 10)
  caster:SetSize(icon:GetSize())
  caster:ClearAllPoints()
  caster:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
  caster:Show()
end

-- Shows the part of the list from a point down, and marks on the right which part it is.
local BAR_MIN = 16
local function ScrollTo(y)
  local view, bar = tracker.view, tracker.bar
  local height = view:GetHeight()
  local range = math.max(tracker.listHeight - height, 0)
  tracker.scroll = math.max(0, math.min(y, range))
  view:SetVerticalScroll(tracker.scroll)
  view:EnableMouseWheel(range > 0) -- else the wheel zooms the camera, as always
  bar:SetShown(range > 0)
  if range > 0 then
    local size = math.max(BAR_MIN, height * height / tracker.listHeight)
    bar:SetHeight(size)
    bar:SetPoint("TOPRIGHT", view, "TOPRIGHT", 6, -(height - size) * tracker.scroll / range)
  end
end

local function CreateTracker()
  tracker = CreateFrame("Frame", "BeastTalentsTracker", UIParent)
  tracker.rows = {}
  tracker:SetFrameStrata("LOW")
  tracker:SetClampedToScreen(true)
  tracker:SetMovable(true)
  tracker:SetDontSavePosition(true) -- saved with our own settings
  Place()
  tracker.back = tracker:CreateTexture(nil, "BACKGROUND")
  tracker.edges = {}
  for i, corners in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local edge = tracker:CreateTexture(nil, "BORDER")
    for _, corner in ipairs(corners) do edge:SetPoint(corner, tracker.back) end
    tracker.edges[i] = edge
  end

  local header = CreateFrame("Button", nil, tracker)
  tracker.header = header
  header.art = header:CreateTexture(nil, "BACKGROUND")
  header.art:SetPoint("LEFT", -10, 0)
  header.art:SetPoint("RIGHT", 10, 0)
  header.art:SetAtlas("UI-QuestTracker-Secondary-Objective-Header", true)
  header.line = header:CreateTexture(nil, "BACKGROUND")
  header.line:SetHeight(1)
  header.text = header:CreateFontString(nil, "ARTWORK", "ObjectiveTrackerHeaderFont")
  header.text:SetPoint("LEFT", 7, 0)
  header.fold = header:CreateTexture(nil, "ARTWORK")
  header.fold:SetPoint("RIGHT", -19, 0)
  local close = CreateFrame("Button", nil, header)
  header.close = close
  close:SetSize(18, 18)
  close:SetPoint("RIGHT", 3, 0)
  close.x = close:CreateTexture(nil, "ARTWORK")
  close.x:SetPoint("CENTER")
  close.x:SetSize(12, 12)
  close.x:SetAtlas("uitools-icon-close")
  close.x:SetAlpha(0.7)
  close:SetScript("OnClick", function() GameTooltip_Hide(); ns.SetTracker(false) end)
  close:SetScript("OnEnter", function(self)
    self.x:SetAlpha(1)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Hide the zone tracker", 1, 0.82, 0)
    GameTooltip:AddLine("Show it again from the Beast Talents window (/beast) or the options.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  close:SetScript("OnLeave", function(self) self.x:SetAlpha(0.7); GameTooltip_Hide() end)
  local stable = CreateFrame("Frame", nil, header)
  header.stable = stable
  stable:SetSize(18, 18)
  stable:SetPoint("RIGHT", -38, 0)
  stable:EnableMouse(true)
  stable:SetMouseClickEnabled(false) -- clicks and drags go to the header
  stable.icon = stable:CreateTexture(nil, "ARTWORK")
  stable.icon:SetAllPoints()
  stable.icon:SetTexture("Interface\\Minimap\\Tracking\\StableMaster")
  stable:SetScript("OnEnter", StableTooltip)
  stable:SetScript("OnLeave", GameTooltip_Hide)
  local train = CreateFrame("Button", nil, header)
  header.train = train
  train:SetSize(16, 16)
  train:SetPoint("RIGHT", stable, "LEFT", -4, 0)
  train.icon = train:CreateTexture(nil, "ARTWORK")
  train.icon:SetAllPoints()
  train.icon:SetTexture(ns.SpellIcon(ns.BEAST_TRAINING, "Interface\\Icons\\Ability_Hunter_BeastCall"))
  train.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  train:SetScript("OnEnter", function(self) TrainTooltip(self); ArmCaster(self) end)
  train:SetScript("OnLeave", GameTooltip_Hide)
  train:SetScript("OnClick", function() -- only in combat: else the click lands on the secure button
    if InCombatLockdown() then UIErrorsFrame:AddMessage("Beast Talents: Available after combat", 1, 0.82, 0) end
  end)
  local filter = CreateFrame("Button", nil, header)
  header.filter = filter
  filter:SetSize(16, 16)
  filter:SetPoint("RIGHT", train, "LEFT", -4, 0)
  filter.icon = filter:CreateTexture(nil, "ARTWORK")
  filter.icon:SetAllPoints()
  filter.icon:SetTexture(FILTER_ICON)
  filter.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  filter:SetScript("OnEnter", FilterTooltip)
  filter:SetScript("OnLeave", GameTooltip_Hide)
  filter:SetScript("OnClick", FilterMenu)
  header.text:SetPoint("RIGHT", filter, "LEFT", -4, 0)
  header.text:SetWordWrap(false)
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
    SaveSpot()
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

  tracker.view = CreateFrame("ScrollFrame", nil, tracker)
  tracker.view:SetScript("OnMouseWheel", function(_, delta) ScrollTo(tracker.scroll - delta * 40) end)
  tracker.bar = tracker:CreateTexture(nil, "ARTWORK")
  tracker.bar:SetWidth(3)
  tracker.body = CreateFrame("Frame", nil, tracker.view)
  tracker.view:SetScrollChild(tracker.body)
  tracker.more = tracker.body:CreateFontString(nil, "ARTWORK", "ObjectiveTrackerLineFont")
end

-- Fonts to choose from: the game's, and those other addons share.
local FONTS = { ["Friz Quadrata TT"] = "Fonts\\FRIZQT__.TTF", ["Arial Narrow"] = "Fonts\\ARIALN.TTF",
  ["Morpheus"] = "Fonts\\MORPHEUS.TTF", ["Skurri"] = "Fonts\\SKURRI.TTF" }
local function SharedMedia() return LibStub and LibStub("LibSharedMedia-3.0", true) end

local function FontChoices()
  local names, seen = {}, {}
  for name in pairs(FONTS) do names[#names + 1], seen[name] = name, true end
  local media = SharedMedia()
  for _, name in ipairs(media and media:List("font") or {}) do
    if not seen[name] then names[#names + 1] = name end
  end
  table.sort(names)
  local choices = { { "auto", "Match the look" } }
  for i, name in ipairs(names) do choices[i + 1] = { name, name } end
  return choices
end

local FLAGS = { shadow = "", outline = "OUTLINE", thick = "THICKOUTLINE" }

-- Font, size and color of a text. "Match the look" is EllesmereUI's font while that
-- look is on, else the quest tracker's.
local function Style(fs, own, size, color)
  fs:SetFontObject(own)
  if ns.UseEUI() then ns.eui.Font(fs) end
  local path, _, flags = fs:GetFont()
  local media, name, outline = SharedMedia(), Look("font"), FLAGS[Look("outline")]
  if name ~= "auto" then path = FONTS[name] or media and media:Fetch("font", name, true) or path end
  if path then fs:SetFont(path, size, outline or flags or "") end
  if outline then
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(outline == "" and 1 or 0, outline == "" and -1 or 0)
  end
  fs:SetTextColor(unpack(color))
  fs:SetJustifyH("LEFT")
  fs:SetSpacing(Look("lineGap"))
end

local function HeaderColor()
  local mode = Look("headerMode")
  if mode == "custom" then return Look("headerColor") end
  if mode == "class" then
    local c = RAID_CLASS_COLORS.HUNTER
    return { c.r, c.g, c.b }
  end
  if ns.eui and (mode == "accent" or ns.UseEUI()) then return { ns.eui.GetAccentColor() } end
  return DEFAULTS.headerColor
end

-- Puts the header on the side the list grows from, and its line towards the list.
local function Arrange()
  local up, header, view, back = GrowsUp(), tracker.header, tracker.view, tracker.back
  local outer, inner = up and "BOTTOM" or "TOP", up and "TOP" or "BOTTOM"
  for _, part in ipairs({ header, header.line, view, back }) do part:ClearAllPoints() end
  header:SetPoint(outer .. "LEFT")
  header.line:SetPoint(inner .. "LEFT")
  header.line:SetPoint(inner .. "RIGHT")
  view:SetPoint(outer .. "LEFT", header, inner .. "LEFT", 0, up and 8 or -8)
  back:SetPoint("TOPLEFT", -8, up and 8 or 6)
  back:SetPoint("BOTTOMRIGHT", 8, up and -6 or -8)
end

local function PaintFrame()
  Arrange()
  local width, color = Look("width"), Look("backColor")
  tracker:SetWidth(width)
  tracker.back:SetColorTexture(color[1], color[2], color[3], Look("back") / 100)
  local size, edge = Look("border"), Look("borderColor")
  for i, texture in ipairs(tracker.edges) do
    texture:SetShown(size > 0)
    if i <= 2 then texture:SetHeight(size) else texture:SetWidth(size) end
    texture:SetColorTexture(edge[1], edge[2], edge[3], 1)
  end

  local header, folded, headerColor = tracker.header, ns.db.trackerFolded, HeaderColor()
  local style = Look("headerStyle")
  if style == "auto" then style = ns.UseEUI() and "line" or "art" end
  local height = math.max(26, Look("headerSize") + 12)
  header:SetSize(width, height)
  header.art:SetShown(style == "art")
  header.line:SetShown(style == "line")
  header.line:SetColorTexture(unpack(headerColor))
  Style(header.text, "ObjectiveTrackerHeaderFont", Look("headerSize"), headerColor)
  header.fold:SetAtlas(folded and "ui-questtrackerbutton-secondary-expand" or "ui-questtrackerbutton-secondary-collapse", true)
  return height
end

-- The lines with beasts under an ability.
local function BeastLines(entry)
  local lines, dim, limit = {}, Hex(Look("spotColor")), Look("beasts")
  for n = 1, math.min(#entry.near, limit) do
    local beast = entry.near[n]
    local levels = ns.CanTame(beast) and beast.levels or "|cffff5a4d" .. beast.levels .. "|r"
    lines[n] = "- " .. beast.name .. " (" .. levels .. (beast.kind and ", " .. beast.kind or "") .. ")"
      .. (Look("spots") and beast.spot and "  " .. dim .. beast.spot .. "|r" or "")
  end
  if #entry.near > limit then lines[#lines + 1] = dim .. "+" .. #entry.near - limit .. " more|r" end
  return table.concat(lines, "\n")
end

-- Fills a row and returns its height.
local function PaintRow(row, entry)
  row.entry = entry
  local icons, size, width = Look("icons"), Look("iconSize"), Look("width")
  row.icon:SetShown(icons)
  row.icon:SetSize(size, size)
  row.icon:SetTexture(ns.SKILLS[entry.key].icon)
  row.title:SetText(Title(entry))
  row.pets:SetText(Users(entry.key))
  row.text:SetText(BeastLines(entry))
  Style(row.title, "ObjectiveTrackerLineFont", Look("titleSize"), Look("titleColor"))
  Style(row.pets, "ObjectiveTrackerLineFont", Look("textSize"), Look("petsColor"))
  Style(row.text, "ObjectiveTrackerLineFont", Look("textSize"), Look("textColor"))
  row.pets:SetShown(Look("pets"))
  local x, y = icons and size + 10 or 10, 0
  for _, fs in ipairs({ row.title, row.pets, row.text }) do
    if fs ~= row.pets or Look("pets") then
      fs:SetPoint("TOPLEFT", x, -y)
      fs:SetWidth(width - x)
      y = y + fs:GetStringHeight() + Look("lineGap")
    end
  end
  local height = math.max(y - Look("lineGap"), icons and size or 0)
  row:SetSize(width, height)
  return height
end

function ns.UpdateTracker()
  DisarmCaster() -- the icon may move or go; if it stays under the mouse, that arms it again
  local list, tooHigh = {}, 0
  local hidden = Look("hideCombat") and inCombat or Look("hideInstance") and IsInInstance()
  local show = ns.db.tracker and not hidden
  if show then list, tooHigh = ns.ZoneAbilities() end
  if not Look("count") then tooHigh = 0 end
  local empty = #list + tooHigh == 0
  if not show or empty and Look("hideEmpty") then
    if tracker then tracker:Hide() end
    return
  end
  if not tracker then CreateTracker() end

  local headerHeight, folded = PaintFrame(), ns.db.trackerFolded
  tracker.header.text:SetText("Pet Abilities" .. (folded and " (" .. #list .. ")" or ""))
  tracker.view:SetShown(not folded)
  local zone = ns.ZoneName()
  if tracker.zone ~= zone then tracker.zone, tracker.scroll = zone, 0 end

  local y = 0
  for i, entry in ipairs(list) do
    local row = tracker.rows[i] or CreateRow(i)
    local height = PaintRow(row, entry)
    row:SetPoint("TOPLEFT", 0, -y)
    row:Show()
    y = y + height + Look("gap")
  end
  for i = #list + 1, #tracker.rows do tracker.rows[i]:Hide() end

  local x = Look("icons") and not empty and Look("iconSize") + 10 or 10
  local _, kind, name, problem = Filter()
  local nothing = problem or "Nothing to learn here" .. (kind == "all" and "." or " for " .. name .. ".")
  tracker.more:SetText(empty and nothing or tooHigh > 0 and "+" .. tooHigh .. " from beasts above your level" or "")
  Style(tracker.more, "ObjectiveTrackerLineFont", Look("textSize"), Look("spotColor"))
  tracker.more:SetPoint("TOPLEFT", x, -y)
  tracker.more:SetWidth(Look("width") - x)
  tracker.listHeight = (empty or tooHigh > 0) and y + tracker.more:GetStringHeight() or y - Look("gap")
  -- Longer than allowed: the list scrolls. The background covers what shows.
  local height = math.min(tracker.listHeight, Look("maxHeight"))
  tracker.body:SetSize(Look("width"), tracker.listHeight)
  tracker.view:SetSize(Look("width"), height)
  tracker.bar:SetColorTexture(unpack(HeaderColor()))
  tracker.bar:SetAlpha(0.6)
  ScrollTo(tracker.scroll)
  if folded then tracker.bar:Hide() end
  tracker:SetHeight(folded and headerHeight or headerHeight + 8 + height)
  tracker:Show()
  if tracker.up ~= GrowsUp() then SaveSpot() end
end

---------------------------------------------------------------------------
-- Segments for data bars
---------------------------------------------------------------------------

-- LibDataBroker sources, which EllesmereUI's data bars take in through their Broker
-- Plugin segment, as other bars do. The bar draws an icon and a text, so they follow all
-- of the bar's own rules. Everything next to the icon is part of the text: inline
-- pictures and words. Both work with the tracker itself off.
--
-- A segment: { broker = the source, parts = the pieces of its text, cells = what each
-- piece stands for, iconCell = what the icon stands for, show(cell, frame) = tooltip }.
local STABLE = "|TInterface\\Minimap\\Tracking\\StableMaster:0|t"
local INLINE = "|T%s:0:0:0:0:64:64:5:59:5:59|t"
local mini, status, watcher, spot

local function SetParts(segment, cells, parts)
  segment.cells, segment.parts, segment.text = cells, parts, table.concat(parts, " ")
  segment.broker.text = segment.text
end

-- The mini tracker: pet filter, stable masters and every ability of the zone. Its icon
-- is Beast Training.
function UpdateMini()
  if not mini then return end
  local parts, cells = { INLINE:format(FILTER_ICON), STABLE }, { "filter", "stable" }
  for i, entry in ipairs((ns.ZoneAbilities())) do
    parts[i + 2] = INLINE:format(ns.SKILLS[entry.key].icon)
    cells[i + 2] = entry
  end
  SetParts(mini, cells, parts)
  local shade, broker = inCombat and 0.4 or 1, mini.broker -- Beast Training can't be cast now
  broker.iconR, broker.iconG, broker.iconB = shade, shade, shade
end

-- The pet's status: a smiley as the icon, then the happiness bar, loyalty, experience and food.
local FOOD = INLINE:format("Interface\\Icons\\INV_Misc_Food_14")
local BLOCK = "|TInterface\\Buttons\\WHITE8X8:%d:%d:0:0:8:8:0:8:0:8:%d:%d:%d|t"
local ARROW = "|A:minimal-scrollbar-arrow-%s:%d:%d:0:0:%d:%d:%d|a"
local smileys = {} -- by mood: the file and the part of it, as the bar wants them

local function Smiley(mood)
  if not smileys[mood] then
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(ns.MOODS[mood].atlas)
    local file = info and (info.file or info.filename)
    if not file then return end
    smileys[mood] = { file, { info.leftTexCoord, info.rightTexCoord, info.topTexCoord, info.bottomTexCoord } }
  end
  return unpack(smileys[mood])
end

local function Hidden(v) return issecretvalue and issecretvalue(v) end
local function IsExactHidden(care) return care.value and (Hidden(care.value) or Hidden(care.max)) end

-- How full the bar is. The game can hide the exact number from calculations, and drawing
-- a bar inside a text is one. Then it's the last one known, within the mood's own third.
-- Only for when there's no place for a real bar, see PlaceBars.
local function Fullness(care)
  local pet = ns.PetKey()
  if status.pet ~= pet then status.pet, status.full = pet, nil end
  if care.value and not IsExactHidden(care) then
    status.full = math.max(0, math.min(care.value / care.max, 1))
    return status.full
  end
  return math.max((care.mood - 1) / 3, math.min(status.full or (care.mood - 0.5) / 3, care.mood / 3))
end

local function BarSize(size) return math.floor(size * 4.5 + 0.5), math.floor(size * 0.7 + 0.5) end

-- A bar inside the text, for a text of that size. full: 0 to 1, color: 0 to 1 each.
local function InlineBar(size, full, color)
  local width, height = BarSize(size)
  full = math.floor(width * full + 0.5)
  return (full > 0 and BLOCK:format(height, full, color[1] * 255, color[2] * 255, color[3] * 255) or "")
    .. (full < width and BLOCK:format(height, width - full, 45, 45, 45) or "")
end

-- A hidden number can still fill a real status bar, like the one in our window. So the text
-- gets an empty space, and a status bar of ours goes on top of it. For that we need the
-- button the data bar shows our text on. It only hands that over on hover, so look for it:
-- EllesmereUI's bars are named, and their buttons are a few levels down.
local SPACE = "|TInterface\\Common\\spacer:%d:%d|t"
local bars, hovered, realBars, lookedAt = {}, {}, {}, nil

local function OwnText(frame)
  if status.text == "" or frame:IsForbidden() then return end
  for _, region in ipairs({ frame:GetRegions() }) do
    if region:GetObjectType() == "FontString" and region:IsShown() then
      local text = region:GetText()
      -- Other segments can show text that's hidden from us.
      if not Hidden(text) and type(text) == "string" and text:find(status.text, 1, true) then return region end
    end
  end
end

local function LookIn(frame, depth, found)
  local ok, text = pcall(OwnText, frame)
  if ok and text then found[#found + 1] = { button = frame, text = text } return end
  if depth == 0 or frame:IsForbidden() then return end
  for _, child in ipairs({ frame:GetChildren() }) do LookIn(child, depth - 1, found) end
end

local function FindOwnTexts()
  local now = GetTime()
  if not lookedAt or now - lookedAt > 10 then
    lookedAt = now
    for _, child in ipairs({ UIParent:GetChildren() }) do
      local name = not child:IsForbidden() and child:GetName()
      if type(name) == "string" and not Hidden(name) and name:find("^EllesmereUIDataBarsBar") then bars[child] = true end
    end
  end
  local found, seen = {}, {}
  for bar in pairs(bars) do LookIn(bar, 3, found) end
  for _, f in ipairs(found) do seen[f.button] = true end
  for button in pairs(hovered) do if not seen[button] then LookIn(button, 0, found) end end
  return found
end

local function PlaceBars(found, care, size)
  for _, bar in pairs(realBars) do bar:Hide() end
  for _, f in ipairs(found) do
    local bar, text = realBars[f.button], f.text
    if not bar then
      bar = CreateFrame("StatusBar", nil, f.button) -- so it fades, scales and hides with the button
      realBars[f.button] = bar
      bar:EnableMouse(false)
      bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
      local back = bar:CreateTexture(nil, "BACKGROUND")
      back:SetAllPoints()
      back:SetColorTexture(45 / 255, 45 / 255, 45 / 255)
    end
    local width, height = BarSize(size)
    bar:SetSize(width, height)
    bar:ClearAllPoints()
    local lines = text:GetNumLines() or 1
    if lines > 1 then -- a vertical bar: the first line, centered
      bar:SetPoint("TOP", text, "TOP", 0, -(text:GetHeight() / lines - height) / 2)
    else
      local shown, ruler, offset = text:GetText(), watcher.ruler, 0
      local before = shown:sub(1, shown:find(status.text, 1, true) - 1) -- a label
      if before ~= "" then
        ruler:SetFont(text:GetFont())
        ruler:SetText(before)
        offset = ruler:GetUnboundedStringWidth()
      end
      bar:SetPoint("LEFT", text, "LEFT", offset, 0)
    end
    bar:SetStatusBarColor(unpack(ns.MOODS[care.mood].color))
    bar:SetMinMaxValues(0, care.max)
    bar:SetValue(care.value)
    bar:Show()
  end
end

-- Purple like the game's own experience bar; full and darker while the pet can't gain any.
local XP_COLOR, XP_CAPPED = { 0.58, 0, 0.55 }, { 0.33, 0.12, 0.32 }

local function UpdateStatus()
  if not status then return end
  local care, dead = ns.PetCare(), ns.PetIsDead()
  local real = care and not dead and IsExactHidden(care) and FindOwnTexts() or {}
  local seen = real[1] and select(2, real[1].text:GetFont())
  if seen and math.abs(seen - (ns.db.barText or 13)) > 0.5 then ns.db.barText = seen end
  local size = ns.db.barText or 13 -- of the bar's text, once we've seen it
  local parts, cells = {}, {}
  local file, coords
  if care and not dead then
    file, coords = Smiley(care.mood)
    local width, height = BarSize(size)
    parts[1] = real[1] and SPACE:format(height, width) or InlineBar(size, Fullness(care), ns.MOODS[care.mood].color)
    cells[1] = "care"
    if care.loyalty then
      local arrow = ""
      if care.rate ~= 0 then
        local up = care.rate > 0
        arrow = " " .. ARROW:format(up and "top" or "bottom", math.floor(size * 0.55 + 0.5), math.floor(size * 0.8 + 0.5),
          up and 50 or 255, up and 255 or 65, 50)
      end
      parts[2], cells[2] = care.loyalty .. arrow, "care"
    end
    local xp = ns.PetXP()
    if xp then
      parts[#parts + 1] = InlineBar(size, xp.capped and 1 or math.min(xp.now / xp.need, 1), xp.capped and XP_CAPPED or XP_COLOR)
      cells[#cells + 1] = "xp"
    end
  else
    parts[1], cells[1] = dead and "Pet is dead" or ns.HasPet() and "No pet status" or "No pet out", "none"
  end
  if ns.PetDiet() then parts[#parts + 1], cells[#cells + 1] = FOOD, "food" end
  status.care = care
  SetParts(status, cells, parts)
  status.broker.icon, status.broker.iconCoords = file, coords
  PlaceBars(real, care, size)
end

local function StatusTooltip(self, cell)
  local xp = cell == "xp" and ns.PetXP()
  Own(self)
  if cell == "food" then
    local pet = ns.CurrentPet()
    GameTooltip:SetText((pet and pet.name or "Your pet") .. " eats", 1, 0.82, 0)
    for _, food in ipairs(ns.PetDiet() or {}) do GameTooltip:AddLine(food, 1, 1, 1) end
  elseif xp then
    GameTooltip:SetText("Pet level " .. xp.level, 1, 0.82, 0)
    if xp.capped then
      GameTooltip:AddLine("Max for your level", 1, 1, 1)
      GameTooltip:AddLine("Your pet gains experience again once you level up.", 0.7, 0.7, 0.7, true)
    else
      local Big = BreakUpLargeNumbers or tostring
      GameTooltip:AddLine(("%s / %s XP (%d%%)"):format(Big(xp.now), Big(xp.need), xp.now / xp.need * 100), 1, 1, 1)
      GameTooltip:AddLine(Big(xp.need - xp.now) .. " to level " .. xp.level + 1, 0.7, 0.7, 0.7)
    end
  elseif cell == "care" and status.care then
    ns.AddCareLines(status.care)
  else
    GameTooltip:SetText(ns.PetIsDead() and "Your pet is dead" or "No pet out", 1, 0.82, 0)
    GameTooltip:AddLine("Happiness and loyalty show while your pet is with you.", 0.7, 0.7, 0.7, true)
  end
  GameTooltip:Show()
end

-- Where a region of the bar is on the screen: left, top, width, height, in the units of
-- the mouse position.
local function ScreenRect(region)
  local scale, left, top = region:GetEffectiveScale(), region:GetLeft(), region:GetTop()
  if left and top then return left * scale, top * scale, region:GetWidth() * scale, region:GetHeight() * scale end
end

-- The icon and the text of a segment. The bar only hands over the button they're on.
local function Regions(segment, button)
  local icon, text
  for _, region in ipairs({ button:GetRegions() }) do
    if region:IsShown() then
      local kind = region:GetObjectType()
      if kind == "FontString" and (region:GetText() or ""):find(segment.text, 1, true) then text = region
      elseif kind == "Texture" and region:GetDrawLayer() ~= "HIGHLIGHT" then icon = icon or region end
    end
  end
  return icon, text
end

-- On a vertical bar the text wraps, and each line is centered.
local function WrappedCell(segment, text, lines, mx, my)
  local left, top, width, height = ScreenRect(text)
  local cells = segment.cells
  height = height / lines
  local line = math.floor((top - my) / height)
  if line < 0 or line >= lines then return end
  if segment ~= mini then -- a line each, but the loyalty in the middle can take more
    local fromEnd = lines - 1 - line
    local cell = line == 0 and cells[1] or fromEnd < #cells - 2 and cells[#cells - fromEnd] or cells[2] or cells[1]
    return cell, left, top - line * height, width, height
  end
  local pitch = text:GetUnboundedStringWidth() * text:GetEffectiveScale() / #cells -- all icons are equally wide
  if pitch <= 0 then return end
  local perLine = math.max(1, math.floor(width / pitch + 0.25))
  if math.ceil(#cells / perLine) ~= lines then perLine = math.ceil(#cells / lines) end
  local first = line * perLine
  local count = math.min(perLine, #cells - first)
  left = left + (width - count * pitch) / 2
  local n = math.floor((mx - left) / pitch)
  if n < 0 or n >= count then return end
  return cells[first + n + 1], left + n * pitch, top - line * height, pitch, height
end

-- What's under the mouse and its place on the screen.
local function CellUnderMouse(segment, button)
  local mx, my = GetCursorPosition()
  local icon, text = Regions(segment, button)
  if icon then
    local left, top, width, height = ScreenRect(icon)
    if left and mx >= left - 3 and mx <= left + width + 3 and my <= top + 3 and my >= top - height - 3 then
      return segment.iconCell, left, top, width, height
    end
  end
  local left, top, width, height
  if text then left, top, width, height = ScreenRect(text) end
  if not left then return end
  local lines = text:GetNumLines() or 1
  if lines > 1 then return WrappedCell(segment, text, lines, mx, my) end
  if mx < left or mx > left + width then return end
  -- Measure the text piece by piece, in the same font. The bar may have put a label first.
  local ruler = watcher.ruler
  local font, size, flags = text:GetFont()
  if not font then return end
  ruler:SetFont(font, size, flags)
  local shown = text:GetText()
  ruler:SetText(shown)
  local total = ruler:GetUnboundedStringWidth()
  if total <= 0 then return end
  local scale = text:GetUnboundedStringWidth() * text:GetEffectiveScale() / total
  local before = shown:sub(1, shown:find(segment.text, 1, true) - 1)
  local from = 0
  for i, cell in ipairs(segment.cells) do
    ruler:SetText(before .. table.concat(segment.parts, " ", 1, i))
    local to = ruler:GetUnboundedStringWidth() * scale
    if mx < left + to then return cell, left + from, top, to - from, height end
    from = to
  end
end

local function HideSpotTooltip()
  if spot and GameTooltip:IsOwned(spot) then GameTooltip:Hide() end
end

local function WatchMouse(self)
  local button, segment = self.button, self.segment
  if not button:IsVisible() then self:Hide() return end
  local cell, left, top, width, height = CellUnderMouse(segment, button)
  if cell ~= self.cell then
    self.cell = cell
    HideSpotTooltip()
    if not cell then return end
    local scale = UIParent:GetEffectiveScale()
    spot.onBar, spot.entry = button, type(cell) == "table" and cell or nil
    spot:SetFrameStrata(button:GetFrameStrata())
    spot:SetFrameLevel(button:GetFrameLevel())
    spot:SetSize(width / scale, height / scale)
    spot:ClearAllPoints()
    spot:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / scale, top / scale)
    segment.show(spot, cell)
  end
  if cell == "train" and not (caster and caster:IsShown()) then ArmCaster(spot) end
end

local function StartSegments()
  local lib = LibStub and LibStub("LibDataBroker-1.1", true)
  if not lib then return end
  spot = CreateFrame("Frame", nil, UIParent)
  watcher = CreateFrame("Frame")
  watcher:Hide()
  watcher:SetScript("OnUpdate", WatchMouse)
  watcher:SetScript("OnHide", function(self) self.cell = nil; HideSpotTooltip() end)
  watcher.ruler = watcher:CreateFontString()

  local function Segment(name, segment, source)
    segment.parts, segment.cells, segment.text = {}, {}, ""
    source.type, source.text = "data source", ""
    source.OnEnter = function(button)
      watcher.button, watcher.segment = button, segment
      watcher:Show()
      if segment == status and not hovered[button] then hovered[button] = true; UpdateStatus() end
      -- The happiness bar's size is in pixels, so it needs to know how big the text is.
      local _, text = Regions(segment, button)
      local size = text and select(2, text:GetFont())
      if segment == status and size and math.abs(size - (ns.db.barText or 13)) > 0.5 then
        ns.db.barText = size
        UpdateStatus()
      end
    end
    source.OnLeave = function() watcher:Hide() end
    segment.broker = lib:NewDataObject(name, source)
    return segment
  end

  mini = Segment("Beast Talents", {
    iconCell = "train",
    show = function(self, cell)
      if cell == "train" then TrainTooltip(self) elseif cell == "stable" then StableTooltip(self)
      elseif cell == "filter" then FilterTooltip(self) else RowTooltip(self) end
    end,
  }, {
    label = "mini tracker", -- the name stays: bars remember a source by it
    icon = ns.SpellIcon(ns.BEAST_TRAINING, "Interface\\Icons\\Ability_Hunter_BeastCall"),
    iconCoords = { 0.07, 0.93, 0.07, 0.93 },
    OnClick = function(button)
      local cell = CellUnderMouse(mini, button)
      if cell == "filter" then FilterMenu(button)
      elseif cell == "train" and InCombatLockdown() then
        UIErrorsFrame:AddMessage("Beast Talents: Available after combat", 1, 0.82, 0)
      end
    end,
  })
  status = Segment("Beast Talents: pet status", { iconCell = "care", show = StatusTooltip }, {})
  UpdateMini()
  UpdateStatus()
  C_Timer.NewTicker(2, UpdateStatus) -- not everything about the pet has an event
end

-- Turns the tracker on or off, from the options, the tree window or its own X.
function ns.SetTracker(on)
  ns.db.tracker = on
  ns.UpdateTracker()
  if on and not (tracker and tracker:IsShown()) then
    UIErrorsFrame:AddMessage("Zone tracker is on. Nothing to show here right now.", 1, 0.82, 0)
  end
  ns.Refresh()
  ns.RefreshOptions()
end

-- One update per burst of events. New levels and spells take a moment to show up.
local pending = false
local function UpdateSoon()
  if pending or not (ns.db.tracker or mini) then return end
  pending = true
  C_Timer.After(0.5, function() pending = false; ns.UpdateTracker(); UpdateMini(); UpdateStatus() end)
end

-- Called at login, for hunters.
function ns.StartTracker()
  StartSegments()
  local frame = CreateFrame("Frame")
  for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP", "SPELLS_CHANGED", "CHAT_MSG_SYSTEM",
    "UNIT_PET", "UNIT_HAPPINESS", "UNIT_PET_EXPERIENCE", "PET_STABLE_SHOW", "PET_STABLE_UPDATE", "PET_STABLE_CLOSED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    frame:RegisterEvent(event)
  end
  frame:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_PET" and unit ~= "player" then return end
    if event == "UNIT_HAPPINESS" or event == "UNIT_PET_EXPERIENCE" then UpdateStatus() return end
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
      inCombat = event == "PLAYER_REGEN_DISABLED"
      if inCombat then
        -- Not through DisarmCaster: the game can report the lock here already, though
        -- hiding is still allowed until this event is over.
        if caster then caster:Hide() end
      elseif tracker and tracker.header.train:IsMouseMotionFocus() then ArmCaster(tracker.header.train) end
      if Look("hideCombat") then ns.UpdateTracker() end
      UpdateMini()
    else
      UpdateSoon()
    end
  end)
  UpdateSoon()
end

---------------------------------------------------------------------------
-- Options, shown by Options.lua on their own page
---------------------------------------------------------------------------

-- An option for one part of the look.
local function Part(key, text, o)
  o = o or {}
  o.text = text
  o.get = function() return Look(key) end
  o.set = o.set or function(value) SetLook(key, value) end
  return o
end

local function Slider(key, text, min, max, step, unit)
  return Part(key, text, { min = min, max = max, step = step or 1, unit = unit })
end

local function Color(key, text, extra)
  local o = extra or {}
  o.color = true
  return Part(key, text, o)
end

ns.TRACKER_OPTIONS = {
  { title = "TRACKER",
    { text = "Track pet abilities in this zone",
      note = function() return "What you can still learn by taming here." end,
      get = function() return ns.db.tracker end,
      set = function(on) ns.SetTracker(on) end },
    { text = "Lock position",
      note = function() return "Off: drag its header to move it." end,
      get = function() return ns.db.trackerLocked == true end,
      set = function(on) ns.db.trackerLocked = on end },
    Slider("maxHeight", "Max height (a longer list scrolls)", 60, 1000, 10),
    Slider("width", "Width", 180, 500, 5),
    Part("hideEmpty", "Hide when there's nothing to learn"),
    Part("hideCombat", "Hide in combat"),
    Part("hideInstance", "Hide in dungeons and raids"),
    { text = "Reset position", button = true,
      set = function()
        ns.db.trackerSpot = nil
        if tracker then Place() end
      end },
    { text = "Reset look", button = true, set = function()
      ns.db.look = {}
      ns.UpdateTracker()
      UpdateMini()
    end },
  },
  { title = "BACKGROUND",
    Slider("back", "Background opacity", 0, 100, 5, "%"),
    Color("backColor", "Background color"),
    Slider("border", "Border size", 0, 5),
    Color("borderColor", "Border color"),
  },
  { title = "HEADER",
    Part("headerStyle", "Header style", { choices = { { "auto", "Match the look" }, { "art", "Quest tracker" }, { "line", "Line" }, { "none", "Text only" } } }),
    Slider("headerSize", "Header text size", 8, 24),
    Part("headerMode", "Header color", { choices = function()
      local list = { { "auto", "Match the look" }, { "class", "Class color" }, { "custom", "Custom color" } }
      if ns.eui then table.insert(list, 3, { "accent", "EllesmereUI accent" }) end
      return list
    end }),
    Color("headerColor", "Custom header color", { set = function(value)
      ns.db.look.headerMode = "custom"
      SetLook("headerColor", value)
    end }),
  },
  { title = "TEXT",
    Part("font", "Font", { choices = FontChoices }),
    Part("outline", "Outline", { choices = { { "auto", "Match the font" }, { "shadow", "Shadow" }, { "outline", "Outline" }, { "thick", "Thick outline" } } }),
    Slider("titleSize", "Ability text size", 8, 24),
    Slider("textSize", "Beast text size", 8, 24),
    Color("titleColor", "Ability color"),
    Color("petsColor", "Pet types color"),
    Color("textColor", "Beast color"),
    Color("spotColor", "Coordinates color"),
  },
  { title = "LAYOUT",
    Part("grow", "Grow direction", { choices = { { "down", "Down" }, { "up", "Up (header at the bottom)" } } }),
    Slider("iconSize", "Icon size", 12, 48),
    Slider("gap", "Ability spacing", 0, 30),
    Slider("lineGap", "Line spacing", 0, 10),
  },
  { title = "CONTENT",
    Part("icons", "Show ability icons"),
    Part("pets", "Show pet types"),
    Part("spots", "Show coordinates"),
    Slider("beasts", "Beasts per ability", 1, 10),
    Part("above", "List beasts above my level"),
    Part("count", "Count abilities above my level"),
  },
}
