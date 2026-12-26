local _, ns = ...

-- A Pet tab in Blizzard's Talents window, next to Primary and Secondary.
--
-- It isn't part of Blizzard's own tab system: adding to that, or selecting its
-- tabs from an addon, taints the window, and then Apply Changes stops working.
-- Our tab is a button of our own beside theirs, and the tree is laid over the
-- talents (UI.lua). Of Blizzard's tabs only the alpha is ever changed.

local tab                          -- our button
local back                         -- stands in for Blizzard's selected tab
local dimmed                       -- the tab it stands in for

local function Talents() return PlayerSpellsFrame and PlayerSpellsFrame.TalentsFrame end

-- Blizzard hides its tabs while you inspect someone, and ours goes along.
function ns.CanOpenTab()
  local frame = Talents()
  return tab ~= nil and ns.db.tab and frame:IsVisible() and frame.TabSystem:IsShown()
end

-- Blizzard's ButtonsParent covers the whole window, tabs included, and takes the
-- mouse. Anything below it shows but can't be clicked. Its level isn't fixed: it
-- moves along when the window is raised or nested, so measure instead of assuming.
local function RaiseTabs()
  local frame = Talents()
  local top = frame.ButtonsParent and frame.ButtonsParent:GetFrameLevel() or 0
  for _, theirs in ipairs(frame.TabSystem.tabs) do top = math.max(top, theirs:GetFrameLevel()) end
  tab:SetFrameLevel(top + 10)
  back:SetFrameLevel(top + 10)
end

function ns.UpdateTab()
  if not tab then return end
  RaiseTabs()
  local show = ns.db.tab and Talents().TabSystem:IsShown()
  tab:SetShown(show)
  if not show and ns.IsTabOpen() then ns.CloseTree() end
end

-- A tab with Blizzard's tab art, but none of its tab system.
local function CreateTab(parent, height)
  local b = CreateFrame("Button", nil, parent, "TabSystemButtonArtTemplate")
  b.isTabOnTop = true
  b.selectedFontObject, b.unselectedFontObject = GameFontHighlight, GameFontNormal
  b:SetHighlightFontObject(GameFontHighlight)
  b.GetTextYOffset = function() return -4 end
  b:SetHeight(height)
  b:HandleRotation()
  b:SetTabHeight(height)
  b:SetTabSelected(false)
  return b
end

-- Shows our tab as the selected one, and Blizzard's selected tab as unselected.
-- Blizzard's is disabled while selected, so a button of ours takes its place.
function ns.PaintTabs(open)
  if not tab then return end
  tab:SetTabSelected(open)
  if dimmed then dimmed:SetAlpha(1); dimmed = nil end
  back:Hide()
  if not open then return end
  for _, theirs in ipairs(Talents().TabSystem.tabs) do
    if theirs.isSelected then
      dimmed = theirs
      theirs:SetAlpha(0)
      back:ClearAllPoints()
      back:SetPoint("TOPLEFT", theirs)
      back:SetTabWidth(theirs:GetWidth())
      back:SetText(theirs.Text:GetText())
      back:Show()
    end
  end
end

-- Called once Blizzard's Talents window is loaded.
function ns.StartTab()
  local _, class = UnitClass("player")
  local frame = Talents()
  local system = frame and frame.TabSystem
  local last = system and system.tabs and system.tabs[#system.tabs]
  if tab or class ~= "HUNTER" or not (last and frame.ClassBackground) then return end
  local height = last:GetHeight()
  -- Children of the talents frame rather than of the tab strip, which lays out its children.
  tab = CreateTab(frame, height)
  tab:SetPoint("LEFT", last, "RIGHT", 1, 0)
  tab:SetTabWidth(last:GetWidth())
  tab:SetText("Pet")
  tab:SetScript("OnClick", function()
    -- Lua errors are hidden by default, and the tab would just seem dead.
    local ok, err = pcall(ns.OpenTab)
    if not ok then
      ns.CloseTree()
      print("|cff66ccffBeast Talents:|r the Pet tab couldn't open: " .. tostring(err))
    end
    if ns.IsTabOpen() then PlaySound(SOUNDKIT.UI_CLASS_TALENT_TAB) end
  end)
  back = CreateTab(frame, height)
  back:Hide()
  back:SetScript("OnClick", function()
    ns.CloseTree()
    PlaySound(SOUNDKIT.UI_CLASS_TALENT_TAB)
  end)
  for _, theirs in ipairs(system.tabs) do
    theirs:HookScript("OnClick", function() if ns.IsTabOpen() then ns.CloseTree() end end)
  end
  system:HookScript("OnShow", ns.UpdateTab)
  system:HookScript("OnHide", ns.UpdateTab)
  frame:HookScript("OnHide", function() if ns.IsTabOpen() then ns.CloseTree() end end)
  ns.UpdateTab()
end
