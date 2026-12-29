-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Every mount in WoW Forever we know a way to get, as of 26 December 2026, in the addon's own words.
-- Gathered from community guides and Blizzard's hotfix notes (CREDITS.txt). Where sources disagree it says so.
-- cat: racial, new, class, pvp, rep, drop, shop, later. side: "H", "A" or "B" (both).
-- cost: gold. lvl: level needed. who/zone/x/y: where to get it (the arrow goes there). race: whose racial family.
-- need: what else it takes. note: anything worth knowing.
local _, GL = ...

GL.RIDING = {
  { lvl = 40, cost = 100, name = "Apprentice Riding", speed = 60, note = "Includes your race's first mount (pick its colour from your trainer's quest). Other colours 20g." },
  { lvl = 60, cost = 1000, name = "Journeyman Riding", speed = 100, note = "Your first swift mount is free: Swift as the Wind, then An Epic Ride, from your riding trainer. Others 200g." },
  discount = "10% off riding and mounts at Honored with your home city.",
  noFlying = "There are no flying mounts in WoW Forever.",
}

-- your race's home city faction (for the Honored discount) and its riding trainer
GL.MOUNT_RACES = {
  Orc = { faction = 76, city = "Orgrimmar", trainer = "Kildar", vendor = "Ogunaro Wolfrunner", zone = "Orgrimmar", x = 69.4, y = 12.2, family = "wolves" },
  Troll = { faction = 530, city = "Darkspear Trolls", trainer = "Xar'Ti", vendor = "Zjolnir", zone = "Durotar", x = 55.3, y = 75.5, family = "raptors" },
  Tauren = { faction = 81, city = "Thunder Bluff", trainer = "Kar Stormsinger", vendor = "Harb Clawhoof", zone = "Mulgore", x = 46.7, y = 62.1, family = "kodos" },
  Scourge = { faction = 68, city = "Undercity", trainer = "Velma Warnam", vendor = "Zachariah Post", zone = "Tirisfal Glades", x = 59.9, y = 52.7, family = "skeletal horses" },
  Human = { faction = 72, city = "Stormwind", trainer = "Randal Hunter", vendor = "Katie Hunter", zone = "Elwynn Forest", x = 84.2, y = 65.5, family = "horses" },
  Dwarf = { faction = 47, city = "Ironforge", trainer = "Ultham Ironhorn", vendor = "Veron Amberstill", zone = "Dun Morogh", x = 63.5, y = 50.6, family = "rams" },
  Gnome = { faction = 54, city = "Gnomeregan", trainer = "Binjy Featherwhistle", vendor = "Milli Featherwhistle", zone = "Dun Morogh", x = 49.1, y = 48.0, family = "mechanostriders" },
  NightElf = { faction = 69, city = "Darnassus", trainer = "Jartsam", vendor = "Lelanai", zone = "Darnassus", x = 38.3, y = 15.4, family = "sabers" },
  Skyborne = { city = "Zephras Isle", trainer = "Genn Fairweather", vendor = "Genn Fairweather", zone = "Zephras Isle", x = 53.8, y = 81.2, family = "galestriders" },
}

local M = {}
GL.MOUNTS = M
local function racial(race, side, list40, list60, extra)
  local r = GL.MOUNT_RACES[race]
  for _, n in ipairs(list40) do
    M[#M + 1] = { n = n, cat = "racial", side = side, lvl = 40, cost = 20, race = race, who = r.vendor, zone = r.zone, x = r.x, y = r.y,
      need = "Apprentice Riding", note = extra }
  end
  for _, n in ipairs(list60) do
    M[#M + 1] = { n = n, cat = "racial", side = side, lvl = 60, cost = 200, race = race, who = r.vendor, zone = r.zone, x = r.x, y = r.y,
      need = "Journeyman Riding", note = extra }
  end
end
local other = "Another race's mounts need Exalted with that race's city."
racial("Orc", "H", { "Brown Wolf", "Dire Wolf", "Large Timber Wolf" }, { "Swift Brown Wolf", "Swift Gray Wolf", "Swift Timber Wolf" })
racial("Troll", "H", { "Emerald Raptor", "Turquoise Raptor", "Violet Raptor" }, { "Swift Blue Raptor", "Swift Olive Raptor", "Swift Orange Raptor" })
racial("Tauren", "H", { "Brown Kodo", "Gray Kodo", "White Kodo" }, { "Great Brown Kodo", "Great Gray Kodo", "Great White Kodo" })
racial("Scourge", "H", { "Blue Skeletal Horse", "Brown Skeletal Horse", "Red Skeletal Horse", "Black Skeletal Horse" },
  { "Green Skeletal Warhorse", "Purple Skeletal Warhorse", "Ochre Skeletal Warhorse" })
racial("Human", "A", { "Brown Horse", "Chestnut Mare", "Pinto Horse" }, { "Swift Brown Steed", "Swift Palomino", "Swift White Steed" })
racial("Dwarf", "A", { "Brown Ram", "Gray Ram", "White Ram" }, { "Swift Brown Ram", "Swift Gray Ram", "Swift White Ram" })
racial("Gnome", "A", { "Blue Mechanostrider", "Green Mechanostrider", "Red Mechanostrider", "Unpainted Mechanostrider" },
  { "Swift Green Mechanostrider", "Swift White Mechanostrider", "Swift Yellow Mechanostrider" })
racial("NightElf", "A", { "Spotted Frostsaber", "Striped Frostsaber", "Striped Nightsaber", "Striped Dawnsaber" },
  { "Swift Frostsaber", "Swift Mistsaber", "Swift Stormsaber" })
racial("Skyborne", "B", { "Empyrean Galestrider", "Stormy Galestrider", "Umber Galestrider" },
  { "Swift Empyrean Galestrider", "Swift Stormy Galestrider", "Swift Umber Galestrider" }, "Needs Galestrider Riding as well.")
GL.MOUNT_OTHER_RACE = other
local function add(t) M[#M + 1] = t end
add({ n = "Lavender Kodo", cat = "racial", side = "H", lvl = 40, cost = 20, race = "Tauren", who = "Tylana Clawhoof", zone = "Stonetalon Mountains", x = 46.1, y = 59.9,
  where = "Sun Rock Retreat", need = "Apprentice Riding", note = "New in Forever." })
add({ n = "Black Stallion", cat = "racial", side = "A", lvl = 40, cost = 20, race = "Human", who = "Unger Statforth", zone = "Wetlands", x = 8.6, y = 54.3, need = "Apprentice Riding" })

-- new in Forever
for _, v in ipairs({ { "H", "Okamache", "The Barrens", 49.7, 28.8, "the supply camp west of the Crossroads" }, { "A", "Huey Sunnydale", "Redridge Mountains", 8.5, 72.1, "Three Corners" } }) do
  add({ n = "Pack Kodo", cat = "new", side = v[1], lvl = 60, cur = "6,000 Merchant's Favor", who = v[2], zone = v[3], x = v[4], y = v[5], where = v[6],
    need = "Exalted with your faction's supply group, Journeyman Riding", note = "Merchant's Favor comes from Waylaid Crates and the supply work." })
end
add({ n = "Spectral Bear", cat = "new", side = "B", lvl = 60, cur = "55 Legacy Points", need = "Journeyman Riding",
  note = "A Legacy reward track mount: earn 55 Legacy Points on your account. Not sold." })
add({ n = "Mossmane Groverunner", aka = { "Gray Druid Moose" }, cat = "new", side = "B", lvl = 60, cur = "rare drop", who = "The Wild King", zone = "Hyjal Summit",
  where = "the last boss of the Hyjal Summit raid", note = "Bind on Pickup since a quiet hotfix (it first sold for about 15,000g). Early lists called it Gray Druid Moose." })
add({ n = "Gray Warden Saber", aka = { "Watchers saber", "Shadowsong Prowler", "Gray Warden Saber Mount" }, cat = "new", side = "B", lvl = 60, cost = 180, who = "Nelanna Keeneye", zone = "Winterspring", x = 52.9, y = 40.4,
  need = "The Watchers reputation (Exalted, per one source)", note = "Some lists call it Shadowsong Prowler." })
add({ n = "Cerulean Prideclaw", cat = "shop", side = "B", lvl = 60, cur = "Skyborne Heroic Pack or higher", note = "Comes with the paid edition; claim it on the account." })
add({ n = "Veteran Adventurer's Loyal Companion", cat = "shop", side = "B", lvl = 40, cur = "Skyborne Epic Pack or higher", note = "Comes with the paid edition." })

-- class
add({ n = "Felsteed", cat = "class", side = "B", class = "WARLOCK", lvl = 40, cur = "class quest", who = "Strahad Farsan", zone = "The Barrens", x = 62.6, y = 35.5, where = "Ratchet",
  note = "Free Apprentice Riding with it; if it's missing, your class trainer now gives it for free (18 December hotfix)." })
add({ n = "Dreadsteed", cat = "class", side = "B", class = "WARLOCK", lvl = 60, cur = "class quest chain", who = "Mor'zul Bloodbringer",
  where = "ritual in Dire Maul", note = "Reagents cost a few hundred gold." })
add({ n = "Warhorse", cat = "class", side = "A", class = "PALADIN", lvl = 40, cur = "class quest", zone = "Stormwind City", where = "Cathedral of Light" })
add({ n = "Charger", cat = "class", side = "A", class = "PALADIN", lvl = 60, cur = "class quest chain", who = "Lord Grayson Shadowbreaker",
  where = "ends in Scholomance", note = "About 350g in fees plus materials." })
add({ n = "Forsaken Warhorse", cat = "class", side = "H", class = "PALADIN", race = "Scourge", lvl = 40, cur = "class quest", who = "Danitha Morr",
  zone = "Tirisfal Glades", x = 22.1, y = 44.7, note = "Forsaken Paladins only." })
add({ n = "Forsaken Charger", cat = "class", side = "H", class = "PALADIN", race = "Scourge", lvl = 60, cur = "class quest chain",
  where = "ends in Scholomance", note = "About 350g in fees plus materials. Forsaken Paladins only." })

-- PvP: rank 11 (Lieutenant General / Commander), 16,600 rank points
for _, n in ipairs({ "Black War Wolf", "Black War Raptor", "Black War Kodo", "Red Skeletal Warhorse" }) do
  add({ n = n, cat = "pvp", side = "H", lvl = 40, cost = 100, who = "Raider Bork", zone = "Orgrimmar", need = "PvP rank 11 (Lieutenant General)", note = "Usable from level 40; 100% speed takes Journeyman Riding." })
end
for _, n in ipairs({ "Black War Steed", "Black War Tiger", "Black Battlestrider", "Black War Ram" }) do
  add({ n = n, cat = "pvp", side = "A", lvl = 40, cost = 100, who = "Lieutenant Karter", zone = "Stormwind City", where = "Champion's Hall",
    need = "PvP rank 11 (Commander)", note = "Usable from level 40; 100% speed takes Journeyman Riding." })
end

-- reputation
add({ n = "Frostwolf Howler", cat = "rep", side = "H", lvl = 60, rep = 729, who = "Jekyll Flandring", zone = "Alterac Mountains", x = 62.8, y = 59.3, where = "outside Alterac Valley (Grunnda Wolfheart sells it inside)",
  need = "Exalted with Frostwolf Clan", note = "200g in the game's own data." })
add({ n = "Venomhide Ravasaur", cat = "rep", side = "H", lvl = 60, cost = 200, need = "Exalted with the Ravasaur Trainers",
  note = "New in Forever: the Horde's answer to the Winterspring Frostsaber, earned through Un'Goro's ravasaur quests." })
add({ n = "Stormpike Battle Charger", cat = "rep", side = "A", lvl = 60, rep = 730, who = "Thanthaldis Snowgleam", zone = "Alterac Mountains", x = 39.5, y = 81.7, where = "outside Alterac Valley (Gaelden Hammersmith sells it inside)",
  need = "Exalted with Stormpike Guard", note = "200g in the game's own data." })
add({ n = "Winterspring Frostsaber", cat = "rep", side = "A", lvl = 60, rep = 589, who = "Rivern Frostwind", zone = "Winterspring", x = 49.8, y = 9.8,
  where = "Frostsaber Rock", need = "Exalted with Wintersaber Trainers (42,000 reputation from three repeatable quests)",
  note = "200g in the game's own data." })

-- drops and other
add({ n = "Deathcharger", cat = "drop", side = "B", lvl = 60, cur = "rare drop", who = "Baron Rivendare", zone = "Eastern Plaguelands",
  where = "Stratholme (Undead side)", need = "Journeyman Riding", note = "Remember the cap: 5 dungeon entries an hour." })
add({ n = "Riding Turtle", cat = "drop", side = "B", lvl = 20, cur = "Black Market (bids from 3,000g)", who = "Madam Swyndle", zone = "Riverglades", x = 78.3, y = 51.9, where = "Powderfuse Port, Riverglades",
  note = "Listed by one source only; it may not show up." })

-- not in the game yet: their raids aren't open
for _, n in ipairs({ "Swift Zulian Tiger", "Swift Razzashi Raptor" }) do
  add({ n = n, cat = "later", side = "B", lvl = 60, note = "In the game files, but Zul'Gurub isn't open yet." })
end
add({ n = "Qiraji Battle Tanks", cat = "later", side = "B", lvl = 60, note = "Ahn'Qiraj isn't open yet. (They only work inside it anyway.)" })

GL.MOUNT_CATS = {
  { "racial", "Racial" }, { "new", "New in Forever" }, { "class", "Class" }, { "pvp", "PvP" }, { "rep", "Reputation" },
  { "drop", "Drops & other" }, { "shop", "Paid editions" }, { "later", "Not yet" },
}
