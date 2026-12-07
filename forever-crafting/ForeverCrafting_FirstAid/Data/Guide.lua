-- First Aid routes. Skill ranges follow the Icy Veins WoW Forever First Aid guide (Nov 2026):
-- healing potions to 150 then bandages, or bandages all the way. Notes are written for this addon.
local _, ns = ...
ns.routes = {}
ns.routeOrder = { "potions", "bandages" }

local TO_300 = {
    { from = 150, to = 180, spell = 7928 },                                   -- Silk Bandage
    { from = 180, to = 210, spell = 7929,  note = "fa.heavysilk" },           -- Heavy Silk Bandage
    { from = 210, to = 240, spell = 10840, note = "fa.triage" },              -- Mageweave Bandage
    { from = 240, to = 260, spell = 10841, note = "fa.doctor" },              -- Heavy Mageweave Bandage
    { from = 260, to = 290, spell = 18629, note = "fa.doctor" },              -- Runecloth Bandage
    { from = 290, to = 300, spell = 18630, note = "fa.doctor" },              -- Heavy Runecloth Bandage
}

local function with300(steps)
    for _, s in ipairs(TO_300) do
        local copy = {}
        for k, v in pairs(s) do copy[k] = v end
        table.insert(steps, copy)
    end
    return steps
end

-- Icy Veins main route: healing potions to 150 (herbs, vials and spices), then cloth.
ns.routes.potions = {
    name = "Potions, then bandages",
    steps = with300({
        { from = 1,   to = 75,  spell = 1244431, note = "fa.journeyman" },     -- Minor Healing Potion
        { from = 75,  to = 110, spell = 1244432 },                             -- Lesser Healing Potion
        { from = 110, to = 150, spell = 1244433, note = "fa.expert" },         -- Healing Potion
    }),
}

-- Icy Veins alternative route: bandages from the start (cloth only).
ns.routes.bandages = {
    name = "Bandages only",
    steps = with300({
        { from = 1,   to = 40,  spell = 3275 },                                -- Linen Bandage
        { from = 40,  to = 80,  spell = 3276,  note = "fa.journeyman" },       -- Heavy Linen Bandage
        { from = 80,  to = 115, spell = 3277 },                                -- Wool Bandage
        { from = 115, to = 150, spell = 3278,  note = "fa.expert" },           -- Heavy Wool Bandage
    }),
}
