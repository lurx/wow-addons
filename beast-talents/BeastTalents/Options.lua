local ADDON, ns = ...

-- Options, and the optional EllesmereUI look. The same options are on two pages in
-- the game's options (Esc > Options > AddOns) and, with EllesmereUI, in its settings:
-- the ones below, and the zone tracker's from Tracker.lua. Loaded on Retail too, but only started on Forever (see Core.lua).

-- The EllesmereUI look needs EllesmereUI's skin functions, which it hands over at
-- login unless its own skinning is turned off for this addon.
function ns.UseEUI() return ns.eui ~= nil and ns.db.eui end

-- An option is a switch, unless it has: choices (a list, or a function that makes it),
-- min and max (a slider), color, or button (get is not used then).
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
    text = "Show a Pet tab in the Talents window",
    note = function() return "Next to Primary and Secondary. Hunters only." end,
    get = function() return ns.db.tab end,
    set = function(on) ns.db.tab = on; ns.UpdateTab() end,
  },
  {
    text = "Use the EllesmereUI look",
    note = function()
      if ns.eui then return "Off: the tree looks like Blizzard's Talents window. The Pet tab always does." end
      if EllesmereUI then
        return "Skinning is turned off in EllesmereUI: Blizzard Skins+ > Window Skins > Third-Party Addons."
      end
      return "Needs EllesmereUI, which isn't loaded."
    end,
    enabled = function() return ns.eui ~= nil end,
    get = function() return ns.db.eui end,
    set = function(on) ns.db.eui = on; ns.ApplyLook() end,
  },
  {
    text = "When the tree opens, show",
    note = function() return "The arrow under an ability shows all its ranks, or folds them again." end,
    choices = {
      { "next", "My pet's ranks and the next one" },
      { "trainer", "All ranks of trainer-taught abilities" },
      { "ready", "All ranks of abilities I can train now" },
      { "all", "All ranks of every ability" },
    },
    get = function() return ns.db.expand end,
    set = function(choice) ns.db.expand = choice; ns.ResetExpanded() end,
  },
  {
    text = "Remember my last view",
    note = function() return "Keeps what you expand or collapse, for each pet family. Picking another start above clears it." end,
    get = function() return ns.db.views ~= nil end,
    set = function(on) ns.RememberViews(on) end,
  },
}
ns.OPTIONS = OPTIONS

local category
local pages = {}                   -- the game's pages, each with its refresh function
local euiPage                      -- the zone tracker's page in EllesmereUI's settings

-- A setting was changed outside the options: show it on a page that's open.
function ns.RefreshOptions()
  for page, refresh in pairs(pages) do if page:IsVisible() then refresh() end end
  if euiPage and euiPage:IsVisible() then EllesmereUI:RefreshPage() end
end

local function Choices(o) return type(o.choices) == "function" and o.choices() or o.choices end

local function Round(o, value) return math.floor(value / o.step + 0.5) * o.step end

-- One row's control on a page of the game's options. Returns it with a function that
-- shows the current value.
local CONTROL_X = 270
local CREATE = {}

function CREATE.switch(body, y, o)
  local check = CreateFrame("CheckButton", nil, body, "UICheckButtonTemplate")
  check:SetPoint("TOPLEFT", CONTROL_X, y + 9)
  check:SetScript("OnClick", function(self) o.set(self:GetChecked() and true or false) end)
  return check, function() check:SetChecked(o.get()) end
end

function CREATE.choices(body, y, o)
  local menu = CreateFrame("DropdownButton", nil, body, "WowStyle1DropdownTemplate")
  menu:SetWidth(270)
  menu:SetPoint("TOPLEFT", CONTROL_X, y + 6)
  menu:SetupMenu(function(_, root)
    root:SetScrollMode(400)
    for _, choice in ipairs(Choices(o)) do
      root:CreateRadio(choice[2], function() return o.get() == choice[1] end, function() o.set(choice[1]) end)
    end
  end)
  return menu, function() menu:GenerateMenu() end -- its text follows the setting
end

function CREATE.slider(body, y, o)
  local slider = CreateFrame("Frame", nil, body, "MinimalSliderWithSteppersTemplate")
  slider:SetPoint("TOPLEFT", CONTROL_X - 4, y + 13)
  local mixin, showing = MinimalSliderWithSteppersMixin, true
  slider:Init(o.get(), o.min, o.max, (o.max - o.min) / o.step, {
    [mixin.Label.Right] = function(value) return Round(o, value) .. (o.unit or "") end,
  })
  slider:RegisterCallback(mixin.Event.OnValueChanged, function(_, value)
    if not showing and Round(o, value) ~= o.get() then o.set(Round(o, value)) end
  end, slider)
  return slider, function()
    showing = true
    slider.Slider:SetValue(o.get())
    showing = false
  end
end

function CREATE.color(body, y, o, refresh)
  local swatch = CreateFrame("Button", nil, body)
  swatch:SetSize(40, 18)
  swatch:SetPoint("TOPLEFT", CONTROL_X + 4, y + 2)
  local rim = swatch:CreateTexture(nil, "BACKGROUND")
  rim:SetAllPoints()
  rim:SetColorTexture(0.6, 0.6, 0.6, 1)
  local fill = swatch:CreateTexture(nil, "ARTWORK")
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMRIGHT", -1, 1)
  local function Show() fill:SetColorTexture(unpack(o.get())) end
  swatch:SetScript("OnClick", function()
    local r, g, b = unpack(o.get())
    local function Set(red, green, blue)
      if InCombatLockdown() then return end
      o.set({ red, green, blue })
      refresh()
    end
    ColorPickerFrame:SetupColorPickerAndShow({
      r = r, g = g, b = b,
      swatchFunc = function()
        local red, green, blue = ColorPickerFrame:GetColorRGB()
        local now = o.get()
        if red ~= now[1] or green ~= now[2] or blue ~= now[3] then Set(red, green, blue) end
      end,
      cancelFunc = function() Set(r, g, b) end,
    })
  end)
  return swatch, Show
end

function CREATE.button(body, y, o, refresh)
  local button = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
  button:SetSize(160, 24)
  button:SetPoint("TOPLEFT", CONTROL_X, y + 5)
  button:SetText(o.text)
  button:SetScript("OnClick", function() o.set(); refresh() end)
  return button, function() end
end

local function Kind(o)
  return o.choices and "choices" or o.min and "slider" or o.color and "color" or o.button and "button" or "switch"
end

-- A page of the game's options for a list of sections: { title, option, option ... }
local function BuildGamePage(name, sections, footer)
  local page = CreateFrame("Frame")
  page:Hide()
  local body = CreateFrame("Frame", nil, page)
  body:SetAllPoints()
  local locked = page:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  locked:SetPoint("CENTER")
  locked:SetText("Available after combat")

  local title = body:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 16, -16)
  title:SetText(name)
  local scroll = CreateFrame("ScrollFrame", nil, body, "ScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 0, -44)
  scroll:SetPoint("BOTTOMRIGHT", -24, 40)
  local list = CreateFrame("Frame", nil, scroll)
  scroll:SetScrollChild(list)

  -- PLAYER_REGEN_DISABLED comes just before the lock starts, so go by the event.
  local rows = {}
  local function Refresh(inCombat)
    body:SetShown(not inCombat)
    locked:SetShown(inCombat)
    for _, row in ipairs(rows) do
      local on = not row.option.enabled or row.option.enabled()
      row.show()
      row.control:SetAlpha(on and 1 or 0.4)
      if row.control.SetEnabled then row.control:SetEnabled(on) end
      row.label:SetAlpha(on and 1 or 0.5)
      if row.note then row.note:SetText(row.option.note()) end
    end
  end
  local function RefreshNow() Refresh(InCombatLockdown()) end

  local y = -10
  for _, section in ipairs(sections) do
    if section.title then
      local head = list:CreateFontString(nil, "ARTWORK", "GameFontNormal")
      head:SetPoint("TOPLEFT", 16, y - 6)
      head:SetText(section.title)
      y = y - 34
    end
    for _, o in ipairs(section) do
      local row = { option = o }
      row.label = list:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
      row.label:SetPoint("TOPLEFT", 20, y)
      row.label:SetText(o.button and "" or o.text)
      row.control, row.show = CREATE[Kind(o)](list, y, o, RefreshNow)
      if o.note then
        row.note = list:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
        row.note:SetPoint("TOPLEFT", 28, y - 22)
        y = y - 20
      end
      rows[#rows + 1] = row
      y = y - 34
    end
    y = y - 8
  end
  list:SetSize(600, -y)

  local support = CreateFrame("Button", nil, body)
  local text = support:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  text:SetPoint("LEFT")
  text:SetText("|TInterface\\Icons\\INV_Drink_04:14|t Support on Ko-fi")
  text:SetTextColor(0.4, 0.75, 1)
  support:SetSize(text:GetStringWidth() + 4, 16)
  support:SetPoint("BOTTOMLEFT", 18, 14)
  support:SetScript("OnClick", function() StaticPopup_Show("BEASTTALENTS_COPY_LINK") end)
  if footer then footer(body) end

  page:RegisterEvent("PLAYER_REGEN_DISABLED")
  page:RegisterEvent("PLAYER_REGEN_ENABLED")
  page:SetScript("OnEvent", function(_, event) Refresh(event == "PLAYER_REGEN_DISABLED") end)
  page:SetScript("OnShow", RefreshNow)
  pages[page] = RefreshNow
  return page
end

local function OpenButton(body)
  local open = CreateFrame("Button", nil, body, "UIPanelButtonTemplate")
  open:SetSize(160, 24)
  open:SetPoint("BOTTOMRIGHT", -30, 10)
  open:SetText("Open Beast Talents")
  open:SetScript("OnClick", function()
    if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
    ns.OpenBrowser()
  end)
end

local function BuildGamePages()
  if not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
  category = Settings.RegisterCanvasLayoutCategory(BuildGamePage("Beast Talents", { OPTIONS }, OpenButton), "Beast Talents")
  Settings.RegisterCanvasLayoutSubcategory(category, BuildGamePage("Zone Tracker", ns.TRACKER_OPTIONS), "Zone Tracker")
  Settings.RegisterAddOnCategory(category)
end

-- The same option for EllesmereUI's settings, which show two to a row.
local function EUIOption(o)
  local kind = Kind(o)
  local cfg = { text = o.text, getValue = o.get, setValue = o.set, tooltip = o.note and o.note() }
  if kind == "switch" then
    cfg.type = "toggle"
  elseif kind == "slider" then
    cfg.type, cfg.min, cfg.max, cfg.step = "slider", o.min, o.max, o.step
  elseif kind == "choices" then
    cfg.type, cfg.values, cfg.order = "dropdown", {}, {}
    for i, choice in ipairs(Choices(o)) do cfg.values[choice[1]], cfg.order[i] = choice[2], choice[1] end
  elseif kind == "color" then
    cfg.type = "colorpicker"
    cfg.getValue = function() return unpack(o.get()) end
    cfg.setValue = function(r, g, b)
      o.set({ r, g, b })
      EllesmereUI:RefreshPage() -- a custom color can switch another option
    end
  end
  return cfg
end

local function BuildEUIOptions(widgets, parent, y, sections)
  local h
  for _, section in ipairs(sections) do
    _, h = widgets:SectionHeader(parent, section.title, y)
    y = y - h
    local left
    for i, o in ipairs(section) do
      if o.button then
        _, h = widgets:Button(parent, o.text, y, function() o.set(); EllesmereUI:RefreshPage() end)
        y = y - h
      elseif left or not section[i + 1] or section[i + 1].button then
        _, h = widgets:DualRow(parent, y, left or EUIOption(o), left and EUIOption(o) or { type = "label", text = "" })
        y, left = y - h, nil
      else
        left = EUIOption(o)
      end
    end
  end
  return y
end

local function BuildEUIPage()
  if not (EllesmereUI and EllesmereUI.RegisterPlugin) then return end
  EllesmereUI.RegisterPlugin(ADDON, {
    label = "Beast Talents",
    modules = { {
      key = "Main",
      title = "Beast Talents",
      description = "Beast Training as a talent tree.",
      pages = { "General", "Zone Tracker" },
      buildPage = function(page, parent, yOffset)
        local widgets = EllesmereUI.Widgets
        if page == "Zone Tracker" then
          euiPage = parent
          return math.abs(BuildEUIOptions(widgets, parent, yOffset, ns.TRACKER_OPTIONS))
        end
        local y = yOffset
        local _, h = widgets:SectionHeader(parent, "GENERAL", y)
        y = y - h
        for _, o in ipairs(OPTIONS) do -- long names: a row each
          if o.choices then
            local cfg = EUIOption(o)
            _, h = widgets:Dropdown(parent, o.text, y, cfg.values, o.get, o.set, cfg.order)
          else
            _, h = widgets:Toggle(parent, o.text, y, o.get, o.set)
          end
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
  BuildGamePages()
  BuildEUIPage()
  if EllesmereUI and EllesmereUI.RegisterSkin then
    EllesmereUI.RegisterSkin(ADDON, function(S)
      ns.eui = S
      S.OnLooksChanged(ns.ApplyLook)
      ns.ApplyLook()
    end)
  end
end
