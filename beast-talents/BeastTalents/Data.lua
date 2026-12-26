local _, ns = ...

-- Pet skills and family trees. Names, icons and descriptions come from the
-- game at runtime (so they're localized); this file only holds ids and numbers.
--
-- Each rank is { pet spell id, hunter's learn spell id, pet level, total training points }.
-- A fifth value, true, means the cost isn't confirmed.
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
  dash = { name = "Dash", icon = 132120, wild = true, ranks = {
    { 23099, 23100, 30, 15 }, { 23109, 23111, 40, 20 }, { 23110, 23112, 50, 25 } } },
  dive = { name = "Dive", icon = 136126, wild = true, ranks = {
    { 23145, 23146, 30, 15 }, { 23147, 23149, 40, 20 }, { 23148, 23150, 50, 25 } } },
  charge = { name = "Charge", icon = 132184, wild = true, ranks = {
    { 7371, 7370, 1, 5 }, { 26177, 26184, 12, 9 }, { 26178, 26185, 24, 13 }, { 26179, 26186, 36, 17 },
    { 26201, 26202, 48, 21 }, { 27685, 28343, 60, 25 } } },
  screech = { name = "Demoralizing Screech", icon = 132200, wild = true, ranks = {
    { 24423, 24424, 8, 10 }, { 24577, 24580, 24, 15 }, { 24578, 24581, 48, 20 }, { 24579, 24582, 56, 25 } } },
  dismember = { name = "Dismember", icon = 132187, wild = true, ranks = {
    { 1264758, 1264937, 12, 1, true }, { 1264927, 1264939, 24, 1, true }, { 1264929, 1264970, 36, 1, true },
    { 1264930, 1264971, 48, 1, true }, { 1264933, 1264972, 60, 1, true } } },
  dustcloud = { name = "Dust Cloud", icon = 136090, wild = true, ranks = {
    { 1265899, 1265907, 12, 0, true }, { 1265901, 1265908, 24, 0, true }, { 1265902, 1265909, 36, 0, true },
    { 1265903, 1265913, 48, 0, true }, { 1265904, 1265911, 60, 0, true } } },
  furioushowl = { name = "Furious Howl", icon = 132203, wild = true, ranks = {
    { 24604, 24609, 10, 10 }, { 24605, 24608, 24, 15 }, { 24603, 24607, 40, 20 }, { 24597, 24599, 56, 25 } } },
  lightningbreath = { name = "Lightning Breath", icon = 136048, wild = true, ranks = {
    { 24844, 24845, 1, 1 }, { 25008, 25013, 12, 5 }, { 25009, 25014, 24, 10 }, { 25010, 25015, 36, 15 },
    { 25011, 25016, 48, 20 }, { 25012, 25017, 60, 25 } } },
  mine = { name = "Mine!", icon = 136063, wild = true, ranks = {
    { 1265054, 1265059, 10, 0 }, { 1265055, 1265060, 20, 0 }, { 1265056, 1265061, 30, 0 },
    { 1265057, 1265062, 40, 0 }, { 1265058, 1265064, 50, 0 } } },
  pinch = { name = "Pinch", icon = 132186, wild = true, ranks = {
    { 1264735, 1264745, 12, 0 }, { 1264736, 1264749, 24, 0 }, { 1264739, 1264750, 36, 0 },
    { 1264741, 1264751, 48, 0 }, { 1264742, 1264752, 60, 0 } } },
  prowl = { name = "Prowl", icon = 132142, wild = true, ranks = {
    { 24450, 24451, 30, 15 }, { 24452, 24454, 40, 20 }, { 24453, 24455, 50, 25 } } },
  savagerend = { name = "Savage Rend", icon = 132193, wild = true, ranks = {
    { 1265065, 1265831, 12, 0, true }, { 1265066, 1265833, 24, 0, true }, { 1265067, 1265834, 36, 0, true },
    { 1265068, 1265835, 48, 0, true }, { 1265069, 1265836, 60, 0, true } } },
  scorpidpoison = { name = "Scorpid Poison", icon = 132274, wild = true, ranks = {
    { 24640, 24641, 8, 10 }, { 24583, 24584, 24, 15 }, { 24586, 24588, 40, 20 }, { 24587, 24589, 56, 25 } } },
  shellshield = { name = "Shell Shield", icon = 132199, wild = true, ranks = {
    { 26064, 26065, 20, 15 } } },
  -- Its learn spells aren't known: a rank counts as learned once Beast Training has listed it.
  sonicblast = { name = "Sonic Blast", icon = 252188, wild = true, ranks = {
    { 1264478, false, 12, 1, true }, { 1264479, false, 24, 1, true }, { 1264480, false, 36, 1, true },
    { 1264481, false, 48, 1, true }, { 1264482, false, 60, 1, true } } },
  tendonrip = { name = "Tendon Rip", icon = 132190, wild = true, ranks = {
    { 1265038, 1265043, 12, 0 }, { 1265039, 1265045, 24, 0 }, { 1265040, 1265046, 36, 0 },
    { 1265041, 1265047, 48, 0 }, { 1265042, 1265048, 60, 0 } } },
  thunderstomp = { name = "Thunderstomp", icon = 132189, wild = true, ranks = {
    { 26090, 26094, 30, 15 }, { 26187, 26189, 40, 20 }, { 26188, 26190, 50, 25 },
    { 1264455, 1264456, 60, 30, true } } },
  trickstersdance = { name = "Trickster's Dance", icon = 458223, wild = true, ranks = {
    { 1310612, 1310617, 20, 10 } } },
  web = { name = "Web", icon = 136113, wild = true, ranks = {
    { 1265843, 1265887, 12, 0 }, { 1265878, 1265888, 24, 0 }, { 1265880, 1265890, 36, 0 },
    { 1265881, 1265891, 48, 0 }, { 1265883, 1265892, 60, 0 } } },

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

-- Pet spell id -> skill key and rank. And the hunter's learn spell ids, as a set.
ns.bySpell, ns.isLearnSpell = {}, {}
for key, skill in pairs(ns.SKILLS) do
  skill.key = key
  for rank, r in ipairs(skill.ranks) do
    skill.ranks[rank] = { spell = r[1], learn = r[2], level = r[3], cost = r[4], unsure = r[5] }
    ns.bySpell[r[1]] = { key = key, rank = rank }
    if r[2] then ns.isLearnSpell[r[2]] = true end
  end
end

-- One family's tree: the attacks it has out of Claw and Bite, Dash or Dive, and
-- the skill only this family has. Every family has Growl, Cower and the passives.
-- A branch cell is { skill, tier row, column }.
local function Tree(attacks, sprint, special)
  local level = ns.SKILLS[special].ranks[1].level
  -- The pet level where each tier row starts. false: same tier as the row above.
  local tiers = { 1, 5, 20, false, 30 }
  if level > 5 and level < 20 then table.insert(tiers, 3, level) end
  local row = {}
  for i, l in ipairs(tiers) do if l then row[l] = i end end
  local cells = { { "growl", 1, 1 } }
  local function Add(key, column)
    cells[#cells + 1] = { key, row[ns.SKILLS[key].ranks[1].level], column }
  end
  for i, key in ipairs(attacks) do Add(key, i + 1) end
  Add("cower", 1)
  Add(sprint, level == 30 and 1 or 2)
  Add(special, level == 1 and #attacks + 2 or 2)
  local magic = row[20]
  return { tiers = tiers, branches = {
    { title = "Skills", icon = "Interface\\Icons\\Ability_Hunter_BeastCall", cells = cells },
    { title = "Passives", icon = "Interface\\Icons\\Ability_Hunter_BeastSoothe", cells = {
      { "stamina", 1, 1 }, { "armor", 1, 2 },
      { "arcane", magic, 1 }, { "fire", magic, 2 }, { "frost", magic, 3 },
      { "nature", magic + 1, 1 }, { "shadow", magic + 1, 2 } } },
  } }
end

-- Creature family ids are the game's own (second return of UnitCreatureFamily).
-- Blizzard's window is left alone for a family that isn't listed here.
local BITE, CLAW, BOTH = { "bite" }, { "claw" }, { "claw", "bite" }
ns.FAMILIES = {
  { id = 24, name = "Bat", icon = 132182, tree = Tree(BITE, "dive", "sonicblast") },
  { id = 4, name = "Bear", icon = 132183, tree = Tree(BOTH, "dash", "swipe") },
  { id = 26, name = "Bird of Prey", icon = 132192, tree = Tree(CLAW, "dive", "mine") },
  { id = 5, name = "Boar", icon = 132184, tree = Tree(BITE, "dash", "charge") },
  { id = 7, name = "Carrion Bird", icon = 132200, tree = Tree(BOTH, "dive", "screech") },
  { id = 2, name = "Cat", icon = 132185, tree = Tree(BOTH, "dash", "prowl") },
  { id = 8, name = "Crab", icon = 132186, tree = Tree(CLAW, "dash", "pinch") },
  { id = 6, name = "Crocolisk", icon = 132187, tree = Tree(BITE, "dash", "dismember") },
  { id = 319, name = "Fox", icon = 458223, tree = Tree(BITE, "dash", "trickstersdance") },
  { id = 9, name = "Gorilla", icon = 132189, tree = Tree(BITE, "dash", "thunderstomp") },
  { id = 25, name = "Hyena", icon = 132190, tree = Tree(BITE, "dash", "tendonrip") },
  { id = 11, name = "Raptor", icon = 132193, tree = Tree(BOTH, "dash", "savagerend") },
  { id = 20, name = "Scorpid", icon = 132195, tree = Tree(CLAW, "dash", "scorpidpoison") },
  { id = 3, name = "Spider", icon = 132196, tree = Tree(BITE, "dash", "web") },
  { id = 12, name = "Tallstrider", icon = 132198, tree = Tree(BITE, "dash", "dustcloud") },
  { id = 21, name = "Turtle", icon = 132199, tree = Tree(BITE, "dash", "shellshield") },
  { id = 27, name = "Wind Serpent", icon = 132202, tree = Tree(BITE, "dive", "lightningbreath") },
  { id = 1, name = "Wolf", icon = 132203, tree = Tree(BITE, "dash", "furioushowl") },
}

ns.familyById = {}
for _, f in ipairs(ns.FAMILIES) do ns.familyById[f.id] = f end
