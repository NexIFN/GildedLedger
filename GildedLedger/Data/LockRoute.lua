-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Lockpicking 1-300 in WoW Forever: where to pick, which boxes, the box spots per skill tier (zone coordinates).
-- Gathered 21 December 2026 from wowhandbook.com, ConquestCapped, wowforever.be, Zockify, Wowhead (and its
-- comments), LepreStore and others; facts and coordinates only, written in Gilded Ledger's own words.
-- Box spots widened the same day from the WoW Forever spawn records on wowforever.gg (Atlas), wow-forever.gg,
-- foreverquestlog.com, outof.games and forg.gg, and from players' coordinates in Wowhead comments.
-- side: "H" Horde, "A" Alliance, "B" both. tiers: { skill needed, box name, { {x, y}, ... } }
local _, GL = ...
GL.LOCK_ROUTE = {
  stops = {
    { key = "ship", lo = 1, hi = 100, side = "H", zone = "The Barrens", place = "Southsea pirate ship (Tide Razor), Merchant Coast",
      tiers = { { 1, "Buccaneer's Strongbox", { { 65.0, 45.4 } } } },
      note = "South of Ratchet. Climb aboard at the bowsprit and go below deck. The strongboxes respawn fast; points come slowly after about 65. Don't reopen The Jewel of the Southsea - it calls Polly again." },
    { key = "mill", lo = 1, hi = 100, side = "A", zone = "Redridge Mountains", place = "Alther's Mill",
      tiers = { { 1, "Practice Lockbox", { { 46.4, 45.0 }, { 46.9, 45.5 } } } },
      note = "The spiders around the mill (19-20) interrupt the 5-second pick: come at 20 or with a friend. At 25, open Lucius's Lockbox (47.0, 44.7) for the quest." },
    { key = "everstill", lo = 70, hi = 110, side = "A", zone = "Redridge Mountains", place = "Lake Everstill", water = true,
      tiers = { { 70, "Waterlogged Footlocker", { { 39.2, 56.4 }, { 41.7, 61.0 }, { 36.2, 60.3 }, { 32.7, 58.8 }, { 34.2, 64.4 }, { 38.3, 64.4 }, { 36.6, 62.4 } } } },
      note = "Under water - surface before your breath runs out." },
    { key = "windshear", lo = 70, hi = 150, side = "H", zone = "Stonetalon Mountains", place = "Windshear Crag",
      tiers = { { 70, "Battered Footlocker", { { 63.3, 51.2 }, { 71.4, 52.6 }, { 62.9, 53.2 }, { 70.2, 48.7 }, { 71.5, 56.8 }, { 61.9, 51.5 }, { 61.4, 55.6 }, { 71.9, 49.5 }, { 67.8, 56.6 }, { 59.7, 53.5 }, { 66.1, 50.9 }, { 62.5, 51.1 }, { 64.7, 45.8 }, { 65.0, 49.0 }, { 70.0, 54.4 } } }, { 110, "Battered Footlocker", { { 73.7, 59.6 }, { 72.4, 62.8 }, { 73.0, 60.8 }, { 72.3, 61.3 } } } },
      note = "80 to 110 is the slowest stretch of the whole skill: be patient, and use the 70 boxes while the 110 ones are too hard." },
    { key = "zoram", lo = 70, hi = 150, side = "H", zone = "Ashenvale", place = "The Zoram Strand", water = true,
      tiers = { { 70, "Waterlogged Footlocker", { { 13.9, 26.5 }, { 13.0, 30.0 }, { 13.9, 20.0 }, { 14.6, 16.7 }, { 13.1, 26.1 }, { 14.2, 27.5 }, { 11.1, 27.0 }, { 14.8, 20.2 }, { 11.2, 13.4 }, { 7.2, 14.2 }, { 15.6, 18.9 }, { 12.9, 19.9 }, { 13.9, 25.7 }, { 9.6, 30.2 } } }, { 110, "Waterlogged Footlocker", { { 10.7, 17.3 } } } },
      note = "Footlockers along the shore and in the shallows, west and north of the Zoram Strand. Forever has just one 110 box, out at the northern end." },
    { key = "bluegill", lo = 70, hi = 150, side = "A", zone = "Wetlands", place = "Bluegill Marsh (murloc camps north of Menethil)",
      tiers = { { 70, "Battered Footlocker", { { 23.2, 31.9 }, { 20.6, 35.4 }, { 22.0, 31.2 }, { 12.6, 41.7 }, { 17.2, 36.2 }, { 19.0, 37.7 }, { 15.3, 36.7 }, { 14.3, 36.0 }, { 21.4, 34.3 }, { 20.2, 36.0 }, { 17.0, 40.4 }, { 13.0, 37.3 } } }, { 110, "Battered Footlocker", { { 13.6, 41.5 }, { 15.3, 39.0 }, { 18.4, 39.5 }, { 16.1, 36.3 }, { 13.8, 38.1 }, { 13.8, 34.9 }, { 13.2, 33.8 }, { 14.5, 32.9 }, { 16.5, 30.8 }, { 15.6, 29.3 }, { 18.3, 29.7 }, { 19.8, 32.8 }, { 22.6, 31.6 } } } },
      note = "The murloc camps along the coast north of Menethil Harbor - the outer camps hold the 70 boxes, the inner ones the 110s. Clear a camp before you pick." },
    { key = "durnholde", lo = 100, hi = 175, side = "B", zone = "Hillsbrad Foothills", place = "Durnholde Keep",
      tiers = { { 70, "Battered Footlocker", { { 81.9, 41.7 }, { 80.7, 44.1 }, { 82.6, 41.0 }, { 82.9, 42.6 }, { 77.5, 44.3 }, { 79.0, 46.0 }, { 79.0, 44.5 }, { 79.6, 46.5 }, { 75.8, 39.9 } } }, { 110, "Battered Footlocker", { { 78.3, 43.4 }, { 76.0, 41.9 }, { 80.2, 41.2 }, { 74.9, 38.3 }, { 75.8, 44.1 }, { 83.4, 40.3 } } } },
      note = "Inside the walls, the yards and up the slope behind the houses. If a lock is too hard, use the 70 boxes; if boxes open but give nothing, the 110 ones." },
    { key = "desolace", lo = 150, hi = 225, side = "H", zone = "Desolace", place = "North coast (Sar'theris Strand)", water = true,
      tiers = { { 150, "Waterlogged Footlocker", { { 31.6, 22.5 }, { 36.6, 22.1 }, { 37.2, 22.0 }, { 37.5, 21.3 }, { 37.6, 22.9 }, { 34.0, 20.7 }, { 35.4, 20.8 }, { 34.8, 20.9 }, { 34.3, 24.0 }, { 40.0, 17.2 }, { 35.9, 23.5 } } }, { 175, "Mossy Footlocker", { { 34.7, 12.6 }, { 34.4, 16.9 }, { 35.5, 13.9 } } } },
      note = "Many boxes, some under water: bring water breathing (a potion, or a warlock's Unending Breath). Quieter than Angor Fortress." },
    { key = "angor", lo = 150, hi = 250, side = "B", zone = "Badlands", place = "Angor Fortress",
      tiers = { { 150, "Battered Footlocker", { { 41.4, 26.3 }, { 40.3, 27.5 }, { 41.7, 30.0 }, { 41.8, 29.0 } } }, { 175, "Dented Footlocker", { { 40.7, 28.1 }, { 41.1, 27.4 }, { 40.8, 28.7 }, { 42.3, 28.4 } } } },
      note = "Upper floor from 150, lower floor from 175. Often camped by other rogues - the Desolace coast or Pool of Tears are the way round." },
    { key = "tears", lo = 175, hi = 250, side = "B", zone = "Swamp of Sorrows", place = "Pool of Tears",
      tiers = { { 175, "Mossy Footlocker", { { 66.3, 58.4 }, { 69.7, 61.2 }, { 71.7, 48.2 }, { 65.4, 51.7 }, { 71.8, 61.6 }, { 74.2, 58.5 }, { 69.8, 45.4 }, { 68.7, 48.4 }, { 64.8, 56.2 }, { 68.0, 56.5 }, { 71.6, 57.3 }, { 65.3, 53.8 } } } },
      note = "Boxes all round the pool and the sunken temple, many under water - bring water breathing. Fewer rogues than Angor Fortress." },
    { key = "slag", lo = 200, hi = 300, side = "B", zone = "Searing Gorge", place = "The Slag Pit",
      tiers = { { 200, "Dented Footlocker", { { 35.9, 45.2 }, { 42.3, 29.5 }, { 39.1, 24.4 }, { 38.4, 50.8 }, { 40.4, 38.2 }, { 40.6, 52.8 }, { 38.0, 45.9 }, { 40.7, 31.2 }, { 44.6, 54.1 }, { 42.3, 54.1 }, { 42.4, 44.1 }, { 36.9, 39.9 }, { 37.5, 40.4 }, { 35.0, 42.8 }, { 40.7, 37.5 } } }, { 225, "Dented Footlocker", { { 45.8, 28.3 }, { 46.9, 43.8 }, { 46.9, 25.7 }, { 42.9, 31.2 }, { 43.9, 30.9 }, { 46.1, 25.9 }, { 44.4, 35.3 }, { 43.5, 28.4 }, { 43.9, 32.6 } } } },
      note = "The biggest spot (about 43 box spawns in Forever): lower levels from 200, upper from 225. Pick Pocket the Dark Iron dwarves on the way - their junkboxes count too." },
    { key = "rigger", lo = 225, hi = 300, side = "B", zone = "Tanaris", place = "Lost Rigger Cove",
      tiers = { { 225, "Dented Footlocker", { { 71.3, 48.4 }, { 70.9, 47.4 }, { 74.8, 45.5 }, { 74.6, 47.3 }, { 75.6, 45.1 }, { 72.9, 45.9 }, { 72.2, 44.6 } } } },
      note = "Players report 265 to 300 here 'fairly easily' - easier than Tyr's Hand. The pirates carry junkboxes." },
    { key = "storms", lo = 225, hi = 300, side = "B", zone = "Azshara", place = "Bay of Storms",
      tiers = { { 225, "Mossy Footlocker", { { 57.9, 56.6 }, { 71.3, 74.3 }, { 78.0, 44.9 }, { 61.2, 71.1 }, { 59.2, 43.1 }, { 60.6, 50.8 }, { 49.9, 63.5 }, { 58.2, 42.9 }, { 55.1, 48.3 }, { 73.1, 40.9 }, { 56.4, 58.2 }, { 49.5, 41.7 }, { 78.5, 85.7 }, { 46.4, 42.4 }, { 78.6, 39.1 }, { 82.5, 30.7 }, { 52.6, 59.5 }, { 50.5, 64.8 }, { 77.5, 45.6 }, { 66.0, 32.7 }, { 47.4, 46.2 }, { 48.2, 46.4 }, { 60.0, 51.2 }, { 50.2, 64.2 }, { 77.3, 45.0 } } } },
      note = "Mossy Footlockers all along the Azshara coast - the bay, Southridge Beach, the Shattered Strand and the naga ruins, a few on land. A player at 274 found them still yellow: 'much easier than Tyr's Hand'." },
    { key = "tyr", lo = 250, hi = 300, side = "B", zone = "Eastern Plaguelands", place = "Tyr's Hand",
      tiers = { { 250, "Scarlet Footlocker", { { 68.1, 68.4 }, { 68.5, 64.9 }, { 69.4, 69.1 }, { 70.9, 72.3 }, { 72.1, 68.2 }, { 72.9, 71.4 }, { 74.1, 69.2 }, { 74.6, 68.0 }, { 76.7, 69.4 }, { 77.4, 74.4 }, { 72.8, 72.3 }, { 69.8, 74.8 }, { 76.4, 71.2 }, { 68.7, 68.9 } } } },
      note = "Boxes in the buildings and round the grounds of the town. Elite Scarlets (55-60) that come in pairs, and the boxes respawn slowly. Their pockets hold boxes you can open from 280. Scout from Stealth; Sap and Preparation help." },
  },
  -- the training quests at level 16
  quests = {
    H = {
      "Orc or Troll: 'To Orgrimmar!' from Kaplak in Razor Hill. Undead: 'Find the Shattered Hand' from Mennet Carkad in the Undercity.",
      "Both lead to Shenthul in Orgrimmar (Cleft of Shadow): hand it in, take 'Zando'zan', then 'Wrenix of Ratchet' from Zando'zan.",
      "In Ratchet, hand it in to Wrenix the Wretched and take 'Plundering the Plunderers'.",
      "Use Wrenix's Gizmotronic Apparatus beside him for the Thieves' Tools and the E.C.A.C. (it only gives them once you've learned Pick Lock). Put the E.C.A.C. on your bars.",
      "On the pirate ship south of Ratchet, pick Buccaneer's Strongboxes to at least 80, then open The Jewel of the Southsea below deck.",
      "Polly the parrot appears: use the E.C.A.C. on her, kill her, loot the Southsea Treasure and bring it to Wrenix.",
    },
    A = {
      "Human: 'Redridge Rendezvous' from Renzik \"The Shiv\" in Old Town, Stormwind. Dwarf and Gnome: 'To Hulfdan!' then 'Kingly Shakedown'. Night Elf: 'Erion's Behest'. All lead to Redridge Rendezvous.",
      "In Lakeshire, Lucius by the pier gives 'Alther's Mill' and the Thieves' Tools.",
      "At Alther's Mill pick the Practice Lockboxes to at least 80 (Lucius's Lockbox opens from 25) and bring back the Token of Thievery.",
    },
  },
  junkboxes = {
    { "Battered Junkbox", 1, "20-30" }, { "Worn Junkbox", 70, "30-40" }, { "Sturdy Junkbox", 175, "40-50" }, { "Heavy Junkbox", 250, "51-60" },
  },
  doors = {
    { "Gnomeregan back door (Workshop Key)", 150 }, { "Scarlet Monastery Armory and Cathedral (The Scarlet Key)", 175 },
    { "Blackrock Depths gates near the entrance (Shadowforge Key) - a point each, reset to repeat", 280 },
    { "Dire Maul West and North (Crescent Key)", 300 },
  },
  tips = {
    "Your Lockpicking can be at most five times your level: 80 at 16, 150 at 30, 200 at 40, 250 at 50, 300 at 60.",
    "Only picking a lock gives points - looting the box doesn't.",
    "In Forever the box colours lie: boxes can look grey and still give points. Go by \"Your skill in Lockpicking has increased\" in chat, and move on after several boxes in a row give nothing (the tracker counts them).",
    "Easy locks give fewer points: if boxes open but you don't gain, go to the next tier or stop.",
    "Picking takes 5 seconds and damage interrupts it: clear or Sap what's near first.",
    "Blackrock Depths' Shadowforge Lock stops giving points around 265 in Forever - finish at Lost Rigger Cove, the Bay of Storms or Tyr's Hand. The gates near the entrance give a point each from 280 (5 dungeon entries an hour).",
    "Working Overtime (Legacy perk, Professions) adds 4% chance of a skill-up per rank, up to 20%.",
    "Pick Pocket junkboxes count as locks: keep the ones you can open and pick them between boxes.",
    "Lockbox peeking (looting part of a box) has been switched off since 22 November.",
  },
}
