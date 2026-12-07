-- First Aid sources from the Icy Veins WoW Forever database and First Aid guide (Dec 2026).
local _, ns = ...

-- First Aid ranks in WoW Forever: Expert comes from a book, Artisan from the quest Triage.
ns.ranks = {
    { key = "Apprentice", cap = 75, skill = 0, level = 0 },
    { key = "Journeyman", cap = 150, skill = 50, level = 0 },
    { key = "Expert", cap = 225, skill = 125, level = 0 },
    { key = "Artisan", cap = 300, skill = 225, level = 35 },
}

-- rank = highest rank they teach. faction A/H/N. exact = only that rank (book vendor, quest giver).
ns.trainers = {
    { name = "Dannelor", rank = "Journeyman", faction = "A", mapID = 1457, x = 0.516, y = 0.126 },
    { name = "Shaina Fuller", rank = "Journeyman", faction = "A", mapID = 1453, x = 0.428, y = 0.266 },
    { name = "Nissa Firestone", rank = "Journeyman", faction = "A", mapID = 1455, x = 0.548, y = 0.586 },
    { name = "Byancie", rank = "Journeyman", faction = "A", mapID = 1438, x = 0.552, y = 0.568 },
    { name = "Michelle Belle", rank = "Journeyman", faction = "A", mapID = 1429, x = 0.434, y = 0.656 },
    { name = "Thamner Pol", rank = "Journeyman", faction = "A", mapID = 1426, x = 0.472, y = 0.526 },
    { name = "Fremal Doohickey", rank = "Journeyman", faction = "A", mapID = 1437, x = 0.108, y = 0.612 },
    { name = "Angelique Butler", rank = "Journeyman", faction = "A", mapID = 1416, x = 0.172, y = 0.610 },
    { name = "Arnok", rank = "Journeyman", faction = "H", mapID = 1454, x = 0.340, y = 0.844 },
    { name = "Mary Edras", rank = "Journeyman", faction = "H", mapID = 1458, x = 0.736, y = 0.556 },
    { name = "Pand Stonebinder", rank = "Journeyman", faction = "H", mapID = 1456, x = 0.296, y = 0.214 },
    { name = "Rawrk", rank = "Journeyman", faction = "H", mapID = 1411, x = 0.540, y = 0.420 },
    { name = "Nurse Neela", rank = "Journeyman", faction = "H", mapID = 1420, x = 0.618, y = 0.528 },
    { name = "Vira Younghoof", rank = "Journeyman", faction = "H", mapID = 1412, x = 0.468, y = 0.608 },
    { name = "Naleeia Tattermend", rank = "Journeyman", faction = "N", mapID = 2521, x = 0.430, y = 0.462 },
    { name = "Melasa Fairmend", rank = "Journeyman", faction = "N", mapID = 2521, x = 0.630, y = 0.726 },
    { name = "Deneb Walker", rank = "Expert", exact = true, faction = "A", mapID = 1417, x = 0.270, y = 0.588 },        -- Expert First Aid - Under Wraps
    { name = "Balai Lok'Wein", rank = "Expert", exact = true, faction = "H", mapID = 1445, x = 0.364, y = 0.304 },      -- Expert First Aid - Under Wraps
    { name = "Doctor Gustaf VanHowzen", rank = "Artisan", exact = true, faction = "A", mapID = 1445, x = 0.676, y = 0.488 }, -- quest Triage
    { name = "Doctor Gregory Victor", rank = "Artisan", exact = true, faction = "H", mapID = 1417, x = 0.734, y = 0.368 },  -- quest Triage
}

-- Recipe items: vendors = { npc, price }, drops = { npc, chance }, quests = { id, name }
ns.patterns = {
    [6454] = { name = "Manual: Strong Anti-Venom", spell = 7935, req = 130, drops = { { 2476, "0.676%" }, { 521, "0.444%" }, { 6407, "0.152%" } } },
    [16112] = { name = "Manual: Heavy Silk Bandage", spell = 7929, req = 180, vendors = { { 2805, 2200 }, { 13476, 2200 } } },
    [16113] = { name = "Manual: Mageweave Bandage", spell = 10840, req = 210, vendors = { { 2805, 5000 }, { 13476, 5000 } } },
    [19442] = { name = "Formula: Powerful Anti-Venom", spell = 23787, req = 300, bop = true, vendors = { { 10856, 100000 }, { 10857, 100000 }, { 11536, 100000 } } },
    [255723] = { name = "Manual: Greater Healing Potion", spell = 1244434, req = 155, drops = { { 2589, "12.9%" } } },
    [255724] = { name = "Manual: Clever Poultice", spell = 1259343, req = 140, drops = { { 910, "11.9%" } } },
    [255725] = { name = "Manual: Superior Healing Potion", spell = 1244435, req = 215, drops = { { 5236, "13.4%" } } },
    [255726] = { name = "Manual: Leather Tourniquet", spell = 1259348, req = 200, drops = { { 2739, "11%" } } },
    [255727] = { name = "Manual: Superior Poultice", spell = 1259344, req = 210, drops = { { 2243, "12.4%" } } },
    [255728] = { name = "Manual: Potent Anti-Venom", spell = 1259341, req = 215, drops = { { 760, "12.7%" } } },
    [255729] = { name = "Manual: Major Healing Potion", spell = 1244436, req = 275, vendors = { { 266901, 80000 } }, quests = { { 96622, "A Rest Without Pain" } } },
    [255730] = { name = "Manual: Surgical Tourniquet", spell = 1259349, req = 265, drops = { { 6575, "4.31%" } } },
    [255731] = { name = "Manual: Powerful Poultice", spell = 1259345, req = 280, quests = { { 86812, "Transmuted Tincture" } } },
    [273105] = { name = "Blueprint: Toxin Study", spell = 1262996, req = 140, drops = { { 4278, "7.29%" } } },
    [273118] = { name = "Blueprint: Plague Doctor's Laboratory", spell = 1263001, req = 300, drops = { { 11261, "3.42%" } } },
}

ns.npcs = {
    [521] = { name = "Lupos", mapID = 1431, x = 0.214, y = 0.304 },
    [760] = { name = "Lost One Muckdweller", mapID = 1435, x = 0.307, y = 0.387 },
    [910] = { name = "Defias Enchanter", mapID = 1431, x = 0.187, y = 0.686 },
    [2243] = { name = "Syndicate Sentry", mapID = 1416, x = 0.401, y = 0.156 },
    [2476] = { name = "Large Loch Crocolisk", mapID = 1432, x = 0.576, y = 0.274 },
    [2589] = { name = "Syndicate Mercenary", mapID = 1417, x = 0.289, y = 0.258 },
    [2739] = { name = "Shadowforge Tunneler", mapID = 1418, x = 0.483, y = 0.308 },
    [2805] = { name = "Deneb Walker", f = "A", mapID = 1417, x = 0.270, y = 0.588 },
    [4278] = { name = "Commander Springvale", zone = "Shadowfang Keep" },
    [5236] = { name = "Gordunni Shaman", mapID = 1444, x = 0.568, y = 0.733 },
    [6407] = { name = "Holdout Technician", zone = "Gnomeregan" },
    [6575] = { name = "Scarlet Trainee", zone = "Scarlet Monastery" },
    [10856] = { name = "Argent Quartermaster Hasana", mapID = 1420, x = 0.832, y = 0.682 },
    [10857] = { name = "Argent Quartermaster Lightspark", mapID = 1416, x = 0.790, y = 0.305 },
    [11261] = { name = "Doctor Theolen Krastinov", zone = "Scholomance" },
    [11536] = { name = "Quartermaster Miranda Breechlock", mapID = 1423, x = 0.717, y = 0.502 },
    [13476] = { name = "Balai Lok'Wein", f = "H", mapID = 1445, x = 0.364, y = 0.304 },
    [266901] = { name = "Pexmit", mapID = 2482, x = 0.492, y = 0.400 },
}

ns.vendorItems = {
    [2678] = 10,   -- Mild Spices
    [2692] = 40,   -- Hot Spices
}
