local _, ns = ...

-- Pet skills and family trees. Names, icons and descriptions come from the
-- game at runtime (so they're localized); this file only holds ids and numbers.
--
-- Each rank is { pet spell id, hunter's learn spell id, pet level, total training points }.
-- When Beast Training is open, the level and cost it reports win over these.

ns.SKILLS = {
  growl = { name = "Growl", icon = 132270, ranks = {
    { 2649, 1853, 1, 0 }, { 14916, 14922, 10, 0 }, { 14917, 14923, 20, 0 }, { 14918, 14924, 30, 0 },
    { 14919, 14925, 40, 0 }, { 14920, 14926, 50, 0 }, { 14921, 14927, 60, 0 } } },
  claw = { name = "Claw", icon = 132140, wild = true, ranks = {
    { 16827, 2980, 1, 1 }, { 16828, 2981, 8, 4 }, { 16829, 2982, 16, 7 }, { 16830, 3667, 24, 10 },
    { 16831, 2975, 32, 13 }, { 16832, 2976, 40, 17 }, { 3010, 2977, 48, 21 }, { 3009, 3666, 56, 25 } } },
  bite = { name = "Bite", icon = 132278, wild = true, ranks = {
    { 17253, 17254, 1, 1 }, { 17255, 17262, 8, 4 }, { 17256, 17263, 16, 7 }, { 17257, 17264, 24, 10 },
    { 17258, 17265, 32, 13 }, { 17259, 17266, 40, 17 }, { 17260, 17267, 48, 21 }, { 17261, 17268, 56, 25 } } },
  cower = { name = "Cower", icon = 132118, wild = true, ranks = {
    { 1742, 1747, 5, 8 }, { 1753, 1748, 15, 10 }, { 1754, 1749, 25, 12 }, { 1755, 1750, 35, 14 },
    { 1756, 1751, 45, 16 }, { 16697, 16698, 55, 18 } } },
  swipe = { name = "Swipe", icon = 134296, wild = true, ranks = {
    { 1264494, 1264727, 12, 0 }, { 1264497, 1264729, 24, 0 }, { 1264498, 1264730, 36, 0 },
    { 1264501, 1264731, 48, 0 }, { 1264502, 1264732, 60, 0 } } },
  -- Sources disagree on what Dash costs a bear (15/20/25 or nothing).
  dash = { name = "Dash", icon = 132120, wild = true, costUnsure = true, ranks = {
    { 23099, 23100, 30, 15 }, { 23109, 23111, 40, 20 }, { 23110, 23112, 50, 25 } } },

  stamina = { name = "Great Stamina", icon = 136112, ranks = {
    { 4187, 4195, 1, 5 }, { 4188, 4196, 12, 10 }, { 4189, 4197, 18, 15 }, { 4190, 4198, 24, 25 },
    { 4191, 4199, 30, 50 }, { 4192, 4200, 36, 75 }, { 4193, 4201, 42, 100 }, { 4194, 4202, 48, 125 },
    { 5041, 5048, 54, 150 }, { 5042, 5049, 60, 185 } } },
  armor = { name = "Natural Armor", icon = 136094, ranks = {
    { 24545, 24547, 1, 1 }, { 24549, 24556, 12, 5 }, { 24550, 24557, 18, 10 }, { 24551, 24558, 24, 15 },
    { 24552, 24559, 30, 25 }, { 24553, 24560, 36, 50 }, { 24554, 24561, 42, 75 }, { 24555, 24562, 48, 100 },
    { 24629, 24631, 54, 125 }, { 24630, 24632, 60, 150 } } },
  arcane = { name = "Arcane Resistance", icon = 136096, ranks = {
    { 24493, 24495, 20, 5 }, { 24497, 24508, 30, 15 }, { 24500, 24509, 40, 45 }, { 24501, 24510, 50, 90 } } },
  fire = { name = "Fire Resistance", icon = 135806, ranks = {
    { 23992, 24440, 20, 5 }, { 24439, 24441, 30, 15 }, { 24444, 24463, 40, 45 }, { 24445, 24464, 50, 90 } } },
  frost = { name = "Frost Resistance", icon = 135850, ranks = {
    { 24446, 24475, 20, 5 }, { 24447, 24476, 30, 15 }, { 24448, 24477, 40, 45 }, { 24449, 24478, 50, 90 } } },
  nature = { name = "Nature Resistance", icon = 136085, ranks = {
    { 24492, 24494, 20, 5 }, { 24502, 24511, 30, 15 }, { 24503, 24512, 40, 45 }, { 24504, 24513, 50, 90 } } },
  shadow = { name = "Shadow Resistance", icon = 136121, ranks = {
    { 24488, 24490, 20, 5 }, { 24505, 24514, 30, 15 }, { 24506, 24515, 40, 45 }, { 24507, 24516, 40, 90 } } },
}

-- Passives are the same for every family, so every tree can reuse this branch.
-- A branch cell is { skill, tier row, column }.
local PASSIVES = { title = "Passives", icon = "Interface\\Icons\\Ability_Hunter_BeastSoothe", cells = {
  { "stamina", 1, 1 }, { "armor", 1, 2 },
  { "arcane", 4, 1 }, { "fire", 4, 2 }, { "frost", 4, 3 },
  { "nature", 5, 1 }, { "shadow", 5, 2 } } }

-- Creature family ids are the game's own (second return of UnitCreatureFamily).
-- A family without a tree is listed in the dropdown but can't be picked yet,
-- and Blizzard's window is left alone for it.
ns.FAMILIES = {
  { id = 24, name = "Bat" },
  { id = 4, name = "Bear", icon = 132183, tree = {
    -- The pet level where each tier row starts. false: same tier as the row above.
    tiers = { 1, 5, 12, 20, false, 30 },
    branches = {
      { title = "Skills", icon = "Interface\\Icons\\Ability_Hunter_BeastCall", cells = {
        { "growl", 1, 1 }, { "claw", 1, 2 }, { "bite", 1, 3 },
        { "cower", 2, 1 }, { "swipe", 3, 2 }, { "dash", 6, 2 } } },
      PASSIVES,
    } } },
  { id = 26, name = "Bird of Prey" },
  { id = 5, name = "Boar" },
  { id = 7, name = "Carrion Bird" },
  { id = 2, name = "Cat" },
  { id = 8, name = "Crab" },
  { id = 6, name = "Crocolisk" },
  { id = 319, name = "Fox" },
  { id = 9, name = "Gorilla" },
  { id = 25, name = "Hyena" },
  { id = 11, name = "Raptor" },
  { id = 20, name = "Scorpid" },
  { id = 3, name = "Spider" },
  { id = 12, name = "Tallstrider" },
  { id = 21, name = "Turtle" },
  { id = 27, name = "Wind Serpent" },
  { id = 1, name = "Wolf" },
}

ns.familyById = {}
for _, f in ipairs(ns.FAMILIES) do ns.familyById[f.id] = f end

-- Pet spell id -> skill key and rank.
ns.bySpell = {}
for key, skill in pairs(ns.SKILLS) do
  skill.key = key
  for rank, r in ipairs(skill.ranks) do
    skill.ranks[rank] = { spell = r[1], learn = r[2], level = r[3], cost = r[4] }
    ns.bySpell[r[1]] = { key = key, rank = rank }
  end
end
