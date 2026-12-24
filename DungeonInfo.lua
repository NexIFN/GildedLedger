-- Part of Gilded Ledger (GPL-3.0-or-later). See LICENSE.txt and CREDITS.txt.
-- Every WoW Forever dungeon and raid: recommended level, entrance, instance ID, raid size.
-- Taken from OneForAll by Smoergi (GPL-3.0-or-later), its DungeonData.lua. OneForAll's sources: level ranges from the
-- Warcraft Tavern Forever dungeon list and the Wowhead Forever overview; entrances from QuestieDB Forever
-- (support/Forever/Zones/dungeons.lua, GPL-3); instance IDs from the Forever client's Map table.
-- coordsUnverified: an entrance not yet checked in the game.
local _, GL = ...

GL.DUNGEON_INFO = {
  ["Hall of Thanes"] = {key="hall", instanceID=3065, short="Hall of Thanes", territory="Alliance", mapZone="Ironforge", mapX=27.63, mapY=47.83, betaNew=true, minLevel=13},
  ["Ragefire Chasm"] = {key="rfc", instanceID=389, territory="Horde", mapZone="Orgrimmar", mapX=52.6, mapY=49.0, minLevel=13},
  ["Ruins of Lordaeron"] = {key="lordaeron", instanceID=2999, territory="Horde", mapZone="Undercity", mapX=72.48, mapY=11.33, betaNew=true, minLevel=15, coordsUnverified=true},
  ["The Deadmines"] = {key="deadmines", instanceID=36, territory="Alliance", mapZone="Westfall", mapX=42.5, mapY=71.7, minLevel=15},
  ["Wailing Caverns"] = {key="wc", instanceID=43, territory="Horde", mapZone="The Barrens", mapX=46.0, mapY=36.5, minLevel=17},
  ["Shadowfang Keep"] = {key="sfk", instanceID=33, territory="Horde", mapZone="Silverpine Forest", mapX=44.8, mapY=67.8, minLevel=20},
  ["Blackfathom Deeps"] = {key="bfd", instanceID=48, territory="Contested", mapZone="Ashenvale", mapX=14.5, mapY=14.2, minLevel=22},
  ["Excavation Site: Wetlands"] = {key="excavation", instanceID=2998, short="Excavation Site", territory="Contested", mapZone="Wetlands", mapX=47.79, mapY=56.16, betaNew=true, minLevel=26, coordsUnverified=true},
  ["The Stockade"] = {key="stockade", instanceID=34, territory="Alliance", mapZone="Stormwind City", mapX=52.41, mapY=70.01, minLevel=25, coordsUnverified=true},
  ["City of Dalaran"] = {key="dalaran", instanceID=2959, territory="Contested", mapZone="Alterac Mountains", mapX=8.46, mapY=59.21, betaNew=true, minLevel=28, coordsUnverified=true},
  ["Gnomeregan"] = {key="gnomeregan", instanceID=90, territory="Alliance", mapZone="Dun Morogh", mapX=24.3, mapY=39.8, minLevel=29, coordsUnverified=true, openToBoth=true},
  ["Razorfen Kraul"] = {key="rfk", instanceID=47, territory="Horde", mapZone="The Barrens", mapX=42.9, mapY=90.2, minLevel=29, coordsUnverified=true},
  ["Scarlet Monastery: Library"] = {key="smlib", instanceID=189, short="SM: Library", uiMaps={303}, territory="Horde", mapZone="Tirisfal Glades", mapX=82.6, mapY=33.8, minLevel=33, coordsUnverified=true},
  ["Scarlet Monastery: Graveyard"] = {key="smgy", instanceID=189, uiMaps={302}, short="SM: Graveyard", territory="Horde", mapZone="Tirisfal Glades", mapX=82.6, mapY=33.8, minLevel=30, coordsUnverified=true},
  ["The Drowned City"] = {key="drowned", instanceID=2970, short="Drowned City", territory="Contested", mapZone="Stranglethorn Vale", mapX=21.4, mapY=27.9, coordsUnverified=true, betaNew=true, minLevel=35},
  ["Scarlet Monastery: Armory"] = {key="smarm", instanceID=189, short="SM: Armory", uiMaps={304}, territory="Horde", mapZone="Tirisfal Glades", mapX=82.6, mapY=33.8, minLevel=36, coordsUnverified=true},
  ["Razorfen Downs"] = {key="rfd", instanceID=129, territory="Horde", mapZone="The Barrens", mapX=49.0, mapY=93.9, minLevel=37, coordsUnverified=true},
  ["Scarlet Monastery: Cathedral"] = {key="smcath", instanceID=189, short="SM: Cathedral", uiMaps={305}, territory="Horde", mapZone="Tirisfal Glades", mapX=82.6, mapY=33.8, minLevel=38, coordsUnverified=true},
  -- entrances (all unverified in game): Krol'dok 37.5, 39.0 (6.2.13, Discord tovox 20.11. with a screenshot at the real entrance;
  -- before foreverchanges.pro "a fortress on a hill at about 48.6, 26.3"); 6.2.7-beta16
  -- (user's list 13.11., checked against warcrafttavern.com): Alcaz the portal in the basement of the northern prison building
  -- (mmonster 75.5, 13.7; Warcraft Tavern "around 75, 15"), Drowned City underwater off Stranglethorn past the Vile Reef
  -- (Sunken Hollow, about 21.4, 27.9), Blackmaw Hold the furbolg tunnel with the meeting stone in Azshara (38.4, 32.6; Warcraft
  -- Tavern 38.7, 33.4 - the portal itself is deep inside, Winterspring 66.6, 84.4), Shaper's Terrace the titan gate on the
  -- hill above Marshal's Refuge (48.1, 6.1)
  -- instanceID (6.2.17-beta9, a friend of the user 24.11.: the tracker did not notice Alcaz Prison): the five new dungeons had no ID,
  -- so only the English name matched (GetInstanceInfo gives the client's language); IDs = the Forever client's Map table (1.60.1.71091),
  -- also Hall of Thanes, Ruins of Lordaeron, Excavation Site and Dalaran; Barrow Deeps / Hyjal Summit are not in the client yet
  ["Krol'dok Stronghold"] = {key="kroldok", instanceID=3039, territory="Contested", mapZone="Riverglades", mapX=37.5, mapY=39.0, betaNew=true, minLevel=40},
  ["Uldaman"] = {key="uldaman", instanceID=70, territory="Contested", mapZone="Badlands", mapX=44.6, mapY=12.1, minLevel=41, coordsUnverified=true},
  ["Zul'Farrak"] = {key="zf", instanceID=209, territory="Contested", mapZone="Tanaris", mapX=38.7, mapY=20.1, minLevel=44, coordsUnverified=true},
  ["Maraudon"] = {key="maraudon", instanceID=349, territory="Contested", mapZone="Desolace", mapX=29.1, mapY=62.5, minLevel=46, coordsUnverified=true},
  ["Alcaz Prison"] = {key="alcaz", instanceID=2994, territory="Contested", mapZone="Dustwallow Marsh", mapX=75.5, mapY=13.7, coordsUnverified=true, betaNew=true, minLevel=48},
  ["The Temple of Atal'Hakkar"] = {key="st", instanceID=109, short="Sunken Temple", territory="Contested", mapZone="Swamp of Sorrows", mapX=69.9, mapY=53.5, minLevel=50, coordsUnverified=true},
  ["Blackrock Depths"] = {key="brd", instanceID=230, territory="Contested", mapZone="Searing Gorge", mapX=34.8, mapY=85.3, minLevel=52, coordsUnverified=true},
  ["Dire Maul: East"] = {key="dme", instanceID=429, short="DM: East", territory="Contested", mapZone="Feralas", mapX=59.2, mapY=45.1, minLevel=54, coordsUnverified=true},
  ["Lower Blackrock Spire"] = {key="lbrs", instanceID=229, short="LBRS", territory="Contested", mapZone="Searing Gorge", mapX=34.8, mapY=85.3, minLevel=55, coordsUnverified=true},
  ["Blackmaw Hold"] = {key="blackmaw", instanceID=2974, territory="Contested", mapZone="Azshara", mapX=38.4, mapY=32.6, coordsUnverified=true, betaNew=true, minLevel=55},
  ["Dire Maul: West"] = {key="dmw", instanceID=429, short="DM: West", territory="Contested", mapZone="Feralas", mapX=59.2, mapY=45.1, minLevel=56, coordsUnverified=true},
  ["Dire Maul: North"] = {key="dmn", instanceID=429, short="DM: North", territory="Contested", mapZone="Feralas", mapX=59.2, mapY=45.1, minLevel=56, coordsUnverified=true},
  ["Scholomance"] = {key="scholo", instanceID=289, territory="Contested", mapZone="Western Plaguelands", mapX=69.7, mapY=73.2, minLevel=58, coordsUnverified=true},
  -- two dungeons of one instance (6.11.0-beta37, user 07.12.2026); uiMaps: the client's map of each half (as Scarlet Monastery)
  ["Stratholme: Living"] = {key="stratlive", instanceID=329, uiMaps={317}, short="Strat: Living", territory="Contested", mapZone="Eastern Plaguelands", mapX=26.5, mapY=10.4, minLevel=58, coordsUnverified=true},
  ["Stratholme: Undead"] = {key="stratud", instanceID=329, uiMaps={318}, short="Strat: Undead", territory="Contested", mapZone="Eastern Plaguelands", mapX=26.5, mapY=10.4, minLevel=58, coordsUnverified=true},
  ["Shaper's Terrace"] = {key="shapers", instanceID=3001, territory="Contested", mapZone="Un'Goro Crater", mapX=48.1, mapY=6.1, coordsUnverified=true, betaNew=true, minLevel=58},
  ["Upper Blackrock Spire"] = {key="ubrs", instanceID=229, short="UBRS", territory="Contested", mapZone="Searing Gorge", mapX=34.8, mapY=85.3, minLevel=59, coordsUnverified=true},
  -- Raids (Raids view of the Dungeons tab): size = players, raidStatus as announced by Blizzard,
  -- attunement "unknown" = not known yet (Onyxia's comes from Data\RaidAttunements.lua)
  ["Barrow Deeps"] = {key="barrow", raid=true, size=10, raidStatus="New raid, open since 9 December 2026", territory="Contested", mapZone="Mount Hyjal", betaNew=true, minLevel=60, dataStatus="partial", attunement="unknown"},
  ["Hyjal Summit"] = {key="hyjal", raid=true, size=20, raidStatus="New raid, open since 9 December 2026", territory="Contested", mapZone="Mount Hyjal", betaNew=true, minLevel=60, dataStatus="partial", attunement="unknown"},
  ["Onyxia's Lair"] = {key="onyxia", instanceID=249, raid=true, size=40, raidStatus="Open since 9 December 2026", territory="Contested", mapZone="Dustwallow Marsh", mapX=52.6, mapY=76.8, minLevel=60, coordsUnverified=true},
}
