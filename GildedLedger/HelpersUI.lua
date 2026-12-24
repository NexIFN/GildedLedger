-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Helpers panel: every everyday helper with its switch, in three columns, plus the restock and buff lists.
local _, GL = ...
local UI = GL.UI
local Q = GL.QoL
local kit = UI.kit
local C, box, text, button, input, check = kit.C, kit.box, kit.text, kit.button, kit.input, kit.check

local COLS = { 24, 316, 608 }
local QUALITY = { { 0, "Grey and up" }, { 1, "White and up" }, { 2, "Green and up" }, { 3, "Blue and up" }, { 4, "Purple only" } }

local function build()
  local main = UI.frame
  local shade = CreateFrame("Frame", nil, main)
  shade:SetPoint("TOPLEFT", 1, -55); shade:SetPoint("BOTTOMRIGHT", -1, 1)
  shade:SetFrameLevel(main:GetFrameLevel() + 40); shade:EnableMouse(true); shade:EnableMouseWheel(true)
  shade:SetScript("OnMouseWheel", function() end)
  local dim = shade:CreateTexture(nil, "BACKGROUND"); dim:SetAllPoints(); dim:SetColorTexture(0, 0, 0, 0.7)
  local p = box(shade, 900, 640, "window"); p:SetPoint("CENTER")
  local title = text(p, 20, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); title:SetPoint("TOPLEFT", 24, -16); title:SetText("Helpers")
  local sub = text(p, 11, C.muted); sub:SetPoint("TOPLEFT", 120, -22); sub:SetWidth(600)
  sub:SetText("Chores done for you. Hold Shift to pause the automations.")
  sub:SetWidth(380)
  local done = button(p, "Done", 70, 26, function() shade:Hide() end); done:SetPoint("TOPRIGHT", -20, -16)
  local tabs = {}
  local function showPage(n)
    p.page1:SetShown(n == 1); p.page2:SetShown(n == 2)
    tabs[1]:SetActive(n == 1); tabs[2]:SetActive(n == 2)
  end
  tabs[1] = button(p, "Everyday", 96, 24, function() showPage(1) end); tabs[1]:SetPoint("TOPRIGHT", -258, -17)
  tabs[2] = button(p, "Professions & more", 150, 24, function() showPage(2) end); tabs[2]:SetPoint("LEFT", tabs[1], "RIGHT", 6, 0)
  p.showPage, p.tabs = showPage, tabs
  p.checks, p.cycles, p.inputs = {}, {}, {}
  -- two pages of switches, picked by the buttons in the title bar
  local page1 = CreateFrame("Frame", nil, p); page1:SetAllPoints(p)
  local page2 = CreateFrame("Frame", nil, p); page2:SetAllPoints(p); page2:Hide()
  p.page1, p.page2 = page1, page2
  local host = page1
  local col, y = 1, -56
  local function at(c, top) col, y = c, top end
  local function heading(label)
    local h = text(host, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); h:SetPoint("TOPLEFT", COLS[col], y); h:SetText(label)
    y = y - 24
  end
  local function tick(label, key, indent, tip)
    local c = check(host, label, key, function() local fn = Q.watch[key]; if fn then pcall(fn, GL.settings[key]) end end)
    c:SetWidth(270 - (indent or 0)); c:SetPoint("TOPLEFT", COLS[col] + 4 + (indent or 0), y)
    if tip then
      c:HookScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(tip, 1, 1, 1, true); GameTooltip:Show() end)
      c:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    p.checks[#p.checks + 1] = c
    y = y - 21
    return c
  end
  -- a small button beside the last tick that steps through choices
  local function cycle(key, options, x, w)
    local b = button(host, "", w or 104, 20, function(self)
      local cur, nextOne = GL.settings[key], options[1][1]
      for i, o in ipairs(options) do if o[1] == cur then nextOne = (options[i + 1] or options[1])[1] end end
      GL.settings[key] = nextOne
      local fn = Q.watch[key]; if fn then pcall(fn, nextOne) end
      UI:RefreshHelpers()
    end)
    b:SetPoint("TOPLEFT", COLS[col] + x, y + 23)
    b:SetFrameLevel(b:GetFrameLevel() + 3) -- above the tick beside it, so a click on the button is the button's
    b.key, b.options = key, options
    p.cycles[#p.cycles + 1] = b
    return b
  end
  local function number(key, x, w, lo, hi, unit)
    local e = input(host, w or 40, "", function(v)
      local n = tonumber(v)
      if n then GL.settings[key] = math.max(lo, math.min(hi, n)); local fn = Q.watch[key]; if fn then pcall(fn, GL.settings[key]) end end
    end, true)
    e:SetPoint("TOPLEFT", COLS[col] + x, y + 25)
    e:SetFrameLevel(e:GetFrameLevel() + 3)
    local pct = text(host, 11, C.muted); pct:SetPoint("LEFT", e, "RIGHT", 4, 0); pct:SetText(unit or "%")
    e.key = key
    p.inputs[#p.inputs + 1] = e
    return e
  end

  -- column 1 ---------------------------------------------------------------
  at(1, -56)
  heading("Merchants and loot")
  tick("Loot everything at once", "qQuickLoot", 0, "When the game auto-loots, take it all in one go. Your auto-loot key still opens the loot window.")
  tick("Repair at merchants", "qRepair")
  tick("Use guild funds when allowed", "qGuildRepair", 16)
  tick("Sell junk at merchants", "qSellJunk", 0, "Grey items, and anything you put on your junk list: Alt + right-click an item in your bags.")
  tick("Restock at merchants", "qRestock", 0, "Buys what's missing from your restock list (in the third column).")
  tick("Loot feed on screen", "qLootFeed")
  cycle("qLootQuality", QUALITY, 160, 100)
  tick("Money in the loot feed", "qLootMoney", 16)
  tick("Skill-ups in the loot feed", "qLootSkills", 16)
  tick("Help when my bags are full", "qBagsFull", 0, "Shows the cheapest thing in your bags with its icon; the arrows (or the mouse wheel) go through the next-cheapest. A button throws it away and, with loot still open, picks up what didn't fit. Never quest items or profession tools (mining pick, skinning knife, fishing pole ...).")
  tick("Free slots on the bag button", "qBagSlots")
  y = y - 8
  heading("Quests and NPCs")
  tick("Accept quests", "qAccept", 0, "Not grey (trivial) or repeatable quests.")
  tick("Turn in quests", "qTurnIn", 0, "Not when you choose a reward, nor quests that take battleground marks.")
  tick("Only while holding Shift", "qShiftOnly", 16)
  tick("Straight to the flight map", "qFlightMap")
  tick("Skip the talk: vendors", "qSkipVendor", 0, "Only when that's all the NPC offers and they have no quests for you.")
  tick("Skip the talk: bankers", "qSkipBank")
  tick("Skip the talk: trainers", "qSkipTrainer")
  tick("Skip the talk: other services", "qSkipOther")
  tick("Coin on the reward that sells best", "qRewardCoin")
  tick("Quest XP on the experience bar", "qQuestXP", 0, "XP waiting in finished quests, on Gilded Ledger's experience bar (Settings > Experience bar).")

  -- column 2 ---------------------------------------------------------------
  at(2, -56)
  heading("Social")
  tick("Accept group invites from", "qInvite"); cycle("qInviteWho", Q.WHO, 176)
  tick("Invite on whisper from", "qKeyword"); cycle("qKeywordWho", Q.WHO, 176)
  local kwLabel = text(host, 11, C.muted); kwLabel:SetPoint("TOPLEFT", COLS[col] + 20, y - 3); kwLabel:SetText("Keyword")
  local kw = input(host, 90, "inv", function(v) GL.settings.qKeywordText = v end)
  kw:SetPoint("TOPLEFT", COLS[col] + 80, y + 2); p.keyword = kw
  y = y - 24
  tick("Decline duels, except from", "qDuels"); cycle("qDuelWho", { { "friendsguild", "Friends & guild" }, { "friends", "Friends" }, { "guild", "Guild" }, { "off", "No one" } }, 176)
  tick("Thank players for long buffs", "qThanks", 0, "A /thank to players outside your group who buff you for more than 2 minutes.")
  y = y - 8
  heading("Warnings")
  tick("Durability warning below", "qDurability"); number("qDurabilityPct", 176, 40, 1, 99)
  tick("Hide red error messages", "qHideErrors", 0, "\"Not enough rage\", \"Out of range\" and the like. Full bags and the like still show.")
  tick("Buff reminder", "qBuffs", 0, "Your buffs from the list in the third column: a card when one runs low; click it to cast again.")
  tick("Also in cities and inns", "qBuffsInCities", 16)
  tick("Further camera zoom", "qMaxZoom")
  y = y - 8
  heading("Tooltips")
  tick("Who drops an item (Questie)", "qTipDrops")
  tick("Upgrade or not, for your role", "qTipUpgrade", 0, "Gear you can wear, scored for the role picked on Gear > Best in slot, against what you wear.")
  tick("Who on your account knows a recipe", "qTipKnown")
  tick("A unit's target", "qTipTarget")
  tick("Tooltip at the mouse", "qTipMouse")
  tick("Also in combat", "qTipMouseCombat", 16)
  tick("Hide \"appearance not collected\"", "qHideAppearance")
  tick("Skill a node needs", "nodeTips")

  -- column 3 ---------------------------------------------------------------
  at(3, -56)
  heading("Screen and map")
  tick("Arrow keys for chat history", "qChatArrows", 0, "Up and down go through what you sent, no Alt needed.")
  tick("Copy button on chat windows", "qCopyChat")
  tick("Move Blizzard windows", "qMoveWindows", 0, "Drag a window by its title; where you put it is remembered.")
  tick("Class colours on health bars", "qClassColors")
  tick("Fade the map while moving, to", "qMapFade"); number("qMapFadeAlpha", 206, 40, 10, 100)
  tick("Name flight paths I haven't learned", "qFlightRemind", 0, "When you enter their zone. Home > Tools > Nearest flight path points the arrow at the nearest one.")
  tick("Assistant button on screen", "askButton", 0, "A round button that opens the assistant. Drag it anywhere; Shift-right-click hides it.")
  tick("Animated", "askButtonAnim", 16, "A slow glow and a twinkle on its sparkles every few seconds.")
  tick("Collect minimap buttons", "qCollector", 0, "Other addons' minimap buttons go into one bar behind a small button you can move.")
  tick("Quest marks on nameplates", "qQuestMarks", 0, "A sword on mobs to kill, a bag on mobs that drop what you need, with your progress.")
  tick("Only my own objectives", "qQuestMarksMine", 16)
  tick("Glow on quest objects and mobs", "questGlow", 0, "Quest objects in front of you, corpses with a quest item you need and quest mobs get the node glow's look in gold, with your progress (\"Candle - 2/8\"). Looks: the Looks button beside the node glow.")
  tick("Crafting countdown", "craftTimer")
  tick("Map: flight masters, dungeons, books", "qMapPins", 0, "Icons on the world map; flight paths you lack are red. Click a dungeon for its page.")
  tick("Map: the zone's level range", "qZoneLevels")
  tick("Share my spot with my guild's map", "qGuildMap", 0, "Gilded Ledger users in your guild see each other on the world map. Off: you neither send nor see.")
  y = y - 8
  heading("Restock list")
  local rsItem = input(host, 150, "", function() end); rsItem:SetPoint("TOPLEFT", COLS[col] + 4, y)
  local rsN = input(host, 40, "20", function() end, true); rsN:SetPoint("TOPLEFT", COLS[col] + 160, y)
  local rsAdd = button(host, "Add", 60, 22, function()
    local v = rsItem:GetText() or ""
    local id = tonumber(v:match("item:(%d+)")) or tonumber(v)
    if not id and v ~= "" then
      local _, link = GL.ItemInfo(v)
      id = link and tonumber(link:match("item:(%d+)"))
    end
    if id then Q.SetRestock(id, tonumber(rsN:GetText()) or 20); rsItem:SetText(""); UI:RefreshHelpers()
    else GL:Print("Shift-click an item into the box, or type its exact name.") end
  end)
  rsAdd:SetPoint("TOPLEFT", COLS[col] + 206, y + 1)
  p.rsItem = rsItem
  y = y - 28
  p.rsList = text(host, 11, C.text); p.rsList:SetPoint("TOPLEFT", COLS[col] + 4, y); p.rsList:SetWidth(196); p.rsList:SetWordWrap(true)
  local rsClear = button(host, "Clear", 60, 20, function()
    if not p.rsArmed then p.rsArmed = true; UI:RefreshHelpers(); return end
    p.rsArmed = false
    for id in pairs(Q.RestockList()) do Q.SetRestock(id, nil) end
    UI:RefreshHelpers()
  end)
  rsClear:SetPoint("TOPLEFT", COLS[col] + 206, y + 2); p.rsClear = rsClear
  y = y - 56
  heading("Buff reminder list")
  local bfName = input(host, 150, "", function() end); bfName:SetPoint("TOPLEFT", COLS[col] + 4, y)
  local bfS = input(host, 40, "60", function() end, true); bfS:SetPoint("TOPLEFT", COLS[col] + 160, y)
  local bfAdd = button(host, "Add", 60, 22, function()
    local name = (bfName:GetText() or ""):match("^%s*(.-)%s*$"):gsub("|c%x+|Hspell.-|h%[(.-)%]|h|r", "%1")
    if name ~= "" then GL.Screen.BuffList()[name] = tonumber(bfS:GetText()) or 60; bfName:SetText(""); UI:RefreshHelpers(); GL.Screen.CheckBuffs()
    else GL:Print("Type the buff's name, e.g. Demon Skin.") end
  end)
  bfAdd:SetPoint("TOPLEFT", COLS[col] + 206, y + 1)
  y = y - 28
  p.bfList = text(host, 11, C.text); p.bfList:SetPoint("TOPLEFT", COLS[col] + 4, y); p.bfList:SetWidth(196); p.bfList:SetWordWrap(true)
  local bfClear = button(host, "Clear", 60, 20, function() wipe(GL.Screen.BuffList()); UI:RefreshHelpers(); GL.Screen.CheckBuffs() end)
  bfClear:SetPoint("TOPLEFT", COLS[col] + 206, y + 2)
  -- page 2: professions and extras
  host = page2
  at(1, -56)
  heading("Professions")
  tick("Card under the profession window", "profCard", 0, "The recipe you pick: its colour, cost, sale and profit, the materials you're short on (and in your bank and on alts), who knows it, and Track.")
  tick("Item tracker window", "trackerShown", 0, "Counts what you're collecting. Alt-click an item to track it, or type one in on Home > Tools.")
  tick("Tell me when a cooldown is ready", "cdAlerts", 0, "Transmutes, Mooncloth and the like, on every character (More > Cooldowns).")
  y = y - 8
  heading("Fishing")
  tick("Fishing bar when I hold a pole", "fishBar", 0, "Cast and lure buttons, your skill and this session's catch and its worth.")
  tick("Louder splashes while fishing", "fishSound", 0, "Sound effects up, music and ambience down while the bar is open; your volumes come back after.")
  y = y - 8
  heading("Gear upgrades")
  tick("Arrows on character-sheet slots", "qGearArrows", 0, "A green arrow on a slot with an upgrade for your level and role; its tooltip names the best one. Alt-click a slot for the list.")
  tick("Upgrades on creature tooltips", "qTipMobUpgrades", 0, "\"Your upgrades here\": what this creature drops or sells that beats what you wear, with the dungeon drop chance.")
  tick("Tell me when an upgrade lands in my bags", "qGearToast", 0, "A card with an Equip button, for loot, quest rewards and purchases.")
  y = y - 8
  heading("Minimap and bags")
  tick("Ore and herbs on the minimap", "qMinimapNodes", 0, "Nodes you can gather that were seen up lately (under your mouse on the minimap or in the world, or by the node glow); gathered ones go away. Seen only / All spots: Professions > Gathering. The arrow to the nearest: Home > Tools.")
  tick("Glow on quest items and tools in bags", "qBagGlow", 0, "Quest items glow gold, gathering tools (mining pick, skinning knife, fishing pole) green.")
  tick("Glow on the node ahead", "nodeGlow", 0, "The herb, ore vein, skinnable corpse or chest the game's Interact Key picks gets a glow and its skill. Changes two game settings while on; they come back when it's off. Looks: the button beside it.")
  local looks = button(host, "Looks...", 74, 20, function() GL.NodeGlowUI.Show() end)
  looks:SetPoint("TOPLEFT", COLS[col] + 196, y + 23); looks:SetFrameLevel(looks:GetFrameLevel() + 3)
  at(2, -56)
  heading("Trade chat")
  tick("Keep the trade board", "tradeBoard", 0, "Every WTS and WTB post from Trade chat in one list (More > Trade board).")
  tick("Tell me about customers", "tradeAlerts", 0, "Someone wants something one of your characters can craft: a line in chat with their name to whisper.")
  y = y - 8
  heading("Library Books")
  tick("Tell me when a book is nearby", "bookAlerts", 0, nil)
  y = y - 8
  heading("Guild")
  tick("Share attunements with my guild", "qGuildAttune", 0, "Guild members with Gilded Ledger see how far along you are, and you see them (World > Attunements).")
  y = y - 8
  heading("Groups")
  tick("Buff icon on screen (priest, mage, druid, paladin)", "buffIcon", 0, "Click it to buff the next player around you with the best buff you have for them; right-click for the list.")
  tick("My Need / Greed window with a suggestion", "lootRolls", 0, "Gilded Ledger's loot roll window in place of the game's: what the item means for you and Need or Greed lit up. /gl rolls test shows one.")
  y = y - 8
  heading("World map")
  tick("Zone exits", "qMapTransitions", 0, "Where a zone meets the next; click one to open that map.")
  tick("Skyborne spots", "qMapSkyborne", 0, "Ley Lines (Alliance) or Elemental Convergences (Horde).")
  tick("Boats, zeppelins, tram", "qMapTransport", 0, "Docks and towers with where they go and when the next one leaves.")
  tick("Show unexplored areas", "qMapFog", 0, "Draws the parts of a zone you haven't explored yet, a little darker.")
  at(3, -56)
  heading("Items and tooltips")
  tick("Who on my account owns an item", "qTipOwners", 0, "Every character's bags and bank (the bank is read when you open it): \"Owned (52): Flint 12, Mule 40\".")
  tick("BiS lists in item tooltips", "qTipBis", 0, "\"BiS Fury pre-raid\" or \"#3 for Arms T1\", from the WoW Forever BiS lists for your class.")
  tick("Where to get a reagent", "qTipSource", 0, "The nearest vendor on your side, or the mobs, nodes and waters it comes from.")
  tick("Short green stats", "qShortStats", 0, "\"Equip: Improves your chance to hit by 1%.\" becomes \"+1% Hit\".")
  tick("Mark leftover quest items", "qLeftovers", 0, "Quest items whose quests are all done. Home > Tools lists them (or click it on Home's Up next).")
  tick("Ammo on the quiver slot: all of it", "qAmmoCount", 0, "The quiver or ammo pouch on the bag bar counts every arrow or bullet in your bags.")
  tick("Compare items only with Shift", "qCompareShift")
  tick("Quest loot sparkles", "qSparkles", 0, "The game's glow on lootable quest items.")
  y = y - 8
  heading("Windows and chat")
  tick("Resize Blizzard windows", "qResizeWindows", 0, "Hold Ctrl and drag with the right mouse button on a window: right or down is larger. The size is remembered.")
  local fl = text(host, 11, C.muted); fl:SetPoint("TOPLEFT", COLS[col] + 8, y - 3); fl:SetText("Chat font size (0 = the game's)")
  y = y - 22
  number("qChatFont", 186, 40, 0, 30, "")
  local hint = text(p, 10, C.muted); hint:SetPoint("BOTTOMLEFT", 24, 14); hint:SetWidth(850)
  hint:SetText("Junk list: Alt + right-click an item in your bags (with Sell junk on).  Restock: shift-click an item into the box.  Buff reminder: seconds before it runs out (0 = when it's gone).")
  p.shade = shade
  showPage(1)
  UI.helpersPanel = p
  return p
end

function UI:RefreshHelpers()
  local p = self.helpersPanel
  if not p then return end
  for _, c in ipairs(p.checks) do c:Refresh() end
  for _, b in ipairs(p.cycles) do
    local cur, label = GL.settings[b.key], b.options[1][2]
    for _, o in ipairs(b.options) do if o[1] == cur then label = o[2] end end
    b.label:SetText(label)
  end
  for _, e in ipairs(p.inputs) do e:SetText(tostring(GL.settings[e.key] or "")) end
  p.keyword:SetText(GL.settings.qKeywordText or "")
  local rs = {}
  for id, n in pairs(Q.RestockList()) do rs[#rs + 1] = ("%s x%d"):format(GL.ItemName(id), n) end
  table.sort(rs)
  p.rsList:SetText(#rs > 0 and table.concat(rs, ",  ") or "|cffb39e7dNothing yet.|r")
  p.rsClear.label:SetText(p.rsArmed and "Sure?" or "Clear")
  local bf = {}
  for name, sec in pairs(GL.Screen.BuffList()) do bf[#bf + 1] = ("%s (%ds)"):format(name, sec) end
  table.sort(bf)
  p.bfList:SetText(#bf > 0 and table.concat(bf, ",  ") or "|cffb39e7dNothing yet.|r")
end

function UI:ToggleHelpers()
  local p = self.helpersPanel or build()
  if p.shade:IsShown() and p.opened then p.shade:Hide(); return end
  p.opened = true
  if self.settingsPanel then self.settingsPanel.shade:Hide() end
  if self.themePanel then self.themePanel.shade:Hide() end
  p.shade:Show()
  self:RefreshHelpers()
end

-- shift-clicking an item or spell while the restock or buff box has focus puts its link there
GL:On("READY", function()
  if hooksecurefunc and rawget(_G, "ChatEdit_InsertLink") then
    hooksecurefunc("ChatEdit_InsertLink", function(link)
      local p = UI.helpersPanel
      if p and p.shade:IsShown() and p.rsItem:HasFocus() then p.rsItem:SetText(link) end
    end)
  end
end)
