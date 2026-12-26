local ADDON, ns = ...

-- Options, and the optional EllesmereUI look. The same switches are on a page in
-- the game's options (Esc > Options > AddOns) and, with EllesmereUI, on a page in
-- its settings. Loaded on Retail too, but only started on Forever (see Core.lua).

-- The EllesmereUI look needs EllesmereUI's skin functions, which it hands over at
-- login unless its own skinning is turned off for this addon.
function ns.UseEUI() return ns.eui ~= nil and ns.db.eui end

local OPTIONS = {
  {
    text = "Show the tree in Beast Training",
    note = function() return "Off: Beast Training keeps Blizzard's window. /beast still opens the tree." end,
    get = function() return ns.db.auto end,
    set = function(on)
      ns.db.auto = on
      if on then ns.OpenTrainer() else ns.CloseTree() end
    end,
  },
  {
    text = "Show a Beast tab in the Talents window",
    note = function() return "Next to Primary and Secondary. Hunters only." end,
    get = function() return ns.db.tab end,
    set = function(on) ns.db.tab = on; ns.UpdateTab() end,
  },
  {
    text = "Use the EllesmereUI look",
    note = function()
      if ns.eui then return "Off: the tree looks like Blizzard's Talents window. The Beast tab always does." end
      if EllesmereUI then
        return "Skinning is turned off in EllesmereUI: Blizzard Skins+ > Window Skins > Third-Party Addons."
      end
      return "Needs EllesmereUI, which isn't loaded."
    end,
    enabled = function() return ns.eui ~= nil end,
    get = function() return ns.db.eui end,
    set = function(on) ns.db.eui = on; ns.ApplyLook() end,
  },
}
ns.OPTIONS = OPTIONS

local category

local function BuildGamePage()
  if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
  local page = CreateFrame("Frame")
  page:Hide()
  local body = CreateFrame("Frame", nil, page)
  body:SetAllPoints()
  local locked = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  locked:SetPoint("CENTER")
  locked:SetText("Available after combat")

  local title = body:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText("Beast Talents")
  local rows = {}
  for i, o in ipairs(OPTIONS) do
    local check = CreateFrame("CheckButton", nil, body, "UICheckButtonTemplate")
    check:SetPoint("TOPLEFT", 14, -44 - (i - 1) * 54)
    check:SetScript("OnClick", function(self) o.set(self:GetChecked() and true or false) end)
    local label = body:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    label:SetPoint("LEFT", check, "RIGHT", 4, 0)
    label:SetText(o.text)
    local note = body:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    note:SetPoint("TOPLEFT", check, "BOTTOMLEFT", 36, 4)
    rows[i] = { check = check, label = label, note = note, option = o }
  end
  local open = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
  open:SetSize(160, 24)
  open:SetPoint("TOPLEFT", 18, -52 - #OPTIONS * 54)
  open:SetText("Open Beast Talents")
  open:SetScript("OnClick", function()
    if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
    ns.OpenBrowser()
  end)
  local support = CreateFrame("Button", nil, body)
  local text = support:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  text:SetPoint("LEFT")
  text:SetText("|TInterface\\Icons\\INV_Drink_04:14|t Support on Ko-fi")
  text:SetTextColor(0.4, 0.75, 1)
  support:SetSize(text:GetStringWidth() + 4, 16)
  support:SetPoint("BOTTOMLEFT", 18, 14)
  support:SetScript("OnClick", function() StaticPopup_Show("BEASTTALENTS_COPY_LINK") end)

  -- PLAYER_REGEN_DISABLED comes just before the lock starts, so go by the event.
  local function Refresh(inCombat)
    body:SetShown(not inCombat)
    locked:SetShown(inCombat)
    for _, row in ipairs(rows) do
      local o = row.option
      local on = not o.enabled or o.enabled()
      row.check:SetChecked(o.get() and on)
      row.check:SetEnabled(on)
      row.label:SetAlpha(on and 1 or 0.5)
      row.note:SetText(o.note())
    end
  end
  page:RegisterEvent("PLAYER_REGEN_DISABLED")
  page:RegisterEvent("PLAYER_REGEN_ENABLED")
  page:SetScript("OnEvent", function(_, event) Refresh(event == "PLAYER_REGEN_DISABLED") end)
  page:SetScript("OnShow", function() Refresh(InCombatLockdown()) end)
  ns.optionsPage = page

  category = Settings.RegisterCanvasLayoutCategory(page, "Beast Talents")
  Settings.RegisterAddOnCategory(category)
end

local function BuildEUIPage()
  if not (EllesmereUI and EllesmereUI.RegisterPlugin) then return end
  EllesmereUI.RegisterPlugin(ADDON, {
    label = "Beast Talents",
    modules = { {
      key = "Main",
      title = "Beast Talents",
      description = "Beast Training as a talent tree.",
      pages = { "General" },
      buildPage = function(_, parent, yOffset)
        local widgets = EllesmereUI.Widgets
        local y = yOffset
        local _, h = widgets:SectionHeader(parent, "GENERAL", y)
        y = y - h
        for _, o in ipairs(OPTIONS) do
          _, h = widgets:Toggle(parent, o.text, y, o.get, o.set)
          y = y - h
        end
        return math.abs(y)
      end,
    } },
  })
end

function ns.OpenOptions()
  if InCombatLockdown() then
    UIErrorsFrame:AddMessage("Beast Talents: Available after combat", 1, 0.82, 0)
    return
  end
  if ns.UseEUI() and EllesmereUI.OpenPlugin and EllesmereUI.OpenPlugin(ADDON) then return end
  if category then Settings.OpenToCategory(category:GetID()) end
end

-- Called once the saved settings are loaded.
function ns.StartOptions()
  BuildGamePage()
  BuildEUIPage()
  if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin(ADDON, function(S)
      ns.eui = S
      S.OnLooksChanged(ns.ApplyLook)
      ns.ApplyLook()
    end)
  end
end
