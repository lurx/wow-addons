-- Registers First Aid with the shared profession module in Forever Crafting.
local _, ns = ...
local FC = ForeverCrafting
local L = FC.L

FC:NewProfession({
    key = "firstaid",
    title = L["Forever First Aid"],
    shortTitle = L["First Aid"],
    icon = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
    skillLine = 129,
    order = 45,
    slash = "/fa",
    filters = {},
}, ns)
