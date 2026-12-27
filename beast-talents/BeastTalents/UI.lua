local ADDON, ns = ...

-- The tree window. In Beast Training it lies over Blizzard's window, which stays
-- open but see-through underneath, because the real clicks have to land there.
-- Opened with /beast it's a plain window for browsing.
--
-- It comes in three looks, each a window of its own that is built when first
-- needed: like Blizzard's Talents window, EllesmereUI (see Options.lua), and a wide
-- one without borders that fills the Pet tab of the Talents window (see Tab.lua).
-- EllesmereUI's skin can't be taken off a frame again, so switching looks swaps
-- one window for the other instead of repainting.

-- Sizes that differ between the windows and the tab: SetSizes.
local WIDTH, EDGE, HEAD, DETAIL_H, BAR_H, FOOT
local TILE, LANE, STEP             -- a square, the width of a skill's lane, the height of one pet level
local BRANCH_HEAD = 76
local TOP = 6                      -- from a branch's heading to level 1
local ARROW = 9                    -- the least room an arrow needs between two squares
local MAX_LEVEL = 60
local TOGGLE = 13                  -- the button under a lane that expands or collapses it
local CARE_H = 24                  -- the pet's happiness and loyalty, under the training points
local TAB_H = 631                  -- the talents, from under the tabs down to the bottom bar
local BEAST_ROWS, BEAST_H = 7, 28    -- the list of beasts in the tab
local CREDIT = "From Tamed! by moody"
local ICON = "Interface\\Icons\\Ability_Hunter_BeastCall"

-- Blizzard's own talent square, one frame per state, and the color of its number.
local SQUARE = {
  has = "talents-node-square-yellow", ok = "talents-node-square-green",
  planned = "talents-node-square-yellow", off = "talents-node-square-gray", locked = "talents-node-square-locked",
}
local COLORS = { has = { 1, 0.82, 0 }, ok = { 0.1, 1, 0.1 }, planned = { 0.1, 1, 0.1 }, off = { 0.7, 0.7, 0.7 }, locked = { 0.6, 0.6, 0.6 } }

local windows = {}                 -- [look] = { frame, tiles, toggles, cards, fonts, eui }
local W                            -- the look in use, one of the above
local P                            -- its frame; nil until first opened
local inTab                        -- W is the one for the Pet tab
local eui                          -- EllesmereUI's skin functions when W wears its look
local tiles, toggles, cards
local petFamily                    -- family of the last pet seen out
local family, pick                 -- shown family; pick = { key, rank, auto }
local ctx
local plan = {}                    -- ranks added but not trained yet: [skill] = rank
local planPet                      -- the pet they're for
local keepPlan                     -- Beast Training was just cast from the tree: the plan goes along
local trainNote                    -- what the last press of Train left undone
local expanded = {}                -- skills opened or folded by hand: [family id][key] = true or false
local mode                         -- "trainer", "browse", "tab" or nil (closed)
local beside = false               -- trainer mode: Blizzard's list is visible next to the tree
local reopen                       -- mode to go back to after combat
local swapping = false             -- one look is being swapped for the other

local function Name(name) return name .. (inTab and "Tab" or eui and "EUI" or "") end

local function SetSizes()
  if inTab then
    -- The same places as Blizzard's talents: three columns, a strip above, a bar below.
    WIDTH, EDGE, HEAD, DETAIL_H, BAR_H, FOOT = 1212, 0, 46 + CARE_H, 0, 36, 0
    TILE, LANE, STEP = 28, 50, 6.8
  else
    -- HEAD is the title bar, then the family dropdown and points, then
    -- happiness and loyalty.
    WIDTH, EDGE, HEAD, DETAIL_H, BAR_H, FOOT = 672, 8, 82 + CARE_H, 76, 34, 24
    TILE, LANE, STEP = 26, 46, 6
  end
end

local function FromTemplate(kind, name, parent, template)
  local ok, frame = pcall(CreateFrame, kind, name, parent, template)
  return ok and frame or nil
end

local function Text(parent, font, justify)
  local fs = parent:CreateFontString(nil, "ARTWORK", font or "GameFontHighlightSmall")
  fs:SetJustifyH(justify or "LEFT")
  if eui then
    eui.Font(fs)
    W.fonts[#W.fonts + 1] = fs
  end
  return fs
end

local function AtlasInfo(atlas)
  return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
end

-- Shows an atlas at its own size times scale. Leaves the size alone without one.
local function Atlas(texture, atlas, scale)
  local info = AtlasInfo(atlas)
  if not info then return nil end
  texture:SetAtlas(atlas)
  if scale then texture:SetSize(info.width * scale, info.height * scale) end
  return info
end

local function Border(frame, size)
  local b = {}
  for i, a in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = frame:CreateTexture(nil, "OVERLAY")
    t:SetPoint(a[1]); t:SetPoint(a[2])
    if i <= 2 then t:SetHeight(size) else t:SetWidth(size) end
    b[i] = t
  end
  function frame:SetBorder(r, g, b2, alpha)
    for _, t in ipairs(b) do t:SetColorTexture(r, g, b2, alpha or 1) end
  end
end

-- EllesmereUI's skin leaves the text of buttons and dropdowns in Blizzard's font. These
-- are its own font in the shades of the buttons in its settings. A button switches
-- between them by itself: normal, hovered, disabled, and in the accent color.
local BUTTON_TEXT = { normal = 0.75, hover = 1, off = 0.35, main = true }
local buttonFonts
local function PaintButtonFonts()
  buttonFonts = buttonFonts or {}
  local path, flags = eui.GetFont()
  for kind, shade in pairs(BUTTON_TEXT) do
    local font = buttonFonts[kind] or CreateFont("BeastTalentsButton_" .. kind)
    buttonFonts[kind] = font
    font:SetFont(path, 12, flags or "")
    font:SetShadowColor(0, 0, 0, 0.8)
    font:SetShadowOffset(1, -1)
    if shade == true then font:SetTextColor(eui.GetAccentColor()) else font:SetTextColor(shade, shade, shade) end
  end
end

local function SkinButton(button, main)
  if not eui then return end
  if not buttonFonts then PaintButtonFonts() end
  eui.Button(button)
  button:SetNormalFontObject(main and buttonFonts.main or buttonFonts.normal)
  button:SetHighlightFontObject(buttonFonts.hover)
  button:SetDisabledFontObject(buttonFonts.off)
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

ns.SecureClicker = SecureClicker

local function SamePick(a, b) return a and b and a.key == b.key and a.rank == b.rank end

local function Say(text, r, g, b) UIErrorsFrame:AddMessage(text, r or 1, g or 0.82, b or 0) end

local function ReadContext()
  ctx = ns.ReadContext(family)
  local pet = ns.PetKey()
  if pet ~= planPet then plan, planPet, trainNote = {}, pet, nil end
  if not ctx.mine then return end
  for key, rank in pairs(plan) do
    if ctx.petRank(key) >= rank then plan[key] = nil end
  end
  if not next(plan) then trainNote = nil end
  ctx.planned = plan
end

-- Like a talent: a click adds the rank, a right-click takes it back.
local function ClickSquare(self, button)
  local p = self.pick
  if not p or InCombatLockdown() then return end
  pick = { key = p.key, rank = p.rank }
  ReadContext()
  local planned = plan[p.key] or 0
  if ctx.mine and button == "RightButton" then
    if planned >= p.rank then plan[p.key] = nil end
  elseif ctx.mine and planned < p.rank and ns.CanPlan(ns.SKILLS[p.key], p.rank, ctx) then
    plan[p.key] = p.rank
  end
  trainNote = nil
  ns.Refresh()
  if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
end

---------------------------------------------------------------------------
-- Training
---------------------------------------------------------------------------

-- Only Blizzard's own buttons can train: select a row, then press Train. So one click
-- on our Train runs a macro that clicks them for every rank that was added. It clicks
-- through small secure buttons of ours, which look up the right one at that moment:
--   BTTFit   makes the list long enough to hold every row, as rows scrolled out of
--            view have no button. A right-click makes it short again.
--   BTTRow1  the row of the first rank, and so on
--   BTTBuy1  Blizzard's Train button, only if that very rank is selected
-- Blizzard's code has to do all the work on its window. If ours did, the game would
-- refuse to train. That's why the list is resized from a secure snippet.
local MOST = 7                     -- ranks per press; a macro holds 255 characters
local LIST_H = 330                 -- Blizzard's height for the list
local queue = {}
local fit
local steps = {}                   -- what the last press did, for /beast debug
ns.trainSteps = steps

local function PrepareRow(self)
  if InCombatLockdown() then return end
  self:SetAttribute("clickbutton", nil)
  local p = queue[self:GetID()]
  if not p or mode ~= "trainer" then return end
  local listed = ns.ReadContext(family).listed[p.key]
  local row = listed and listed[p.rank]
  local button = row and ns.RowButton(row.index)
  self:SetAttribute("clickbutton", button)
  steps[#steps + 1] = p.key .. p.rank .. (button and " row clicked" or row and " row out of view" or " not listed")
end

local function PrepareBuy(self)
  if InCombatLockdown() then return end
  self:SetAttribute("clickbutton", nil)
  local p = queue[self:GetID()]
  if not p or mode ~= "trainer" then return end
  local selected = SamePick(ns.BlizzardSelection(ns.ReadContext(family)), p)
  local clean = not issecurevariable or issecurevariable(ClassTrainerFrame, "selectedService")
  local ready = ClassTrainerTrainButton:IsEnabled()
  if selected and clean and ready then self:SetAttribute("clickbutton", ClassTrainerTrainButton) end
  steps[#steps + 1] = p.key .. p.rank .. (not selected and " not selected" or not clean and " selection is tainted"
    or not ready and " Train is off" or " Train clicked")
end

local function BuildTraining()
  if fit then return end
  fit = CreateFrame("Button", "BTTFit", UIParent, "SecureHandlerClickTemplate")
  fit:RegisterForClicks("AnyUp")
  SecureHandlerSetFrameRef(fit, "list", ClassTrainerFrame.ScrollBox)
  -- Asking for its size makes the game lay the list out now instead of next frame.
  fit:SetAttribute("_onclick", [[
    local list = self:GetFrameRef("list")
    list:SetHeight(button == "RightButton" and self:GetAttribute("short") or self:GetAttribute("long"))
    list:GetRect()
    list:GetHeight()
  ]])
  fit:SetAttribute("short", LIST_H)
  for i = 1, MOST do
    local row = SecureClicker("BTTRow" .. i, UIParent)
    row:SetID(i)
    row:SetScript("PreClick", PrepareRow)
    local buy = SecureClicker("BTTBuy" .. i, UIParent)
    buy:SetID(i)
    buy:SetScript("PreClick", PrepareBuy)
  end
end

-- In the order of the tree.
local function Planned()
  local list = {}
  for _, branch in ipairs(family.tree.branches) do
    for _, key in ipairs(branch.lanes) do
      if plan[key] then list[#list + 1] = { key = key, rank = plan[key] } end
    end
  end
  return list
end

local function PrepareTrain(self)
  if InCombatLockdown() then return end
  self:SetAttribute("macrotext", nil)
  if mode ~= "trainer" then return end
  ReadContext()
  queue = ctx.mine and Planned() or {}
  wipe(steps)
  if #queue == 0 then return end
  BuildTraining()
  fit:SetAttribute("long", math.max(LIST_H, (GetNumTrainerServices() + 1) * (CLASS_TRAINER_SKILL_HEIGHT or 47)))
  local lines = { "/click BTTFit" }
  for i = 1, math.min(#queue, MOST) do
    lines[#lines + 1] = "/click BTTRow" .. i
    lines[#lines + 1] = "/click BTTBuy" .. i
  end
  lines[#lines + 1] = "/click BTTFit RightButton"
  self:SetAttribute("macrotext", table.concat(lines, "\n"))
end

-- The game answers a moment later. Whatever is still planned then wasn't trained.
local function AfterTrain()
  if #queue == 0 or mode ~= "trainer" then return end
  trainNote = nil
  local pressed = queue
  C_Timer.After(2, function()
    if mode ~= "trainer" or InCombatLockdown() or pressed ~= queue then return end
    ReadContext()
    if next(plan) then trainNote = "Not everything was trained. Press Train again, or use Blizzard's list." end
    ns.Refresh()
  end)
end

---------------------------------------------------------------------------
-- Building
---------------------------------------------------------------------------
local function CostText(cost, unsure, unit)
  if cost == 0 then return unsure and "Probably free" or "Free" end
  return (unsure and "About " or "") .. cost .. " " .. (cost == 1 and unit:gsub("s$", "") or unit)
end

-- The beasts to tame for a rank the hunter hasn't learned, if that's how it's learned.
local function BeastsFor(skill, rank, state)
  local list = state == "unlearned" and ns.Beasts(skill, rank)
  return list and #list > 0 and list or nil
end

local function LevelColor(beast)
  if ns.CanTame(beast) then return 1, 1, 1 end
  return 1, 0.35, 0.3
end

-- The beasts as a table inside the game's tooltip. A tooltip only knows a left and a
-- right text per line, so it gets one empty line per row, and our own texts sit on
-- those lines in columns as wide as their longest entry.
local COLUMNS = {
  { title = "Beast", text = function(b) return b.name end, color = function() return 1, 0.82, 0 end },
  { title = "Level", text = function(b) return b.levels end, color = LevelColor, right = true },
  { title = "Family", text = function(b) return b.family .. (b.kind and " (" .. b.kind .. ")" or "") end },
  { title = "Zone", text = function(b) return b.zone end },
  { title = "Around", text = function(b) return b.spot or "" end, right = true },
}
local COLUMN_GAP = 14
local beastTable

-- A tooltip can hold values the game hides from addons, and then the width of any text
-- inside it is hidden too. So widths are measured on a text of our own outside of it.
local ruler
local function TextWidth(text, font, size, flags)
  ruler = ruler or CreateFrame("Frame"):CreateFontString(nil, "ARTWORK", "GameTooltipText")
  if font then ruler:SetFont(font, size, flags) else ruler:SetFontObject("GameTooltipText") end
  ruler:SetText(text)
  return math.ceil(ruler:GetStringWidth())
end

local function TooltipFont(line)
  local font, size, flags = line:GetFont() -- a skin may have changed it
  if issecretvalue and (issecretvalue(font) or issecretvalue(size) or issecretvalue(flags)) then return nil end
  return font, size, flags
end

local function CreateBeastTable()
  local t = CreateFrame("Frame", nil, GameTooltip)
  t:SetSize(1, 1)
  t:SetPoint("TOPLEFT")
  t.cells = {}
  for c = 1, #COLUMNS do t.cells[c] = {} end
  -- The game's tooltip is shared: leave nothing behind for the next one to use it.
  t:SetScript("OnHide", function(self)
    self:Hide()
    self.owner = nil
    GameTooltip:SetMinimumWidth(0)
  end)
  t:SetScript("OnUpdate", function(self)
    if not GameTooltip:IsOwned(self.owner) then
      self:Hide()
    elseif GameTooltip:NumLines() < self.lines then
      -- The game rebuilt the tooltip when the spell's text arrived, without our lines.
      self.redraw(self.owner)
    end
  end)
  return t
end

-- Everything is measured before the first line is added.
local function DrawBeastTable(owner, beasts, redraw)
  local t = beastTable or CreateBeastTable()
  beastTable = t
  local last = GameTooltip:NumLines()
  local font, size, flags = TooltipFont(GameTooltip:GetLeftLine(last))
  local widths = {}
  for c, column in ipairs(COLUMNS) do
    widths[c] = TextWidth(column.title, font, size, flags)
    for _, beast in ipairs(beasts) do widths[c] = math.max(widths[c], TextWidth(column.text(beast), font, size, flags)) end
  end
  for _ = 0, #beasts do GameTooltip:AddLine(" ") end
  local x = 0
  for c, column in ipairs(COLUMNS) do
    local cells = t.cells[c]
    for i = 0, #beasts do
      local line, beast = GameTooltip:GetLeftLine(last + 1 + i), beasts[i]
      local cell = cells[i] or t:CreateFontString(nil, "ARTWORK", "GameTooltipText")
      cells[i] = cell
      if font then cell:SetFont(font, size, flags) else cell:SetFontObject("GameTooltipText") end
      cell:SetText(beast and column.text(beast) or column.title)
      if not beast then cell:SetTextColor(0.6, 0.6, 0.6)
      elseif column.color then cell:SetTextColor(column.color(beast))
      else cell:SetTextColor(0.8, 0.8, 0.8) end
      cell:ClearAllPoints()
      if column.right then cell:SetPoint("RIGHT", line, "LEFT", x + widths[c], 0)
      else cell:SetPoint("LEFT", line, "LEFT", x, 0) end
    end
    for i, cell in pairs(cells) do cell:SetShown(i <= #beasts) end
    x = x + widths[c] + COLUMN_GAP
  end
  GameTooltip:SetMinimumWidth(x - COLUMN_GAP)
  t.owner, t.redraw, t.lines = owner, redraw, last + 1 + #beasts
  t:Show()
end

-- An error here would keep the tooltip from fitting its box to the lines added so far.
-- So if the table can't be drawn, the beasts are listed as plain lines.
local function AddBeastTable(owner, beasts, redraw)
  local ok, problem = pcall(DrawBeastTable, owner, beasts, redraw)
  if ok then return end
  ns.tableProblem = tostring(problem)
  if beastTable then beastTable:Hide() end
  for _, beast in ipairs(beasts) do
    local parts = {}
    for _, column in ipairs(COLUMNS) do
      local text = column.text(beast)
      if text ~= "" then parts[#parts + 1] = text end
    end
    GameTooltip:AddLine(table.concat(parts, ", "), 0.8, 0.8, 0.8)
  end
end

ns.AddBeastTable, ns.BEAST_CREDIT = AddBeastTable, CREDIT

local function TileTooltip(self)
  local p = self.pick
  if not p then return end
  local skill = ns.SKILLS[p.key]
  local rank = p.rank
  if beastTable then beastTable:Hide() end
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
    GameTooltip:AddLine(CostText(cost, unsure, "training points"), 1, 1, 1)
  end
  local text, good = ns.Explain(skill, rank, state, ctx)
  if good then GameTooltip:AddLine(text, 0.3, 1, 0.3, true)
  elseif good == false then GameTooltip:AddLine(text, 1, 0.35, 0.3, true)
  else GameTooltip:AddLine(text, 0.7, 0.7, 0.7, true) end
  local beasts = BeastsFor(skill, rank, state)
  if beasts then
    GameTooltip:AddLine(" ")
    AddBeastTable(self, beasts, TileTooltip)
    GameTooltip:AddLine(CREDIT, 0.5, 0.5, 0.5)
  end
  GameTooltip:Show()
end

-- A square for one rank of a skill. The layers and sizes of the talent look are those of Blizzard's own talent buttons.
local function CreateSquare(name)
  local b = CreateFrame("Button", Name(name), P)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:SetSize(TILE, TILE)
  b.icon = b:CreateTexture(nil, "BORDER")
  b.dim = b:CreateTexture(nil, "BORDER", nil, 1)
  b.dim:SetAllPoints(b.icon)
  b.dim:SetColorTexture(0, 0, 0, 1)
  b.sel = b:CreateTexture(nil, "BACKGROUND", nil, 1)
  if eui then
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    Border(b, 1)
    b.sel:SetPoint("TOPLEFT", -2, 2)
    b.sel:SetPoint("BOTTOMRIGHT", 2, -2)
    b.sel:SetColorTexture(1, 1, 1, 0.9)
    local hover = b:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints(b.icon)
    hover:SetColorTexture(1, 1, 1, 0.15)
  else
    b.scale = TILE / 40
    b.icon:SetPoint("CENTER")
    b.icon:SetSize(36 * b.scale, 36 * b.scale)
    local mask = b:CreateMaskTexture()
    mask:SetAllPoints(b.icon)
    if AtlasInfo("UI-Frame-IconMask") then
      mask:SetAtlas("UI-Frame-IconMask")
      b.dim:AddMaskTexture(mask)
    end
    local shadow = b:CreateTexture(nil, "BACKGROUND")
    shadow:SetPoint("CENTER")
    Atlas(shadow, "talents-node-square-shadow", b.scale)
    b.frame = b:CreateTexture(nil, "ARTWORK")
    b.frame:SetPoint("CENTER")
    b.hover = b:CreateTexture(nil, "HIGHLIGHT")
    b.hover:SetPoint("CENTER")
    b.hover:SetBlendMode("ADD")
    -- Blizzard's glow is green, which here already means "can be trained".
    b.sel:SetPoint("CENTER")
    b.sel:SetSize(62 * b.scale, 62 * b.scale)
    Atlas(b.sel, "talents-node-square-greenglow")
    b.sel:SetDesaturated(true)
    b.sel:SetBlendMode("ADD")
  end
  b:SetScript("OnClick", ClickSquare)
  b:SetScript("OnEnter", TileTooltip)
  b:SetScript("OnLeave", GameTooltip_Hide)
  return b
end

-- state: has, ok, planned, off (not now) or locked (not learned, or level too low).
local function PaintSquare(b, state, selected)
  local gray = state == "off" or state == "locked"
  b.icon:SetDesaturated(gray)
  b.dim:SetShown(gray)
  b.dim:SetAlpha(state == "locked" and 0.7 or 0.25)
  b.sel:SetShown(selected)
  b.plus:SetShown(state == "planned")
  if eui then
    if state == "ok" then b:SetBorder(eui.GetAccentColor())
    elseif gray then b:SetBorder(1, 1, 1, 0.15)
    else b:SetBorder(1, 0.82, 0) end
  elseif b.state ~= state then
    b.state = state
    Atlas(b.frame, SQUARE[state], b.scale)
    Atlas(b.hover, SQUARE[state], b.scale)
    b.hover:SetAlpha(gray and 0.4 or 0.6)
  end
end

-- The square, the pet level it needs in the corner, and the arrow down to it from
-- the rank before (on its own frame, under the squares).
local function CreateTile(i)
  local b = CreateSquare("BeastTalentsTile" .. i)
  b.need = b:CreateFontString(nil, "OVERLAY", "SystemFont_Outline_Small")
  b.need:SetPoint("TOPLEFT", -3, 4)
  -- Marks a rank that's added but not trained yet.
  b.plus = CreateFrame("Frame", nil, b)
  b.plus:SetSize(11, 11)
  b.plus:SetPoint("BOTTOMRIGHT", 3, -3)
  for i, size in ipairs({ { 11, 11 }, { 7, 1.5 }, { 1.5, 7 } }) do
    local t = b.plus:CreateTexture(nil, "ARTWORK", nil, i)
    t:SetSize(size[1], size[2])
    t:SetPoint("CENTER")
    if i == 1 then t:SetColorTexture(0, 0, 0, 0.85) else t:SetColorTexture(0.1, 1, 0.1) end
  end
  if eui then
    eui.Font(b.need)
    W.fonts[#W.fonts + 1] = b.need
  end
  local arrow = CreateFrame("Frame", nil, P)
  b.arrow = arrow
  arrow:SetWidth(12)
  arrow.line = arrow:CreateTexture(nil, "ARTWORK")
  arrow.line:SetWidth(2)
  arrow.line:SetPoint("TOP")
  arrow.line:SetPoint("BOTTOM", 0, 4)
  arrow.head = arrow:CreateTexture(nil, "ARTWORK", nil, 1)
  arrow.head:SetPoint("BOTTOM", 0, -1)
  return b
end

local function PaintArrow(arrow, lit)
  if arrow.lit == lit then return end
  arrow.lit = lit
  if lit then arrow.line:SetColorTexture(1, 0.82, 0, 0.9) else arrow.line:SetColorTexture(0.45, 0.45, 0.45, 0.9) end
  local info = Atlas(arrow.head, lit and "talents-arrow-head-yellow" or "talents-arrow-head-gray")
  if info then
    local scale = math.min(1, ARROW / info.height)
    arrow.head:SetSize(info.width * scale, info.height * scale)
  end
end

-- Whether a skill shows all its ranks, or is folded. Unless the player
-- opened or folded it, that's up to the option.
local function IsExpanded(key)
  local view = (ns.db.views or expanded)[family.id]
  if view and view[key] ~= nil then return view[key] end
  local skill, option = ns.SKILLS[key], ns.db.expand
  if option == "ready" then return (select(2, ns.NextRank(skill, ctx))) end
  return option == "all" or option == "trainer" and not skill.wild
end

local function SetExpanded(key, on)
  local views = ns.db.views or expanded
  views[family.id] = views[family.id] or {}
  views[family.id][key] = on
end

-- Another starting view was picked: show it, without what was changed by hand.
function ns.ResetExpanded()
  expanded = {}
  if ns.db.views then ns.db.views = {} end
  ns.Refresh()
end

-- With saved views, what's opened or folded by hand is kept for each family.
function ns.RememberViews(on)
  if on then ns.db.views = expanded else expanded, ns.db.views = ns.db.views or {}, nil end
end

local function ToggleTooltip(self)
  local skill = ns.SKILLS[self.key]
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(ns.SkillName(skill), 1, 0.82, 0)
  if ctx.mine then
    GameTooltip:AddLine("Your pet has rank " .. ctx.petRank(self.key) .. " of " .. #skill.ranks .. ".", 1, 1, 1)
  end
  GameTooltip:AddLine(IsExpanded(self.key) and (ctx.mine and "Click to show only your pet's ranks and the next one."
    or "Click to show only the first rank.") or "Click to show all ranks.", 0.7, 0.7, 0.7)
  GameTooltip:Show()
end

-- The small arrow under a lane that shows all ranks of its skill, or folds them.
local function CreateToggle()
  local b = CreateFrame("Button", nil, P)
  b:SetSize(TILE, TOGGLE)
  b.arrow = b:CreateTexture(nil, "ARTWORK")
  b.arrow:SetPoint("CENTER")
  b.arrow:SetAlpha(0.7)
  b:SetScript("OnClick", function(self)
    SetExpanded(self.key, not IsExpanded(self.key))
    GameTooltip_Hide()
    ns.Refresh()
  end)
  b:SetScript("OnEnter", function(self) self.arrow:SetAlpha(1); ToggleTooltip(self) end)
  b:SetScript("OnLeave", function(self) self.arrow:SetAlpha(0.7); GameTooltip_Hide() end)
  return b
end

-- One branch of the tree. Talent look: its slice of the hunter talent painting,
-- with the round icon, points box, name and glowing line of a talent tree.
local function CreateCard()
  local c = CreateFrame("Frame", nil, P)
  if eui then
    eui.Panel(c, { inset = true })
    c.title = Text(c, "GameFontNormal")
    c.title:SetPoint("TOPLEFT", 50, -20)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(28, 28)
    c.icon:SetPoint("TOPLEFT", 14, -14)
    c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    c.points = Text(c, "GameFontHighlightSmall", "RIGHT")
    c.points:SetPoint("TOPRIGHT", -14, -22)
    c.line = c:CreateTexture(nil, "ARTWORK")
    c.line:SetHeight(1)
    c.line:SetPoint("TOPLEFT", 14, -52)
    c.line:SetPoint("TOPRIGHT", -14, -52)
    return c
  end
  c.art = c:CreateTexture(nil, "BACKGROUND")
  c.art:SetAllPoints()
  c.icon = c:CreateTexture(nil, "BORDER")
  c.icon:SetSize(36, 36)
  local mask = c:CreateMaskTexture()
  mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
  mask:SetSize(40, 40)
  mask:SetPoint("CENTER", c.icon)
  c.icon:AddMaskTexture(mask)
  local ring = c:CreateTexture(nil, "ARTWORK")
  ring:SetPoint("CENTER", c.icon)
  Atlas(ring, "Talents-Main-Ring-c60", 1)
  local box = c:CreateTexture(nil, "ARTWORK", nil, 1)
  box:SetPoint("CENTER", c.icon, 17, -15)
  Atlas(box, "talents-main-ring-box-c60", 1)
  c.points = c:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  c.points:SetPoint("CENTER", box)
  c.title = c:CreateFontString(nil, "OVERLAY", "GameFontWhiteLarge")
  c.title:SetPoint("LEFT", c.icon, "RIGHT", 15, 0)
  c.line = c:CreateTexture(nil, "ARTWORK")
  c.line:SetPoint("BOTTOM", c, "TOP", 0, -BRANCH_HEAD + 4)
  return c
end

-- Gives branch i of n its own part of the painting, cropped to the branch's shape
-- so the picture isn't squeezed.
local function PaintBranch(c, i, n, width, height)
  local info = AtlasInfo("talent-background-hunter")
  local file = info and (info.file or info.filename)
  if file then
    local top = info.topTexCoord + (info.bottomTexCoord - info.topTexCoord) * 0.075 -- under the strip
    local part = math.min(width / height / 2.2, 1 / 3)
    local mid = n > 1 and 1 / 6 + (i - 1) / (n - 1) * 2 / 3 or 1 / 6
    local span = info.rightTexCoord - info.leftTexCoord
    c.art:SetTexture(file)
    c.art:SetTexCoord(info.leftTexCoord + (mid - part / 2) * span, info.leftTexCoord + (mid + part / 2) * span,
      top, info.bottomTexCoord)
  else
    c.art:SetColorTexture(0.05, 0.05, 0.08, 1)
  end
  local line = Atlas(c.line, "Talents-small-divider-c60", 1)
  if line then c.line:SetWidth(math.min(line.width, width - 8)) end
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
  credit:SetPoint("BOTTOMRIGHT", inTab and -120 or -EDGE - 6, inTab and 13 or 9)
  credit:SetTextColor(0.55, 0.55, 0.55)
  local version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON, "Version")
  credit:SetText("v" .. (version or "?") .. "  ·  Created by Lurx")

  local support = CreateFrame("Button", nil, P)
  support.text = Text(support)
  support.text:SetPoint("LEFT")
  support.text:SetText("|TInterface\\Icons\\INV_Drink_04:14|t Support on Ko-fi")
  support.text:SetTextColor(0.4, 0.75, 1)
  support:SetSize(support.text:GetStringWidth() + 4, 16)
  support:SetPoint("BOTTOMLEFT", inTab and 18 or EDGE + 6, inTab and 11 or 7)
  support:SetScript("OnClick", function() StaticPopup_Show("BEASTTALENTS_COPY_LINK") end)
end

-- The picked skill. Under the tree, or in the tab as a third column beside it.
-- In the tab: the beasts that teach the picked rank. Six fit, the mouse wheel
-- moves through the rest.
local function PaintBeasts(list)
  local all = list.beasts
  list.first = math.max(1, math.min(list.first, #all - BEAST_ROWS + 1))
  local last = math.min(list.first + BEAST_ROWS - 1, #all)
  list.title:SetText(#all == 1 and "One beast teaches this rank" or #all .. " beasts teach this rank")
  list.range:SetText(#all > BEAST_ROWS and (list.first .. "-" .. last .. ", scroll for more") or "")
  for i, row in ipairs(list.rows) do
    local beast = all[list.first + i - 1]
    row.name:SetText(beast and beast.name or "")
    row.levels:SetText(beast and ("Level " .. beast.levels) or "")
    row.place:SetText(beast and (beast.family .. (beast.kind and " (" .. beast.kind .. ")" or "") .. "  ·  " .. beast.place) or "")
    if beast then row.levels:SetTextColor(LevelColor(beast)) end
  end
end

local function CreateBeasts(d, pad, y)
  local list = CreateFrame("Frame", nil, d)
  list.first, list.rows = 1, {}
  list:SetPoint("TOPLEFT", pad, y)
  list:SetPoint("TOPRIGHT", -pad, y)
  list:SetHeight(20 + BEAST_ROWS * BEAST_H + 12)
  list.title = Text(list, "GameFontNormal")
  list.title:SetPoint("TOPLEFT")
  list.range = Text(list, "GameFontDisableSmall", "RIGHT")
  list.range:SetPoint("TOPRIGHT", 0, -2)
  for i = 1, BEAST_ROWS do
    local top = -20 - (i - 1) * BEAST_H
    local row = { name = Text(list, "GameFontHighlight"), levels = Text(list, "GameFontHighlightSmall", "RIGHT"),
      place = Text(list, "GameFontDisableSmall") }
    row.name:SetPoint("TOPLEFT", 0, top)
    row.levels:SetPoint("TOPRIGHT", 0, top - 1)
    row.place:SetPoint("TOPLEFT", 0, top - 13)
    list.rows[i] = row
  end
  list.credit = Text(list, "GameFontDisableSmall", "RIGHT")
  list.credit:SetPoint("BOTTOMRIGHT")
  list.credit:SetText(CREDIT)
  list:EnableMouseWheel(true)
  list:SetScript("OnMouseWheel", function(self, delta)
    self.first = self.first - delta
    PaintBeasts(self)
  end)
  list:Hide()
  return list
end

local function BuildDetails()
  local d = inTab and CreateCard() or CreateFrame("Frame", nil, P)
  P.detail = d
  local pad, descY, whyY = 14, -28, 6
  if inTab then
    pad, descY, whyY = 40, -BRANCH_HEAD - 44, 30
  else
    d:SetHeight(DETAIL_H)
    d:SetPoint("BOTTOMLEFT", EDGE, FOOT + BAR_H)
    d:SetPoint("BOTTOMRIGHT", -EDGE, FOOT + BAR_H)
    if eui then eui.Panel(d, { inset = true }) end
    d.title = Text(d, "GameFontNormal")
    d.title:SetPoint("TOPLEFT", 14, -9)
  end
  d.info = Text(d, inTab and "GameFontHighlight" or nil, inTab and "LEFT" or "RIGHT")
  if inTab then d.info:SetPoint("TOPLEFT", pad, -BRANCH_HEAD - 18) else d.info:SetPoint("TOPRIGHT", -14, -10) end
  d.desc = Text(d, inTab and "GameFontHighlight" or nil)
  d.desc:SetPoint("TOPLEFT", pad, descY)
  d.desc:SetPoint("TOPRIGHT", -pad, descY)
  d.desc:SetHeight(inTab and 70 or 26)
  d.desc:SetJustifyV("TOP")
  d.desc:SetTextColor(0.85, 0.8, 0.65)
  d.why = Text(d, inTab and "GameFontHighlight" or nil)
  d.why:SetPoint("BOTTOMLEFT", pad, whyY)
  d.why:SetPoint("BOTTOMRIGHT", -pad, whyY)
  d.why:SetHeight(inTab and 40 or 13)
  if inTab then d.beasts = CreateBeasts(d, pad, descY - 76) end

  -- The bar below, with the main button in the middle like Apply Changes.
  local barY = FOOT + (BAR_H - 24) / 2
  d.train = SecureClicker(Name("BeastTalentsTrain"), P, "UIPanelButtonTemplate")
  d.train:SetSize(164, 24)
  d.train:SetPoint("BOTTOM", 0, barY)
  d.train:SetAttribute("type", "macro")
  d.train:SetScript("PreClick", PrepareTrain)
  d.train:SetScript("PostClick", AfterTrain)
  SkinButton(d.train, true)

  -- Browsing: opens Beast Training itself, which then turns into the tree.
  d.open = SecureClicker(Name("BeastTalentsOpen"), P, "UIPanelButtonTemplate")
  d.open:SetSize(164, 24)
  d.open:SetPoint("BOTTOM", 0, barY)
  d.open:SetText("Open Beast Training")
  d.open:SetAttribute("type", "spell")
  d.open:SetAttribute("spell", ns.SpellName(ns.BEAST_TRAINING, "Beast Training"))
  d.open:SetScript("PostClick", function() keepPlan = true end)
  SkinButton(d.open, true)

  local list = CreateFrame("Button", nil, P, "UIPanelButtonTemplate")
  list:SetSize(150, 22)
  list:SetPoint("BOTTOMLEFT", EDGE + 6, barY + 1)
  list:SetScript("OnClick", function()
    if not InCombatLockdown() then ns.SetBeside(not beside); ns.Refresh() end
  end)
  SkinButton(list)
  P.list = list

  local options = CreateFrame("Button", nil, P, "UIPanelButtonTemplate")
  options:SetSize(90, 22)
  options:SetPoint("BOTTOMRIGHT", -EDGE - 6, barY + 1)
  options:SetText("Options")
  options:SetScript("OnClick", function() ns.OpenOptions() end)
  SkinButton(options)

  if ns.IsHunter() then
    local track = CreateFrame("Button", nil, P, "UIPanelButtonTemplate")
    track:SetSize(136, 22)
    track:SetPoint("RIGHT", options, "LEFT", -6, 0)
    track:SetScript("OnClick", function() ns.SetTracker(not ns.db.tracker) end)
    SkinButton(track)
    P.track = track
  end
end

local function BuildDropdown()
  local dd = FromTemplate("DropdownButton", nil, P, "WowStyle1DropdownTemplate")
  if not (dd and dd.SetupMenu) then return end
  dd:SetWidth(170)
  dd:SetPoint("TOPLEFT", inTab and 18 or eui and EDGE + 6 or 70, inTab and -9 or -29)
  dd:SetupMenu(function(_, root)
    if root.SetScrollMode then root:SetScrollMode(420) end
    for _, f in ipairs(ns.FAMILIES) do
      root:CreateRadio(f.name, function() return family == f end, function() ns.ShowFamily(f) end)
    end
  end)
  if eui then
    eui.Dropdown(dd)
    if dd.Text then
      eui.Font(dd.Text)
      W.fonts[#W.fonts + 1] = dd.Text
    end
  end
  P.dropdown = dd
end

-- The dark strip, painting frame and dividers of Blizzard's Talents window.
local function BuildTalentArt()
  local back = P:CreateTexture(nil, "BACKGROUND", nil, 1)
  back:SetPoint("TOPLEFT", inTab and 0 or 4, inTab and 0 or -22)
  back:SetPoint("BOTTOMRIGHT", inTab and 0 or -4, inTab and 0 or 4)
  local info = AtlasInfo("Talents-Background-c60")
  local file = info and (info.file or info.filename)
  if file then
    -- In the tab, line up with the same picture behind it, which starts 70 higher.
    local top = info.topTexCoord + (info.bottomTexCoord - info.topTexCoord) * (inTab and 70 / 701 or 0)
    back:SetTexture(file)
    back:SetTexCoord(info.leftTexCoord, info.rightTexCoord, top, info.bottomTexCoord)
  else
    back:SetColorTexture(0.06, 0.05, 0.05, 1)
  end
  -- Above the branches (their own frames), below the squares.
  local over = CreateFrame("Frame", nil, P)
  over:SetPoint("TOPLEFT", EDGE - 2, inTab and 4 or -HEAD + 2)
  over:SetPoint("BOTTOMRIGHT", -EDGE + 2, FOOT + BAR_H + DETAIL_H - 2)
  over:SetFrameLevel(P:GetFrameLevel() + 4)
  local rim = over:CreateTexture(nil, "ARTWORK")
  rim:SetAllPoints()
  Atlas(rim, "Talents-inner-frame-c60")
  for _, side in ipairs({ "left", "right" }) do
    local t = over:CreateTexture(nil, "ARTWORK", nil, 1)
    local art = Atlas(t, "Talents-divider-" .. side .. "-c60", 1)
    if art then t:SetWidth(math.min(art.width, WIDTH / 2 - EDGE)) end
    -- The gold line is at the bottom of the picture, below a glow for the strip.
    t:SetPoint(side == "left" and "BOTTOMRIGHT" or "BOTTOMLEFT", P, "TOP", 0, -HEAD - 6)
  end
  P.splits = {}
  for i = 1, 2 do
    P.splits[i] = over:CreateTexture(nil, "ARTWORK")
    Atlas(P.splits[i], "Talents-divider-vertical-c60", 1)
  end
end

local function BuildPoints()
  -- Above the glow of the gold line, which reaches up into the strip.
  local strip = CreateFrame("Frame", nil, P)
  strip:SetAllPoints()
  strip:SetFrameLevel(P:GetFrameLevel() + 6)
  P.points = strip:CreateFontString(nil, "ARTWORK", eui and "GameFontNormalLarge" or "Game32Font_Shadow2")
  P.pointsLabel = Text(strip, eui and "GameFontHighlight" or "SystemFont_Shadow_Med1", "RIGHT")
  if eui then
    eui.Font(P.points)
    W.fonts[#W.fonts + 1] = P.points
    P.points:SetPoint("TOPRIGHT", -EDGE - 8, -33)
    P.pointsLabel:SetPoint("RIGHT", P.points, "LEFT", -8, 0)
  else
    P.pointsBox = CreateFrame("Frame", nil, strip)
    P.pointsBox:SetSize(48, 36)
    P.pointsBox:SetPoint("TOPRIGHT", inTab and -20 or -EDGE - 10, inTab and -5 or -29)
    local box = P.pointsBox:CreateTexture(nil, "ARTWORK")
    box:SetPoint("RIGHT", 4, 0)
    Atlas(box, "Talents-Square-Box-c60", 1)
    P.points:SetParent(P.pointsBox)
    P.points:SetDrawLayer("OVERLAY")
    P.points:SetPoint("CENTER")
    P.pointsLabel:SetPoint("RIGHT", P.pointsBox, "LEFT", -8, 0)
  end
  P.sub = Text(strip)
  P.sub:SetPoint("TOPLEFT", inTab and 200 or eui and EDGE + 8 or 72, inTab and -17 or -57)
  P.sub:SetTextColor(0.7, 0.7, 0.7)
end

-- Happiness and loyalty, under the training points.
local MOODS = {
  { global = "PET_HAPPINESS1", name = "Unhappy", atlas = "UI-PetMad", color = { 0.8, 0.2, 0.15 } },
  { global = "PET_HAPPINESS2", name = "Content", atlas = "UI-PetNeutral", color = { 0.85, 0.65, 0.1 } },
  { global = "PET_HAPPINESS3", name = "Happy", atlas = "UI-PetHappiness", color = { 0.2, 0.65, 0.2 } },
}
local function MoodName(mood) return _G[MOODS[mood].global] or MOODS[mood].name end

local function PaintCare(c)
  local care = ctx and ctx.mine and ns.PetCare()
  c.care = care or nil
  c.body:SetShown(c.care ~= nil)
  if not care then return end
  c.bar:SetStatusBarColor(unpack(MOODS[care.mood].color))
  if care.value then
    c.bar:SetMinMaxValues(0, care.max)
    c.bar:SetValue(care.value)
    c.text:SetFormattedText("%s  %d/%d", MoodName(care.mood), care.value, care.max)
  else
    -- No exact number: fill the bar up to the mood's own third.
    c.bar:SetMinMaxValues(0, 3)
    c.bar:SetValue(care.mood)
    c.text:SetText(MoodName(care.mood))
  end
  c.loyalty:SetText(care.loyalty and (care.loyalty .. (care.level and " (" .. care.level .. "/6)" or "")) or "")
  c.arrow:SetShown(care.rate ~= 0)
  c.loyalty:ClearAllPoints()
  c.loyalty:SetPoint("RIGHT", care.rate ~= 0 and -20 or 0, 0)
  if care.rate ~= 0 then
    local up = care.rate > 0
    Atlas(c.arrow, up and "minimal-scrollbar-arrow-top" or "minimal-scrollbar-arrow-bottom", 1)
    c.arrow:SetSize(14, 9)
    if up then c.arrow:SetVertexColor(0.2, 1, 0.2) else c.arrow:SetVertexColor(1, 0.25, 0.2) end
  end
end

-- What the tooltips say about it, here and on a data bar. marks: the bar has them.
local function AddCareLines(care, marks)
  GameTooltip:AddLine(MoodName(care.mood), 1, 0.82, 0)
  if care.damage then GameTooltip:AddLine("Does " .. care.damage .. "% of normal damage", 1, 1, 1) end
  if marks then GameTooltip:AddLine("The marks on the bar are where your pet turns Content and Happy.", 0.7, 0.7, 0.7, true) end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Loyalty: " .. (care.loyalty or "unknown"), 1, 0.82, 0)
  if care.rate > 0 then GameTooltip:AddLine(GAINING_LOYALTY or "Gaining loyalty", 0.3, 1, 0.3)
  elseif care.rate < 0 then GameTooltip:AddLine(LOSING_LOYALTY or "Losing loyalty", 1, 0.35, 0.3)
  else GameTooltip:AddLine("Not changing", 1, 1, 1) end
end
ns.MOODS, ns.AddCareLines = MOODS, AddCareLines

local function CareTooltip(self)
  local care = self:GetParent().care
  if not care then return end
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
  AddCareLines(care, true)
  GameTooltip:Show()
end

local function BuildCare()
  local c = CreateFrame("Frame", nil, P)
  P.care = c
  c:SetSize(1, 1)
  c:SetPoint("TOPRIGHT", inTab and -20 or -EDGE - 10, inTab and -44 or -68)
  -- The body is hidden without a pet; c itself stays, to notice the next one.
  local body = CreateFrame("Frame", nil, c)
  c.body = body
  body:SetSize(360, 20)
  body:SetPoint("TOPRIGHT")
  body:SetFrameLevel(P:GetFrameLevel() + 8)
  body:EnableMouse(true)
  body:SetScript("OnEnter", CareTooltip)
  body:SetScript("OnLeave", GameTooltip_Hide)
  c.arrow = body:CreateTexture(nil, "ARTWORK")
  c.arrow:SetPoint("RIGHT")
  c.arrow:SetDesaturated(true)
  c.loyalty = Text(body, "GameFontHighlight", "RIGHT")

  local bar = CreateFrame("StatusBar", nil, body)
  c.bar = bar
  bar:SetSize(170, 14)
  bar:SetPoint("RIGHT", c.loyalty, "LEFT", -12, 0)
  bar:SetStatusBarTexture(eui and "Interface\\Buttons\\WHITE8X8" or "Interface\\TargetingFrame\\UI-StatusBar")
  local back = bar:CreateTexture(nil, "BACKGROUND")
  back:SetPoint("TOPLEFT", -1, 1)
  back:SetPoint("BOTTOMRIGHT", 1, -1)
  back:SetColorTexture(0, 0, 0, 0.8)
  for i = 1, 2 do
    local mark = bar:CreateTexture(nil, "OVERLAY")
    mark:SetSize(1, 14)
    mark:SetPoint("LEFT", 170 * i / 3, 0)
    mark:SetColorTexture(1, 1, 1, 0.6)
  end
  c.text = Text(bar, nil, "CENTER")
  c.text:SetPoint("CENTER")
  c.text:SetDrawLayer("OVERLAY")
  local wait = 0
  c:SetScript("OnUpdate", function(self, elapsed)
    wait = wait - elapsed
    if wait <= 0 then wait = 1; PaintCare(self) end
  end)
end

-- The window's border, title and X.
local function BuildWindow()
  if eui then eui.Shell(P) else BuildTalentArt() end
  if P.CloseButton then P.CloseButton:Hide() end
  if not P.titleText then
    P.titleText = Text(P, "GameFontNormal", "CENTER")
    P.titleText:SetPoint("TOP", 0, -7)
  end
  P:SetClampedToScreen(true)
  P:SetMovable(true)
  P:RegisterForDrag("LeftButton")
  P:SetScript("OnDragStart", function(self)
    if mode == "browse" and not InCombatLockdown() then self:StartMoving() end
  end)
  P:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)

  -- Our own X: in Beast Training it presses Blizzard's X, so the game closes it.
  local x = SecureClicker(Name("BeastTalentsClose"), P, "UIPanelCloseButtonNoScripts")
  x:SetPoint("TOPRIGHT", 0, 0)
  x:SetFrameLevel(520)
  x:SetScript("PreClick", function(self)
    if InCombatLockdown() then return end
    self:SetAttribute("clickbutton", mode == "trainer" and ClassTrainerFrame.CloseButton or nil)
  end)
  x:SetScript("PostClick", function() ns.CloseTree() end)
  if eui then eui.CloseButton(x) end
  tinsert(UISpecialFrames, Name("BeastTalentsFrame")) -- Escape closes it
end

local function Build()
  P = not eui and not inTab and FromTemplate("Frame", Name("BeastTalentsFrame"), UIParent, "PortraitFrameTemplate") or nil
  if P then
    P.titleText = P.TitleContainer and P.TitleContainer.TitleText or P.TitleText
    P.portraitIcon = P.PortraitContainer and P.PortraitContainer.portrait or P.portrait
  else
    P = CreateFrame("Frame", Name("BeastTalentsFrame"), UIParent)
  end
  W.frame = P
  P:SetWidth(WIDTH)
  P:SetFrameStrata("HIGH")
  -- Above every part of Blizzard's trainer window (its list is HIGH), and in the
  -- tab above the effects layer of the talents (HIGH, 4000).
  P:SetFrameLevel(inTab and 4100 or 500)
  P:EnableMouse(true)
  P:EnableMouseWheel(true) -- or the talents underneath would scroll
  P:Hide()
  P:SetScript("OnHide", function() if not swapping then ns.OnWindowHidden() end end)
  if inTab then
    BuildTalentArt()
    P:SetScript("OnUpdate", function() ns.PlaceTab() end)
  else
    BuildWindow()
  end

  BuildPoints()
  BuildCare()
  BuildDropdown()
  BuildDetails()
  BuildFooter()
end

-- Makes the look for a mode the current one, building it if it's new.
local function UseLook(newMode)
  local tab = newMode == "tab"
  local skin = not tab and ns.UseEUI() and ns.eui or nil
  local look = tab and "tab" or skin and "eui" or "talents"
  if W and W == windows[look] then return end
  if P and P:IsShown() then
    swapping = true
    P:Hide()
    swapping = false
  end
  eui, inTab = skin, tab
  SetSizes()
  local new = windows[look]
  W = new or { tiles = {}, toggles = {}, cards = {}, fonts = {}, eui = skin }
  windows[look] = W
  tiles, toggles, cards = W.tiles, W.toggles, W.cards
  P = W.frame
  if not new then Build() end
end

-- Centers a branch's round icon and name, together, over its column.
local function CenterHeading(card, width)
  local nameW = card.title:GetStringWidth()
  card.icon:ClearAllPoints()
  card.icon:SetPoint("CENTER", card, "TOPLEFT", (width - 36 - 15 - nameW) / 2 + 18, -36)
end

-- The ranks a folded skill shows: those the pet has, and the next one or the one added.
local function FoldedRanks(key)
  local rank = math.max(ns.NextRank(ns.SKILLS[key], ctx), ctx.planned and ctx.planned[key] or 0)
  return ctx.mine and ctx.petRank(key) > 0 and 1 or rank, rank
end

local function ShownRanks(key)
  if IsExpanded(key) then return 1, #ns.SKILLS[key].ranks end
  return FoldedRanks(key)
end

-- Lays out one family's tree: a card per branch, and in it a lane per skill, with
-- each square at the height of the pet level it needs. The levels run evenly from
-- 1 at the top to 60 at the bottom.
local function Layout()
  local tree = family.tree
  local count = #tree.branches
  local columns = count + (inTab and 1 or 0)
  local n, lanes, x = 0, 0, EDGE
  local gap = eui and 6 or 0
  local cardW = (WIDTH - 2 * EDGE - (columns - 1) * gap) / columns
  local levelTop = -BRANCH_HEAD - TOP -- the top of a square for level 1
  local cardH = inTab and TAB_H - HEAD - BAR_H or BRANCH_HEAD + TOP + (MAX_LEVEL - 1) * STEP + TILE + TOGGLE + 4
  for i, branch in ipairs(tree.branches) do
    local card = cards[i] or CreateCard()
    cards[i] = card
    card.branch = branch
    card:SetSize(cardW, cardH)
    card:ClearAllPoints()
    card:SetPoint("TOPLEFT", x, -HEAD)
    card.title:SetText(branch.title)
    card.icon:SetTexture(branch.icon)
    if not eui then
      if inTab then
        CenterHeading(card, cardW)
      else
        card.icon:ClearAllPoints()
        card.icon:SetPoint("CENTER", card, "TOPLEFT", cardW / 2 - 55, -36)
      end
      PaintBranch(card, i, columns, cardW, cardH)
    end
    card:Show()
    local left = (cardW - #branch.lanes * LANE) / 2 + (LANE - TILE) / 2
    for lane, key in ipairs(branch.lanes) do
      local above -- the square of the rank before, and its height
      local aboveY
      local ranks = ns.SKILLS[key].ranks
      local first, last = ShownRanks(key)
      local tileX = left + (lane - 1) * LANE
      for rank = first, last do
        n = n + 1
        local tile = tiles[n] or CreateTile(n)
        tiles[n] = tile
        tile.pick = { key = key, rank = rank }
        tile:SetFrameLevel(P:GetFrameLevel() + 8)
        local y = levelTop - (ranks[rank].level - 1) * STEP
        -- Two ranks for the same level: the later one goes right below.
        if above then y = math.min(y, aboveY - TILE - ARROW) end
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", card, "TOPLEFT", tileX, y)
        tile:Show()
        tile.arrow:SetShown(above ~= nil)
        if above then
          tile.arrow:SetFrameLevel(P:GetFrameLevel() + 6)
          tile.arrow:ClearAllPoints()
          tile.arrow:SetPoint("TOP", card, "TOPLEFT", tileX + TILE / 2, aboveY - TILE)
          tile.arrow:SetHeight(aboveY - TILE - y)
        end
        above, aboveY = tile, y
      end
      local foldedFirst, foldedLast = FoldedRanks(key)
      if foldedFirst > 1 or foldedLast < #ranks then -- or there's nothing to fold
        lanes = lanes + 1
        local toggle = toggles[lanes] or CreateToggle()
        toggles[lanes] = toggle
        toggle.key = key
        toggle:SetFrameLevel(P:GetFrameLevel() + 8)
        toggle:ClearAllPoints()
        toggle:SetPoint("TOPLEFT", card, "TOPLEFT", tileX, aboveY - TILE - 1)
        Atlas(toggle.arrow, IsExpanded(key) and "minimal-scrollbar-arrow-top" or "minimal-scrollbar-arrow-bottom")
        toggle.arrow:SetSize(12, 8)
        toggle:Show()
      end
    end
    x = x + cardW + gap
    local split = P.splits and P.splits[i]
    if split then
      split:SetPoint("TOP", P, "TOPLEFT", x, -HEAD)
      split:SetHeight(cardH)
      split:SetShown(i < columns)
    end
  end
  if inTab then
    local d = P.detail
    d:SetSize(cardW, cardH)
    d:SetPoint("TOPLEFT", x, -HEAD)
    d.width = cardW
    CenterHeading(d, cardW)
    PaintBranch(d, columns, columns, cardW, cardH)
  end
  for i = count + 1, #cards do cards[i].branch = nil; cards[i]:Hide() end
  for i = n + 1, #tiles do tiles[i].pick = nil; tiles[i]:Hide(); tiles[i].arrow:Hide() end
  for i = lanes + 1, #toggles do toggles[i]:Hide() end
  P:SetHeight(HEAD + cardH + gap + DETAIL_H + BAR_H + FOOT) -- in the tab: TAB_H
end

-- Lays the tree out again when it shows other ranks than before: another family, a
-- skill expanded or collapsed, or a rank trained.
local function UpdateLayout()
  local shown = { family.id }
  for _, branch in ipairs(family.tree.branches) do
    for _, key in ipairs(branch.lanes) do
      local first, last = ShownRanks(key)
      shown[#shown + 1] = first .. "-" .. last .. "/" .. select(2, FoldedRanks(key))
    end
  end
  shown = table.concat(shown, " ")
  if W.shown == shown then return end
  W.shown = shown
  Layout()
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------

-- Not learned or too low a level is locked, like a talent row you can't reach yet.
local LOOK = { has = "has", ok = "ok", planned = "planned", unlearned = "locked", level = "locked" }

local function RefreshTiles()
  local before -- the look of the rank before
  for _, tile in ipairs(tiles) do
    local p = tile.pick
    if p then
      local skill = ns.SKILLS[p.key]
      local look = LOOK[ns.RankState(skill, p.rank, ctx)] or "off"
      tile.icon:SetTexture(skill.icon)
      PaintSquare(tile, look, SamePick(p, pick) or false)
      tile.need:SetText(ns.RankLevel(skill, p.rank, ctx))
      local c = COLORS[look]
      tile.need:SetTextColor(c[1], c[2], c[3])
      PaintArrow(tile.arrow, (before == "has" or before == "planned") and (look == "has" or look == "ok" or look == "planned"))
      before = look
    end
  end
  for _, card in ipairs(cards) do
    if card.branch then
      local spent = ns.BranchPoints(card.branch, ctx)
      card.points:SetText(eui and (spent .. " points") or spent)
      if eui then
        local r, g, b = eui.GetAccentColor()
        card.line:SetColorTexture(r, g, b, 0.6)
      end
    end
  end
end

local function RefreshDetails()
  local d = P.detail
  local skill = pick and ns.SKILLS[pick.key]
  local training = mode == "trainer"
  d.train:SetShown(training)
  d.open:SetShown(not training and ns.HasPet() and family == ns.PetFamily())
  if not skill then return end

  local rank = pick.rank
  local state = ns.RankState(skill, rank, ctx)
  local cost, unsure = ns.RankCost(skill, rank, ctx)
  local rankText = "Rank " .. rank .. " of " .. #skill.ranks
  local info = "Pet level " .. ns.RankLevel(skill, rank, ctx)
    .. (state == "has" and "" or ("  ·  " .. CostText(cost, unsure, "points"):lower()))
  if inTab then
    d.icon:SetTexture(skill.icon)
    d.points:SetText(ctx.mine and ctx.petRank(skill.key) or 0)
    d.title:SetText(ns.SkillName(skill))
    CenterHeading(d, d.width)
    d.info:SetText(rankText .. "  ·  " .. info)
  else
    d.title:SetText(ns.SkillName(skill) .. "  |cffffffff" .. rankText .. "|r")
    d.info:SetText(info)
  end
  local desc = C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(skill.ranks[rank].spell)
  d.desc:SetText(desc or "")

  local text, good = ns.Explain(skill, rank, state, ctx)
  local beasts = BeastsFor(skill, rank, state)
  if d.beasts then
    d.beasts:SetShown(beasts ~= nil)
    if beasts and d.beasts.beasts ~= beasts then d.beasts.beasts, d.beasts.first = beasts, 1 end
    if beasts then PaintBeasts(d.beasts) end
  elseif beasts then
    text = "You haven't learned this rank. Hover its square to see which beasts teach it."
  end
  if state == "unlearned" and skill.wild and not beasts then
    text = "You haven't learned this rank. The beast list has none that teaches it."
  end
  local count = 0
  for _ in pairs(ctx.planned or {}) do count = count + 1 end
  if training and trainNote then text, good = trainNote, false end
  d.why:SetText(text)
  if good then d.why:SetTextColor(0.3, 1, 0.3)
  elseif good == false then d.why:SetTextColor(1, 0.45, 0.4)
  else d.why:SetTextColor(1, 0.82, 0) end
  d.train:SetText((TRAIN or "Train") .. (count > 0 and " (" .. count .. ")" or ""))
  d.train:SetEnabled(count > 0)
end

-- Until the player picks something, show the first skill that can be trained.
local function DefaultPick()
  if pick and not pick.auto then return end
  for _, branch in ipairs(family.tree.branches) do
    for _, key in ipairs(branch.lanes) do
      local rank, ready = ns.NextRank(ns.SKILLS[key], ctx)
      if ready then pick = { key = key, rank = rank, auto = true } return end
    end
  end
  local key = family.tree.branches[1].lanes[1]
  pick = { key = key, rank = ns.NextRank(ns.SKILLS[key], ctx), auto = true }
end

function ns.Refresh()
  if not (P and P:IsShown()) or InCombatLockdown() then return end
  -- A pet of another family came out: show its tree.
  local f = ns.PetFamily()
  if f and f ~= petFamily then
    petFamily = f
    if f ~= family then ns.ShowFamily(f) return end
  end
  ReadContext()
  UpdateLayout()
  DefaultPick()
  -- The details are always for a square that shows.
  local first, last = ShownRanks(pick.key)
  if pick.rank < first or pick.rank > last then pick = { key = pick.key, rank = last, auto = pick.auto } end
  RefreshTiles()
  RefreshDetails()

  P.pointsLabel:SetText(ctx.mine and ctx.free and "Training points" or "")
  P.points:SetText(ctx.mine and ns.PointsLeft(ctx) or "")
  if P.pointsBox then P.pointsBox:SetShown(ctx.mine and ctx.free ~= nil) end
  PaintCare(P.care)
  if P.titleText then
    P.titleText:SetText(ctx.mine and "Beast Talents: " .. (UnitName("pet") or family.name) or "Beast Talents")
  end
  if ctx.mine then
    P.sub:SetText("Level " .. (ctx.level or "?") .. " " .. family.name
      .. (ctx.total and (", " .. ctx.total .. " points in total") or ""))
  else
    P.sub:SetText(ns.HasPet() and "Browsing. Your pet is from another family."
      or ("Browsing. Call a " .. family.name:lower() .. " to see its ranks."))
  end
  if P.track then P.track:SetText(ns.db.tracker and "Hide zone tracker" or "Show zone tracker") end
  P.list:SetShown(mode == "trainer")
  P.list:SetText(beside and "Hide Blizzard's list" or "Show Blizzard's list")
end

local function UseFamily(f)
  family = f
  local icon = f.icon or ICON
  if P.portraitIcon then
    if not (SetPortraitToTexture and pcall(SetPortraitToTexture, P.portraitIcon, icon)) then P.portraitIcon:SetTexture(icon) end
  end
  if P.dropdown then P.dropdown:GenerateMenu() end
end

function ns.ShowFamily(f)
  if InCombatLockdown() then return end
  if family ~= f then pick = nil end
  UseFamily(f)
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

-- Fills the talents under the tabs of Blizzard's window, at that window's scale.
-- Runs every frame while the tab is open, so it follows when the window is moved.
function ns.PlaceTab()
  if mode ~= "tab" or InCombatLockdown() then return end
  local area = PlayerSpellsFrame.TalentsFrame.ClassBackground
  local x, y = area:GetLeft(), area:GetTop()
  local scale = area:GetEffectiveScale() / UIParent:GetEffectiveScale()
  -- Stay on top. HIGH does it for the window's normal strata, but other addons can
  -- lift the window (EllesmereUI does, next to a moved character window).
  local strata, level = PlayerSpellsFrame:GetFrameStrata(), 4100
  if strata == "HIGH" or strata == "DIALOG" then
    level = math.min(PlayerSpellsFrame:GetFrameLevel() + 5600, 9000)
  else
    strata = "HIGH"
  end
  if P:GetFrameStrata() ~= strata then P:SetFrameStrata(strata) end
  if P:GetFrameLevel() < level then P:SetFrameLevel(level) end
  if not (x and y) or (P.x == x and P.y == y and P.scale == scale) then return end
  P.x, P.y, P.scale = x, y, scale
  P:SetScale(scale)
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
  UseLook(newMode)
  mode, pick, P.x, P.y = newMode, nil, nil, nil
  keepPlan = false
  petFamily = ns.PetFamily() or petFamily
  UseFamily(f)
  P:Show()
  ns.PaintTabs(mode == "tab")
end

-- The tree takes over Beast Training if the options say so, or if it was cast from the
-- tracker a moment ago, whose icon always opens the tree.
local askedAt
function ns.WantsTree() return ns.db.auto or askedAt ~= nil and GetTime() - askedAt < 5 end
function ns.AskForTree() askedAt = GetTime(); keepPlan = mode ~= nil end

function ns.OpenTrainer()
  local f = ns.PetFamily()
  if mode == "trainer" or not f or not ns.WantsTree() or not ns.IsPetTrainerOpen() then return end
  if InCombatLockdown() then
    reopen = "trainer"
    Say("Beast Talents: Available after combat")
    return
  end
  Open("trainer", f)
  ns.SetBeside(false)
  ns.Refresh()
end

function ns.OpenTab()
  if InCombatLockdown() then
    Say("Beast Talents: Available after combat")
    return
  end
  if not ns.CanOpenTab() then return end
  local f = ns.PetFamily()
  if mode == "trainer" then ns.OnWindowHidden() end -- uncover Blizzard's trainer
  Open("tab", f or ns.familyById[4])
  ns.PlaceTab()
  ns.Refresh()
end

function ns.OpenBrowser()
  if InCombatLockdown() then
    Say("Beast Talents: Available after combat")
    return
  end
  if ns.IsPetTrainerOpen() then ns.OpenTrainer() return end
  local f = ns.PetFamily()
  Open("browse", f or ns.familyById[4])
  P:ClearAllPoints()
  P:SetPoint("CENTER")
  ns.Refresh()
end

-- The look was changed in the options (or EllesmereUI changed its colours). An
-- open tree is swapped on the spot; a closed one picks its look when it opens.
function ns.ApplyLook()
  ns.UpdateTracker()
  if not mode or InCombatLockdown() then return end
  local old, wasMode, wasFamily, wasPick, wasBeside = P, mode, family, pick, beside
  UseLook(mode)
  if P == old then
    if eui then PaintButtonFonts() end
    for _, fs in ipairs(W.fonts) do if eui then eui.Font(fs) end end
    ns.Refresh()
    return
  end
  local left, top = old:GetLeft(), old:GetTop()
  Open(wasMode, wasFamily)
  pick = wasPick
  if wasMode == "trainer" then
    ns.SetBeside(wasBeside)
  else
    P:ClearAllPoints()
    if left and top then P:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top) else P:SetPoint("CENTER") end
  end
  ns.Refresh()
end

function ns.CloseTree()
  if P and P:IsShown() and not InCombatLockdown() then P:Hide() end
end

-- However the window went away, Blizzard's must never stay invisible.
function ns.OnWindowHidden()
  mode, beside = nil, false
  if not reopen and not keepPlan then plan = {} end
  if not reopen then expanded, trainNote = {}, nil end -- the next visit starts from the option (or the saved view)
  if ClassTrainerFrame then ClassTrainerFrame:SetAlpha(1) end
  ns.PaintTabs(false)
  GameTooltip_Hide()
end

function ns.IsTabOpen() return mode == "tab" end

function ns.Toggle()
  if P and P:IsShown() and mode == "browse" then ns.CloseTree() else ns.OpenBrowser() end
end

-- Runs a few times a second while the tree is open.
function ns.Tick()
  if mode == "tab" then
    if not ns.CanOpenTab() then ns.CloseTree() else ns.Refresh() end
    return
  end
  if mode ~= "trainer" or InCombatLockdown() then return end
  if not ns.IsPetTrainerOpen() then ns.CloseTree() return end
  local f = ns.PetFamily()
  if not f then ns.CloseTree() return end -- pet dismissed, or swapped for a family we don't know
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
  if was == "trainer" then askedAt = GetTime(); ns.OpenTrainer() elseif was == "browse" then ns.OpenBrowser()
  elseif was == "tab" then ns.OpenTab() end
end

function ns.IsOpen() return mode ~= nil end
