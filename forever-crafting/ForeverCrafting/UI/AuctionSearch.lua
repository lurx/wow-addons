-- "Search in AH" for shopping list items. With Auctionator, its Shopping tab runs the
-- search (one item, or the whole list). Without it, the game's own auction house search
-- bar does. Both need the auction house open: no addon can search it from elsewhere.
local _, FC = ...
local L = FC.L
FC.AH = {}
local AH = FC.AH

local CALLER = "Forever Crafting"

function AH:IsOpen()
    return AuctionHouseFrame and AuctionHouseFrame:IsShown() or false
end

function AH:HasAuctionator()
    return Auctionator and Auctionator.API and Auctionator.API.v1
        and Auctionator.API.v1.MultiSearchExact ~= nil or false
end

local function name(id)
    return C_Item.GetItemNameByID(id)
end

-- The game's own search bar, on the Buy tab. Quotes ask for an exact name match.
local function blizzardSearch(text)
    local f = AuctionHouseFrame
    if f.SetDisplayMode and AuctionHouseFrameDisplayMode and AuctionHouseFrameDisplayMode.Buy then
        f:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
    end
    local bar = f.SearchBar
    if bar and bar.SearchBox and bar.StartSearch then
        bar.SearchBox:SetText('"' .. text .. '"')
        bar:StartSearch()
        return true
    end
    if C_AuctionHouse and C_AuctionHouse.SendBrowseQuery then
        C_AuctionHouse.SendBrowseQuery({ searchString = text, sorts = {}, filters = {} })
        return true
    end
end

-- Search for one item (itemID).
function AH:Search(id)
    if not self:IsOpen() then
        FC:Print(L["Open the auction house to search."])
        return
    end
    local n = name(id)
    if not n then
        FC:Print(L["Item info isn't loaded yet; try again in a moment."])
        return
    end
    if self:HasAuctionator() then
        local ok, err = pcall(Auctionator.API.v1.MultiSearchExact, CALLER, { n })
        if ok then return end
        if FC.db.debugBar then FC:Print("Auctionator search failed:", tostring(err)) end
    end
    if not blizzardSearch(n) then FC:Print(L["Couldn't start an auction house search."]) end
end

-- Search for every item in `ids` at once (Auctionator only).
function AH:SearchAll(ids)
    if not self:IsOpen() then
        FC:Print(L["Open the auction house to search."])
        return
    end
    local names = {}
    for _, id in ipairs(ids) do
        local n = name(id)
        if n then table.insert(names, n) end
    end
    if #names == 0 then return end
    local ok, err = pcall(Auctionator.API.v1.MultiSearchExact, CALLER, names)
    if not ok then FC:Print(L["Couldn't start an auction house search."], FC.db.debugBar and tostring(err) or "") end
end

-- Redraw an open shopping list when the auction house opens or closes, so the
-- search buttons wake up or grey out.
local watcher = CreateFrame("Frame")
watcher:RegisterEvent("AUCTION_HOUSE_SHOW")
watcher:RegisterEvent("AUCTION_HOUSE_CLOSED")
watcher:SetScript("OnEvent", function()
    C_Timer.After(0, function() FC.Window:Refresh(true) end)
end)
