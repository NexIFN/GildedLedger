-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Settings (2.73.0): one window for everything that can be switched. Topics down the left with how many of their
-- switches are on; the topic's settings on the right, each with a switch and a line saying what it does. The search box
-- looks through all of them. (Settings and Helpers used to be two crowded windows of tick boxes; the idea of topics
-- with counts and described switches is OneForAll's - see CREDITS.txt - the window itself is our own code.)
local _, GL = ...
local UI, Art = GL.UI, GL.Art
local kit = UI.kit
local C, box, text, tex, icon, button, input = kit.C, kit.box, kit.text, kit.tex, kit.icon, kit.button, kit.input

local Set = {}
UI.SettingsPages = Set
local W, H = 904, 664
local NAV_W, NAV_H = 206, 36
local X0, VIEW_W, TOP, VIEW_H = 244, 634, -108, 536 -- the settings' area
local INDENT = 26

local function class() return UnitClass and select(2, UnitClass("player")) end
local function rogue() return class() == "ROGUE" end
local function buffer() local c = class(); return c == "PRIEST" or c == "MAGE" or c == "DRUID" or c == "PALADIN" end
local function watch(key) return GL.QoL and GL.QoL.watch and GL.QoL.watch[key] end

-- ------------------------------------------------------------------ what there is to set
-- a setting: { key, title, what it does, more... }. more: sub = belongs to the switch above; after = run on change;
--   data = prices or lists depend on it; cycle = { key, { { value, label }, ... } }; num = { key, lowest, highest, unit };
--   btn = { label, function }; get / set for values that aren't a plain switch
-- a string on its own is a heading. A setting with key = false has no switch.
local QUALITY = { { 0, "Grey and up" }, { 1, "White and up" }, { 2, "Green and up" }, { 3, "Blue and up" }, { 4, "Purple only" } }
local DUEL = { { "friendsguild", "Friends & guild" }, { "friends", "Friends" }, { "guild", "Guild" }, { "off", "No one" } }
local function dirty() GL.Flips:Dirty(); GL.Disenchant.dirty = true end
local function away(fn) return function() UI.settingsPanel.shade:Hide(); fn() end end
local function arrow() if GL.Arrow then GL.Arrow:Refresh() end end
local function marks() GL.PickMarks.UpdateAll() end
local function buffs() GL.Buffer:Refresh() end
local function reminders() GL.Remind.Changed() end

function Set.Topics()
  if Set.topics then return Set.topics end
  local WHO = GL.QoL.WHO
  Set.topics = {
    { id = "auction", name = "Auction house", icon = "INV_Misc_Coin_02", note = "Deals, prices and scans.",
      "Deals",
      { "alerts", "Tell me about big deals", "A line in chat after a scan when a deal makes at least this much.", data = true,
        num = { get = function() return math.floor((GL.settings.alertProfit or 10000) / 10000) end, set = function(n) GL.settings.alertProfit = n * 10000; dirty() end, unit = "gold" } },
      { "watchLive", "Price watch: keep looking", "While the auction house is open, looks up your watched items one by one.", btn = { "Watch list", away(function() UI:Show("watch") end) } },
      { "watchPopup", "Price watch: pop-up", "A window with a buy button when something is at your price. Off: a line in chat.", sub = true },
      { false, "Hide small deals", "Deals that make less than this stay out of the list.",
        num = { get = function() return math.floor((GL.settings.minProfit or 100) / 100) end, set = function(n) GL.settings.minProfit = n * 100; dirty() end, unit = "silver" } },
      "Prices",
      { "tooltips", "Prices in item tooltips", "What an item sells for, what it's worth to a vendor and disenchanted.", data = true },
      { false, "Auction prices from", function() local v = GL.settings.prices or "auto"
          return v == "tsm" and "TSM, ForeverPrices, Forever Flip or Auctionator when they have one." or v == "scan" and "Only your own scans."
            or "Your scan while it's fresh, then the newest there is: other players, TSM, Auctionator..." end,
        id = "prices", data = true, cycle = { "prices", { { "auto", "Auto" }, { "tsm", "Addons" }, { "scan", "My scans" } } }, after = function() GL.TSM:Forget(); dirty() end },
      { "sharePrices", "Share prices with players", function() return GL.Share.Status() end, data = true, after = function() GL.Share.Switch() end },
      { "shiftSearch", "Shift-click searches the auction house", "Shift-click an item in your bags or in chat. With a chat line open it's linked there, as always." },
      { "priceChat", "Answer price questions in chat", "When someone in your guild or group, or a whisper, says ?price Linen Cloth. Only one Gilded Ledger answers." },
      { false, "Price when I sell", function() return GL.settings.sellPrice == "cheapest" and "1 copper under the cheapest auction, always." or "1 copper under the first big stack, not under a few stragglers." end,
        id = "sellPrice", cycle = { "sellPrice", { { "wall", "Under the wall" }, { "cheapest", "Under cheapest" } } } },
      "Scans",
      { "fullAuto", "Full scan at the auction house", "Every auction, once in 15 minutes: exact kinds of gear, and real sales. Takes about a minute.", data = true },
      { false, "Items checked closely", "How many items a page-by-page scan looks at in detail (20 to 2000).",
        num = { get = function() return GL.settings.maxDeep end, set = function(n) GL.settings.maxDeep = math.max(20, math.min(n, 2000)); dirty() end, unit = "items" } },
      { false, "Background work", function() local v = GL.settings.perf; return v == "smooth" and "Least lag; scans and lists take longer." or v == "fast" and "Quickest results; can cost frames." or "A little work every frame." end,
        id = "perf", cycle = { "perf", { { "smooth", "Smooth" }, { "balanced", "Balanced" }, { "fast", "Fast" } } } },
    },
    { id = "look", name = "Look and feel", icon = "INV_Misc_Gem_Variety_01", note = "Themes, size and sounds.",
      "Theme",
      { false, "Theme", function() return "Now: " .. (Art.Theme().name or "?") .. "." end, btn = { "Themes...", away(function() UI:ToggleThemes() end) } },
      { "classTheme", "Match my class and spec", "Uses the theme of wherever your talent points are.", after = function(on)
          if on and Art.Season() and GL.settings.seasonal ~= false then GL.settings.seasonal = false; GL:Print("Holiday themes switched off so your class theme shows.") end
          Art.Apply() end },
      { "seasonal", "Holiday themes in their season", "Switches to the holiday's theme by itself, and back when it ends.", after = function() Art.Apply() end },
      { "effects", "Theme effects", "Snow, embers, bubbles, hearts, paw prints: whatever fits the theme.", after = function() Art.Apply() end },
      "Window",
      { "news", "What's new after an update", "A window with the changes, once per version.", btn = { "Show", away(function() GL.NewsWindow.Show() end) } },
      { false, "Window size", "60 to 140 percent.", num = { get = function() return math.floor((GL.settings.scale or 1) * 100 + 0.5) end, set = function(n) if n >= 60 and n <= 140 then UI.SetScale(n) end end, unit = "%" } },
      { "sound", "Window sounds", "Clicks and page turns in Gilded Ledger's windows." },
      { "minimapHide", "Minimap button", "Hidden, it's still /gl.", get = function() return not GL.settings.minimapHide end, set = function() UI:ToggleMinimap() end },
      { "askButton", "Assistant button on screen", "A round button that opens the assistant. Drag it anywhere; Shift-right-click hides it." },
      { "askButtonAnim", "Animated", "A slow glow, and a twinkle every few seconds.", sub = true },
      { false, "Experience bar", "Your XP, rested XP and XP waiting in finished quests.", btn = { "Set up...", away(function() UI:ToggleXP() end) } },
    },
    { id = "loot", name = "Loot & vendors", icon = "INV_Misc_Bag_10", note = "Looting, selling, repairs and your bags.",
      "Vendors",
      { "vendorUI", "My vendor window", "Buy 1, 5 or any amount, search the shelves, buy back. Off: the game's own window." },
      { "qRepair", "Repair at merchants", "Repairs everything when you talk to someone who can." },
      { "qGuildRepair", "Use guild funds when allowed", "Your own gold covers the rest.", sub = true },
      { "vendorWarn", "Tell me when I sell too cheap", "A line in chat when a vendor got something the auction house pays a lot more for." },
      { "qSellJunk", "Sell junk at merchants", "Grey items, and your junk list: Alt + right-click an item in your bags." },
      { "qRestock", "Restock at merchants", "Buys whatever is missing from this list." },
      { custom = "restock", title = "restock list", h = 62 },
      "Looting",
      { "qQuickLoot", "Loot everything at once", "When the game auto-loots, takes it all in one go." },
      { "usePawn", "Judge gear with Pawn", "Uses the Pawn addon's upgrades and stat weights when you have it. Off: Gilded Ledger's own.", after = function() GL.PawnLink.Forget(); if GL.LevelGear then GL.LevelGear.Forget() end end },
      { "lootRolls", "My Need / Greed window", "Says what the item means for you, suggests Need or Greed, and shows everyone's rolls.", btn = { "Show one", away(function() GL.LootRoll.Test() end) } },
      { "wishFlash", "Wish list: light up the screen", "Gold light round the edges when a wished item is up for a roll.", btn = { "Show me", away(function() GL.Wish.Test() end) } },
      { "wishSound", "Wish list: sound", "The raid warning sound, once." },
      { "qLootFeed", "Loot feed on screen", "What you pick up floats by, from this quality.", cycle = { "qLootQuality", QUALITY } },
      { "qLootMoney", "Money too", "Coins in the loot feed.", sub = true },
      { "qLootSkills", "Skill-ups too", "Skill points in the loot feed.", sub = true },
      "Bags",
      { "qBagsFull", "Help when my bags are full", "Shows the cheapest thing in your bags with a button to throw it away. Never quest items or profession tools." },
      { "qBagSlots", "Free slots on the bag button", "The number of empty slots, on your backpack." },
      { "qBagGlow", "Glow on quest items and tools", "Quest items glow gold, gathering tools green." },
      { "qLeftovers", "Mark leftover quest items", "Quest items whose quests are all done. Tools lists them." },
      { "qAmmoCount", "All ammo on the quiver", "Counts every arrow or bullet in your bags, not just the quiver." },
      { false, "When I get a lockbox", "A small button with the count, the window by itself, or nothing.", mode = "pick", btn = { "Open", function() GL.Actions.Pick:Toggle() end } },
      { false, "When I get something to disenchant", "The same choice for gear you can disenchant.", mode = "de", btn = { "Open", function() GL.Actions.Disenchant:Toggle() end } },
    },
    { id = "quests", name = "Quests & NPCs", icon = "INV_Misc_Note_01", note = "Accepting, handing in and finding things. Hold Shift to pause.",
      "Quests",
      { "qAccept", "Accept quests", "Not grey (trivial) or repeatable ones." },
      { "qTurnIn", "Turn in quests", "Not when you choose a reward, nor quests that take battleground marks." },
      { "qShiftOnly", "Only while holding Shift", "Turns it round: nothing happens unless Shift is down.", sub = true },
      { "qRewardCoin", "Coin on the best-selling reward", "Marks the reward a vendor pays most for." },
      { "qQuestXP", "Quest XP on the experience bar", "XP waiting in finished quests, on Gilded Ledger's bar." },
      "Finding things",
      { "questGlow", "Quest glow", "Marks what your quests need: objects, corpses with your item and mobs.", btn = { "Looks...", away(function() GL.QuestGlowUI.Show() end) } },
      { "hideNpcIcons", "No extra bars and icons over NPCs", "The health bar and small icon the game puts on whoever is in front of you.", sub = true, after = function() GL.NodeGlow.Apply() end },
      { "qQuestMarks", "Quest marks on nameplates", "A sword on mobs to kill, a bag on mobs that drop what you need." },
      { "qQuestMarksMine", "Only my own objectives", "Leaves out your group's.", sub = true },
      { "rareAlert", "Rare monsters nearby", "A sound and a small window with the arrow to it. Once per creature." },
      { "rareSound", "With a sound", "The raid warning sound.", sub = true },
      { "bodyArrow", "Arrow back to my body", "When you've released, the arrow shows the way to your body and then goes back to what it was." },
      { "dungeonRun", "Dungeon run window", "In a dungeon: the time, bosses down, what you looted and your best run.", after = function() GL.DungeonRun.hidden = nil; GL.DungeonRun.Show() end },
      { "qSparkles", "Quest loot sparkles", "The game's own glow on lootable quest items." },
      "Dungeons",
      { "prepWindow", "Dungeon quest window", "While you get ready for a dungeon (Dungeons > Get ready): its quests and what's next.", after = function() GL.Prep:Changed(true) end },
      { "prepTravel", "Flights and ships on the way", "The arrow takes you by the flight paths you know, ships, zeppelins and the tram when that's quicker than walking: box runs, dungeon quests, trainers, everything.", after = function() GL.Way.Forget(); GL.Prep:Changed(true); arrow() end },
      { "prepHearth", "Hearthstone on the way", "It also says when your hearthstone is the quickest way (only when it saves two minutes or more).", after = function() GL.Way.Forget(); GL.Prep:Changed(true); arrow() end },
      "Class quests",
      { "classQuestTracker", "Class quest tracker", "A small window with your next step.", after = function() GL.ClassQuests.RefreshWindow() end },
      { "classQuestAuto", "Track chains by themselves", "When you reach the level they start at.", sub = true, after = function() GL.ClassQuests:Changed(true) end },
      { "classQuestChat", "Say the next step in chat", "When you finish a step.", sub = true },
      "Skip the talk",
      { "qFlightMap", "Straight to the flight map", "Skips the flight master's greeting." },
      { "qSkipVendor", "Vendors", "Only when selling is all they offer and they have no quests for you." },
      { "qSkipBank", "Bankers", "Straight to the bank." },
      { "qSkipTrainer", "Trainers", "Straight to training." },
      { "qSkipOther", "Other services", "Stable masters, auctioneers, battlemasters and tabards." },
    },
    { id = "tips", name = "Tooltips", icon = "INV_Misc_Spyglass_02", note = "What shows when you point at something.",
      "Items",
      { "qTipDrops", "Who drops it", "From Questie's data, when Questie is installed." },
      { "qTipUpgrade", "Upgrade or not", "Gear you can wear, scored for your role against what you have on." },
      { "qTipBis", "Best-in-slot lists", "\"BiS Fury pre-raid\" or \"#3 for Arms T1\", for your class." },
      { "qTipOwners", "Who on my account has it", "Every character's bags and bank." },
      { "qTipKnown", "Who on my account knows a recipe", "And who could learn it." },
      { "qTipSource", "Where to get a reagent", "The nearest vendor on your side, or what it comes from." },
      { "qShortStats", "Short green stats", "\"+1% Hit\" instead of the whole sentence." },
      { "qCompareShift", "Compare only with Shift", "Your own gear shows beside an item only while Shift is down." },
      { "qHideAppearance", "Hide \"appearance not collected\"", "Takes that line out." },
      "Creatures and nodes",
      { "qTipTarget", "A unit's target", "Who they're looking at." },
      { "qTipMobUpgrades", "Upgrades they drop or sell", "What beats your gear, with the dungeon drop chance." },
      { "nodeTips", "Skill a node needs", "On herbs and ore veins.", data = true },
      "Place",
      { "qTipMouse", "Tooltip at the mouse", "Instead of the corner of the screen." },
      { "qTipMouseCombat", "Also in combat", "Off: back to the corner while you fight.", sub = true },
    },
    { id = "gear", name = "Gear upgrades", icon = "INV_Sword_27", note = "Spotting and hunting better gear.",
      { "qGearArrows", "Arrows on the character sheet", "A green arrow on a slot with an upgrade for your level. Alt-click the slot for the list." },
      { "qGearToast", "Tell me when an upgrade lands", "A card with an Equip button, for loot, rewards and purchases." },
      "Gear hunts",
      { "arrow", "Arrow to what I'm hunting", "Points the way to the next step.", after = arrow, data = true },
      { "mapPin", "Pin on the world map", "One for each step.", after = function(on) if not on then GL.Nav.Unpin() end; arrow() end, data = true },
      { "tomtom", "Use TomTom's arrow instead", "When TomTom is installed.", after = function() GL.Nav.Unpin(); arrow() end, data = true },
    },
    { id = "social", name = "Social & chat", icon = "INV_Letter_15", note = "Friends, groups, guild and trade chat.",
      "Players",
      { "qInvite", "Accept group invites", "From these people only.", cycle = { "qInviteWho", WHO } },
      { "qKeyword", "Invite on whisper", "When one of these people whispers the keyword.", cycle = { "qKeywordWho", WHO }, word = "qKeywordText" },
      { "qDuels", "Decline duels", "Except from these people.", cycle = { "qDuelWho", DUEL } },
      { "qThanks", "Thank players for long buffs", "A /thank to players outside your group who buff you for over 2 minutes." },
      { "gfAlerts", "Tell me about groups I fit", "A line in chat when a group wants your role for something you're after." },
      "Trade chat",
      { "tradeBoard", "Keep the trade board", "Every WTS and WTB in one list (More > Trade board)." },
      { "tradeAlerts", "Tell me about customers", "Someone wants something one of your characters can craft.", sub = true },
      "Guild",
      { "qGuildMap", "Share my spot on the map", "With guild members who use Gilded Ledger. Off: you neither send nor see." },
      { "qGuildAttune", "Share my attunements", "You see how far along each other are (World > Attunements)." },
      "Chat windows",
      { "qChatArrows", "Arrow keys for history", "Up and down go through what you sent, no Alt needed." },
      { "qCopyChat", "Copy button", "On every chat window." },
      { false, "Chat font size", "0 leaves the game's own.", num = { key = "qChatFont", lo = 0, hi = 30, unit = "" } },
    },
    { id = "remind", name = "Buff reminders", icon = "INV_Potion_32", note = "A row of icons for what's missing or running out.",
      { "remind", "Buff reminders", "Click an icon to cast, drink, eat or apply it. Away during fights.", after = reminders, btn = { "Show one", away(function() GL.Remind.Test() end) } },
      "What to watch",
      { "remindClass", "My class", "Buffs, forms, pets, poisons, imbues, stones and oils.", after = reminders },
      { "remindFood", "Food and elixirs", "The best you carry for your spec. Flasks only in dungeons and raids.", after = reminders },
      { "remindAsk", "Buffs from my group", "When someone there can give it; the click asks them.", after = reminders },
      { "remindGroup", "What my group is missing", "On a ready check; the click tells the group.", after = reminders },
      "Where",
      { "remindWorld", "Out in the world", "Questing and travelling; quiet while you're mounted.", after = reminders },
      { "remindDungeon", "In dungeons, raids and battlegrounds", "Between fights. Flasks count here too.", after = reminders },
      { "remindCity", "In cities and inns", "Anywhere you rest.", after = reminders },
      { "remindReady", "On ready checks", "Wherever you are, also what you set to \"not now\".", after = reminders },
      "How",
      { false, "Show a buff when it has", "Short buffs (10 minutes or less) show in their last half minute.", cycle = { "remindLow", { { 60, "1 min" }, { 120, "2 min" }, { 300, "5 min" }, { 600, "10 min" } } }, id = "remindLow", after = reminders },
      { false, "Icon size", "Of the row on your screen.", cycle = { "remindSize", { { "small", "Small" }, { "medium", "Medium" }, { "large", "Large" } } }, id = "remindSize", after = reminders },
      { false, "Where it sits", "Shows an example row for you to drag anywhere.", btn = { "Move it", away(function() GL.Remind.Move() end) } },
      { "remindLock", "Lock it in place", "Dragging an icon does nothing.", sub = true, after = reminders },
      { false, "Hidden reminders", function() local n = GL.Remind.Hidden(); return n == 0 and "None. Right-click an icon: not now. Shift-right-click: never." or n .. " hidden." end, btn = { "Show again", function() GL.Remind.ShowAll(); UI:RefreshSettings() end } },
      { custom = "bufflist", title = "also remind me of", h = 62 },
    },
    { id = "buffs", name = "Buff players", icon = "Spell_Holy_WordFortitude", show = buffer, note = "The buff icon: the next player around you who needs one.",
      { "buffIcon", "Buff icon on screen", "Click it to buff the next player; right-click it for the list.", after = buffs, btn = { "List", away(function() GL.Buffer:Show() end) } },
      { "buffFresh", "Fresh buffs for everyone", "Once nobody is missing one, goes round again so everyone's time starts over.", sub = true, after = buffs },
      { "buffStrangers", "Players outside my group too", "Only while the game's own friendly nameplates are on.", sub = true, after = buffs },
      { "buffSkipPvP", "Skip PvP-flagged players", "Buffing them would flag you.", sub = true, after = buffs },
      { "buffKingsFirst", "Kings first", "When you know it.", sub = true, after = buffs, show = function() return class() == "PALADIN" end },
    },
    { id = "map", name = "Map & travel", icon = "INV_Misc_Map_01", note = "World map icons, flights and the way there.",
      "On the world map",
      { "qMapPins", "Flight masters, dungeons, books", "Flight paths you lack are red. Click a dungeon for its page." },
      { "qMapTransitions", "Zone exits", "Where a zone meets the next; click one to open that map.", after = function() GL.MapPins.Refresh() end },
      { "qMapTransport", "Boats, zeppelins, tram", "Where they go and when the next one leaves.", after = function() GL.MapPins.Refresh() end },
      { "boatWindow", "Boat and zeppelin window", "Near a dock or tower: when the next one arrives and leaves.", after = function() GL.BoatWindow.closed = nil; GL.BoatWindow.Check() end },
      { "qMapSkyborne", "Skyborne spots", "Ley Lines (Alliance) or Elemental Convergences (Horde).", after = function() GL.MapPins.Refresh() end },
      { "qZoneLevels", "Level ranges", "The levels a zone is for." },
      { "qMapFog", "Unexplored areas", "Draws the parts you haven't been to, a little darker." },
      { "qMapFade", "Fade the map while moving", "To this much.", num = { key = "qMapFadeAlpha", lo = 10, hi = 100, unit = "%" } },
      "Travel",
      { "flightTimer", "Flight timer", "Time left while flying, and flight times on the flight map.", data = true },
      { "qFlightRemind", "Name flight paths I'm missing", "When you enter their zone." },
      { "bookAlerts", "Tell me when a library book is near", "One you haven't read yet." },
    },
    { id = "prof", name = "Professions", icon = "INV_Pick_02", note = "Crafting and fishing.",
      "Crafting",
      { "profCard", "Card under the profession window", "The recipe's cost, sale and profit, and what you're short on." },
      { "craftTimer", "Crafting countdown", "Time left while you craft several.", data = true },
      { "levelSafe", "Buy materials for bad luck", "Enough for 9 leveling runs in 10.", data = true, after = function() if UI.RefreshLevel then UI:RefreshLevel() end end },
      { "levelTips", "Leveling tips in chat", "When the cheapest skill-up changes." },
      { "shopWindow", "Shopping list window", "Opens when you add something to the list, and counts what you still need.", after = function() GL.ShopWindow.Refresh() end },
      { "trackerShown", "Item tracker window", "Counts what you're collecting. Alt-click an item to track it." },
      { "cdAlerts", "Tell me when a timed craft is ready", "Arcanite, Mooncloth, the Salt Shaker and the like, on every character." },
      { "cdPopup", "With a pop-up", "The craft and the character it's ready on. Off: only a line in chat.", sub = true, btn = { "Show one", away(function() GL.Cooldowns.Test() end) } },
      { "cdSound", "With a sound", "An alarm chime when the pop-up opens.", sub = true },
      "Fishing",
      { "fishBar", "Fishing bar when I hold a pole", "Cast and lure buttons, your skill and what the catch is worth.", after = function() GL.Fishing.Update() end },
      { "fishSound", "Louder splashes", "Effects up, music down while the bar is open; your volumes come back after.",
        get = function() return GL.Fishing.SoundMode() ~= "off" end, set = function(on) GL.settings.fishSound = on; GL.settings.fishSoundMode = on and "focus" or "off"; GL.Fishing.Update() end },
    },
    { id = "rogue", name = "Rogue", icon = "INV_Misc_Bag_11", show = rogue, note = "Pickpocketing and lockboxes.",
      "Pickpocketing",
      { "pickMarks", "Mark mobs I've picked", "A badge on their nameplate until their pockets fill up again.", after = marks,
        cycle = { "pickRefill", { { 5, "5 min" }, { 8, "8 min" }, { 10, "10 min" }, { 12, "12 min" }, { 15, "15 min" } } } },
      { "pickReady", "Coin on mobs I can pick", "And a cross on ones with no pockets.", sub = true, after = marks },
      { "pickRaidIcon", "Raid icon on picked mobs", "Your group sees it too.", sub = true },
      "Lockpicking run",
      { "lockTracker", "Box run window", "The next box and your skill, until 300.", after = function() GL.LockGuide.RefreshWindow() end },
      { "lockArrowAuto", "Start when I arrive", "The run starts by itself in your stop's zone." },
      { "lockBeacon", "Beacon over boxes", "A light on the box in front of you.", after = function() GL.NodeGlow.Apply() end, cycle = { "lockBeaconLook", { { "soft", "Soft" }, { "medium", "Medium" }, { "bright", "Bright" } } } },
    },
    { id = "alerts", name = "Warnings", icon = "INV_Misc_Bell_01", note = "Things worth knowing in time.",
      { "qDurability", "Low durability", "Warns when a piece of gear drops below this.", num = { key = "qDurabilityPct", lo = 1, hi = 99, unit = "%" } },
      { "qHideErrors", "Hide red error messages", "\"Not enough rage\", \"Out of range\". Full bags and the like still show." },
    },
    { id = "screen", name = "Game windows", icon = "INV_Misc_EngGizmos_20", note = "Changes to the game's own windows and screen.",
      { "qMoveWindows", "Move Blizzard windows", "Drag a window by its title; the place is remembered." },
      { "qResizeWindows", "Resize Blizzard windows", "Hold Ctrl and drag with the right mouse button." },
      { "qClassColors", "Class colours on health bars", "On the player, target and party frames." },
      { "qMaxZoom", "Further camera zoom", "As far out as the game allows." },
      { "qCollector", "Collect minimap buttons", "Other addons' buttons go into one bar behind a small button." },
      "If something's in the wrong place",
      { false, "Gilded Ledger's windows", "Puts every moved or resized one back.", btn = { "Put back", function() GL.Screen.ResetWindows() end } },
      { false, "Diagnostics", "A report to copy if something goes wrong.", btn = { "Run", function() GL.Diag:Run() end } },
    },
  }
  return Set.topics
end
local function shown(o) return not o.show or o.show() end

function Set.Value(it)
  if it.get then return it.get() and true or false end
  local v = GL.settings[it[1]]
  if v == nil then v = GL.defaults[it[1]] end
  return v and true or false
end
function Set.Flip(it)
  if not it[1] then return end
  if it.set then it.set(not it.get())
  else
    local on = not Set.Value(it)
    GL.settings[it[1]] = on
    local fn = watch(it[1]); if fn then pcall(fn, on) end
    if it.after then it.after(on) end
  end
  if it.data then GL:Fire("DATA_CHANGED") end
  UI:RefreshSettings()
end
function Set.Cycle(it)
  local key, options = it.cycle[1], it.cycle[2]
  local cur, nxt = GL.settings[key], options[1][1]
  for i, o in ipairs(options) do if o[1] == cur then nxt = (options[i + 1] or options[1])[1] end end
  GL.settings[key] = nxt
  local fn = watch(key); if fn then pcall(fn, nxt) end
  if it.after then it.after(Set.Value(it)) end
  if it.data then GL:Fire("DATA_CHANGED") end
  UI:RefreshSettings()
end
function Set.Number(it, v)
  local n, s = tonumber(v), it.num
  if not n then return end
  if s.set then return s.set(n) end
  GL.settings[s.key] = math.max(s.lo, math.min(s.hi, n))
  local fn = watch(s.key); if fn then pcall(fn, GL.settings[s.key]) end
end
-- how many of a topic's switches are on: on, of
function Set.Count(topic)
  local on, all = 0, 0
  for _, it in ipairs(topic) do if type(it) == "table" and it[1] and shown(it) then all = all + 1; if Set.Value(it) then on = on + 1 end end end
  return on, all
end
local function says(it) return type(it[3]) == "function" and it[3]() or it[3] or "" end
-- what the right side shows: { heading = text } and settings, for the open topic or the search
function Set.Lines(topicId, query)
  local out = {}
  query = query and query:lower():match("^%s*(.-)%s*$") or ""
  for _, t in ipairs(Set.Topics()) do
    if shown(t) and (query ~= "" or t.id == topicId) then
      local head, first, parent = nil, true, nil
      for _, it in ipairs(t) do
        if type(it) == "string" then head = it
        elseif shown(it) then
          if not it.sub and not it.custom then parent = it end
          if query == "" then
            if head then out[#out + 1] = { heading = head }; head = nil end
            out[#out + 1] = { it = it, parent = it.sub and parent }
          elseif not it.custom then
            local hay = (it[2] .. " " .. says(it) .. " " .. t.name):lower()
            local ok = true
            for w in query:gmatch("%S+") do if not hay:find(w, 1, true) then ok = false end end
            if ok then
              if first then out[#out + 1] = { heading = t.name }; first = false end
              out[#out + 1] = { it = it, found = true }
            end
          end
        end
      end
    end
  end
  return out
end

-- ------------------------------------------------------------------ the pieces
-- the switch: a pill whose knob sits right (filled with the theme's accent) when on
local function switch(parent)
  local s = CreateFrame("Frame", nil, parent); s:SetSize(38, 20)
  s.art = Art.round(s, "pill")
  s.knob = CreateFrame("Frame", nil, s); s.knob:SetSize(14, 14)
  s.knob.art = Art.round(s.knob, "pill")
  function s:Set(on)
    self.on = on
    self.art:Set(on and "pill_on" or "field")
    for _, t in ipairs(self.knob.art.fill.parts) do Art.tint(t, on and C.ink or C.muted) end
    for _, t in ipairs(self.knob.art.edge.parts) do Art.tint(t, on and C.ink or C.muted) end
    self.knob:ClearAllPoints(); self.knob:SetPoint(on and "RIGHT" or "LEFT", on and -3 or 3, 0)
  end
  return s
end

local function makeRow(p)
  local r = CreateFrame("Button", nil, p.view); r:SetSize(VIEW_W - 10, 44)
  r.hi = Art.image(r, "rowhi", "BORDER"); r.hi:SetAllPoints(); r.hi:SetBlendMode("ADD"); r.hi:Hide()
  r.switch = switch(r)
  r.title = text(r, 13, C.text); r.info = text(r, 11, C.muted); r.info:SetWordWrap(true)
  if r.info.SetJustifyV then r.info:SetJustifyV("TOP") end
  r.step = button(r, "", 112, 22, function() local it = r.it; if it.mode then GL.Actions.CycleMode(it.mode); UI:RefreshSettings() else Set.Cycle(it) end end)
  r.go = button(r, "", 80, 22, function() r.it.btn[2]() end)
  r.num = input(r, 58, "", function(v) Set.Number(r.it, v) end, true)
  r.unit = text(r, 11, C.muted); r.unit:SetWidth(36)
  r.word = input(r, 84, "keyword", function(v) GL.settings[r.it.word] = v end)
  r:SetScript("OnEnter", function(self) if self.it and self.it[1] then self.hi:Show() end end)
  r:SetScript("OnLeave", function(self) self.hi:Hide() end)
  r:SetScript("OnClick", function(self) if self.it and self.it[1] then Art.sound("click"); Set.Flip(self.it) end end)
  return r
end
local function controlsWidth(it)
  local w = 0
  if it.btn then w = w + 86 end
  if it.cycle or it.mode then w = w + 118 end
  if it.word then w = w + 90 end
  if it.num then w = w + 104 end
  return w
end
local function lineHeight(p, d)
  if d.heading then return 34 end
  if d.it.custom then return d.it.h end
  local room = VIEW_W - 10 - 56 - (d.it.sub and INDENT or 0) - controlsWidth(d.it) - 12
  p.measure:SetText(says(d.it))
  local n = math.max(1, math.ceil((p.measure:GetStringWidth() or 0) * 1.04 / room))
  return 32 + 13 * n, room
end
local function fillRow(r, d, h, room)
  local it = d.it
  r.it = it
  r:SetHeight(h - 2)
  local x = (it.sub and not d.found) and INDENT or 0
  local on = it[1] and Set.Value(it)
  r.switch:SetShown(it[1] and true or false)
  r.switch:ClearAllPoints(); r.switch:SetPoint("TOPLEFT", x + 6, -10)
  if it[1] then r.switch:Set(on) end
  r.title:ClearAllPoints(); r.title:SetPoint("TOPLEFT", x + 56, -6); r.title:SetText(it[2]); r.title:SetWidth(room)
  r.info:ClearAllPoints(); r.info:SetPoint("TOPLEFT", x + 56, -23); r.info:SetWidth(room); r.info:SetText(says(it))
  r:SetAlpha(d.parent and d.parent[1] and not Set.Value(d.parent) and 0.5 or 1) -- its main switch is off
  local right = -8
  local function put(f, show, w) f:SetShown(show and true or false); if show then f:ClearAllPoints(); f:SetPoint("RIGHT", r, "RIGHT", right, 0); right = right - w end end
  put(r.go, it.btn, 86); if it.btn then r.go.label:SetText(it.btn[1]) end
  put(r.step, it.cycle or it.mode, 118)
  if it.mode then r.step.label:SetText(GL.Actions.MODES[GL.Actions.Mode(it.mode)][1])
  elseif it.cycle then
    local cur, label = GL.settings[it.cycle[1]], it.cycle[2][1][2]
    for _, o in ipairs(it.cycle[2]) do if o[1] == cur then label = o[2] end end
    r.step.label:SetText(label)
  end
  put(r.word, it.word, 90); if it.word and not (r.word.HasFocus and r.word:HasFocus() == true) then r.word:SetText(GL.settings[it.word] or ""); r.word.hint:SetShown((GL.settings[it.word] or "") == "") end
  put(r.unit, it.num, 40); if it.num then r.unit:SetText(it.num.unit) end
  put(r.num, it.num, 64)
  if it.num and not (r.num.HasFocus and r.num:HasFocus() == true) then r.num:SetText(tostring(it.num.get and it.num.get() or GL.settings[it.num.key] or "")); r.num.hint:Hide() end
end

-- the two lists: items to restock, buffs to be reminded of
local function listRow(p, w1, hint1, w2, start, add, clear)
  local f = CreateFrame("Frame", nil, p.view); f:SetSize(VIEW_W - 10, 60)
  f.name = input(f, w1, hint1, function() end); f.name:SetPoint("TOPLEFT", 56, -2)
  f.n = input(f, w2, start, function() end, true); f.n:SetPoint("LEFT", f.name, "RIGHT", 6, 0)
  f.add = button(f, "Add", 60, 24, function() add(f) end); f.add:SetPoint("LEFT", f.n, "RIGHT", 6, 0)
  f.clear = button(f, "Clear", 60, 24, function() if not f.armed then f.armed = true else f.armed = false; clear() end; UI:RefreshSettings() end); f.clear:SetPoint("LEFT", f.add, "RIGHT", 6, 0)
  f.list = text(f, 11, C.text); f.list:SetPoint("TOPLEFT", 58, -34); f.list:SetWidth(VIEW_W - 80); f.list:SetWordWrap(true)
  return f
end
local function restockRow(p)
  local Q = GL.QoL
  local f = listRow(p, 220, "Shift-click an item, or its name", 48, "20", function(f)
    local v = f.name:GetText() or ""
    local id = tonumber(v:match("item:(%d+)")) or tonumber(v)
    if not id and v ~= "" then local _, link = GL.ItemInfo(v); id = link and tonumber(link:match("item:(%d+)")) end
    if id then Q.SetRestock(id, tonumber(f.n:GetText()) or 20); f.name:SetText(""); UI:RefreshSettings()
    else GL:Print("Shift-click an item into the box, or type its exact name.") end
  end, function() for id in pairs(Q.RestockList()) do Q.SetRestock(id, nil) end end)
  function f:Refresh()
    local rs = {}
    for id, n in pairs(Q.RestockList()) do rs[#rs + 1] = ("%s x%d"):format(GL.ItemName(id), n) end
    table.sort(rs)
    self.list:SetText(#rs > 0 and table.concat(rs, ",  ") or "|cffb39e7dNothing on the list yet.|r")
  end
  return f
end
local function buffRow(p)
  local f = listRow(p, 220, "Buff name, e.g. Demon Skin", 48, "60", function(f)
    local name = (f.name:GetText() or ""):match("^%s*(.-)%s*$"):gsub("|c%x+|Hspell.-|h%[(.-)%]|h|r", "%1")
    if name ~= "" then GL.Screen.BuffList()[name] = tonumber(f.n:GetText()) or 60; f.name:SetText(""); UI:RefreshSettings(); GL.Remind.Changed()
    else GL:Print("Type the buff's name, e.g. Demon Skin.") end
  end, function() wipe(GL.Screen.BuffList()); GL.Remind.Changed() end)
  function f:Refresh()
    local bf = {}
    for name, sec in pairs(GL.Screen.BuffList()) do bf[#bf + 1] = ("%s (%d s left)"):format(name, sec) end
    table.sort(bf)
    self.list:SetText(#bf > 0 and table.concat(bf, ",  ") or "|cffb39e7dNothing on the list yet. The number is how many seconds before it runs out.|r")
  end
  return f
end

-- ------------------------------------------------------------------ the window
local function build()
  local main = UI.frame
  local shade = CreateFrame("Frame", nil, main)
  shade:SetPoint("TOPLEFT", 1, -55); shade:SetPoint("BOTTOMRIGHT", -1, 1)
  shade:SetFrameLevel(main:GetFrameLevel() + 40); shade:EnableMouse(true); shade:EnableMouseWheel(true)
  shade:SetScript("OnMouseWheel", function() end)
  local dim = shade:CreateTexture(nil, "BACKGROUND"); dim:SetAllPoints(); dim:SetColorTexture(0, 0, 0, 0.7)
  local p = box(shade, W, H, "window"); p:SetPoint("CENTER")
  p.shade = shade
  local title = text(p, 20, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); title:SetPoint("TOPLEFT", 24, -16); title:SetText("Settings")
  local done = button(p, "Done", 70, 26, function() shade:Hide() end); done:SetPoint("TOPRIGHT", -20, -16)
  p.search = input(p, 230, "Search all settings...", function(v) p.query, p.offset = v, 0; UI:RefreshSettings() end)
  p.search:SetPoint("TOPRIGHT", -100, -16)
  -- the topics
  p.nav = {}
  for i = 1, #Set.Topics() do
    local n = CreateFrame("Button", nil, p); n:SetSize(NAV_W, NAV_H - 2); n:SetPoint("TOPLEFT", 16, -56 - (i - 1) * (NAV_H + 9))
    n.bg = box(n, NAV_W, NAV_H - 2, "open"); n.bg:SetPoint("TOPLEFT"); n.bg:SetFrameLevel(n:GetFrameLevel())
    n.hi = Art.image(n, "rowhi", "BORDER"); n.hi:SetAllPoints(); n.hi:SetBlendMode("ADD"); n.hi:Hide()
    n.top = CreateFrame("Frame", nil, n); n.top:SetAllPoints(); n.top:SetFrameLevel(n:GetFrameLevel() + 2)
    n.icon = icon(n.top, 20); n.icon:SetPoint("LEFT", 10, 0)
    n.name = text(n.top, 13, C.text); n.name:SetPoint("LEFT", 40, 0); n.name:SetWidth(118)
    n.count = text(n.top, 11, C.muted, "RIGHT"); n.count:SetPoint("RIGHT", -10, 0); n.count:SetWidth(44)
    n:SetScript("OnEnter", function(self) self.hi:Show() end); n:SetScript("OnLeave", function(self) self.hi:Hide() end)
    n:SetScript("OnClick", function(self) Art.sound("click"); UI:OpenTopic(self.topic.id) end)
    p.nav[i] = n
  end
  local line = tex(p, C.edge); line:SetPoint("TOPLEFT", 232, -56); line:SetSize(1, H - 76)
  -- the open topic
  p.icon = icon(p, 32); p.icon:SetPoint("TOPLEFT", X0 + 6, -60)
  p.head = text(p, 18, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); p.head:SetPoint("TOPLEFT", X0 + 50, -58)
  p.note = text(p, 11, C.muted); p.note:SetPoint("TOPLEFT", X0 + 50, -80); p.note:SetWidth(560)
  p.view = CreateFrame("Frame", nil, p); p.view:SetPoint("TOPLEFT", X0, TOP); p.view:SetSize(VIEW_W, VIEW_H)
  p.view:EnableMouseWheel(true)
  p.view:SetScript("OnMouseWheel", function(_, d) p.offset = (p.offset or 0) - d * 2; UI:RefreshSettings() end)
  p.measure = text(p, 11, C.muted); p.measure:Hide()
  p.none = text(p.view, 12, C.muted); p.none:SetPoint("TOPLEFT", 8, -12)
  p.track = tex(p.view, { 0, 0, 0, 0.55 }); p.track:SetPoint("TOPRIGHT"); p.track:SetSize(6, VIEW_H)
  p.thumb = kit.tex(p.view, C.gold, "OVERLAY"); p.thumb:SetWidth(6)
  p.rows, p.heads, p.custom = {}, {}, {}
  p.offset, p.topic = 0, "auction"
  UI.settingsPanel = p
  UI.helpersPanel = p -- (Helpers is part of Settings since 2.73.0)
  return p
end
local BUILD = { restock = restockRow, bufflist = buffRow }

function UI:RefreshSettings()
  local p = self.settingsPanel
  if not p then return end
  local searching = (p.query or ""):match("%S")
  local open, i = nil, 0
  for _, t in ipairs(Set.Topics()) do
    if shown(t) then
      i = i + 1
      if t.id == p.topic then open = t end
      local n = p.nav[i]
      n.topic = t; n:Show()
      n.icon:SetTexture("Interface\\Icons\\" .. t.icon); n.name:SetText(t.name)
      local on, all = Set.Count(t); n.count:SetText(all > 0 and ("%d/%d"):format(on, all) or "")
      local act = t.id == p.topic and not searching
      n.active = act; n.bg:SetShown(act)
      n.name:SetTextColor(unpack(act and C.gold or C.text))
    end
  end
  for k = i + 1, #p.nav do p.nav[k]:Hide() end
  if not open then open = Set.Topics()[1]; p.topic = open.id end
  p.icon:SetTexture("Interface\\Icons\\" .. (searching and "INV_Misc_Spyglass_03" or open.icon))
  p.head:SetText(searching and "Search" or open.name)
  local lines = Set.Lines(p.topic, p.query)
  local found = 0; for _, d in ipairs(lines) do if d.it then found = found + 1 end end
  p.note:SetText(searching and ("%d setting%s found"):format(found, found == 1 and "" or "s") or open.note)
  p.none:SetText(#lines == 0 and "Nothing by that name. Try another word." or "")
  -- the furthest it can scroll: where the last lines just fill the view
  local hs, total = {}, 0
  for k, d in ipairs(lines) do local h, room = lineHeight(p, d); hs[k] = { h, room }; total = total + h end
  local last, sum = #lines, 0
  while last > 0 and sum + hs[last][1] <= VIEW_H do sum = sum + hs[last][1]; last = last - 1 end
  p.last = last
  p.offset = math.max(0, math.min(p.offset or 0, last))
  local y, nr, nh, usedCustom, above, seen = 0, 0, 0, {}, 0, 0
  for k, d in ipairs(lines) do
    local h, room = hs[k][1], hs[k][2]
    if k <= p.offset then above = above + h
    elseif y + h > VIEW_H then break
    else
      if d.heading then
        nh = nh + 1
        local hd = p.heads[nh]
        if not hd then
          hd = { t = text(p.view, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"), l = tex(p.view, C.edge) }
          hd.l:SetHeight(1); p.heads[nh] = hd
        end
        hd.t:ClearAllPoints(); hd.t:SetPoint("TOPLEFT", 6, -y - 11); hd.t:SetText(d.heading); hd.t:Show()
        hd.l:ClearAllPoints(); hd.l:SetPoint("LEFT", hd.t, "RIGHT", 10, 0)
        hd.l:SetWidth(math.max(20, VIEW_W - 34 - (hd.t:GetStringWidth() or 0))); hd.l:Show()
      elseif d.it.custom then
        local f = p.custom[d.it.custom]
        if not f then f = BUILD[d.it.custom](p); p.custom[d.it.custom] = f end
        usedCustom[d.it.custom] = true
        f:ClearAllPoints(); f:SetPoint("TOPLEFT", 0, -y); f:Show(); f:Refresh()
        f.clear.label:SetText(f.armed and "Sure?" or "Clear")
      else
        nr = nr + 1
        local r = p.rows[nr]
        if not r then r = makeRow(p); p.rows[nr] = r end
        -- a box you were typing in must not carry its text over to another setting
        if r.it ~= d.it then r.num:ClearFocus(); r.word:ClearFocus() end
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:Show()
        fillRow(r, d, h, room)
      end
      y = y + h; seen = seen + h
    end
  end
  for k = nr + 1, #p.rows do p.rows[k]:Hide(); p.rows[k].it = nil end
  for k = nh + 1, #p.heads do p.heads[k].t:Hide(); p.heads[k].l:Hide() end
  for k, f in pairs(p.custom) do if not usedCustom[k] then f:Hide(); f.armed = false end end
  local scrolls = last > 0
  p.track:SetShown(scrolls); p.thumb:SetShown(scrolls)
  if scrolls then
    local th = math.max(30, VIEW_H * VIEW_H / total)
    p.thumb:SetHeight(th); p.thumb:ClearAllPoints(); p.thumb:SetPoint("TOPRIGHT", 0, -(VIEW_H - th) * p.offset / last)
  end
end
UI.RefreshHelpers = UI.RefreshSettings

function UI:OpenTopic(id)
  local p = self.settingsPanel or build()
  p.topic, p.query, p.offset = id, "", 0
  p.search:SetText(""); p.search.hint:Show(); p.search:ClearFocus()
  self:RefreshSettings()
end
local function open(self, id)
  local p = self.settingsPanel or build()
  if p.shade:IsShown() and p.opened then p.shade:Hide() return end
  p.opened = true
  if GL.Buy.panel then GL.Buy:Close() end
  if self.themePanel then self.themePanel.shade:Hide() end
  p.shade:Show()
  self:OpenTopic(id or p.topic)
end
function UI:ToggleSettings() open(self) end
function UI:ToggleHelpers() open(self, "loot") end

GL:On("THEME_CHANGED", function() local p = UI.settingsPanel; if p and p.shade:IsShown() then UI:RefreshSettings() end end)
-- shift-clicking an item or spell while the restock or buff box has focus puts its link there
GL:On("READY", function()
  GL.OnLinkClick(function(link)
    local p = UI.settingsPanel
    if not (p and p.shade:IsShown()) then return end
    for _, f in pairs(p.custom) do if f:IsShown() and f.name:HasFocus() then f.name:SetText(link); f.name.hint:Hide(); UI.linkTaken = GetTime() end end
  end)
end)
