-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The gold-making guide (Ledger > Gold guide): what WoW Forever players and guide sites reported up to 20 December 2026,
-- summed up in Gilded Ledger's own words. Facts and figures are credited to where they came from (the last chapter);
-- no text is copied. Gold-per-hour figures are reports and estimates, mostly from sites that also sell gold: rough.
-- Item names in the spots are looked up on your realm's auction house when the page opens (GoldGuideUI.lua).
local _, GL = ...
local G = { chapters = {} }
GL.GoldGuide = G
G.ASOF = "23 December 2026"

-- item name -> an item ID to try first (checked against the name; a wrong one only means no price)
G.IDS = {
  ["Black Lotus"] = 13468, ["Arcane Crystal"] = 12363, ["Essence of Water"] = 7080, ["Essence of Air"] = 7082,
  ["Essence of Fire"] = 7078, ["Essence of Earth"] = 7076, ["Living Essence"] = 12803, ["Elemental Air"] = 7069,
  ["Elemental Earth"] = 7067, ["Elemental Fire"] = 7068, ["Elemental Water"] = 7070, ["Heart of the Wild"] = 10286,
  ["Runecloth"] = 14047, ["Felcloth"] = 14256, ["Mageweave Cloth"] = 4338, ["Silk Cloth"] = 4306, ["Wool Cloth"] = 2592,
  ["Linen Cloth"] = 2589, ["Devilsaur Leather"] = 15417, ["Black Dragonscale"] = 15416, ["Rugged Leather"] = 8170,
  ["Demonic Rune"] = 12662, ["Winterfall Firewater"] = 12820, ["Star Ruby"] = 7910, ["Heavy Junkbox"] = 16885,
  ["Thorium Ore"] = 10620, ["Dreamfoil"] = 13463, ["Plaguebloom"] = 13466, ["Golden Sansam"] = 13464,
  ["Mooncloth"] = 14342, ["Arcanite Bar"] = 12360, ["Globe of Water"] = 7079, ["Heart of Fire"] = 7077,
  ["Traveler's Backpack"] = 4500, ["Powerful Mojo"] = 12804, ["Giant Egg"] = 12207, ["Gromsblood"] = 8846,
  ["Icecap"] = 13467, ["Mountain Silversage"] = 13465, ["Major Healing Potion"] = 13446,
  ["Superior Healing Potion"] = 3928, ["Dark Iron Ore"] = 11370, ["Mithril Ore"] = 3858, ["Goldthorn"] = 3821,
  ["Blue Pearl"] = 4611, ["Black Pearl"] = 7971, ["Vibrant Plume"] = 5117, ["Thick Murloc Scale"] = 5785,
  ["Morning Glory Dew"] = 8766, ["Truesilver Ore"] = 7911, ["Greater Fire Protection Potion"] = 13457,
  ["Flask of the Titans"] = 13510, ["Savory Deviate Delight"] = 6657, ["Righteous Orb"] = 12811,
  ["Coyote Meat"] = 2673, ["Elixir of the Mongoose"] = 13452, ["Large Brilliant Shard"] = 14344,
  ["Greater Eternal Essence"] = 16203, ["Illusion Dust"] = 16204, ["Thick Leather"] = 4304, ["Heavy Leather"] = 4234,
  ["Gelatinous Goo"] = 3824, ["Golden Pearl"] = 13926, ["Ghost Mushroom"] = 8845, ["Sungrass"] = 8838,
}

-- building blocks: H heading, P paragraph, B bullet, W warning, S a farm spot, R a table row "label | value"
local function H(t) return { "h", t } end
local function P(t) return { "p", t } end
local function B(t) return { "b", t } end
local function W(t) return { "w", t } end
local function R(a, b) return { "r", a, b } end
-- a spot: n name, z where, l {min, max} level, g gold an hour (as reported), it items worth having, note, src,
-- prof / class: who it's for (used by "For you")
local function S(t) t[1] = "s"; return t end
local function chapter(key, title, blurb, blocks)
  G.chapters[#G.chapters + 1] = { key = key, title = title, blurb = blurb, blocks = blocks }
end
G.Chapter = chapter

-- ---------------------------------------------------------------- 1. read me first
chapter("start", "Read me first", "How to use this guide", {
  P("Everything here is what WoW Forever players and guide sites reported up to " .. G.ASOF .. ", in short. Prices on the right of each item are from YOUR realm's auction house (your last scan, or TSM if you use it), so you can see what pays where you play."),
  W("Gold-per-hour figures are reports and estimates, not promises. Most come from sites that also sell gold or boosts, many still use Classic drop rates, and they often disagree by half. Use them to pick what to try, then trust your own numbers."),
  H("Rules of thumb"),
  B("A sale that actually happens beats a big gold-per-hour claim. Check that an item sells on your realm before you farm it."),
  B("Prices move fast in Forever: charms and essences have tripled in two days and fallen again. Check before you go."),
  B("Sell in the stack sizes people buy, and not 200 at once: flooding a market drops its price (Giant Eggs are the classic example)."),
  B("If a material is flooded, wait for raid night instead of undercutting."),
  B("Keep enough gold for training, repairs and travel before you put the rest into stock."),
  H("The chapters"),
  B("For you: picks for your level, professions and class."),
  B("Forever's rules: what changed from Classic that moves gold (price caps, quest gold, fees, perks)."),
  B("Mob farms, elementals, cloth, skinning, herbs and ore: open-world farms by level."),
  B("Dungeons and the rogue chapter: solo runs and pickpocketing."),
  B("Crafting, the auction house, crates and side money."),
  B("Not worth it, and Sources."),
})

-- ---------------------------------------------------------------- 3. Forever's rules
chapter("rules", "Forever's rules", "What changed from Classic that moves gold", {
  H("Mister Graphed: a price ceiling"),
  P("A goblin vendor in Powderfuse Port (the Riverglades, about 78, 52, next to the Black Market) sells Black Lotus and Arcane Crystal for 50 gold each with no limit, and Fel Crystal, Stranglevine and Pyrite for 5 gold. The developers called it a ceiling that will never be exceeded (MrGM interview, 6 November)."),
  B("So nobody pays much over 50g for Black Lotus or Arcane Crystal on the auction house - don't buy above it, don't farm expecting more."),
  B("In practice Black Lotus trades far below: around 7 to 15 gold on most realms in late November (about 9 gold typical), so farmers sell to crafters well under the cap."),
  B("He also sells the Gift of Galloping: 150 gold for 10% faster mounts for 15 days of play (reported to need level 60). It binds, so it's a cost, not a trade."),
  B("Madam Swyndle beside him runs the Black Market Auction House: rare gear, pets and mounts from about 100 gold up. Players can't list there, and the gold goes to the NPC."),
  H("Quests pay gold from level 48"),
  B("Since the 10 November hotfix most quests of level 48 and up pay extra gold - roughly 1 to 3 gold each, about 500 gold over a whole 1 to 60."),
  B("Not repeatable quests, very short tasks or quests that already reward something valuable."),
  B("There is NO experience-to-gold conversion at level 60, so don't save quests for 60."),
  H("The auction house"),
  R("Faction house cut", "5% of the sale"),
  R("Neutral (Gadgetzan, Booty Bay, Everlook)", "15% of the sale"),
  R("Deposit", "5% / 20% / 60% of vendor value for 2 / 8 / 24 hours"),
  R("Minimum deposit", "1 copper (was 1 silver until 17-18 November)"),
  B("The deposit comes back only if the item sells, so cheap materials are worth listing again since the change."),
  B("A faction's three capitals share one market. There are no WoW Tokens and no paid boosts."),
  H("Legacy perks that matter for gold"),
  R("Bountiful Harvest", "up to double the chance of scarce finds from Mining, Herbalism, Skinning"),
  R("Bartering", "10% off vendor goods (not training or repairs)"),
  R("Frequent Flier", "half-price flights"),
  R("Reinforce", "less durability loss"),
  R("Working Overtime", "more skill-ups in every tradeskill"),
  R("Performance", "sometimes doubles the Favor from a crate (up to about 15%)"),
  H("Herbs since 17 December"),
  B("Every herb node gives about twice as many herbs as before (not scarce finds or zone and quest herbs)."),
  B("Gromsblood, Golden Sansam, Dreamfoil, Mountain Silversage, Plaguebloom, Icecap and other top herbs have a 1 to 3% chance of a bonus Black Lotus."),
  B("So herb and flask prices are expected to fall over the following days: check your own prices before farming or crafting flasks."),
  B("Mobs that drop food or potions now drop mana potions twice as often (and food a little less)."),
  H("Other changes"),
  B("Scarce finds: Frilled Lichen, Pyrite, Pristine Leather, Death Lotus, Fel Crystal. Some sold for 2 to 4 times their beta prices."),
  B("Healing potions moved to First Aid, so that market is crowded."),
  B("Profession cooldowns are a little shorter than in Classic."),
  B("Ore and essences stack to 20; many profession bags got bigger."),
  B("Dungeons: at most 5 instance entries an hour (since 20 November; one guide says in total, not per dungeon). A sixth locks you out until the oldest expires."),
  B("Respawns were raised for launch, fastest in starting zones and slower as you level; Blizzard plans to bring low zones back to normal later."),
  B("Mage AoE was weakened on purpose (Improved Blizzard slows 40%, not 65%)."),
  B("Vendor prices of crafted items were cut in October, and cut again in November for some Leatherworking, Tailoring and Blacksmithing armor, so crafting to vendor rarely works."),
  B("Quest items that drop in Blackmaw Hold and Maraudon now drop for the whole group (18 December)."),
  H("Big costs to plan for"),
  R("Level 40 riding (with mount)", "100g"),
  R("Level 40 dual spec", "50g"),
  R("Level 60 epic riding", "1,000g"),
  R("Guild bank", "100g"),
})

-- ---------------------------------------------------------------- 4. by level
chapter("levels", "Gold by level", "What to do at each stage", {
  H("1 to 39: the quest log is the farm"),
  P("Below 40, quest, loot everything, vendor the greys and greens you can't use, and sell raw materials to players leveling crafts. Deliberate farming in this band reportedly pays little more than that. One player reports 50 gold at 40 and 365 by 59 with no gold profession - just quests and loot."),
  B("Take two gathering professions early and pick up nodes on your way; skip long detours."),
  B("Low-level materials (Linen, Copper, Peacebloom) sell to crafters and fill Waylaid Crates, so they have a market."),
  B("Save for the 100g riding at 40."),
  H("40 to 49"),
  B("Elementals start paying: Arathi exiles, Badlands rock elementals, Thousand Needles vortexes (Elementals chapter)."),
  B("Mageweave from Tanaris and Feralas ogres; Mithril from the Badlands and Searing Gorge."),
  B("Rare BoE drops and Scarlet Monastery runs."),
  H("48 to 60"),
  B("Quest gold switches on at quest level 48."),
  B("Endgame herbs, Thorium and Arcane Crystals, Runecloth and Felcloth, essences."),
  B("At 60, open-world farms make roughly 30 to 70 gold an hour for most; the best claims run to 100 or more."),
  B("Then the next bill: 1,000g for epic riding."),
  H("Two ways to make gold"),
  B("Sell the raw materials you gather and loot - safe, no start-up cost."),
  B("Craft and sell - more gold once you know your material costs and what sells (Crafting chapter)."),
})

-- ---------------------------------------------------------------- 5. open-world mob farms
chapter("mobs", "Mob farms", "Open-world camps by level", {
  P("From MetaBot.gg's ranking (worked out from one realm's auction prices, Classic drop rates and a typical kill speed; conservative) and other guides. Your own prices on the right decide."),
  H("Level 55 to 60"),
  S{ n = "Dust Stormer", z = "Silithus", l = { 55, 57 }, g = "~69g/h", it = { "Essence of Air", "Elemental Air", "Traveler's Backpack" }, note = "The top-ranked open-world farm in December (about 97 kills an hour)." },
  S{ n = "Warpwood Moss Flayer", z = "Felwood", l = { 52, 53 }, g = "~45g/h", it = { "Living Essence", "Heart of the Wild", "Traveler's Backpack" }, note = "Fast kills, about 150 an hour." },
  S{ n = "Tar Lurker", z = "Un'Goro Crater", l = { 52, 54 }, g = "~44g/h", it = { "Living Essence", "Heart of the Wild" } },
  S{ n = "Jadefire Trickster / Rogue", z = "Felwood", l = { 50, 54 }, g = "~32-38g/h", it = { "Felcloth", "Runecloth", "Demonic Rune" } },
  S{ n = "Jaedenar Darkweaver", z = "Felwood", l = { 51, 55 }, g = "~35g/h", it = { "Runecloth", "Mageweave Cloth" }, note = "Also drops Pattern: Runic Leather Bracers." },
  S{ n = "Zul'Mashar trolls", z = "Eastern Plaguelands (northeast)", l = { 57, 59 }, g = "50-150g/h claimed", it = { "Runecloth", "Powerful Mojo" }, note = "Pull shadow hunters, cannibals and scouts one pack at a time (hexes, scouts call help); skip the zombies. Two rares." },
  S{ n = "Krol'dok Stronghold", z = "AoE farm", l = { 55, 60 }, g = "~100g/h claimed", class = "MAGE", note = "Mages only once they have their AoE spells - mana runs out between pulls otherwise." },
  S{ n = "Fungal Vale", z = "Eastern Plaguelands", l = { 55, 60 }, g = "~28g/h", it = { "Runecloth" }, note = "Needs no profession; plenty of spawns. Alternatives: Thondroril River (Western Plaguelands), the ogres of the Vice in Deadwind Pass." },
  S{ n = "Scorpok Stingers", z = "Blasted Lands", l = { 60, 60 }, g = "36-54g/h", note = "Any class." },
  S{ n = "Water elementals", z = "Eastern Plaguelands", l = { 60, 60 }, g = "20-50g/h", it = { "Essence of Water", "Elemental Water" } },
  S{ n = "Winterfall furbolgs", z = "Winterspring", l = { 54, 58 }, it = { "Winterfall Firewater", "Runecloth", "Morning Glory Dew" }, note = "Firewater drops on about 1 kill in 7-10." },
  S{ n = "Dae'Gun fel hounds and felguards", z = "Mount Hyjal", l = { 60, 60 }, g = "~30g/h", it = { "Demonic Rune" } },
  W("Blackmaw Devotees lost their non-elite drops on 16 November: the old 100-160g/h figure is dead."),
  H("Level 40 to 49"),
  S{ n = "Redstone Basilisk", z = "Blasted Lands", l = { 47, 48 }, g = "~27g/h", note = "Basilisk Brain and Large Basilisk Tail." },
  S{ n = "Rock Elemental", z = "Badlands", l = { 37, 40 }, g = "~17g/h", it = { "Elemental Earth" }, note = "Very crowded at times (40 players reported)." },
  S{ n = "Greater Lava Spider", z = "Searing Gorge", l = { 47, 49 }, g = "~15g/h" },
  S{ n = "Wastewander camps", z = "Tanaris", l = { 40, 45 }, g = "~13g/h", it = { "Mageweave Cloth" }, note = "Tanaris is neutral: safer on PvP realms." },
  S{ n = "Surf Gliders", z = "Tanaris (south shore, east coast)", l = { 47, 50 }, g = "~42g/h with Skinning + Mining", note = "Greys sell well; about 25,000 XP an hour at 47 too." },
  S{ n = "Dunemaul / Gordunni ogres", z = "Tanaris / Feralas", l = { 40, 47 }, it = { "Mageweave Cloth" }, note = "Mageweave on more than half the kills." },
  S{ n = "Steeljaw Snappers / Mudrock turtles", z = "Tanaris / Dustwallow Marsh", l = { 39, 45 }, note = "About 5 silver a kill: shell fragments, turtle meat, clams." },
  H("Level 30 to 39"),
  S{ n = "Swampwalker", z = "Swamp of Sorrows", l = { 38, 40 }, g = "~12g/h", it = { "Heart of the Wild" }, note = "Can drop Enchant Gloves - Advanced Herbalism." },
  S{ n = "Splinter Fist Warrior", z = "Duskwood", l = { 26, 31 }, g = "~11g/h" },
  S{ n = "Syndicate Spy", z = "Alterac Mountains", l = { 35, 36 }, g = "~9g/h" },
  S{ n = "Ridge Huntress", z = "Badlands", l = { 38, 39 }, g = "~8g/h" },
  S{ n = "Lost Ones", z = "Swamp of Sorrows", l = { 30, 35 }, it = { "Silk Cloth" } },
  H("Level 10 to 29"),
  S{ n = "Coyote", z = "Westfall", l = { 10, 11 }, g = "~12g/h", it = { "Coyote Meat" }, note = "Also Infantry Gauntlets." },
  S{ n = "Tarantula", z = "Redridge Mountains", l = { 15, 16 }, g = "~6g/h" },
  S{ n = "Rotting Slime", z = "Ashenvale", l = { 20, 22 }, g = "~6g/h", it = { "Gelatinous Goo" } },
  S{ n = "Murloc Flesheater", z = "Redridge Mountains", l = { 16, 20 }, g = "~6g/h" },
  S{ n = "Crimson Whelp", z = "Wetlands", l = { 25, 26 }, g = "~6g/h" },
  S{ n = "Frostmane / Rockjaw", z = "Dun Morogh", l = { 7, 10 }, g = "~5g/h" },
  H("Fast-respawn camps (reported in November)"),
  P("Blizzard raised respawns for launch. These camps were reported respawning about as fast as you kill - mostly below level 30. Crowding and layering vary."),
  R("Skull Rock, Durotar (9-11)", "Linen on 41%"),
  R("Stonesplinter caves, Loch Modan (11-19)", "Linen on 52%"),
  R("Riverpaw camps, Westfall (11-20)", "Linen on 51-55%"),
  R("Pyrewood Village, Silverpine (13-15, elite)", "Linen on 39%"),
  R("Grimtotem camp, Stonetalon (14-16)", "Linen on 65%"),
  R("Raven Hill Cemetery, Duskwood (25-28)", "Wool 30%, Silk 33%"),
  R("Dragonmaw camps, Wetlands (26-29)", "Silk 39%"),
  R("Harpy camps, Thousand Needles (28-30)", "Silk 35%, Vibrant Plume 18% (crowded)"),
  R("Dustbelcher camps, Badlands (39-45)", "Mageweave 44% (Dustbelch Grotto)"),
  R("Deadwood furbolgs, Felwood (48-55)", "Mageweave 59%"),
  W("Slowed by hotfix: some Dustwallow murlocs (5 Nov) and the Grol'bolar Quarry troggs in Dun Morogh (6 Nov)."),
})

-- ---------------------------------------------------------------- 6. elementals
chapter("elementals", "Elementals and essences", "Charms, Elemental and Essence drops", {
  P("Elementals pay well for their level. Check the essence price first - they swing hard - and look out for the Elemental Invasion event, which adds spawns."),
  H("Level 33 to 45 (value per kill, EU)"),
  S{ n = "Thundering Exile", z = "Arathi Highlands", l = { 38, 39 }, g = "~21s a kill", it = { "Elemental Air" }, note = "Thundering Charm on about 39% of kills. The best per-kill value in this band." },
  S{ n = "Swirling Vortex", z = "Thousand Needles", l = { 33, 34 }, g = "~18s a kill", it = { "Elemental Air" } },
  S{ n = "Rock Elemental", z = "Badlands", l = { 37, 40 }, g = "~16s a kill", it = { "Elemental Earth" }, note = "Jagged Piece of Stone, Lifeless Stone." },
  S{ n = "Lesser Rock Elemental", z = "Badlands", l = { 37, 39 }, it = { "Elemental Earth" }, note = "Elemental Earth on about 9%." },
  S{ n = "Elemental Slave", z = "Alterac Mountains", l = { 33, 34 }, it = { "Elemental Earth" } },
  S{ n = "Burning / Cresting Exile", z = "Arathi Highlands", l = { 38, 39 }, g = "~6-7s a kill", it = { "Elemental Fire", "Elemental Water" } },
  P("At about 100 kills an hour the best of these are worth roughly 16 to 21 gold from loot, before coins and greys. Charm prices can triple within days - check first."),
  H("Level 46 to 60"),
  S{ n = "Toxic Horror", z = "Felwood (Irontree Woods)", l = { 53, 54 }, it = { "Essence of Water", "Globe of Water", "Elemental Water" }, note = "The best Essence of Water spot: 12-19 spawns on a 5-minute respawn, essence on about 5-7% - about twice the Plaguelands rate. A second farmer halves your take." },
  S{ n = "Warpwood Shredder", z = "Felwood (Irontree Cavern)", l = { 53, 56 }, it = { "Living Essence" }, note = "Living Essence on about 1 kill in 20. Also: Tainted Shrubbery (Mount Hyjal), tar elementals (Un'Goro), lashers in Dire Maul East (1 in 4-5)." },
  S{ n = "Entropic Beast / Horror", z = "Felwood", l = { 51, 54 }, it = { "Heart of Fire", "Elemental Fire", "Essence of Fire" } },
  S{ n = "Scorching Elemental", z = "Un'Goro Crater (Fire Plume Ridge)", l = { 53, 54 }, it = { "Elemental Fire", "Essence of Fire" } },
  S{ n = "Dust Stormer", z = "Silithus", l = { 55, 57 }, it = { "Essence of Air", "Elemental Air" }, note = "Also the best Essence of Earth zone nearby." },
  S{ n = "Magma Elemental", z = "Searing Gorge", l = { 46, 48 }, it = { "Elemental Fire" } },
  S{ n = "Sea Spray", z = "Feralas", l = { 47, 49 }, it = { "Elemental Water", "Globe of Water" } },
  S{ n = "Watery Invader", z = "Winterspring (Lake Kel'Theril)", l = { 56, 58 }, it = { "Essence of Water" }, note = "Only during the elemental invasion; Princess Tempestria drops it most of the time." },
})

-- ---------------------------------------------------------------- 7. cloth
chapter("cloth", "Cloth", "Humanoids for every cloth", {
  P("Cloth sells to tailors and First Aid players. Keep Silk, Mageweave and Runecloth; skip cloth only worth a few silver. Runecloth is cheap right now - close to 1 gold a stack of 20 - so it's a side income, not a plan."),
  S{ n = "Pyrewood, Riverpaw, Grimtotem camps", z = "Silverpine / Westfall / Stonetalon", l = { 11, 20 }, it = { "Linen Cloth" } },
  S{ n = "Raven Hill Cemetery", z = "Duskwood", l = { 25, 28 }, it = { "Wool Cloth", "Silk Cloth" } },
  S{ n = "Lost Ones / Dragonmaw / harpies", z = "Swamp of Sorrows / Wetlands / Thousand Needles", l = { 26, 35 }, it = { "Silk Cloth" } },
  S{ n = "Ogres and Wastewanders", z = "Tanaris / Feralas / Badlands", l = { 39, 47 }, it = { "Mageweave Cloth" } },
  S{ n = "Deadwood furbolgs", z = "Felwood", l = { 48, 55 }, it = { "Mageweave Cloth" } },
  S{ n = "Satyrs", z = "Felwood / Azshara", l = { 50, 54 }, it = { "Felcloth", "Runecloth", "Demonic Rune" }, note = "Felcloth and Demonic Runes are the money. Legashi Satyrs in Azshara rank high too." },
  S{ n = "Ogres of the Vice", z = "Deadwind Pass", l = { 58, 60 }, it = { "Runecloth" } },
  S{ n = "Trolls", z = "Eastern Plaguelands", l = { 57, 60 }, it = { "Runecloth" } },
  S{ n = "Mage AoE camps", z = "Hillsbrad / Western Plaguelands / SM Graveyard", l = { 22, 60 }, class = "MAGE", it = { "Mageweave Cloth", "Runecloth" }, note = "Weaker than in Classic (Improved Blizzard nerf)." },
  W("Don't kill Timbermaw furbolgs in Felwood or Winterspring - it costs reputation."),
  W("Turning cloth into bandages to sell doesn't pay."),
})

-- ---------------------------------------------------------------- 8. skinning
chapter("skinning", "Skinning", "Leather, scales and hides", {
  P("Skinning goes well with any farm on beasts. Tails and whiskers add 2-3 silver a kill on top of the leather. Bountiful Harvest doubles scarce finds such as Pristine Leather."),
  S{ n = "Black dragonkin", z = "Burning Steppes (east)", l = { 60, 60 }, g = "40-45g/h, ~55 with a good green", prof = "Skinning", it = { "Black Dragonscale", "Rugged Leather" }, note = "The easiest Black Dragonscale farm: the elites die easily even in modest gear. Needs only Skinning." },
  S{ n = "Devilsaurs", z = "Un'Goro Crater", l = { 54, 56 }, g = "~1g 55s a kill", prof = "Skinning", it = { "Devilsaur Leather" }, note = "Skinning 270 (280 for all). 1-3 leather every skin, about 2. Best for classes that solo an elite without rest (Hunter, Warlock) or a duo. Chance of Pristine Scale. Rogues: Crippling Poison." },
  S{ n = "Hyjal stags (Cradle of Tranquility)", z = "Mount Hyjal", l = { 60, 60 }, g = "~30g/h, ~60 in a lucky hour", prof = "Skinning", it = { "Rugged Leather" }, note = "Fel Hide (4-7 an hour) and Fel Leather - the new level 60 leatherworking recipes need 10-24 Fel Leather each, so demand is steady." },
  S{ n = "Winterspring beasts", z = "Winterspring", l = { 55, 60 }, prof = "Skinning", it = { "Rugged Leather" } },
  S{ n = "Bats and beasts (west)", z = "Eastern Plaguelands", l = { 58, 60 }, prof = "Skinning", it = { "Rugged Leather" } },
  S{ n = "Heavy Leather beasts", z = "The Riverglades", l = { 36, 44 }, prof = "Skinning", it = { "Heavy Leather" }, note = "Forever's new zone is the recommended Heavy Leather spot." },
  S{ n = "Surf Gliders", z = "Tanaris", l = { 48, 50 }, prof = "Skinning", note = "Skins plus greys that sell well." },
  S{ n = "Western Plaguelands bears", z = "Western Plaguelands", l = { 50, 56 }, prof = "Skinning", note = "Warbear Leather." },
})

-- ---------------------------------------------------------------- 9. herbs and ore
chapter("gathering", "Herbs and ore", "Gathering loops", {
  P("Gathering needs no money to start and pays from the first hour. Two gathering professions while leveling, sold raw, is the safest gold. Gilded Ledger's minimap nodes, node glow and arrow (Professions > Gathering) help on these loops."),
  H("Herbs"),
  W("The gold an hour below was worked out before 17 December, when nodes started giving twice the herbs. More herbs a node, but prices are falling, so trust your own prices."),
  S{ n = "Black Lotus loop", z = "Burning Steppes or Eastern Plaguelands", l = { 55, 60 }, g = "~46g/h", prof = "Herbalism", it = { "Black Lotus", "Dreamfoil", "Plaguebloom", "Golden Sansam" }, note = "Herbalism 300. Lotus is over half the value; one player reports two every 20-30 minutes. Remember the 50g ceiling. Since 17 December the other herbs here can carry a bonus Lotus too." },
  S{ n = "Dreamfoil loop", z = "Burning Steppes", l = { 55, 60 }, g = "~44g/h", prof = "Herbalism", it = { "Dreamfoil" } },
  S{ n = "Plaguebloom loop", z = "Eastern Plaguelands", l = { 55, 60 }, g = "~40g/h", prof = "Herbalism", it = { "Plaguebloom" }, note = "Needs Herbalism 285." },
  S{ n = "Winterspring / Felwood / Un'Goro", z = "", l = { 52, 60 }, prof = "Herbalism", it = { "Icecap", "Gromsblood", "Mountain Silversage", "Black Lotus" }, note = "Raiders buy flask herbs every week. Busy zones, world PvP." },
  S{ n = "Mid-level herbs", z = "Stranglethorn / Swamp of Sorrows", l = { 40, 50 }, prof = "Herbalism", it = { "Goldthorn", "Ghost Mushroom", "Sungrass" } },
  H("Ore"),
  S{ n = "Winterspring Thorium loop", z = "Winterspring", l = { 55, 60 }, g = "~43g/h", prof = "Mining", it = { "Arcane Crystal", "Thorium Ore" }, note = "The money is the Arcane Crystals, not the ore (Thorium sells for silver). Un'Goro is the safer edge." },
  S{ n = "Thorium", z = "Un'Goro / Silithus / Burning Steppes", l = { 48, 60 }, prof = "Mining", it = { "Thorium Ore", "Arcane Crystal" }, note = "Burning Steppes ranked as the top mining zone on one realm." },
  S{ n = "Mithril", z = "Badlands / Searing Gorge", l = { 40, 50 }, prof = "Mining", it = { "Mithril Ore", "Truesilver Ore" } },
  S{ n = "Dark Iron", z = "Blackrock Depths", l = { 52, 60 }, prof = "Mining", it = { "Dark Iron Ore" }, note = "Needs the smelting quest to use." },
  H("Stealth gathering (rogues, druids)"),
  B("Stealth through Maraudon and Dire Maul East for herbs and ore that others have to fight through (Gromsblood, Thorium)."),
  B("Rogue estimates: stealth Mining about 30g/h (Mining 230+), stealth Herbalism about 12g/h."),
})

-- ---------------------------------------------------------------- 10. dungeons
chapter("dungeons", "Dungeons and solo runs", "Instance farms", {
  W("At most 5 instance entries an hour. Plan laps of 12 minutes or more, or rotate two dungeons."),
  S{ n = "Dire Maul East: lashers and jump run", z = "Feralas", l = { 58, 60 }, g = "55-85g/h", it = { "Living Essence", "Gromsblood", "Felcloth" }, note = "Herbs, Felcloth and Rich Thorium. Lashers drop Living Essence on 1 kill in 4-5." },
  S{ n = "Dire Maul North tribute run", z = "Feralas", l = { 60, 60 }, g = "50-90g/h", class = "HUNTER", note = "The tribute chest; hunters lead." },
  S{ n = "Stratholme (Live): Righteous Orbs", z = "Eastern Plaguelands", l = { 60, 60 }, g = "50-80g/h", it = { "Righteous Orb" } },
  S{ n = "Zul'Farrak", z = "Tanaris", l = { 55, 60 }, g = "~85g/h (warrior)", class = "WARRIOR", note = "Warrior route; about 32g/h with Enchanting for others." },
  S{ n = "Uldaman stealth boss route", z = "Badlands", l = { 58, 60 }, g = "~45g/h", class = "ROGUE" },
  S{ n = "Maraudon: Princess solo", z = "Desolace", l = { 58, 60 }, note = "Scepter of Celebras shortcut to Princess Theradras. About 9g a run from vendor loot alone in Classic; easiest for Hunters and Warlocks. No competition." },
  S{ n = "Dire Maul East (any class)", z = "Feralas", l = { 60, 60 }, g = "~25g/h", note = "Casters: mobs bunch up." },
  S{ n = "Blackmaw Hold elite runs", z = "", l = { 60, 60 }, g = "35-50g/h", note = "7 bosses." },
  S{ n = "Scarlet Monastery runs", z = "Tirisfal Glades", l = { 30, 45 }, note = "Greens and Worn Junkboxes. The chests don't spawn in Forever." },
  B("Waylaid Crates drop in dungeons too since 9 November."),
  B("Blueprints from five dungeon bosses drop on under 1 kill in 10 (beta data)."),
})

-- ---------------------------------------------------------------- 11. rogues
chapter("rogue", "Rogue pickpocketing", "Pick Pocket, junkboxes and Blackrock Depths", {
  H("How Pick Pocket works in Forever"),
  B("Needs Stealth, melee range and standing still - moving cancels it. No energy, no cooldown, no global cooldown; learned at level 4."),
  B("Most humanoids' pockets refill 8 to 10 minutes after you take them."),
  B("No pockets on dogs, golems, elementals, beasts or Riverglades Paletusks, nor on players."),
  B("If the loot window closes before you take the pocket, it goes onto the corpse - keep Auto Loot on."),
  B("Sap no longer needs or breaks Stealth in Forever, and holds two targets (three with Quick Getaway): pick, sap, walk on."),
  B("Distract lowers enemies' stealth detection for 10 seconds."),
  W("For now Blinding Powder and poisons bind on pickup (can't sell the powder), and junkboxes open straight into your bags."),
  H("Junkboxes by mob level"),
  R("Battered Junkbox (about level 20)", "Lockpicking 1"),
  R("Worn Junkbox (31)", "Lockpicking 70"),
  R("Sturdy Junkbox (40)", "Lockpicking 175"),
  R("Heavy Junkbox (51)", "Lockpicking 250"),
  H("Blackrock Depths: the main farm"),
  S{ n = "Pickpocket-only lap", z = "Blackrock Depths", l = { 56, 60 }, g = "40-55g/h (estimates 34-45)", class = "ROGUE", it = { "Star Ruby", "Heavy Junkbox", "Superior Healing Potion" }, note = "16-20 minutes, no gear and no kills. About 11-12 gold a lap in coins and vendor items, more with a Star Ruby." },
  S{ n = "12-minute loop with Pyromancer Loregrain", z = "Blackrock Depths", l = { 60, 60 }, g = "50-60g/h", class = "ROGUE", note = "5 runs an hour. Loregrain drops Formula: Enchant Weapon - Fiery Weapon about 1 kill in 5 (sells for about 65s, price moves)." },
  S{ n = "Loregrain + Plugger route", z = "Blackrock Depths", l = { 60, 60 }, g = "70-100g/h claimed", class = "ROGUE", note = "About 12.5 minutes. One farmer: 77g/h over a session without opening junkboxes. The 100 needs 'Relic Coffers' no guide explains - treat it as unproven." },
  H("The pickpocket lap, step by step"),
  B("1. Eat a Savory Deviate Delight first: the taller model reaches the upper floor of the Ring of Law."),
  B("2. Stealth from the entrance road and stay in it. Pick every dwarf on the Dark Iron Highway (the two Anvilrage Overseers by the slaves first)."),
  B("3. Ring of Law: stay on the middle floor, pick the Arena Spectators above and below. Don't touch the arena gate."),
  B("4. Drop to Pyromancer Loregrain's room and pick the group there; leave him alone (or kill him on the 12-minute loop)."),
  B("5. Pick the bar on the way; skip Blazing Fireguard packs unless Vanish is ready. Drop to the lower path."),
  B("6. Pick the Weapon Technicians and Doomforge Craftsmen; skip the corner groups."),
  B("7. Grim Guzzler: sell food and greys to Plugger Spazzring, then pick him for the Grim Guzzler Key."),
  B("8. Drop out of the window to the Highway (gnomes and female characters fit; others go back to the gate)."),
  B("9. Pick the Highway again, one more Ring circuit, leave and reset."),
  H("Killing Loregrain"),
  B("Sap both adds, Garrote, Premeditation and Slice and Dice; Evasion for big hits; Kick every cast and click his totem. All inside the 40-45 second Sap."),
  B("If he gets four casts off, Vanish and give up the kill. After the kill, Vanish to the side of the room."),
  H("Killing Plugger"),
  B("Sell to him first - you can't after he's dead. Sap two patrons; don't right-click them (talking breaks Stealth)."),
  B("A Dark Iron Ale Mug pulls patrons the long way round; kill patrons first, break line of sight. If you Vanish after he aggroes, he vanishes for 30-40 seconds."),
  B("Don't reset at 9 minutes or you run into the 5-an-hour limit."),
  H("What the pockets give (Blackrock Depths)"),
  R("Hickory Pipe", "about 43% - vendors for about 3s 30c"),
  R("Heavy Junkbox", "about 22% - about 4-5s once opened"),
  R("Cheese, pie, plantains", "about 11% each - 2s"),
  R("Superior Healing Potion", "about 11%"),
  R("Star Ruby", "about 1% - 50s vendor, a bit more on the AH"),
  R("Grim Guzzler Key", "almost always, from Plugger"),
  P("Heavy Junkboxes hold Blinding Powder in about a third, poison reagents, Flash Powder, a Major Healing Potion about 1 in 12, a Star Ruby under 1%; greens are very rare."),
  H("Talents"),
  B("Master of Deception 3/3 (2 points gets you caught in BRD), Camouflage 3/3, Quick Getaway 2/2, Dirty Tricks 2/2."),
  B("Preparation and Elusiveness for a second Vanish; Premeditation for the Loregrain burst. No talent improves Pick Pocket itself."),
  H("Macros the guides use"),
  B("Pick Pocket then an opener (Ambush, Garrote, Cheap Shot...), then Stealth if you dropped out."),
  B("Mouseover Pick Pocket; Pick Pocket then Sap; one that deletes a junkbox per press; /script ResetInstances() outside the dungeon."),
  B("Picks fail from: moving during the cast, Auto Loot off, loot going to the corpse, a too-fast opener, an empty pocket, or a typo."),
  H("Other pickpocket spots"),
  R("Stockade (Alliance), Hillsbrad Syndicate camps", "20-26"),
  R("Scarlet Monastery: Library then Armory, repeat", "30-40"),
  R("Riverglades humanoid camps (not Paletusks)", "36-44"),
  R("Lost Rigger Cove pirates, Tanaris (pick, kill, Captain's Keys)", "43-47: 14-17g/h, rep, XP"),
  R("Zul'Farrak trolls, Uldaman dwarves", "44-50"),
  R("Lower Blackrock Spire orc and troll packs", "54-60"),
  R("Hearthglen, Western Plaguelands (with Mining, chests, rares)", "60: ~38g/h"),
  R("Alterac Valley mine troggs (Alliance): pick on the way in and out", "battleground"),
  B("Two instances in turn keep you busy while pockets refill. Rogues can also open lockboxes for others and craft poisons."),
  H("Lockpicking in Forever"),
  B("Box colours lie now: practice boxes open regardless of skill and can show grey while still giving points. Watch the chat for skill-ups."),
  B("The Shadowforge Lock in BRD stops giving skill around 265 (opens at 265). Finish 300 in the upper Slag Pit, Lost Rigger Cove or Tyr's Hand. BRD doors give a point each from 280."),
  B("Lockpicking 250 opens Heavy Junkboxes and Large Mithril Bound Chests."),
  P("Gilded Ledger's Grabby Hands companion addon tracks your pickpocket loot and its value."),
})

-- ---------------------------------------------------------------- 12. crafting
chapter("crafting", "Crafting and cooldowns", "What crafters make money on", {
  P("Crafting pays more than gathering once you know your material costs and what sells. Compare the materials (at today's prices), the 5% cut and the finished price before crafting - if the herbs sell for more raw, sell the herbs. Crafting > Crafting profit and Cooldowns do this sum for your realm."),
  H("Cooldowns: steady gold"),
  R("Mooncloth (Tailoring)", "about 1g of cloth into ~38g (EU PvE, Dec)"),
  R("Transmute: Arcanite (Alchemy)", "~12g in, ~23g out; sells hundreds a day"),
  R("Transmute: Legionite (Alchemy, new)", "~16g in, ~26g out"),
  R("Undeath to Water (Alchemy)", "cheap in, steady"),
  R("Cured Rugged Hide (Leatherworking)", "steady"),
  B("Arcanite Bar sold the most gold a day of any craft on one EU realm, because so many sell. Arcane Crystal is capped at 50g, so Arcanite tops out too."),
  H("What sells in volume"),
  B("Cooking: Swiftstrike Steak (about 6,000 sold a day, small profit each) and Clam Linguine beat most expensive crafts on gold a day."),
  B("Since 17 December eight cooking recipes sell for 5 silver and aren't Bind-on-Pickup: Soaring Pamplona, Bat Hachee, Savory Turtle Stew, Flank au Poivre, Bear Bruscitti, Swiftstrike Steak, Prehistoric Pulled Raptor and Clam Linguine. More cooks will make these, so the old margins may shrink; old recipe stock sold on the auction house is now worth little."),
  B("Engineering: Arcane Salvager, Goblin Sapper Charges, Swiftstrike Shot; the Hyper Deluxe Sniper Rifle Mk XVII made the most per craft on one realm (~258g)."),
  B("New Forever recipes with Malleable Essence of Nature, Legionite Bars and Fel Leather show big margins (Forest Defender's Axe ~244g, Depleted Thorium Sabatons ~156g on one US realm)."),
  B("Tailoring: bags and Mooncloth bags sell daily."),
  H("Raid consumables (raids opened 9 December)"),
  R("Greater Fire Protection Potion", "3.5-5.5g before, 7-12g raid week"),
  R("Flask of the Titans / Supreme Power", "125-165g"),
  R("Arcanite Bar", "62-75g (seller's figures)"),
  R("Devilsaur Gauntlets + Leggings", "240-340g"),
  B("Flasks, Elixir of the Mongoose and transmutes are what raiders rebuy each week. Weekly consumable budgets run about 45-130g per raider."),
  W("Healing potions moved to First Aid - a crowded market. Most Favor recipes for armor and weapons bind on pickup: only consumables and enchants from them earn gold."),
  H("Enchanting"),
  B("Buy cheap greens and disenchant when dust and essences are worth more; an Arcane Salvager in camp adds extra materials for 15 minutes (holds about 200 greens)."),
  B("Greater Magic Essence fell to a few silver - check before disenchanting for profit."),
})

-- ---------------------------------------------------------------- 13. auction house
chapter("ah", "Auction house", "Flipping and selling well", {
  H("Selling"),
  B("Sell on your faction's house (5%) unless the neutral one (15%) has buyers yours doesn't."),
  B("List the stack sizes buyers buy; post rare finds as singles; don't post 200 of anything at once."),
  B("Flooded? Wait for raid night instead of undercutting."),
  B("Short listings cost less deposit (5% of vendor value for 2 hours vs 60% for 24) - the deposit is lost if it doesn't sell."),
  B("Vendor the greys; check the vendor price first - sometimes it beats the auction."),
  H("Flipping"),
  B("Buy in times of high supply, sell when demand rises (raid nights, weekends)."),
  B("Trust a price with history behind it, not one cheap listing."),
  B("It's riskier than it looks: one site's week of auto-signals on an EU realm made gold on 2 of 17 and lost on 11; engineering crafting did best."),
  B("Never buy Black Lotus or Arcane Crystal above 50g: Mister Graphed sells them at 50g."),
  P("Auctions > Flips finds flips for your realm; Sell prices your bags."),
})

-- ---------------------------------------------------------------- 14. crates
chapter("crates", "Waylaid Crates and Favor", "Merchant's Favor as a gold decision", {
  P("Waylaid Crates drop from mobs of level 10 and up (open world, dungeons since 9 November, chests). Fill one with any one bundle it lists and hand the sealed crate in for Merchant's Favor: Marcy Baker at Three Corners, Redridge (Alliance) or Dokimi west of the Crossroads, the Barrens (Horde)."),
  H("Favor per crate"),
  R("Apprentice (level 10)", "raw 5, crafted 10"),
  R("Journeyman (10)", "raw 10, crafted 20"),
  R("Expert (20)", "raw 15, crafted 30"),
  R("Artisan (35)", "raw 20, crafted 40"),
  P("Raw = Herbs, Ore, Textiles, Curiosities; crafted = Fabrics, Ingots, Parts. Examples: Apprentice Ore takes 20 Copper Ore or 20 Tin Ore; Artisan Ingots takes 20 Thorium, 10 Truesilver or 2 Dark Iron Bars."),
  H("Where the gold is"),
  B("Empty crates are not bound: sell them on the auction house (they can't be vendored). Filled ones bind."),
  B("Crates create demand for low-level materials - good for gatherers."),
  B("The cheapest bundle changes week to week; crafted crates pay double, so they're usually the ones worth buying."),
  B("Crafting > Merchant's Favor works out the cheapest way to the Favor you want with your realm's prices."),
  H("What Favor buys"),
  R("Recipes (about 300)", "30-360 Favor"),
  R("Profession Certification (title, skill 300)", "1,000"),
  R("Advertising License Application (Honored)", "1,200"),
  R("Packmule Treat - Minimule pet (Revered)", "1,500"),
  R("Reins of the Pack Kodo (Exalted)", "6,000"),
  R("Camp tabard", "200"),
  R("Forged Delivery Receipt (empty crate into 50 rep)", "15"),
  B("Reputation comes from three one-time quests (to Honored), then Craftsman's Writs (175-300 each since 8 December, coin pouch up to 1g / 2.5g / 6g) and Delivery Receipts."),
  B("Since 8 December each writ can be done once, not daily. Expert writs need level 20 and Artisan writs level 35."),
  B("Two one-time Trading Company quests (Special Deliveries is the second: hand in three writs) give 7,000 reputation together, 30 Favor and a sealed writ."),
})

-- ---------------------------------------------------------------- 15. side money
chapter("side", "Side money", "Weekly, fishing and small extras", {
  R("Booty Bay weekly (Pix Xizzix, Ancient Elven Curiosities)", "10g 40%, 20g 35%, 40g 20%, 100g 5% - about 24g a week"),
  R("Quest gold from quest level 48", "1-3g a quest"),
  R("Giant Clams, Stranglethorn coast", "a Blue Pearl almost every time"),
  R("Big-mouth Clams from turtles", "Black Pearl only 4%, about 1s a clam"),
  R("Fishing trunks, Tanaris north coast", "needs Fishing 205; 10-15g/h"),
  R("Tightly Sealed Trunks, open water (Westfall, Silverpine, Barrens)", "3-8% of casts"),
  R("Rare BoE drops while leveling", "always loot and check"),
  W("Fishing as a main gold farm is reported as no longer worth it in Forever; Fishing and Cooking are still a good second income that takes no profession slot."),
  B("Cooking's Well Fed gives 5% more kill XP for 15 minutes, so food sells to levelers."),
})

-- ---------------------------------------------------------------- 16. not worth it
chapter("skip", "Not worth it", "What the guides say to skip", {
  B("Scarlet Monastery chests - they don't spawn in Forever."),
  B("Mage AoE farms as in Classic - weaker by design."),
  B("Dustwallow murlocs and Dun Morogh troggs - no longer respawn fast."),
  B("Blackmaw Devotees - non-elite drops removed on 16 November."),
  B("Turning cloth into bandages."),
  B("Saving quests for level 60 - no XP-to-gold conversion."),
  B("The Obsidian Sentinel 10-minute trick - fixed."),
  B("Crafting to sell to vendors - vendor prices of crafts were cut."),
  B("Buying Black Lotus or Arcane Crystal above 50g."),
  B("Radiant Shards and Powerful Mojo as a reason to farm - both fell under 2g and 1g."),
  B("Healing potions as an Alchemy income - they moved to First Aid."),
})

-- ---------------------------------------------------------------- 17. sources
chapter("sources", "Sources", "Where this came from", {
  P("All read on 20 December 2026 and summed up in Gilded Ledger's own words. Many of these sites sell gold, boosts or carries; their figures are their own estimates or player reports."),
  H("Farms and figures"),
  B("MetaBot.gg - gold farming ranking by level, elemental materials (worked out from auction prices)."),
  B("ConquestCapped - gold farming 30-60, level 60 farms, pickpocket route and macros, Devilsaur, Black Dragonscale, Fel Hide, Living Essence, lockpicking, Black Market."),
  B("BoostingMarket, Elyxir, Forever Stacks, BattlePost, CoachCarry, WarcraftMaps, GamesStarter, Mobalytics - farm and rogue reports."),
  B("Timesaver.gg - fast-respawn camps, Essence of Water; ByteTavern - Black Lotus prices, Essence of Water."),
  B("MMOTradingHub, MMOnster, LFCarry, RaidDex, Skycoach, Overgear, GamingCY, LepreStore, gaminghero - gold making guides."),
  B("RankedBoost - materials and elementals; Method.gg - leather routes."),
  H("Economy and rules"),
  B("Wowhead - minimum deposit change, Azeroth Commerce Authority and Durotar Supply guides, lockpicking."),
  B("wowfah, Power Up Gaming, Space4Games, PC Games, EpicCarry - auction house fees and deposits."),
  B("Bolverk Games, Seramate, Mythic-Store, Icy Veins, wow-forever.top, Bastian's gold diary - Mister Graphed and the Black Market."),
  B("bald.gg, wow-professions.com, foreverchanges.pro, talentsforever.com, metammo.com, wowforeverbuilder.com - Waylaid Crates and Merchant's Favor."),
  B("Out of Games, Forever Tools, Umbral Market, AHledger - crafting profit; classicwowforever.com - flipping results."),
  B("Farm Ticker - the per-100-kills idea; Blizzard forums - the minimap change."),
  B("Blizzard's WoW: Forever hotfix notes (8, 17 and 18 December), with Icy Veins, Warcraft Tavern, wow.gg, LepreStore and GamerFuzion - herbs per node, bonus Black Lotus, cooking recipes, writs."),
})
