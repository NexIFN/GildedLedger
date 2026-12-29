-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Helpers: small automations for the everyday chores, each with its own switch (Helpers panel, /gl helpers).
-- Most start off so they don't fight other addons that do the same. Holding Shift pauses the automations
-- (repair, junk, restock, quests, invites).
local _, GL = ...
local Q = { watch = {} }
GL.QoL = Q

Q.DEFAULTS = {
  qQuickLoot = false, qRepair = false, qGuildRepair = false, qSellJunk = false, qRestock = false,
  qAccept = false, qTurnIn = false, qShiftOnly = false, qFlightMap = false, qSkipVendor = false, qSkipBank = false,
  qSkipTrainer = false, qSkipOther = false,
  qInvite = false, qInviteWho = "friendsguild", qKeyword = false, qKeywordText = "inv", qKeywordWho = "friendsguild",
  qDuels = false, qDuelWho = "friendsguild", qThanks = false,
  qDurability = true, qDurabilityPct = 20, qHideErrors = false, qMaxZoom = false,
  qBuffs = false, qBuffsInCities = false,
  qTipDrops = true, qTipUpgrade = true, qGearArrows = true, qTipMobUpgrades = true, qGearToast = true, qTipKnown = true, qTipTarget = true, qTipMouse = false, qTipMouseCombat = false, qHideAppearance = false,
  qLootFeed = false, qLootQuality = 1, qLootMoney = true, qLootSkills = true,
  qChatArrows = true, qCopyChat = true, qBagSlots = true, qBagsFull = true, qRewardCoin = true, qQuestXP = true,
  qMoveWindows = false, qClassColors = false,
  qMapFade = false, qMapFadeAlpha = 50, qFlightRemind = true, qCollector = false, qQuestMarks = false, qQuestMarksMine = false,
}
for k, v in pairs(Q.DEFAULTS) do GL.defaults[k] = v end
GL.Register("LOOT_READY", "LOOT_CLOSED", "QUEST_PROGRESS", "QUEST_GREETING", "GOSSIP_SHOW", "PARTY_INVITE_REQUEST",
  "CHAT_MSG_WHISPER", "DUEL_REQUESTED", "UPDATE_INVENTORY_DURABILITY")

function Q.Get(k) return GL.settings and GL.settings[k] end
function Q.Set(k, v)
  GL.settings[k] = v
  local fn = Q.watch[k]
  if fn then pcall(fn, v) end
end
function Q.OnChange(k, fn) Q.watch[k] = fn end
local function shift() return IsShiftKeyDown and IsShiftKeyDown() and true or false end
Q.Paused = shift
-- quests: with "only while holding Shift" it's the other way round
function Q.QuestPaused() if Q.Get("qShiftOnly") then return not shift() end return shift() end
local function say(t) GL:Print(t) end
-- a value addons may read: nil for a secret (chat in instances, nameplate GUIDs...). A value can be secret only
-- while execution is tainted, so besides asking the game, try the cheapest thing a secret refuses: comparing it.
local function plain(v)
  if v == nil then return nil end
  if issecretvalue and issecretvalue(v) then return nil end
  if type(v) == "string" and not pcall(function() return v == "" end) then return nil end
  return v
end
Q.Plain = plain

-- ------------------------------------------------------------------ who counts as a friend
local function short(n) return n and GL.FullName(tostring(n)) or nil end
function Q.IsFriend(name, guid)
  guid = plain(guid)
  if guid and C_FriendList and C_FriendList.IsFriend then
    local ok, f = pcall(C_FriendList.IsFriend, guid)
    if ok and f then return true end
  end
  if guid and C_BattleNet and C_BattleNet.GetAccountInfoByGUID then
    local ok, a = pcall(C_BattleNet.GetAccountInfoByGUID, guid)
    if ok and type(a) == "table" and a.isFriend then return true end
  end
  if name and C_FriendList and C_FriendList.GetFriendInfo then
    local ok, f = pcall(C_FriendList.GetFriendInfo, short(name))
    if ok and f then return true end
  end
  return false
end
function Q.IsGuild(name, guid)
  guid = plain(guid)
  if guid and IsGuildMember then
    local ok, g = pcall(IsGuildMember, guid)
    if ok and g then return true end
  end
  if name and IsInGuild and IsInGuild() and GetNumGuildMembers and GetGuildRosterInfo then
    local want = short(name)
    for i = 1, GetNumGuildMembers() or 0 do
      if short(GetGuildRosterInfo(i)) == want then return true end
    end
  end
  return false
end
Q.WHO = { { "friendsguild", "Friends & guild" }, { "friends", "Friends" }, { "guild", "Guild" }, { "all", "Anyone" } }
function Q.Allowed(mode, name, guid)
  if mode == "all" then return true end
  if mode == "off" or not name then return false end
  if (mode == "friends" or mode == "friendsguild") and Q.IsFriend(name, guid) then return true end
  if (mode == "guild" or mode == "friendsguild") and Q.IsGuild(name, guid) then return true end
  return false
end

-- ------------------------------------------------------------------ bags (old and new client calls)
local function cont() return rawget(_G, "C_Container") end
function Q.NumSlots(bag)
  local CC = cont()
  if CC and CC.GetContainerNumSlots then return CC.GetContainerNumSlots(bag) or 0 end
  return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end
-- link, count, quality, no sell value, locked, itemID
function Q.Slot(bag, slot)
  local CC = cont()
  if CC and CC.GetContainerItemInfo then
    local t = CC.GetContainerItemInfo(bag, slot)
    if type(t) ~= "table" then return end
    return t.hyperlink, t.stackCount, t.quality, t.hasNoValue, t.isLocked, t.itemID
  end
  if GetContainerItemInfo then
    local _, count, locked, quality, _, _, link, _, noValue, id = GetContainerItemInfo(bag, slot)
    return link, count, quality, noValue, locked, id
  end
end
function Q.Use(bag, slot)
  local CC = cont()
  if CC and CC.UseContainerItem then CC.UseContainerItem(bag, slot) elseif UseContainerItem then UseContainerItem(bag, slot) end
end
-- The bags you carry: the backpack, the bag slots and the reagent bag (bag 5) where the client has one.
-- Before 2.43.0 this stopped at bag 4, so anything in a reagent bag was invisible to the helpers.
function Q.LastBag()
  local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or ((NUM_BAG_SLOTS or 4) + (NUM_REAGENTBAG_SLOTS or 0))
  local E = Enum and Enum.BagIndex
  if E and type(E.ReagentBag) == "number" and E.ReagentBag > last then last = E.ReagentBag end
  return last
end
function Q.CarriedBags()
  local out = {}
  for b = 0, Q.LastBag() do out[#out + 1] = b end
  return out
end
-- The bank. Forever's bank is a row of tabs (Enum.BagIndex.CharacterBankTab_1 and on), not the old main bank
-- plus bank bags; the old numbers only reached a few tabs. The old layout is used only where there are no tabs.
Q.BANK_TABS = 12
function Q.BankBags()
  local E = Enum and Enum.BagIndex
  local out = {}
  if E and type(E.CharacterBankTab_1) == "number" then
    for i = 1, Q.BANK_TABS do
      local b = E["CharacterBankTab_" .. i]
      if type(b) == "number" then out[#out + 1] = b end
    end
    if #out > 0 then return out end
  end
  out[1] = (E and type(E.Bank) == "number" and E.Bank) or BANK_CONTAINER or -1
  local first = Q.LastBag() + 1
  for b = first, first + (NUM_BANKBAGSLOTS or 7) - 1 do out[#out + 1] = b end
  return out
end
Q.BAGS = Q.LastBag()
function Q.EachSlot(fn)
  for bag = 0, Q.LastBag() do
    for slot = 1, Q.NumSlots(bag) do
      local link, count, quality, noValue, locked, id = Q.Slot(bag, slot)
      if link then
        id = id or tonumber(tostring(link):match("item:(%d+)"))
        if fn(bag, slot, link, count or 1, quality, noValue, locked, id) then return end
      end
    end
  end
end
function Q.SellPrice(id)
  return GL.SellPrice(id)
end

-- ------------------------------------------------------------------ loot
-- takes everything at once when the game auto-loots; holding your auto-loot key gives the loot window.
-- Once per loot window: with full bags every slot fails and the server sends the loot again.
local lootAt
GL:On("LOOT_READY", function() Q.QuickLoot() end)
GL:On("LOOT_OPENED", function() Q.QuickLoot() end)
GL:On("LOOT_CLOSED", function() lootAt = nil end)
function Q.QuickLoot()
  if not Q.Get("qQuickLoot") or not (GetNumLootItems and LootSlot) then return end
  local auto = GetCVarBool and GetCVarBool("autoLootDefault") and true or false
  local mod = GetModifiedClick and GetModifiedClick("AUTOLOOTTOGGLE")
  local held = mod ~= "NONE" and IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE") and true or false
  if auto == held then return end
  if lootAt and GetTime() - lootAt < 10 then return end
  local n = GetNumLootItems() or 0
  if n == 0 then return end
  lootAt = GetTime()
  for i = n, 1, -1 do pcall(LootSlot, i) end
end

-- ------------------------------------------------------------------ merchants: repair, junk, restock
function Q.JunkList()
  GL.db.junk = GL.db.junk or {}
  local mine = GL.MyEntry(GL.db.junk, function() return {} end)
  return mine
end
function Q.IsJunk(id) return id and Q.JunkList()[id] and true or false end
function Q.ToggleJunk(id)
  if not id then return end
  local l = Q.JunkList()
  l[id] = (not l[id]) and true or nil
  say(("%s %s your junk list."):format(GL.ItemName(id), l[id] and "is on" or "is off"))
  GL:Fire("JUNK_CHANGED")
end

function Q.Repair()
  if not Q.Get("qRepair") or shift() then return end
  if not (CanMerchantRepair and CanMerchantRepair() and GetRepairAllCost and RepairAllItems) then return end
  local cost, can = GetRepairAllCost()
  if not can or not cost or cost <= 0 then return end
  local guild = Q.Get("qGuildRepair") and CanGuildBankRepair and CanGuildBankRepair()
    and GetGuildBankWithdrawMoney and (GetGuildBankWithdrawMoney() == -1 or GetGuildBankWithdrawMoney() >= cost)
  if guild then RepairAllItems(true); say(("Repaired for %s from the guild bank."):format(GL.Money(cost)))
  elseif GetMoney() >= cost then RepairAllItems(); say(("Repaired for %s."):format(GL.Money(cost)))
  else say(("Not enough gold to repair (%s)."):format(GL.Money(cost))) end
end

Q.BUYBACK = 12
function Q.SellJunk(after, asked) -- asked: the Sell junk button, which works with the automatic selling off too
  local function done() if after then local f = after; after = nil; C_Timer.After(0.3, f) end end
  if not asked and (not Q.Get("qSellJunk") or shift()) then done(); return end
  local list = {}
  local greys, marked = {}, {}
  Q.EachSlot(function(bag, slot, link, count, quality, noValue, locked, id)
    if (quality == 0 or Q.IsJunk(id)) and not noValue and not locked and Q.SellPrice(id) > 0 then
      table.insert(quality == 0 and greys or marked, { bag, slot, link, id, count })
    end
  end)
  -- Greys first, then at most BUYBACK of the things you marked as junk yourself: the merchant's buyback list holds
  -- the last 12 sold, so anything that isn't grey can always be bought back. The rest go on the next visit.
  for _, e in ipairs(greys) do list[#list + 1] = e end
  for k, e in ipairs(marked) do if k <= Q.BUYBACK then list[#list + 1] = e end end
  Q.heldBack = math.max(0, #marked - Q.BUYBACK)
  if #list == 0 then done(); return end
  local i, sold, gold = 0, 0, 0
  local function step()
    i = i + 1
    local e = list[i]
    local open = MerchantFrame and MerchantFrame.IsShown and MerchantFrame:IsShown()
    if e and open and (asked or (Q.Get("qSellJunk") and not shift())) then
      local link, count, _, _, locked = Q.Slot(e[1], e[2])
      if link == e[3] and not locked then -- the same item still sits there
        Q.Use(e[1], e[2])
        sold, gold = sold + 1, gold + Q.SellPrice(e[4]) * (count or 1)
      end
      C_Timer.After(0.15, step)
      return
    end
    if sold > 0 then say(("Sold %d junk item%s for %s."):format(sold, sold == 1 and "" or "s", GL.Money(gold))) end
    if (Q.heldBack or 0) > 0 then
      say(("Kept %d more junk-list stack%s for next time, so all you sold stays in the buyback list."):format(Q.heldBack, Q.heldBack == 1 and "" or "s"))
    end
    done()
  end
  step()
end

-- Restock: per character, item -> how many to keep. At a merchant that sells one for gold, the missing amount is bought.
function Q.RestockList()
  GL.db.restock = GL.db.restock or {}
  return GL.MyEntry(GL.db.restock, function() return {} end)
end
function Q.SetRestock(id, n)
  if not id then return end
  Q.RestockList()[id] = (n and n > 0) and n or nil
  GL:Fire("RESTOCK_CHANGED")
end
function Q.Restock()
  if not Q.Get("qRestock") or shift() or not (GetMerchantNumItems and GetMerchantItemID and BuyMerchantItem) then return end
  local want = Q.RestockList()
  if not next(want) then return end
  local bought = {}
  for i = 1, GetMerchantNumItems() do
    local id = GetMerchantItemID(i)
    local need = id and want[id]
    if need then
      local info = GL.MerchantInfo(i)
      local have = GL.Owned(id)
      local missing = need - have
      if info and not info.hasExtendedCost and (info.price or 0) > 0 and missing > 0 then
        local per = math.max(info.stackCount or 1, 1)
        local buys = math.ceil(missing / per)
        if (info.numAvailable or -1) >= 0 then buys = math.min(buys, info.numAvailable) end
        buys = math.min(buys, math.floor(GetMoney() / info.price))
        if buys > 0 then
          GL.VendorUI.Buy(i, buys, "restock") -- (it knows how the game counts lots and stacks)
          bought[#bought + 1] = ("%d x %s"):format(buys * per, GL.ItemName(id))
        end
      end
    end
  end
  if #bought > 0 then say("Restocked: " .. table.concat(bought, ", ") .. ".") end
end

GL:On("MERCHANT_SHOW", function()
  Q.Repair()
  Q.SellJunk(Q.Restock) -- junk first, then buy: the bags have room
end)

-- Alt + right-click on an item in your bags puts it on your junk list (or takes it off)
GL:On("READY", function()
  if hooksecurefunc and rawget(_G, "HandleModifiedItemClick") then
    hooksecurefunc("HandleModifiedItemClick", function(link)
      if not (link and IsAltKeyDown and IsAltKeyDown() and GetMouseButtonClicked and GetMouseButtonClicked() == "RightButton") then return end
      if not Q.Get("qSellJunk") then return end
      local id = tonumber(tostring(link):match("item:(%d+)"))
      if id then Q.ToggleJunk(id) end
    end)
  end
end)

-- ------------------------------------------------------------------ quests
-- Grey (trivial) quests aren't taken by themselves, nor repeatable ones, quests with reward choices, or quests that take
-- battleground marks (worth keeping for other rewards).
local MARKS = { [20558] = true, [20559] = true, [20560] = true }
local recent = {} -- [title] = time turned in, so a quest just handed in isn't picked again
local function trivial(id, flag)
  if flag then return true end
  if id and C_QuestLog and C_QuestLog.IsQuestTrivial then
    local ok, t = pcall(C_QuestLog.IsQuestTrivial, id)
    if ok and t then return true end
  end
  return false
end
local function repeatable(id)
  return id and C_QuestLog and C_QuestLog.IsRepeatableQuest and C_QuestLog.IsRepeatableQuest(id) or false
end
local function justDone(title) return title and recent[title] and GetTime() - recent[title] < 60 end
local function choicesInLog(id)
  if not (id and id > 0 and GetNumQuestLogChoices) then return 0 end
  local ok, n = pcall(GetNumQuestLogChoices, id, true)
  return ok and tonumber(n) or 0
end
function Q.TakesMarks()
  if not (GetNumQuestItems and GetQuestItemLink) then return false end
  for i = 1, GetNumQuestItems() or 0 do
    local id = tonumber(tostring(GetQuestItemLink("required", i) or ""):match("item:(%d+)"))
    if id and MARKS[id] then return true end
  end
  return false
end

GL:On("QUEST_DETAIL", function()
  if not Q.Get("qAccept") or Q.QuestPaused() or not AcceptQuest then return end
  if trivial(GetQuestID and GetQuestID()) then return end
  AcceptQuest()
end)
GL:On("QUEST_PROGRESS", function()
  if not Q.Get("qTurnIn") or Q.QuestPaused() or not (IsQuestCompletable and IsQuestCompletable() and CompleteQuest) then return end
  if Q.TakesMarks() then say("Not turned in by itself: this quest takes your battleground marks."); return end
  CompleteQuest()
end)
GL:On("QUEST_COMPLETE", function()
  if not Q.Get("qTurnIn") or Q.QuestPaused() or not GetQuestReward then return end
  local n = GetNumQuestChoices and GetNumQuestChoices() or 0
  local id = GetQuestID and GetQuestID() or 0
  if n > 1 or choicesInLog(id) > 1 then return end -- you pick the reward
  local title = GetTitleText and GetTitleText()
  -- a moment later, and only if nothing changed: a count read too early would hand in the wrong reward
  C_Timer.After(0.3, function()
    if Q.QuestPaused() or not (QuestFrame and QuestFrame:IsShown()) then return end
    if (GetTitleText and GetTitleText()) ~= title or (GetQuestID and GetQuestID() or 0) ~= id then return end
    local now = GetNumQuestChoices and GetNumQuestChoices() or 0
    if now ~= n or now > 1 or choicesInLog(id) > 1 then return end
    if title then recent[title] = GetTime() end
    GetQuestReward(now)
  end)
end)
GL:On("QUEST_GREETING", function()
  if Q.QuestPaused() then return end
  if Q.Get("qTurnIn") and GetNumActiveQuests then
    for i = 1, GetNumActiveQuests() or 0 do
      local title, complete = GetActiveTitle(i)
      local id = GetActiveQuestID and GetActiveQuestID(i)
      if complete and not repeatable(id) and not justDone(title) then SelectActiveQuest(i); return end
    end
  end
  if Q.Get("qAccept") and GetNumAvailableQuests then
    for i = 1, GetNumAvailableQuests() or 0 do
      local isTrivial, _, rep, _, id
      if GetAvailableQuestInfo then isTrivial, _, rep, _, id = GetAvailableQuestInfo(i) end
      if not rep and not trivial(id, isTrivial) then SelectAvailableQuest(i); return end
    end
  end
end)

-- ------------------------------------------------------------------ talking to NPCs
-- Straight to the flight map, or to a vendor's, banker's or trainer's window when that's all the NPC offers
-- (and they have no quests for you). Shift talks normally.
local SERVICES = {
  { "qSkipVendor", { [132060] = true }, "vendor" }, { "qSkipBank", { [132050] = true }, "banker" },
  { "qSkipTrainer", { [132058] = true }, "trainer" },
  { "qSkipOther", { [132056] = true, [132051] = true }, "tabard" }, { "qSkipOther", {}, "battlemaster" },
  { "qSkipOther", {}, "auction" }, { "qSkipOther", {}, "stable" },
}
local function gossipQuests()
  local G = C_GossipInfo
  return #(G.GetAvailableQuests and G.GetAvailableQuests() or {}) + #(G.GetActiveQuests and G.GetActiveQuests() or {})
end
function Q.GossipPick()
  local G = rawget(_G, "C_GossipInfo")
  if not (G and G.GetOptions) or gossipQuests() > 0 then return nil end
  local opts = G.GetOptions() or {}
  if Q.Get("qFlightMap") then
    for _, o in ipairs(opts) do
      local icon = o.icon
      if o.type == "taxi" or icon == 132057 or (type(icon) == "string" and icon:lower():find("taxi")) then return o end
    end
  end
  if #opts ~= 1 then return nil end
  local o = opts[1]
  local path = type(o.icon) == "string" and o.icon:lower() or nil
  for _, s in ipairs(SERVICES) do
    if Q.Get(s[1]) and (s[2][o.icon] or o.type == s[3] or (path and path:find(s[3], 1, true))) then return o end
  end
end
GL:On("GOSSIP_SHOW", function()
  local G = rawget(_G, "C_GossipInfo")
  if not G then return end
  if not shift() then
    local o = Q.GossipPick()
    if o and o.gossipOptionID and G.SelectOption then G.SelectOption(o.gossipOptionID); return end
  end
  if Q.QuestPaused() then return end
  if Q.Get("qTurnIn") and G.GetActiveQuests then
    for _, q in ipairs(G.GetActiveQuests() or {}) do
      if q.isComplete and q.questID and not q.repeatable and (q.frequency or 0) == 0 and not repeatable(q.questID) and not justDone(q.title) then
        G.SelectActiveQuest(q.questID); return
      end
    end
  end
  if Q.Get("qAccept") and G.GetAvailableQuests then
    for _, q in ipairs(G.GetAvailableQuests() or {}) do
      if q.questID and not q.repeatable and (q.frequency or 0) == 0 and not trivial(q.questID, q.isTrivial) then
        G.SelectAvailableQuest(q.questID); return
      end
    end
  end
end)

-- ------------------------------------------------------------------ social
GL:On("PARTY_INVITE_REQUEST", function(name, ...)
  if not Q.Get("qInvite") or shift() then return end
  -- the inviter's id: its place in the list has moved between clients (8th on WoW Forever), so it's found by its looks
  local guid
  for i = 1, select("#", ...) do local v = plain((select(i, ...))); if type(v) == "string" and v:find("^Player%-") then guid = v end end
  if Q.Allowed(Q.Get("qInviteWho"), name, guid) and AcceptGroup then
    AcceptGroup()
    if StaticPopup_Hide then StaticPopup_Hide("PARTY_INVITE") end
    say(("Joined %s's group."):format(short(name) or "?"))
  end
end)
GL:On("CHAT_MSG_WHISPER", function(text, sender, ...)
  if not Q.Get("qKeyword") or type(plain(text)) ~= "string" then return end
  local kw = tostring(Q.Get("qKeywordText") or ""):lower():match("^%s*(.-)%s*$")
  if kw == "" or text:lower():match("^%s*(.-)%s*$") ~= kw then return end
  local guid = select(10, ...)
  if not Q.Allowed(Q.Get("qKeywordWho"), sender, guid) then return end
  if IsInGroup and IsInGroup() and not ((UnitIsGroupLeader and UnitIsGroupLeader("player")) or (UnitIsGroupAssistant and UnitIsGroupAssistant("player"))) then return end
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  if invite then pcall(invite, sender) end
end)
GL:On("DUEL_REQUESTED", function(name)
  if not Q.Get("qDuels") then return end
  if not Q.Allowed(Q.Get("qDuelWho"), name) and CancelDuel then
    CancelDuel()
    if StaticPopup_Hide then StaticPopup_Hide("DUEL_REQUESTED") end
    say(("Declined a duel from %s."):format(short(name) or "?"))
  end
end)

-- ------------------------------------------------------------------ durability, errors, camera
local warnedAt
function Q.Durability()
  if not GetInventoryItemDurability then return nil end
  local low
  for slot = 1, 18 do
    local cur, max = GetInventoryItemDurability(slot)
    cur, max = plain(cur), plain(max)
    if cur and max and max > 0 then
      local p = cur / max * 100
      if not low or p < low then low = p end
    end
  end
  return low
end
GL:On("UPDATE_INVENTORY_DURABILITY", function()
  if not Q.Get("qDurability") then return end
  local low = Q.Durability()
  local limit = Q.Get("qDurabilityPct") or 20
  if low and low <= limit then
    if not warnedAt or low < warnedAt - 5 then
      warnedAt = low
      local text = ("Your gear is at %d%% durability. Time to repair."):format(math.floor(low))
      say(text)
      if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo.RAID_WARNING)
      end
    end
  elseif low and low > limit then warnedAt = nil end
end)

-- The red messages in the middle of the screen ("Not enough rage", "Spell is not ready yet") go; the few that matter stay.
local KEEP = { "ERR_INV_FULL", "ERR_QUEST_LOG_FULL", "ERR_BAG_FULL", "ERR_ITEM_MAX_COUNT", "ERR_NOT_ENOUGH_MONEY", "ERR_LOOT_GONE",
  "ERR_REPAIR_NOT_ENOUGH_MONEY", "ERR_TOO_MANY_CHAT_CHANNELS" }
local keep
function Q.ApplyErrors()
  local f = rawget(_G, "UIErrorsFrame")
  if not (f and f.UnregisterEvent) then return end
  if Q.Get("qHideErrors") then f:UnregisterEvent("UI_ERROR_MESSAGE") else f:RegisterEvent("UI_ERROR_MESSAGE") end
end
GL:On("UI_ERROR_MESSAGE", function(_, message)
  if not Q.Get("qHideErrors") then return end
  local f = rawget(_G, "UIErrorsFrame")
  message = plain(message)
  if not (f and type(message) == "string") then return end
  if not keep then
    keep = {}
    for _, k in ipairs(KEEP) do local s = rawget(_G, k); if type(s) == "string" then keep[s] = true end end
  end
  if keep[message] then f:AddMessage(message, 1, 0.1, 0.1) end
end)
Q.OnChange("qHideErrors", Q.ApplyErrors)

function Q.ApplyZoom()
  if not SetCVar then return end
  if Q.Get("qMaxZoom") then SetCVar("cameraDistanceMaxZoomFactor", 2.6)
  elseif Q.zoomWasOn then SetCVar("cameraDistanceMaxZoomFactor", 1.9) end
  Q.zoomWasOn = Q.Get("qMaxZoom")
end
Q.OnChange("qMaxZoom", Q.ApplyZoom)

GL:On("READY", function()
  Q.ApplyErrors()
  if Q.Get("qMaxZoom") then Q.ApplyZoom() end
end)
