-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Lockpicking 1-300 in WoW Forever: where to pick, which boxes, the box spots per skill tier (zone coordinates).
-- Gathered 21 December 2026 from wowhandbook.com, ConquestCapped, wowforever.be, Zockify, Wowhead (and its
-- comments), LepreStore and others; facts and coordinates only, written in Gilded Ledger's own words.
-- Checked again 26 December 2026 (wow-professions.com, ConquestCapped, talentsforever.com). Box spots first widened from the WoW Forever spawn records on wowforever.gg (Atlas), wow-forever.gg,
-- foreverquestlog.com, outof.games and forg.gg, and from players' coordinates in Wowhead comments.
-- side: "H" Horde, "A" Alliance, "B" both. tiers: { skill needed, box name } (2.83.0: the spots are in LockSpots.lua, by the
-- lock each box really has). lo, hi: where its locks give points. back: seconds until a box is there again, by tier.
local _, GL = ...
GL.LOCK_ROUTE = {
  stops = {
    { key = "ship", lo = 1, hi = 100, side = "H", zone = "The Barrens", place = "Southsea pirate ship (Tide Razor), Merchant Coast", back = { [1] = 6 },
      tiers = { { 1, "Buccaneer's Strongbox" } },
      note = "South of Ratchet: climb aboard at the bowsprit and go below deck. The strongboxes are back within seconds, so stand still and keep picking, slow as the points get after 65. Don't open The Jewel of the Southsea before you mean to: it calls Polly." },
    { key = "mill", lo = 1, hi = 100, side = "A", zone = "Redridge Mountains", place = "Alther's Mill", back = { [1] = 6 },
      tiers = { { 1, "Practice Lockbox" } },
      note = "The boxes are back within seconds: stand still and keep picking, slow as the points get after 65. The spiders (19-20) interrupt the 5-second pick. At 25, open Lucius's Lockbox (47.0, 44.7) for the quest." },
    { key = "everstill", lo = 70, hi = 170, side = "A", zone = "Redridge Mountains", place = "Lake Everstill", water = true, back = { [70] = 480 },
      tiers = { { 70, "Waterlogged Footlocker" } },
      note = "All of them on the lake bed: surface before your breath runs out, or bring a Draught of Water Breathing." },
    { key = "windshear", lo = 70, hi = 210, side = "H", zone = "Stonetalon Mountains", place = "Windshear Crag", back = { [70] = 480, [110] = 480 },
      tiers = { { 70, "Battered Footlocker" }, { 110, "Battered Footlocker" } },
      note = "The 70 boxes are spread over the logged valley, the 110 ones sit together in the south-east (72-74, 59-63), round and in the Windshear Mine." },
    { key = "zoram", lo = 70, hi = 210, side = "B", zone = "Ashenvale", place = "The Zoram Strand", water = true, wetFrom = 110, back = { [70] = 480, [110] = 480 },
      tiers = { { 70, "Waterlogged Footlocker" }, { 110, "Waterlogged Footlocker" } },
      note = "The 70 boxes are on the shore and in the ruins, the 110 ones out at sea on the bottom: for those bring a Draught of Water Breathing. You can also stay on dry land up to 150." },
    { key = "bluegill", lo = 70, hi = 210, tight = 0.8, side = "A", zone = "Wetlands", place = "Bluegill Marsh (murloc camps north of Menethil)", mobs = "20-25", back = { [70] = 480, [110] = 480 },
      tiers = { { 70, "Battered Footlocker" }, { 110, "Battered Footlocker" } },
      note = "The murloc camps on the coast north of Menethil Harbor. The 70 and 110 boxes look the same and stand in the same camps: the list says which is which. Clear a camp before you pick." },
    { key = "durnholde", lo = 70, hi = 210, tight = 0.6, side = "B", zone = "Hillsbrad Foothills", place = "Durnholde Keep", mobs = "20-22", back = { [70] = 480, [110] = 480 },
      tiers = { { 70, "Battered Footlocker" }, { 110, "Battered Footlocker" } },
      note = "The 70 boxes are down in the yards and houses, the 110 ones up on the walls, in the keep and round the outside." },
    { key = "desolace", lo = 150, hi = 275, side = "B", zone = "Desolace", place = "North coast (Sar'theris Strand)", water = true, mobs = "32-36", back = { [150] = 180, [175] = 180 },
      tiers = { { 150, "Waterlogged Footlocker" }, { 175, "Mossy Footlocker" } },
      note = "On the sea bed off the coast, the 175 ones further out to the north. Bring a Draught of Water Breathing. Quieter than Angor Fortress." },
    { key = "angor", lo = 150, hi = 275, tight = 0.6, side = "B", zone = "Badlands", place = "Angor Fortress",
      tiers = { { 150, "Battered Footlocker" }, { 175, "Dented Footlocker" } },
      note = "The 150 boxes are upstairs and on the towers, the 175 ones on the lower floor. Often camped by other rogues: the Desolace coast or the Pool of Tears are the way round." },
    { key = "tears", lo = 175, hi = 275, side = "B", zone = "Swamp of Sorrows", place = "Pool of Tears", water = true, mobs = "36-40", back = { [175] = 600 },
      tiers = { { 175, "Mossy Footlocker" } },
      note = "In the lake round the sunken temple, most of them on the bottom: bring a Draught of Water Breathing. Fewer rogues than Angor Fortress." },
    { key = "slag", lo = 200, hi = 300, tight = 0.8, side = "B", zone = "Searing Gorge", place = "The Slag Pit", mobs = "47-48",
      tiers = { { 200, "Dented Footlocker" }, { 225, "Dented Footlocker" } },
      note = "The 200 boxes are on the lower floors, the 225 ones on the upper: pick both, and only the upper ones when the lower stop giving points." },
    { key = "rigger", lo = 225, hi = 300, tight = 0.6, side = "B", zone = "Tanaris", place = "Lost Rigger Cove", mobs = "44-46",
      tiers = { { 225, "Dented Footlocker" } },
      note = "The pirate camp on the coast: the same boxes as in the upper Slag Pit, with weaker enemies. They give points all the way to 300, slower for the last ten." },
    { key = "storms", lo = 225, hi = 300, side = "B", zone = "Azshara", place = "Bay of Storms", water = true, wetFrom = 999, back = { [225] = 180 },
      tiers = { { 225, "Mossy Footlocker" } },
      note = "All along the Azshara coast, far apart: a few on land, many in the shallows, one very deep. A quiet way out when the Slag Pit and Lost Rigger Cove are full." },
    { key = "tyr", lo = 250, hi = 300, side = "B", zone = "Eastern Plaguelands", place = "Tyr's Hand", mobs = "55-61", elite = true,
      tiers = { { 250, "Scarlet Footlocker" } },
      note = "Elites that come in pairs. The surest points for the last stretch, but only from about level 58, or with a friend. Scout from Stealth; Sap and Preparation help." },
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
  -- locked boxes from enemies: { name, skill }
  lockboxes = {
    { "Ornate Bronze Lockbox", 1 }, { "Heavy Bronze Lockbox", 25 }, { "Iron Lockbox", 70 }, { "Strong Iron Lockbox", 125 }, { "Steel Lockbox", 175 },
    { "Reinforced Steel, Mithril, Thorium and Eternium Lockbox", 225 },
  },
  doors = {
    { "Gnomeregan back door (Workshop Key)", 150 }, { "Scarlet Monastery Armory and Cathedral (The Scarlet Key)", 175 },
    { "Searing Gorge gate (Key to Searing Gorge)", 225 },
    { "Blackrock Depths doors and the Shadowforge Lock (Shadowforge Key): points only to about 265-270", 250 },
    { "Scholomance (Skeleton Key)", 280 }, { "Dire Maul West and North (Crescent Key), Stratholme back gate", 300 },
  },
  tips = {
    "Your Lockpicking can be at most five times your level: 80 at 16, 150 at 30, 200 at 40, 250 at 50, 300 at 60.",
    "Only picking a lock gives points - looting the box doesn't.",
    "How long a lock is worth it: a point every time until 40 over its skill, most of the time until about 65 over, now and then until 100 over, then never. A 175 box is sure until 215 and done at 275.",
    "The same name comes with several locks: a Dented Footlocker needs 175, 200 or 225. The word Locked on its tooltip has the colour: orange, yellow, green, grey.",
    "If the points stop before they should, the guide notices after 8 picks in a row on one kind and sends you to the next.",
    "Picking takes 5 seconds and damage interrupts it: clear or Sap what's near first.",
    "Blackrock Depths' doors and Shadowforge Lock stop giving points around 265 to 270 in Forever: finish at the Slag Pit, Lost Rigger Cove or Tyr's Hand.",
    "Working Overtime (Legacy perk, Professions) adds 4% chance of a skill-up per rank, up to 20%.",
    "Junkboxes count as locks, but only if their enemies are high enough: the ogres of Angor Fortress carry ones that are too easy by then.",
    "Thieves' Tools have to be in your bags. Lost them? A Shady Dealer or a poison vendor sells them.",
  },
}
-- the box spots by the skill of their lock (Data\LockSpots.lua)
for _, s in ipairs(GL.LOCK_ROUTE.stops) do
  for _, t in ipairs(s.tiers) do t[3] = GL.LOCK_SPOTS[s.key] and GL.LOCK_SPOTS[s.key][t[1]] or {} end
end
