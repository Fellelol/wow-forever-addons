-- MageCoach data: trainer spells, level tips and zones from the Mobalytics "WoW Forever Mage Leveling Guide"
-- (by Asuna_qt), spell data from client build 1.60.1.70938. Map coordinates are approximate;
-- add your own with /mc pin <note>.
local _, MC = ...
MC.Data = {}
local D = MC.Data

------------------------------------------------------------------------
-- Spells to learn. { level, spell, rank, talentTree, note } (talentTree = only with that talent)
------------------------------------------------------------------------
D.Spells = {
    { 1, "Frost Armor" }, { 1, "Arcane Intellect" },
    { 4, "Frostbolt" }, { 4, "Conjure Water" },
    { 6, "Conjure Food" }, { 6, "Fireball", 2 }, { 6, "Fire Blast" },
    { 6, "Comprehend Scroll", nil, nil, "new Comprehension tab" }, { 6, "Study", nil, nil, "1 hour CD, needs a library" },
    { 8, "Frostbolt", 2 }, { 8, "Arcane Missiles" }, { 8, "Polymorph" },
    { 10, "Frost Armor", 2 }, { 10, "Frost Nova" }, { 10, "Conjure Water", 2 },
    { 12, "Fireball", 3 }, { 12, "Slow Fall" }, { 12, "Dampen Magic" }, { 12, "Conjure Food", 2 },
    { 14, "Arcane Intellect", 2 }, { 14, "Arcane Explosion" }, { 14, "Fire Blast", 2 }, { 14, "Frostbolt", 3 },
    { 16, "Arcane Missiles", 2 }, { 16, "Flamestrike" },
    { 18, "Fireball", 4 }, { 18, "Amplify Magic" }, { 18, "Remove Lesser Curse" },
    { 20, "Conjure Water", 3 }, { 20, "Evocation" }, { 20, "Blink" }, { 20, "Polymorph", 2 }, { 20, "Fire Ward" },
    { 20, "Frostbolt", 4 }, { 20, "Frost Armor", 3 }, { 20, "Blizzard" }, { 20, "Mana Shield" },
    { 20, "Teleport (city)", nil, nil, "Stormwind/Ironforge or Orgrimmar/Undercity" },
    { 22, "Frost Ward" }, { 22, "Fire Blast", 3 }, { 22, "Scorch" }, { 22, "Arcane Explosion", 2 }, { 22, "Conjure Food", 3 },
    { 24, "Fireball", 5 }, { 24, "Flamestrike", 2 }, { 24, "Pyroblast", 2, "fire" }, { 24, "Dampen Magic", 2 },
    { 24, "Arcane Missiles", 3 }, { 24, "Counterspell" },
    { 26, "Frostbolt", 5 }, { 26, "Frost Nova", 2 }, { 26, "Cone of Cold" },
    { 28, "Blizzard", 2 }, { 28, "Ice Lance", 2, "frost" }, { 28, "Scorch", 2 }, { 28, "Arcane Intellect", 3 },
    { 28, "Conjure Mana Agate" }, { 28, "Mana Shield", 2 },
    { 30, "Ice Armor" }, { 30, "Fireball", 6 }, { 30, "Fire Ward", 2 }, { 30, "Fire Blast", 4 }, { 30, "Pyroblast", 3, "fire" },
    { 30, "Conjure Water", 4 }, { 30, "Arcane Explosion", 3 }, { 30, "Amplify Magic", 2 }, { 30, "Arcane Blast", 2, "arcane" },
    { 30, "Teleport (city)", nil, nil, "Darnassus or Thunder Bluff" },
    { 32, "Conjure Food", 4 }, { 32, "Arcane Missiles", 4 }, { 32, "Flamestrike", 3 }, { 32, "Frostbolt", 6 }, { 32, "Frost Ward", 2 },
    { 34, "Ice Lance", 3, "frost" }, { 34, "Cone of Cold", 2 }, { 34, "Scorch", 3 }, { 34, "Mage Armor" }, { 34, "Arcane Wrath", 2, "arcane" },
    { 36, "Blizzard", 3 }, { 36, "Fireball", 7 }, { 36, "Blast Wave", 2, "fire" }, { 36, "Pyroblast", 4, "fire" },
    { 36, "Dampen Magic", 3 }, { 36, "Mana Shield", 3 },
    { 38, "Frostbolt", 7 }, { 38, "Fire Blast", 5 }, { 38, "Arcane Explosion", 4 }, { 38, "Conjure Mana Jade" },
    { 40, "Ice Armor", 2 }, { 40, "Frost Nova", 3 }, { 40, "Fire Ward", 3 }, { 40, "Scorch", 4 }, { 40, "Frostfire Bolt" },
    { 40, "Flamestrike", 4 }, { 40, "Arcane Missiles", 5 }, { 40, "Conjure Water", 5 }, { 40, "Polymorph", 3 },
    { 40, "Arcane Blast", 3, "arcane" }, { 40, "Portals (city)", nil, nil, "Stormwind/Ironforge or Orgrimmar/Undercity" },
    { 42, "Ice Lance", 4, "frost" }, { 42, "Frost Ward", 3 }, { 42, "Cone of Cold", 3 }, { 42, "Fireball", 8 },
    { 42, "Pyroblast", 5, "fire" }, { 42, "Arcane Intellect", 4 }, { 42, "Conjure Food", 5 }, { 42, "Amplify Magic", 3 },
    { 44, "Blizzard", 4 }, { 44, "Frostbolt", 8 }, { 44, "Blast Wave", 3, "fire" }, { 44, "Mana Shield", 4 },
    { 46, "Ice Barrier", 2, "frost" }, { 46, "Fire Blast", 6 }, { 46, "Scorch", 5 }, { 46, "Arcane Explosion", 5 }, { 46, "Mage Armor", 2 },
    { 48, "Ice Lance", 5, "frost" }, { 48, "Fireball", 9 }, { 48, "Flamestrike", 5 }, { 48, "Pyroblast", 6, "fire" },
    { 48, "Arcane Missiles", 6 }, { 48, "Dampen Magic", 4 }, { 48, "Arcane Wrath", 3, "arcane" }, { 48, "Conjure Mana Citrine" },
    { 50, "Frostbolt", 9 }, { 50, "Ice Armor", 3 }, { 50, "Cone of Cold", 4 }, { 50, "Fire Ward", 4 }, { 50, "Frostfire Bolt", 2 },
    { 50, "Conjure Water", 6 }, { 50, "Arcane Blast", 4, "arcane" },
    { 50, "Portals (city)", nil, nil, "Darnassus or Thunder Bluff" },
    { 50, "Teleport: Dalaran", nil, nil, "Alliance, new in Forever" },
    { 52, "Blizzard", 5 }, { 52, "Frost Ward", 4 }, { 52, "Ice Barrier", 3, "frost" }, { 52, "Scorch", 6 },
    { 52, "Blast Wave", 4, "fire" }, { 52, "Conjure Food", 6 }, { 52, "Mana Shield", 5 },
    { 54, "Arcane Explosion", 6 }, { 54, "Amplify Magic", 4 }, { 54, "Fireball", 10 }, { 54, "Fire Blast", 7 },
    { 54, "Pyroblast", 7, "fire" }, { 54, "Frost Nova", 4 },
    { 56, "Ice Lance", 6, "frost" }, { 56, "Frostbolt", 10 }, { 56, "Flamestrike", 6 }, { 56, "Arcane Intellect", 5 },
    { 56, "Arcane Missiles", 8 }, { 56, "Arcane Brilliance" },
    { 58, "Cone of Cold", 5 }, { 58, "Ice Barrier", 4, "frost" }, { 58, "Scorch", 7 }, { 58, "Mage Armor", 3 }, { 58, "Conjure Mana Ruby" },
    { 60, "Blizzard", 6 }, { 60, "Frostbolt", 11 }, { 60, "Frost Ward", 5 }, { 60, "Ice Armor", 4 },
    { 60, "Fireball", 11, nil, "guide lists 12 ranks; check the trainer for the last one" },
    { 60, "Polymorph", 4 }, { 60, "Dampen Magic", 5 }, { 60, "Polymorph: Cow" }, { 60, "Felfire", nil, nil, "new in Forever" },
    { 60, "Fire Ward", 5 }, { 60, "Blast Wave", 5, "fire" }, { 60, "Frostfire Bolt", 3 }, { 60, "Pyroblast", 8, "fire" },
    { 60, "Conjure Water", 7 }, { 60, "Conjure Food", 7 }, { 60, "Mana Shield", 6 }, { 60, "Arcane Blast", 5, "arcane" },
    { 60, "Arcane Wrath", 4, "arcane" },
}

------------------------------------------------------------------------
-- Level bracket tips: water, wand, quest rewards
------------------------------------------------------------------------
D.Brackets = {
    { min = 1, max = 9,
      aoe = "No AoE yet: single target and wand. Gnome Mage mana at 15 is only about 1,000-1,250.",
      water = "Ice Cold Milk (lvl 5-15) beats your conjured water.",
      wand = "Rush Lesser Magic Wand (lvl 5) - huge for its level.",
      extra = "Pick up First Aid right away and level it with you." },
    { min = 10, max = 19,
      aoe = "Mobs 300-330 HP at 14-15, and you lack the mana for AoE until about 24. Quest single target.",
      water = "Melon Juice (lvl 15-25).",
      wand = "Greater Magic Wand (lvl 13) - check the Auction House.",
      extra = "Quest rewards: Staff of Westfall (Deadmines, A), Deepblaze (Halls of Thanes, A), Staff of Orgrimmar (RFC, H), Gnarled Necromancer's Staff (Ruins of Lordaeron, H). Class quest: Manaweave Robe (A) / Lesser Spellfire Robes (H)." },
    { min = 20, max = 29,
      aoe = "Mobs 550-850 HP. AoE works from 24 (about 600 per cycle), efficient from 28 (about 850). Mana ~1,700-2,100 at 25: about 2 cycles per bar.",
      water = "Sweet Nectar (lvl 25-35).",
      wand = "Gravestone Scepter (Blackfathom Deeps quest, both factions).",
      extra = "Set your Hearthstone in your questing zone - you have city teleports now. Class quest: Astral Knot (A) / Nether-lace (H). Counterspell at 24." },
    { min = 30, max = 39,
      aoe = "Mobs 1,100-2,300+ HP; one cycle does about 1,500 at 36. Big packs need Cold Snap and a second cycle. ~1.5-1.8 cycles per bar.",
      water = "Moonberry Juice (lvl 35-45).",
      wand = "Twisted Nether Wand (Auction House). Class quest: Icefury / Nether Force / Ragefire Wand.",
      extra = "Frost Armor becomes Ice Armor. Gnomeregan / Razorfen Kraul / SM Library quests have good caster gear." },
    { min = 40, max = 49,
      aoe = "Mobs 2,300-5,000 HP; one cycle about 2,400 (2,500 HP mobs die), two cycles about 3,500. Skip AoE on 5,000 HP mobs.",
      water = "Morning Glory Dew (lvl 45-55).",
      wand = "Dreambough Wand or Lesser Eternal Wand (Auction House).",
      extra = "Portals at 40: sell portals in trade chat to fund training. Maraudon quests: Acumen Robes, Woodseed Hoop. Spellshifter Rod from Zul'Farrak." },
    { min = 50, max = 60,
      aoe = "About 1.3-1.6 cycles per bar (5,300-6,300 mana at 60). Expect one pull per bar plus regen; Ice Barrier in every cycle.",
      water = "Your conjured water is best from here.",
      wand = "Greater Eternal Wand (Auction House).",
      extra = "Sunken Temple / Blackrock Depths quests for caster gear. Class quest: Glacial Spike / Arcane Crystal Pendant / Fire Ruby." },
}

D.GeneralTips = {
    "Always be casting - an imperfect spell beats an empty global cooldown (mind your mana).",
    "Rank 1 Frost Nova roots just as long as max rank for a fraction of the mana. Rank 1 Frostbolt is a cheap slow.",
    "Rank 1 Fireball has extra range for pulling; rank 1 Fire Blast / Ice Lance tag mobs instantly.",
    "Solo: Frost/Ice Armor + Dampen Magic on yourself. Dungeons: Mage Armor for regen.",
    "Re-conjure water, food and mana gems and rebuff while you travel.",
    "Fire Ward / Frost Ward when you take that school of damage. Mana Shield only for melee/arrows, it is pricey.",
    "Don't buy ranks of spells you never cast - the Trainer tab marks talent-only spells.",
    "Comprehend Scroll: search \"Scroll:\" on the AH. Skill breakpoints 1 / 15 / 50 / 175. Familiars give Intellect.",
    "XP food (+5%): Longjaw Mud Snapper, Smoked Sagefish, Twice-Spiced Raptor Slice.",
    "Hotfix 13 Nov: Blizzard damage breaks Frost Nova. Nova -> Cone of Cold / Ice Lance, then Blizzard once they are free.",
    "Cone of Cold slows for 6 sec now (not 8); Permafrost brings it back to 8.",
    "Polymorph lasts 20 / 30 / 40 / 50 sec by rank and breaks on damage. Ranks 1-3 are enough while leveling.",
    "Mana: 1 Intellect = 15 mana (the first 20 give 1 each). Gnome Expansive Mind is +5% total mana in Forever.",
    "Arcane Mind: older notes say +20% Intellect, the current talent data says +10% Intellect and +100% Arcane crit damage.",
    "Mage Armor and Arcane Meditation each keep 50% regen while casting, and they stack (confirmed in-game). Less drinking between pulls.",
    "Evocation: 8 sec channel, +1,500% mana regen, 8 min cooldown. Mana gems vanish after 15 min logged out.",
}

D.Professions = {
    "|cffffd100Tailoring|r - strong cloth gear while leveling, some of it best-in-slot at 60.",
    "|cffffd100Enchanting|r - pairs with Tailoring (disenchant what you make). Makes Lesser/Greater Magic Wand.",
    "|cffffd100Engineering|r - gadgets and bombs (SAF-T Nitro Boosts). Expensive without Mining. Gnomes get a bonus.",
    "|cffffd100First Aid|r (secondary) - mages have no self-heal. Level it from the start.",
    "Classic pick: Tailoring + Enchanting, plus First Aid / Cooking / Fishing.",
}

D.Stats = "Hit (to 17%) > Spell Power > Crit > Haste > Intellect > Spirit > Stamina. While leveling: Spell Power + Intellect, with Stamina on PvP/Hardcore."

D.Consumables = {
    "|cffffd100Spell power|r: Minor -> Lesser -> Arcane -> Greater Arcane Elixir (Elixir of Fire Power for Fire).",
    "|cffffd100Mana regen|r: Minor / Lesser / Greater Mageblood Elixir.",
    "|cffffd100Intellect|r: Elixir of Wisdom -> Lesser Intellect -> Greater Intellect -> Elixir of the Sages.",
    "|cffffd100Potions|r share a cooldown: Mana / Healing / Spellblasting potion of your level.",
    "|cffffd100Weapon oil|r: Minor -> Lesser -> Wizard Oil (stacks with Comprehend Scroll imbues).",
}

------------------------------------------------------------------------
-- Leveling zones. uiMapIDs are the Classic-era ones; Forever may add zones not listed here.
------------------------------------------------------------------------
D.Zones = {
    { 1429, "Elwynn Forest", 1, 10, "A" }, { 1426, "Dun Morogh", 1, 10, "A" }, { 1438, "Teldrassil", 1, 10, "A" },
    { 1411, "Durotar", 1, 10, "H" }, { 1412, "Mulgore", 1, 10, "H" }, { 1420, "Tirisfal Glades", 1, 10, "H" },
    { 1436, "Westfall", 10, 20, "A" }, { 1432, "Loch Modan", 10, 20, "A" }, { 1439, "Darkshore", 10, 20, "A" },
    { 1413, "The Barrens", 10, 25, "H" }, { 1421, "Silverpine Forest", 10, 20, "H" },
    { 1433, "Redridge Mountains", 15, 25, "A" }, { 1442, "Stonetalon Mountains", 15, 27, "B" },
    { 1440, "Ashenvale", 18, 30, "B" }, { 1431, "Duskwood", 18, 30, "A" }, { 1437, "Wetlands", 20, 30, "A" },
    { 1424, "Hillsbrad Foothills", 20, 30, "B" }, { 1441, "Thousand Needles", 25, 35, "B" },
    { 1416, "Alterac Mountains", 30, 40, "B" }, { 1417, "Arathi Highlands", 30, 40, "B" }, { 1443, "Desolace", 30, 40, "B" },
    { 1434, "Stranglethorn Vale", 30, 45, "B" }, { 1445, "Dustwallow Marsh", 35, 45, "B" }, { 1418, "Badlands", 35, 45, "B" },
    { 1435, "Swamp of Sorrows", 35, 45, "B" }, { 1444, "Feralas", 40, 50, "B" }, { 1425, "The Hinterlands", 40, 50, "B" },
    { 1446, "Tanaris", 40, 50, "B" }, { 1427, "Searing Gorge", 43, 50, "B" }, { 1447, "Azshara", 45, 55, "B" },
    { 1419, "Blasted Lands", 45, 55, "B" }, { 1449, "Un'Goro Crater", 48, 55, "B" }, { 1448, "Felwood", 48, 55, "B" },
    { 1428, "Burning Steppes", 50, 58, "B" }, { 1422, "Western Plaguelands", 51, 58, "B" },
    { 1423, "Eastern Plaguelands", 53, 60, "B" }, { 1452, "Winterspring", 53, 60, "B" }, { 1451, "Silithus", 55, 60, "B" },
}

------------------------------------------------------------------------
-- Map pins: { uiMapID, x, y, faction, kind, label }. Coordinates are approximate (0-100).
------------------------------------------------------------------------
D.Pins = {
    -- Stormwind
    { 1453, 38.6, 79.4, "A", "mage", "Mage trainers (Wizard's Sanctum)" },
    { 1453, 39.6, 79.6, "A", "portal", "Portal trainer" },
    { 1453, 53.0, 74.2, "A", "prof", "Enchanting trainer" },
    { 1453, 43.2, 73.6, "A", "prof", "Tailoring trainer" },
    { 1453, 42.8, 26.6, "A", "prof", "First Aid trainer" },
    -- Ironforge
    { 1455, 27.2, 8.4, "A", "mage", "Mage trainers (Mystic Ward)" },
    { 1455, 25.4, 7.2, "A", "portal", "Portal trainer" },
    { 1455, 60.6, 45.0, "A", "prof", "Enchanting trainer" },
    { 1455, 43.2, 29.0, "A", "prof", "Tailoring trainer" },
    { 1455, 55.2, 58.6, "A", "prof", "First Aid trainer" },
    -- Orgrimmar
    { 1454, 38.8, 85.6, "H", "mage", "Mage trainers (Darkbriar Lodge)" },
    { 1454, 38.6, 85.6, "H", "portal", "Portal trainer" },
    { 1454, 53.6, 38.2, "H", "prof", "Enchanting trainer" },
    { 1454, 63.0, 51.2, "H", "prof", "Tailoring trainer" },
    { 1454, 34.2, 84.6, "H", "prof", "First Aid trainer" },
    -- Undercity
    { 1458, 85.2, 10.0, "H", "mage", "Mage trainers (Magic Quarter)" },
    { 1458, 84.6, 11.2, "H", "portal", "Portal trainer" },
    { 1458, 62.0, 61.0, "H", "prof", "Enchanting trainer" },
    { 1458, 70.6, 58.6, "H", "prof", "Tailoring trainer" },
    { 1458, 73.4, 55.6, "H", "prof", "First Aid trainer" },
    -- Starting areas / early towns
    { 1429, 49.6, 39.6, "A", "mage", "Mage trainer (Northshire Abbey)" },
    { 1429, 43.2, 66.2, "A", "mage", "Mage trainer (Goldshire, top of the tower)" },
    { 1426, 28.8, 66.4, "A", "mage", "Mage trainer (Coldridge Valley)" },
    { 1426, 47.4, 52.4, "A", "mage", "Mage trainer (Kharanos inn)" },
    { 1420, 32.6, 65.6, "H", "mage", "Mage trainer (Deathknell)" },
    { 1420, 61.8, 52.0, "H", "mage", "Mage trainer (Brill)" },
    { 1411, 42.4, 68.8, "H", "mage", "Mage trainer (Valley of Trials)" },
    { 1411, 56.2, 75.0, "H", "mage", "Mage trainer (Sen'jin Village)" },
}

D.PinColors = {
    mage = { 0.41, 0.80, 0.94 },
    portal = { 0.70, 0.45, 1.00 },
    prof = { 1.00, 0.82, 0.00 },
    custom = { 0.40, 1.00, 0.40 },
}
