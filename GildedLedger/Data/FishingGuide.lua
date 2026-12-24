-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Fishing, in depth: what skill each zone needs, the ranks and where to learn them, every fishing trainer, poles, lures
-- and other boosts, how many catches a point takes, the pools route and WoW Forever's additions. Written by hand in the
-- addon's own words from the guides named in CREDITS.txt (Warcraft Tavern's Forever guides, outof.games' Forever trainer
-- list, classicwowforever.com, bytetavern.com, Blizzard Watch, Zockify). Forever kept Classic's fishing rules; its own
-- zones' numbers aren't published yet, so those are marked as a guess.
local _, GL = ...
local F = {}
GL.FISH = F
F.ASOF = "23 December 2026"

-- ------------------------------------------------------------------ zones
-- cast = the least skill that catches anything; sure = from here no fish gets away. Zones by their uiMapID (any game
-- language) and their English name; parts of a zone that are harder are listed by subzone.
F.TIERS = {
  { cast = 1, sure = 25, name = "Starting zones", maps = { 1426, 1411, 1429, 1412, 1438, 1420 },
    zones = { "Dun Morogh", "Durotar", "Elwynn Forest", "Mulgore", "Teldrassil", "Tirisfal Glades", "Zephras Isle" } },
  { cast = 1, sure = 75, name = "Capitals and second zones", maps = { 1457, 1455, 1454, 1453, 1456, 1458, 1439, 1432, 1421, 1413, 1436 },
    zones = { "Darnassus", "Ironforge", "Orgrimmar", "Stormwind City", "Thunder Bluff", "Undercity", "Darkshore", "Loch Modan",
      "Silverpine Forest", "The Barrens", "Westfall" } },
  { cast = 51, sure = 150, name = "Journeyman zones", maps = { 1440, 1431, 1424, 1433, 1442, 1437 },
    zones = { "Ashenvale", "Duskwood", "Hillsbrad Foothills", "Redridge Mountains", "Stonetalon Mountains", "Wetlands" } },
  { cast = 126, sure = 225, name = "Expert zones", maps = { 1416, 1417, 1443, 1445, 1434, 1435, 1441 },
    zones = { "Alterac Mountains", "Arathi Highlands", "Desolace", "Dustwallow Marsh", "Riverglades", "Stranglethorn Vale",
      "Swamp of Sorrows", "Thousand Needles" } },
  { cast = 201, sure = 300, name = "Artisan zones", maps = { 1447, 1444, 1448, 1450, 1446, 1425, 1449, 1422 },
    zones = { "Azshara", "Feralas", "Felwood", "Moonglade", "Tanaris", "The Hinterlands", "Un'Goro Crater", "Western Plaguelands" } },
  { cast = 326, sure = 425, name = "Beyond 300 (lures needed)", maps = { 1428, 1430, 1423, 1451, 1452 },
    zones = { "Burning Steppes", "Deadwind Pass", "Eastern Plaguelands", "Mount Hyjal", "Silithus", "Winterspring" } },
}
-- harder (or easier) water inside a zone: subzone name -> tier
F.SUBZONES = { ["Jaguero Isle"] = 5, ["Bay of Storms"] = 6, ["Jademir Lake"] = 6 }
F.TIER_NOTE = "Below a zone's sure-catch skill some fish get away; below its cast skill nothing bites. Skill-ups are the "
  .. "same in every zone, so the best water is the easiest one where nothing gets away. Lures count toward both."

-- ------------------------------------------------------------------ ranks
-- what each rank lets you reach and how you get it; npc points take { map, x, y } (0-100)
F.RANKS = {
  { name = "Apprentice", max = 75, from = 0, level = 5, how = "Any fishing trainer." },
  { name = "Journeyman", max = 150, from = 50, level = 10, how = "Any fishing trainer, about 5 silver." },
  { name = "Expert", max = 225, from = 125, level = 20,
    how = "The book Expert Fishing - The Bass and You: 1 gold from Old Man Heming at the bottom of Booty Bay, or the auction house.",
    npc = { "Old Man Heming", 1434, 27.4, 77.0, "Stranglethorn Vale" } },
  { name = "Artisan", max = 300, from = 225, level = 35,
    how = "Quest Nat Pagle, Angler Extreme from Nat Pagle in Dustwallow Marsh: bring him four fish (see Leveling).",
    npc = { "Nat Pagle", 1445, 58.6, 60.0, "Dustwallow Marsh" } },
}
-- the four fish for Nat Pagle
F.ARTISAN = {
  { "Misty Reed Mahi Mahi", "Misty Reed Strand, Swamp of Sorrows (east coast)" },
  { "Savage Coast Blue Sailfin", "the Savage Coast, north-west Stranglethorn" },
  { "Sar'theris Striker", "Sar'theris Strand, Desolace (south-west coast)" },
  { "Feralas Ahi", "the Verdantis River, Feralas - needs 300 with a lure" },
}

-- about how many catches one point takes (Blizzard Watch's Classic counts; about 900 catches from 1 to 300)
F.RATES = { { 1, 75, 1 }, { 75, 145, 2 }, { 145, 190, 3 }, { 190, 225, 4 }, { 225, 265, 5 }, { 265, 300, 6 } }

-- ------------------------------------------------------------------ trainers
-- WoW Forever's fishing trainers (outof.games): name, uiMapID (or nil), x, y, zone, side
F.TRAINERS = {
  { "Kil'Hiwana", 1440, 10.8, 33.7, "Ashenvale", "Horde" },
  { "Astaia", 1457, 47.9, 56.7, "Darnassus", "Alliance" },
  { "Lui'Mala", 1443, 22.7, 72.4, "Desolace", "Horde" },
  { "Paxton Ganter", 1426, 35.5, 40.2, "Dun Morogh", "Alliance" },
  { "Lau'Tiki", 1411, 53.3, 81.6, "Durotar", "Horde" },
  { "Lee Brown", 1429, 47.6, 62.3, "Elwynn Forest", "Alliance" },
  { "Brannock", 1444, 32.3, 41.6, "Feralas", "Alliance" },
  { "Donald Rabonne", 1424, 50.4, 64.2, "Hillsbrad Foothills", "Alliance" },
  { "Hunter Moore", 1424, 54.1, 80.3, "Hillsbrad Foothills", "Alliance" },
  { "Grimnur Stonebrand", 1455, 48.1, 6.9, "Ironforge", "Alliance" },
  { "Warg Deepwater", 1432, 40.6, 39.7, "Loch Modan", "Alliance" },
  { "Uthan Stillwater", 1412, 44.2, 63.8, "Mulgore", "Horde" },
  { "Lumak", 1454, 69.8, 29.2, "Orgrimmar", "Horde" },
  { "Matthew Hooper", 1433, 21.9, 51.1, "Redridge Mountains", "Alliance" },
  { "Krix", nil, 79.3, 54.8, "Riverglades", "Both" },
  { "Arnold Leland", 1453, 55.0, 69.7, "Stormwind City", "Alliance" },
  { "Myizz Luckycatch", 1434, 27.5, 77.1, "Stranglethorn Vale", "Both" },
  { "Androl Oakhand", 1438, 55.9, 93.5, "Teldrassil", "Alliance" },
  { "Katoom the Angler", 1425, 80.3, 81.5, "The Hinterlands", "Horde" },
  { "Kah Mistrunner", 1456, 56.1, 46.4, "Thunder Bluff", "Horde" },
  { "Clyde Kellen", 1420, 67.2, 51.0, "Tirisfal Glades", "Horde" },
  { "Armand Cromwell", 1458, 80.7, 31.3, "Undercity", "Horde" },
  { "Harold Riggs", 1437, 8.1, 58.6, "Wetlands", "Alliance" },
  { "Fenn Fairweather", nil, 45.0, 48.4, "Zephras Isle", "Both" },
}

-- ------------------------------------------------------------------ gear
-- poles: item, bonus, needs, where
F.POLES = {
  { 6256, 0, nil, "Any fishing supplies vendor (Kilxx in Ratchet), 23 copper." },
  { 12225, 3, nil, "Quest The Family and the Fishing Pole (Gubber Blump, Darkshore)." },
  { 6365, 5, "Fishing 10", "Fishing supplies vendors, about 9 silver." },
  { 6367, 20, "Fishing 100, level 25", "From the Shellfish Traps off the Desolace coast." },
  { 19022, 25, "Fishing 100", "Horde quest Snapjaws, Mon! (Katoom the Angler, Revantusk Village)." },
  { 19970, 35, "Fishing 300", "Win the Stranglethorn Fishing Extravaganza (Master Angler)." },
}
-- lures: item, bonus, minutes, least Fishing to use it, where. The first ones are free or reusable.
F.LURES = {
  { 259846, 25, 10, 0, "Wide-Brimmed Fishing Hat - wear it, use it every 10 minutes (where it drops isn't known yet)", hat = true },
  { 268880, 25, 10, 0, "\"Secret\" Bait (conjured; source not known yet)" },
  { 286732, 30, 30, 0, "Shiny Silver Coin (source not known yet)" },
  { 6529, 25, 10, 0, "Shiny Bauble - vendors, 50 copper" },
  { 6530, 50, 10, 50, "Nightcrawlers - vendors, 1 silver" },
  { 6811, 50, 10, 50, "Aquadynamic Fish Lens - quest Electropellers" },
  { 6532, 75, 10, 100, "Bright Baubles - vendors, 2.5 silver" },
  { 7307, 75, 10, 100, "Flesh Eating Worm - from Rotted Ones in Duskwood" },
  { 6533, 100, 5, 100, "Aquadynamic Fish Attractor - vendors 2.5 silver, or Engineering" },
}
-- other boosts: item / spell, bonus, where
F.BOOSTS = {
  { 19972, 5, "Lucky Fishing Hat - trade Keefer's Angelfish to Jang at the Extravaganza" },
  { 19969, 5, "Nat Pagle's Extreme Anglin' Boots - trade Brownell's Blue Striped Racer to Jang" },
  { 19971, 5, "High Test Eternium Fishing Line (puts +5 on your pole) - trade Dezian Queenfish to Jang" },
  { "spell:13620", 2, "Enchant Gloves - Fishing (Enchanting 145; the formula drops in Hillsbrad Foothills)" },
}
-- fish dishes whose Well Fed text says +Fishing (not confirmed in the game yet): item, bonus
F.FOOD = { { "Loch Frenzy Delight", 3 }, { "Fillet of Frenzy", 5 }, { "Bristle Whisker Catfish", 8 }, { "Rockscale Cod", 12 },
  { "Filet of Redgill", 18 }, { "Spinefin Halibut", 18 } }

-- ------------------------------------------------------------------ the route
-- the leveling route by skill: from, to, both / alliance / horde, cooking along, pools
F.ROUTE = {
  { 1, 75, both = "Any starting-zone lake or river (Zephras Isle counts).",
    A = "Elwynn Forest, Dun Morogh or Teldrassil.", H = "Durotar, Mulgore or Tirisfal Glades.",
    cook = "Keep about 55 Raw Slitherskin Mackerel (coast) and Brilliant Smallfish for Cooking.",
    pools = "Floating Debris on the Darkshore, Loch Modan, Barrens, Westfall and Silverpine coasts.",
    tip = "Learn Apprentice at level 5 and buy a Shiny Bauble or two. Journeyman from any trainer at 50 (level 10)." },
  { 75, 150, both = "Any capital's water (Undercity has more junk), or the second zones.",
    A = "Stormwind's canals, Ironforge's Forlorn Cavern, Darnassus, Loch Modan, Westfall, Darkshore.",
    H = "Orgrimmar's Valley of Honor, Thunder Bluff's pools, The Barrens, Silverpine Forest.",
    cook = "About 60 Raw Longjaw Mud Snapper from capital (inland) water.",
    pools = "Floating Wreckage on the Ashenvale, Hillsbrad, Barrens and Wetlands coasts, Mirkfallon Lake (Stonetalon).",
    tip = "At 125 (level 20) buy the Expert book from Old Man Heming in Booty Bay - it's on the auction house too." },
  { 150, 225, both = "Journeyman zones, or Stranglethorn and Dustwallow with Bright Baubles.",
    A = "Wetlands, Hillsbrad, Redridge (Lake Everstill), Duskwood.", H = "Hillsbrad, Ashenvale, Stonetalon Mountains.",
    cook = "About 60 Raw Bristle Whisker Catfish from inland water in level 15-40 zones.",
    pools = "Floating Wreckage around Booty Bay, Lordamere Lake, Faldir's Cove (Arathi), Desolace, Dreadmurk Shore.",
    tip = "Fish Nat Pagle's four fish on the way; at 225 (level 35) he gives the Artisan quest." },
  { 225, 300, both = "Expert zones with a lure until about 260, then Tanaris (Steamwheedle Port) or Feralas.",
    A = "Stranglethorn coast, Arathi, Dustwallow, then Feralas or Tanaris.", H = "Stranglethorn coast, Dustwallow, then Tanaris or Feralas.",
    cook = "About 60 Raw Mithril Head Trout (level 30-58 zones), then about 150 Raw Redgill (level 40-60 zones).",
    pools = "Floating Wreckage on the Feralas and Tanaris coasts; Stonescale Eel and Firefin schools sell well.",
    tip = "Fishing Rack (140) and Fishing Hut (300) camp objects let you catch uncommon and rare fish for an hour." },
}

-- ------------------------------------------------------------------ WoW Forever's additions
F.FOREVER = {
  { "Find Fish", "New tracking spell: shows nearby fishing pools on your minimap." },
  { "Bait and Tackle", "A new crafting window for fishing's camp objects." },
  { "Fish Bowl (Fishing 20)", "Camp object from 1 Raw Brilliant Smallfish and 1 Empty Vial: +8% stats around the camp (not with Blessing of Kings). Taught by Paxton Ganter (Camping 101), Dun Morogh." },
  { "Fishing Rack (Fishing 140)", "2 Simple Wood, 1 Crystal Vial, 2 Raw Mithril Head Trout. Rest by it for an hour of uncommon \"Bloated\" fish and Camper's Lures. Blueprint from Gelihast, Blackfathom Deeps." },
  { "Fishing Hut (Fishing 300)", "5 Simple Wood, 2 Bolts of Runecloth, 1 Seasonal Fish Steaks: an hour of rare fish. Blueprint from Jammal'an the Prophet, Sunken Temple." },
  { "Luremaster (Legacy)", "Professions tree, 2 ranks: 25% a rank to catch an extra fish while a lure is on. Working Overtime (+20% skill-up chance) helps too." },
  { "Trophy fish", "Big fish now sell to vendors for about 1 silver a pound - a 103 lb Mightfish is about 1 gold." },
  { "New recipes", "Plated Armorfish (+150 armor), Spinefin Halibut, Clam Linguine, Savory Whimsyfin Delight; feasts Grand Lobster Banquet and Specklefin Feast." },
  { "Extravaganza", "Stranglethorn, Sundays 2-4 pm (Forever's day not confirmed): first 40 Speckled Tastyfish to Riggle Bassbait win the Arcanite Fishing Pole or the Hook, a Master Angler title for 6.5 days and an Extravaganza Coin for Jang's prizes. Many more winners per ruleset. Tastyfish stack to 40." },
  { "New zones", "Zephras Isle fishes like a starting zone; Riverglades like Stranglethorn; Mount Hyjal like Winterspring (326 / 425). Shen'dralas isn't known yet." },
}
