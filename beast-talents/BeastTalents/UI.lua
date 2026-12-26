local ADDON, ns = ...

-- The tree window. In Beast Training it lies over Blizzard's window, which stays
-- open but see-through underneath, because the real clicks have to land there.
-- Opened with /beast it's a plain window for browsing.

local WIDTH = 520
local EDGE = 12
local HEAD, FOOT = 92, 30          -- above the tree (portrait, dropdown, points) and below the details
local GUTTER = 48                  -- "Level 12" labels on the left
local CELL, TIER_H, TILE = 74, 58, 42
local CARD_HEAD = 28
local DETAIL_H = 132
local CHIP = 24
local ICON = "Interface\\Icons\\Ability_Hunter_BeastCall"

local COLORS = {
  maxed = { 1, 0.82, 0 }, ok = { 0.2, 0.9, 0.2 }, has = { 0.75, 0.62, 0.2 }, off = { 0.35, 0.35, 0.35 },
}

local P                            -- the window, built on first use
local tiles, tierLabels, cards, chips = {}, {}, {}, {}
local family, pick                 -- shown family; pick = { key, rank, byPlayer }
local ctx
local mode                         -- "trainer", "browse" or nil (closed)
local beside = false               -- trainer mode: Blizzard's list is visible next to the tree
local reopen                       -- mode to go back to after combat

local function FromTemplate(kind, name, parent, template)
  local ok, frame = pcall(CreateFrame, kind, name, parent, template)
  return ok and frame or nil
end

local function Text(parent, font, justify)
  local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
  fs:SetJustifyH(justify or "LEFT")
  return fs
end

local function Border(frame, size)
  local b = {}
  for i, a in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = frame:CreateTexture(nil, "OVERLAY")
    t:SetPoint(a[1]); t:SetPoint(a[2])
    if i <= 2 then t:SetHeight(size) else t:SetWidth(size) end
    b[i] = t
  end
  function frame:SetBorder(c, alpha)
    for _, t in ipairs(b) do t:SetColorTexture(c[1], c[2], c[3], alpha or 1) end
  end
end

---------------------------------------------------------------------------
-- Clicks
---------------------------------------------------------------------------

-- A secure button passes the player's click on to one of Blizzard's buttons.
-- PreClick decides which one, right before the click is handled.
local function SecureClicker(name, parent, template)
  local b = CreateFrame("Button", name, parent, "SecureActionButtonTemplate" .. (template and ("," .. template) or ""))
  b:RegisterForClicks("LeftButtonUp")
  b:SetAttribute("useOnKeyDown", false)
  b:SetAttribute("type", "click")
  return b
end

local function SamePick(a, b) return a and b and a.key == b.key and a.rank == b.rank end

local function Say(text, r, g, b) UIErrorsFrame:AddMessage(text, r or 1, g or 0.82, b or 0) end

-- Points a square (or rank chip) at Blizzard's row for the rank it stands for.
local function PrepareSelect(self)
  if InCombatLockdown() then return end
  self:SetAttribute("clickbutton", nil)
  if not self.pick then return end
  pick = { key = self.pick.key, rank = self.pick.rank, byPlayer = true }
  if mode ~= "trainer" then return end
  ctx = ns.ReadContext(family)
  local row = ctx.listed[pick.key] and ctx.listed[pick.key][pick.rank]
  if not row or row.status == "used" then return end
  local button = ns.RowButton(row.index)
  if button then
    self:SetAttribute("clickbutton", button)
  elseif ns.RankState(ns.SKILLS[pick.key], pick.rank, ctx) == "ok" then
    -- Scrolled out of view, and an addon can't scroll it without breaking the
    -- Train button. Bring Blizzard's list out so the player can.
    ns.SetBeside(true)
  end
end

-- Only lets the click through if Blizzard would train exactly what we show.
local function PrepareTrain(self)
  if InCombatLockdown() then return end
  self:SetAttribute("clickbutton", nil)
  if mode ~= "trainer" then return end
  ctx = ns.ReadContext(family)
  if SamePick(ns.BlizzardSelection(ctx), pick) then
    self:SetAttribute("clickbutton", ClassTrainerTrainButton)
  end
end

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------
local function TileTooltip(self)
  local p = self.pick
  if not p then return end
  local skill = ns.SKILLS[p.key]
  local rank = p.rank
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  if not pcall(GameTooltip.SetSpellByID, GameTooltip, skill.ranks[rank].spell) then
    GameTooltip:AddLine(ns.SkillName(skill))
  end
  local cost, unsure = ns.RankCost(skill, rank, ctx)
  local state = ns.RankState(skill, rank, ctx)
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Rank " .. rank .. " of " .. #skill.ranks, 1, 0.82, 0)
  GameTooltip:AddLine("Pet level " .. ns.RankLevel(skill, rank, ctx), 1, 1, 1)
  if state ~= "has" then
    GameTooltip:AddLine((unsure and "About " or "") .. cost .. " training points", 1, 1, 1)
  end
  local text, good = ns.Explain(skill, rank, state, ctx)
  if good then GameTooltip:AddLine(text, 0.3, 1, 0.3, true)
  elseif good == false then GameTooltip:AddLine(text, 1, 0.35, 0.3, true)
  else GameTooltip:AddLine(text, 0.7, 0.7, 0.7, true) end
  GameTooltip:Show()
end

local function CreateTile(i)
  local b = SecureClicker("BeastTalentsTile" .. i, P)
  b:SetSize(TILE, TILE)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", 2, -2)
  b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  b.bg:SetColorTexture(0, 0, 0, 1)
  Border(b, 2)
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints(b.icon)
  hl:SetColorTexture(1, 1, 1, 0.18)
  b.sel = b:CreateTexture(nil, "BACKGROUND", nil, -1)
  b.sel:SetPoint("TOPLEFT", -3, 3)
  b.sel:SetPoint("BOTTOMRIGHT", 3, -3)
  b.sel:SetColorTexture(1, 1, 1, 0.75)
  -- Rank counter, like a talent's.
  b.countBg = b:CreateTexture(nil, "OVERLAY", nil, 1)
  b.countBg:SetColorTexture(0, 0, 0, 0.85)
  b.count = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.count:SetDrawLayer("OVERLAY", 2)
  b.count:SetPoint("BOTTOMRIGHT", 4, -5)
  b.countBg:SetPoint("TOPLEFT", b.count, -3, 2)
  b.countBg:SetPoint("BOTTOMRIGHT", b.count, 3, -2)
  b:SetScript("PreClick", PrepareSelect)
  b:SetScript("PostClick", function() ns.Refresh() end)
  b:SetScript("OnEnter", TileTooltip)
  b:SetScript("OnLeave", GameTooltip_Hide)
  return b
end

local function CreateChip(i, parent)
  local b = SecureClicker("BeastTalentsRank" .. i, parent)
  b:SetSize(CHIP, CHIP)
  b.bg = b:CreateTexture(nil, "BACKGROUND")
  b.bg:SetAllPoints()
  Border(b, 1)
  b.label = Text(b, "GameFontHighlightSmall", "CENTER")
  b.label:SetPoint("CENTER")
  b.label:SetText(i)
  b:SetScript("PreClick", PrepareSelect)
  b:SetScript("PostClick", function() ns.Refresh() end)
  b:SetScript("OnEnter", TileTooltip)
  b:SetScript("OnLeave", GameTooltip_Hide)
  return b
end

local function CreateCard()
  local c = CreateFrame("Frame", nil, P, "BackdropTemplate")
  c:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  c:SetBackdropColor(0.05, 0.05, 0.06, 0.9)
  c:SetBackdropBorderColor(0.4, 0.4, 0.4)
  c.title = Text(c, "GameFontNormal")
  c.title:SetPoint("TOPLEFT", 12, -10)
  return c
end

-- Ko-fi link. The game can't open a browser, so it's shown ready to copy.
ns.SUPPORT_URL = "https://ko-fi.com/lurxie"
StaticPopupDialogs["BEASTTALENTS_COPY_LINK"] = {
  text = "Thank you! Copy this link (Ctrl+C) and open it in your browser.",
  button1 = OKAY, hasEditBox = true, editBoxWidth = 320,
  timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
  OnShow = function(self)
    local box = self.editBox or self.EditBox
    box:SetText(ns.SUPPORT_URL)
    box:HighlightText()
    box:SetFocus()
  end,
  EditBoxOnEnterPressed = function(box) box:GetParent():Hide() end,
  EditBoxOnEscapePressed = function(box) box:GetParent():Hide() end,
}

local function BuildFooter()
  local credit = Text(P, nil, "RIGHT")
  credit:SetPoint("BOTTOMRIGHT", -EDGE - 4, 10)
  credit:SetTextColor(0.55, 0.55, 0.55)
  local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")
  credit:SetText("v" .. (version or "?") .. "  ·  Created by Lurx")

  local support = CreateFrame("Button", nil, P)
  support.text = Text(support)
  support.text:SetPoint("LEFT")
  support.text:SetText("|TInterface\\Icons\\INV_Drink_04:14|t Support on Ko-fi")
  support.text:SetTextColor(0.4, 0.75, 1)
  support:SetSize(support.text:GetStringWidth() + 4, 16)
  support:SetPoint("BOTTOMLEFT", EDGE + 4, 8)
  support:SetScript("OnClick", function() StaticPopup_Show("BEASTTALENTS_COPY_LINK") end)
end

local function BuildDetails()
  local d = CreateCard()
  d:SetHeight(DETAIL_H)
  d:SetPoint("BOTTOMLEFT", EDGE, FOOT)
  d:SetPoint("BOTTOMRIGHT", -EDGE, FOOT)
  P.detail = d
  d.info = Text(d)
  d.info:SetPoint("TOPRIGHT", -12, -12)
  d.info:SetJustifyH("RIGHT")
  for i = 1, 10 do
    chips[i] = CreateChip(i, d)
    chips[i]:SetPoint("TOPLEFT", 12 + (i - 1) * (CHIP + 4), -30)
  end
  d.desc = Text(d)
  d.desc:SetPoint("TOPLEFT", 12, -62)
  d.desc:SetPoint("TOPRIGHT", -12, -62)
  d.desc:SetHeight(26)
  d.desc:SetJustifyV("TOP")
  d.desc:SetTextColor(0.85, 0.8, 0.65)
  d.why = Text(d)
  d.why:SetPoint("BOTTOMLEFT", 12, 10)
  d.why:SetPoint("BOTTOMRIGHT", -172, 10)
  d.why:SetHeight(26)
  d.why:SetJustifyV("MIDDLE")

  d.train = SecureClicker("BeastTalentsTrain", d, "UIPanelButtonTemplate")
  d.train:SetSize(150, 24)
  d.train:SetPoint("BOTTOMRIGHT", -12, 11)
  d.train:SetText(TRAIN or "Train")
  d.train:SetScript("PreClick", PrepareTrain)

  -- Browsing: opens Beast Training itself, which then turns into the tree.
  d.open = SecureClicker("BeastTalentsOpen", d, "UIPanelButtonTemplate")
  d.open:SetSize(150, 24)
  d.open:SetPoint("BOTTOMRIGHT", -12, 11)
  d.open:SetText("Open Beast Training")
  d.open:SetAttribute("type", "spell")
  d.open:SetAttribute("spell", ns.SpellName(ns.BEAST_TRAINING, "Beast Training"))
end

local function BuildDropdown()
  local dd = FromTemplate("DropdownButton", nil, P, "WowStyle1DropdownTemplate")
  if not (dd and dd.SetupMenu) then return end
  dd:SetWidth(170)
  dd:SetPoint("TOPLEFT", 68, -34)
  dd:SetupMenu(function(_, root)
    if root.SetScrollMode then root:SetScrollMode(420) end
    for _, f in ipairs(ns.FAMILIES) do
      local item = root:CreateRadio(f.tree and f.name or (f.name .. " (coming later)"),
        function() return family == f end,
        function() ns.ShowFamily(f) end)
      if not f.tree then item:SetEnabled(false) end
    end
  end)
  P.dropdown = dd
end

local function Build()
  P = FromTemplate("Frame", "BeastTalentsFrame", UIParent, "PortraitFrameTemplate")
  if P then
    P.titleText = P.TitleContainer and P.TitleContainer.TitleText or P.TitleText
    P.portraitIcon = P.PortraitContainer and P.PortraitContainer.portrait or P.portrait
  else
    P = CreateFrame("Frame", "BeastTalentsFrame", UIParent, "BasicFrameTemplate")
    P.titleText = P.TitleText
  end
  if not P.titleText then
    P.titleText = Text(P, "GameFontNormal", "CENTER")
    P.titleText:SetPoint("TOP", 0, -6)
  end
  if P.CloseButton then P.CloseButton:Hide() end
  P:SetWidth(WIDTH)
  -- Above every part of Blizzard's trainer window (its list is HIGH).
  P:SetFrameStrata("HIGH")
  P:SetFrameLevel(500)
  P:SetClampedToScreen(true)
  P:EnableMouse(true)
  P:SetMovable(true)
  P:RegisterForDrag("LeftButton")
  P:SetScript("OnDragStart", function(self)
    if mode == "browse" and not InCombatLockdown() then self:StartMoving() end
  end)
  P:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
  P:Hide()
  P:SetScript("OnHide", function() ns.OnWindowHidden() end)

  -- Our own X: in Beast Training it presses Blizzard's X, so the game closes it.
  local x = SecureClicker("BeastTalentsClose", P, "UIPanelCloseButtonNoScripts")
  x:SetPoint("TOPRIGHT", 0, 0)
  x:SetFrameLevel(520)
  x:SetScript("PreClick", function(self)
    if InCombatLockdown() then return end
    self:SetAttribute("clickbutton", mode == "trainer" and ClassTrainerFrame.CloseButton or nil)
  end)
  x:SetScript("PostClick", function() ns.CloseTree() end)

  P.points = Text(P, "GameFontNormal", "RIGHT")
  P.points:SetPoint("TOPRIGHT", -EDGE - 4, -34)
  P.sub = Text(P, nil, "RIGHT")
  P.sub:SetPoint("TOPRIGHT", -EDGE - 4, -52)
  P.sub:SetTextColor(0.7, 0.7, 0.7)

  local list = CreateFrame("Button", nil, P, "UIPanelButtonTemplate")
  list:SetSize(150, 20)
  list:SetPoint("TOPRIGHT", -EDGE, -68)
  list:SetScript("OnClick", function()
    if not InCombatLockdown() then ns.SetBeside(not beside); ns.Refresh() end
  end)
  P.list = list

  BuildDropdown()
  BuildDetails()
  BuildFooter()
  tinsert(UISpecialFrames, "BeastTalentsFrame") -- Escape closes it
end

-- Lays out one family's tree: a card per branch, a row per tier.
local function Layout()
  local tree = family.tree
  local rows = #tree.tiers
  local top = -HEAD
  local x, n = EDGE + GUTTER, 0
  local cardW = (WIDTH - 2 * EDGE - GUTTER - (#tree.branches - 1) * 6) / #tree.branches
  local cardH = CARD_HEAD + rows * TIER_H + 6
  for i, branch in ipairs(tree.branches) do
    local card = cards[i] or CreateCard()
    cards[i] = card
    card:SetSize(cardW, cardH)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", x + (i - 1) * (cardW + 6), top)
    card.title:SetText(branch.title)
    card:Show()
    local columns = 1
    for _, cell in ipairs(branch.cells) do columns = math.max(columns, cell[3]) end
    local left = (cardW - columns * CELL) / 2
    for _, cell in ipairs(branch.cells) do
      n = n + 1
      local tile = tiles[n] or CreateTile(n)
      tiles[n] = tile
      tile.key = cell[1]
      tile:SetFrameLevel(card:GetFrameLevel() + 5)
      tile:ClearAllPoints()
      tile:SetPoint("TOPLEFT", card, "TOPLEFT",
        left + (cell[3] - 1) * CELL + (CELL - TILE) / 2, -CARD_HEAD - (cell[2] - 1) * TIER_H - (TIER_H - TILE) / 2)
      tile:Show()
    end
  end
  for i = #tree.branches + 1, #cards do cards[i]:Hide() end
  for i = n + 1, #tiles do tiles[i].key = nil; tiles[i]:Hide() end
  for i, level in ipairs(tree.tiers) do
    local fs = tierLabels[i] or Text(P, nil, "CENTER")
    tierLabels[i] = fs
    fs:ClearAllPoints()
    fs:SetPoint("CENTER", P, "TOPLEFT", EDGE + GUTTER / 2, top - CARD_HEAD - (i - 0.5) * TIER_H)
    fs:SetText(level and ("Level\n" .. level) or "")
    fs:Show()
  end
  for i = rows + 1, #tierLabels do tierLabels[i]:Hide() end
  P:SetHeight(HEAD + cardH + 6 + DETAIL_H + FOOT)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------
local function RefreshTiles()
  for _, tile in ipairs(tiles) do
    if tile.key then
      local skill = ns.SKILLS[tile.key]
      local s = ns.SkillState(skill, ctx)
      tile.pick = { key = tile.key, rank = s.rank }
      tile.icon:SetTexture(skill.icon)
      tile.icon:SetDesaturated(s.state == "off")
      tile.icon:SetAlpha(s.state == "off" and 0.45 or 1)
      local c = COLORS[s.state]
      tile:SetBorder(c)
      tile.count:SetText(s.have .. "/" .. s.max)
      tile.count:SetTextColor(c[1], c[2], c[3])
      if s.state == "off" then tile.count:SetTextColor(0.6, 0.6, 0.6) end
      tile.sel:SetShown(pick ~= nil and pick.key == tile.key)
      -- Keep the rank the player picked with the chips, instead of the default.
      if pick and pick.byPlayer and pick.key == tile.key and s.state == "ok"
        and ns.RankState(skill, pick.rank, ctx) == "ok" then
        tile.pick.rank = pick.rank
      end
    end
  end
end

local function RefreshDetails()
  local d = P.detail
  local skill = pick and ns.SKILLS[pick.key]
  for i, chip in ipairs(chips) do
    local r = skill and skill.ranks[i]
    chip:SetShown(r ~= nil)
    if r then
      local state = ns.RankState(skill, i, ctx)
      local c = state == "has" and COLORS.maxed or state == "ok" and COLORS.ok or COLORS.off
      chip.pick = { key = skill.key, rank = i }
      chip.bg:SetColorTexture(c[1] * 0.3, c[2] * 0.3, c[3] * 0.3, 1)
      chip:SetBorder(i == pick.rank and { 1, 1, 1 } or c)
      if state == "has" or state == "ok" then chip.label:SetTextColor(1, 1, 1)
      else chip.label:SetTextColor(0.55, 0.55, 0.55) end
    end
  end

  local training = mode == "trainer"
  d.train:SetShown(training)
  d.open:SetShown(not training and ns.HasPet() and family == ns.PetFamily())
  if not skill then
    d.title:SetText("Pick a skill")
    d.info:SetText("")
    d.desc:SetText("Each square is a skill, with your pet's rank and the highest rank.")
    d.why:SetText("")
    d.train:Disable()
    return
  end

  local rank = pick.rank
  local state = ns.RankState(skill, rank, ctx)
  local cost, unsure = ns.RankCost(skill, rank, ctx)
  d.title:SetText(ns.SkillName(skill) .. "  |cffffffffRank " .. rank .. "|r")
  d.info:SetText("Pet level " .. ns.RankLevel(skill, rank, ctx)
    .. (state == "has" and "" or ("  ·  " .. (unsure and "about " or "") .. cost .. " points")))
  local desc = C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(skill.ranks[rank].spell)
  d.desc:SetText(desc or "")

  local text, good = ns.Explain(skill, rank, state, ctx)
  local ready = false
  if training and state == "ok" then
    ready = SamePick(ns.BlizzardSelection(ctx), pick) and ClassTrainerTrainButton:IsEnabled()
    if not ready then
      local row = ctx.listed[pick.key][pick.rank]
      if not ns.RowButton(row.index) then
        text, good = "Scroll to this rank in Blizzard's list on the left, then click its square again.", nil
      else
        text, good = "Click the square again to select it.", nil
      end
    end
  end
  d.why:SetText(text)
  if good then d.why:SetTextColor(0.3, 1, 0.3)
  elseif good == false then d.why:SetTextColor(1, 0.45, 0.4)
  else d.why:SetTextColor(1, 0.82, 0) end
  d.train:SetEnabled(ready)
end

function ns.Refresh()
  if not (P and P:IsShown()) or InCombatLockdown() then return end
  ctx = ns.ReadContext(family)
  if mode == "trainer" and not pick then
    -- Blizzard selects the first trainable rank by itself when it opens.
    local s = ns.BlizzardSelection(ctx)
    if s then pick = { key = s.key, rank = s.rank } end
  end
  RefreshTiles()
  RefreshDetails()

  if ctx.mine then
    P.titleText:SetText("Beast Talents: " .. (UnitName("pet") or family.name))
    P.points:SetText(ctx.free and ("Training points: |cffffffff" .. ctx.free .. "|r") or "")
    P.sub:SetText("Level " .. (ctx.level or "?") .. " " .. family.name
      .. (ctx.total and (", " .. ctx.total .. " points in total") or ""))
  else
    P.titleText:SetText("Beast Talents")
    P.points:SetText("Browsing")
    P.sub:SetText(ns.HasPet() and "Your pet is from another family" or ("Call a " .. family.name:lower() .. " to see its ranks"))
  end
  P.list:SetShown(mode == "trainer")
  P.list:SetText(beside and "Hide Blizzard's list" or "Show Blizzard's list")
end

function ns.ShowFamily(f)
  if InCombatLockdown() or not f.tree then return end
  if family ~= f then pick = nil end
  family = f
  Layout()
  if P.dropdown then P.dropdown:GenerateMenu() end
  ns.Refresh()
end

---------------------------------------------------------------------------
-- Opening, closing, and sharing the spot with Blizzard's window
---------------------------------------------------------------------------

-- Covers Blizzard's window, or sits right next to it. Positions are copied, not
-- anchored: anchoring secure buttons to Blizzard's frame would lock it in combat.
local function Place()
  local f = ClassTrainerFrame
  local left, right, top = f:GetLeft(), f:GetRight(), f:GetTop()
  if not (left and top) then return end
  local scale = f:GetEffectiveScale() / P:GetEffectiveScale()
  local x, y = (beside and right + 4 or left) * scale, top * scale
  if P.x == x and P.y == y then return end
  P.x, P.y = x, y
  P:ClearAllPoints()
  P:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
end

function ns.SetBeside(on)
  beside = on
  if mode ~= "trainer" then return end
  ClassTrainerFrame:SetAlpha(on and 1 or 0)
  Place()
end

local function Open(newMode, f)
  if not P then Build() end
  mode, pick, P.x, P.y = newMode, nil, nil, nil
  local icon = f.icon or ICON
  if P.portraitIcon then
    if not (SetPortraitToTexture and pcall(SetPortraitToTexture, P.portraitIcon, icon)) then P.portraitIcon:SetTexture(icon) end
  end
  family = f
  Layout()
  if P.dropdown then P.dropdown:GenerateMenu() end
  P:Show()
end

function ns.OpenTrainer()
  local f = ns.PetFamily()
  if mode == "trainer" or not (f and f.tree) or not ns.db.auto or not ns.IsPetTrainerOpen() then return end
  if InCombatLockdown() then
    reopen = "trainer"
    Say("Beast Talents: Available after combat")
    return
  end
  Open("trainer", f)
  ns.SetBeside(false)
  ns.Refresh()
end

function ns.OpenBrowser()
  if InCombatLockdown() then
    Say("Beast Talents: Available after combat")
    return
  end
  if ns.IsPetTrainerOpen() then ns.OpenTrainer() return end
  local f = ns.PetFamily()
  Open("browse", f and f.tree and f or ns.familyById[4])
  P:ClearAllPoints()
  P:SetPoint("CENTER")
  ns.Refresh()
end

function ns.CloseTree()
  if P and P:IsShown() and not InCombatLockdown() then P:Hide() end
end

-- However the window went away, Blizzard's must never stay invisible.
function ns.OnWindowHidden()
  mode, beside = nil, false
  if ClassTrainerFrame then ClassTrainerFrame:SetAlpha(1) end
  GameTooltip_Hide()
end

function ns.Toggle()
  if P and P:IsShown() and mode == "browse" then ns.CloseTree() else ns.OpenBrowser() end
end

-- Runs a few times a second while the tree is open.
function ns.Tick()
  if mode ~= "trainer" or InCombatLockdown() then return end
  if not ns.IsPetTrainerOpen() then ns.CloseTree() return end
  local f = ns.PetFamily()
  if not (f and f.tree) then ns.CloseTree() return end -- pet dismissed, or swapped for one without a tree
  Place()
  ns.Refresh()
end

-- Fires just before the combat lock starts, so hiding is still allowed.
function ns.OnCombatStart()
  if not (P and P:IsShown()) then return end
  reopen = mode
  P:Hide()
  Say("Beast Talents: Available after combat")
end

function ns.OnCombatEnd()
  local was = reopen
  reopen = nil
  if was == "trainer" then ns.OpenTrainer() elseif was == "browse" then ns.OpenBrowser() end
end

function ns.IsOpen() return mode ~= nil end
