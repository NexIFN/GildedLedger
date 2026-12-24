-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- /gl diagnose: checks every game function Gilded Ledger relies on, runs a tiny live auction search,
-- and shows a report you can copy and paste back to the author.
local _, GL = ...
local Diag = {}
GL.Diag = Diag

-- the version running now
function GL.Version()
  local v = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("GildedLedger", "Version"))
    or (GetAddOnMetadata and GetAddOnMetadata("GildedLedger", "Version"))
  return type(v) == "string" and v or "?"
end
function GL.ClearErrors() if GL.db then GL.db.errors = {} end; GL:Print("Error log cleared.") end
-- errors from our own jobs and calls, newest last (kept between sessions)
function GL.LogError(msg)
  local db = GL.db
  if not db then return end
  db.errors = db.errors or {}
  table.insert(db.errors, { t = time(), msg = tostring(msg):sub(1, 400), v = GL.Version and GL.Version() or nil })
  while #db.errors > 20 do table.remove(db.errors, 1) end
end

local CHECKS = {
  { "Auction house", {
    "C_AuctionHouse.SendBrowseQuery", "C_AuctionHouse.RequestMoreBrowseResults", "C_AuctionHouse.HasFullBrowseResults",
    "C_AuctionHouse.GetBrowseResults", "C_AuctionHouse.SendSearchQuery", "C_AuctionHouse.GetItemKeyInfo",
    "C_AuctionHouse.GetNumCommoditySearchResults", "C_AuctionHouse.GetCommoditySearchResultInfo",
    "C_AuctionHouse.GetNumItemSearchResults", "C_AuctionHouse.GetItemSearchResultInfo",
    "C_AuctionHouse.IsThrottledMessageSystemReady" } },
  { "Buying", { "C_AuctionHouse.StartCommoditiesPurchase", "C_AuctionHouse.ConfirmCommoditiesPurchase",
    "C_AuctionHouse.CancelCommoditiesPurchase", "C_AuctionHouse.PlaceBid" } },
  { "Selling", { "C_AuctionHouse.PostCommodity", "C_AuctionHouse.PostItem", "C_AuctionHouse.CalculateCommodityDeposit",
    "C_AuctionHouse.CalculateItemDeposit", "C_AuctionHouse.QueryOwnedAuctions", "C_AuctionHouse.GetNumOwnedAuctions",
    "C_AuctionHouse.GetOwnedAuctionInfo", "C_AuctionHouse.CancelAuction", "ItemLocation" } },
  { "Items and bags", { "C_Item.GetItemInfo", "C_Item.RequestLoadItemDataByID", "C_Item.GetDetailedItemLevelInfo",
    "C_Item.IsEquippableItem", "C_Item.GetItemInfoInstant", "C_Container.GetContainerNumSlots", "C_Container.GetContainerItemInfo" } },
  { "Vendors and mail", { "C_MerchantFrame.GetItemInfo|GetMerchantItemInfo", "BuyMerchantItem", "GetInboxNumItems",
    "GetInboxInvoiceInfo", "GetInboxHeaderInfo" } },
  { "Professions", { "C_TradeSkillUI.GetAllRecipeIDs", "C_TradeSkillUI.GetRecipeInfo", "C_TradeSkillUI.GetRecipeSchematic",
    "C_TradeSkillUI.CraftRecipe", "GetProfessions", "GetProfessionInfo" } },
  { "Tooltips and look", { "TooltipDataProcessor.AddTooltipPostCall", "hooksecurefunc", "PlaySound", "SOUNDKIT" } },
  { "Gear hunts and arrow", { "C_Map.GetBestMapForUnit", "C_Map.GetPlayerMapPosition", "C_Map.GetWorldPosFromMapPos", "C_Map.GetMapInfo",
    "GetPlayerFacing", "C_QuestLog.IsQuestFlaggedCompleted", "C_QuestLog.GetLogIndexForQuestID", "C_QuestLog.IsComplete",
    "C_QuestLog.GetQuestObjectives", "C_Map.SetUserWaypoint" } },
}

local lookup
function lookup(path)
  -- "A|B": either one will do (the newer function and the older one it falls back to)
  if path:find("|", 1, true) then
    for alt in path:gmatch("[^|]+") do local v = lookup(alt); if v ~= nil then return v end end
    return nil
  end
  local v = _G
  for part in path:gmatch("[^%.]+") do
    if type(v) ~= "table" then return nil end
    v = v[part]
  end
  return v
end

local function count(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n end

function Diag:Report(live)
  local out = {}
  local function line(s) out[#out + 1] = s end
  local version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("GildedLedger", "Version"))
    or (GetAddOnMetadata and GetAddOnMetadata("GildedLedger", "Version")) or "?"
  local build = GetBuildInfo and table.concat({ GetBuildInfo() }, " ") or "?"
  line(("Gilded Ledger %s | client %s | %s"):format(version, build, GetLocale and GetLocale() or "?"))
  line(("Realm %s, %s, level %s"):format(GetRealmName and GetRealmName() or "?",
    UnitFactionGroup and UnitFactionGroup("player") or "?", UnitLevel and UnitLevel("player") or "?"))
  local missing = 0
  for _, group in ipairs(CHECKS) do
    local bad = {}
    for _, path in ipairs(group[2]) do if lookup(path) == nil then bad[#bad + 1] = path; missing = missing + 1 end end
    line(("%s: %s"):format(group[1], #bad == 0 and "all present" or ("MISSING " .. table.concat(bad, ", "))))
  end
  -- the game values the addon relies on (2.44.0): what the client answers, not only that the function exists
  local E = Enum and Enum.GameRule or {}
  line(("Ruleset: %s (game rules Hardcore %s, PvP %s, RP %s) | market %s"):format(tostring(GL.Ruleset() or "not known yet"),
    tostring(E.HardcoreRuleset), tostring(E.PvPRuleset), tostring(E.RPRuleset), tostring(GL.MarketKey())))
  local npc = UnitGUID and GL.NpcIdOf(UnitGUID("npc"))
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  line(("Auction house: %s, cut %d%% | auctioneer npc %s, map %s, subzone %s"):format(GL.blackwater and ("Blackwater (" .. GL.blackwater .. ")")
    or "your faction's", GL.Cut(), tostring(npc), tostring(here), tostring(GetSubZoneText and GetSubZoneText() or "?")))
  local durs = {}
  for _, d in ipairs(GL.Sell.DURATIONS) do durs[#durs + 1] = d[2] end
  local tabs = GL.QoL.BankBags()
  line(("Auction lengths %s (game: %s / %s / %s) | bags 0-%d | bank containers %s"):format(table.concat(durs, ", "),
    tostring(AUCTION_DURATION_ONE), tostring(AUCTION_DURATION_TWO), tostring(AUCTION_DURATION_THREE), GL.QoL.LastBag(),
    table.concat(tabs, ",")))
  line(("Sale mail subject: %s | realm name %q, realm id %s"):format(tostring(AUCTION_SOLD_MAIL_SUBJECT),
    tostring(GetRealmName and GetRealmName() or ""), tostring(GetRealmID and GetRealmID() or "?")))
  if GL.Mounts and GL.Mounts.Looks then
    local n, pics = 0, 0
    for _, e in pairs(GL.Mounts.Looks()) do n = n + 1; if e.display and e.display ~= 0 then pics = pics + 1 end end
    local matched = 0
    for _, m in ipairs(GL.MOUNTS or {}) do if GL.Mounts.Look(m) then matched = matched + 1 end end
    line(("Mount pictures: journal %s, %d mounts, %d with a model, %d of our %d matched"):format(C_MountJournal and "yes" or "no",
      n, pics, matched, #(GL.MOUNTS or {})))
  end
  if GL.ITEMDB and GL.Gear then
    local n = 0
    for _ in pairs(GL.ITEMDB) do n = n + 1 end
    local f = GL.Gear.funnel
    line(("Gear planner: %d items in the database%s"):format(n, f and (", last ranking: %d candidates, %d usable, %d from the database, %d from the game, %d estimated"):format(
      f.candidates or 0, f.usable or 0, f.db or 0, f.scored or 0, f.estimated or 0) or ""))
  end
  local GF = GL.GroupFinder
  if GF then
    local okC, cat = pcall(GF.Category)
    line(("Group finder: board %s (category %s), %d chat posts, %d listings, LookingForGroup channel %s%s"):format(GF.HasBoard() and "readable" or "not readable",
      tostring(okC and cat), #GF.Posts(), #GF.listings, tostring(GetChannelName and GetChannelName("LookingForGroup")), GF.problem and (" | " .. GF.problem) or ""))
  end
  local FB = GL.Fishing
  if FB then
    local fr, fm = FB.Skill()
    local zt, zinfo, zwhere = FB.Zone()
    local ok, soft = pcall(function() return C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("SoftTargetInteract") end)
    line(("Fishing: %s/%s, pole %s, water %s (%s) | key %s mode %s next %s | sound %s | soft interact %s | lure on %s"):format(tostring(fr), tostring(fm),
      tostring(FB.PoleEquipped()), zinfo and (zinfo.cast .. "/" .. zinfo.sure) or "?", tostring(zwhere or zt), table.concat(FB.Keys(), ","),
      tostring(FB.keyMode), tostring(FB.next), FB.SoundMode(), tostring(ok and soft), tostring(FB.LureOn())))
  end
  local m = GL:Market()
  line(("Auction house open: %s | scanner: %s | throttle ready: %s"):format(tostring(GL.ahOpen == true), GL.Scanner.state,
    tostring(C_AuctionHouse and C_AuctionHouse.IsThrottledMessageSystemReady and C_AuctionHouse.IsThrottledMessageSystemReady() or false)))
  line(("Market: %d items, %d with history, last scan %s"):format(count(m.items), count(m.history),
    m.scanned > 0 and (math.floor((time() - m.scanned) / 60) .. " min ago") or "never"))
  local name = GL.ItemInfo(2589)
  line("Item data (Linen Cloth): " .. (name and ("loaded as \"" .. name .. "\"") or "not loaded yet (normal on first try)"))
  line(("Saved: %d known recipe lists, %d characters' bags, %d ledger entries, theme %s"):format(count(GL.db.known),
    count(GL.db.inv), GL.db.ledger and #GL.db.ledger.entries or 0, GL.Art.Theme().id))
  if live then line(live) end
  local T = GL.TSM
  if T:Available() then
    local low, mkt = T:Get("lowest", 2589), T:Get("market", 2589)
    line(("TSM: found, auction prices from %s; Linen Cloth min buyout %s, market value %s"):format(GL.settings.prices or "auto",
      low and GL.Money(low, true) or "none", mkt and GL.Money(mkt, true) or "none"))
  else
    line("TSM: not installed")
  end
  if GL.Auctionator:Available() then
    local v = GL.Auctionator:Get(2589)
    line(("Auctionator: found; Linen Cloth %s"):format(v and GL.Money(v, true) or "not priced yet"))
  else
    line("Auctionator: not installed")
  end
  local Src = GL.GearSources
  line(("Questie database: %s%s"):format(Src:Available() and ("found via " .. tostring(Src.via)) or ("not available. " .. (Src:Problem() or "")),
    Src:Available() and (", gear sources " .. Src.state .. (Src.count and (", " .. Src.count .. " items") or "")) or ""))
  if Src.problem then line("  Problem: " .. Src.problem) end
  local k = Src.kinds
  if k then
    line(("  %d items in Questie, %d wearable: %d quest rewards, %d dungeon drops, %d other drops, %d sold by vendors")
      :format(k.total, k.wearable, k.Quest or 0, k.Dungeon or 0, k.Drop or 0, k.Vendor or 0))
  end
  local map, px, py = GL.Nav.Player()
  line(("Your position: %s"):format(map and ("map %d at %.1f, %.1f, facing %s"):format(map, px * 100, py * 100,
    tostring(GetPlayerFacing and GetPlayerFacing())) or "unknown here"))
  local h = GL.Hunts:Followed()
  if h then
    local text, step = GL.Hunts:Now(h)
    line(("Following %s: %s (%d map points)"):format(h.name or h.id, text, step and step.points and #step.points or 0))
  end
  local f = GL.Gear.funnel
  if f then
    line(("Best in Slot (%s tab, level %d): %d with a matching source, %d your class can use, %d loaded with stats, %d listed from Questie's data while loading, %d without stats, %d above your level")
      :format(f.kind, f.level, f.candidates, f.usable, f.scored, f.estimated, f.noStats, f.tooHigh))
  else
    line("Best in Slot: not opened yet this session (open it, then run diagnostics again)")
  end
  local qs = GL.AHQ.stats
  line(("Request queue: %d sent, %d retried, %d dropped by the server and resent, %d gave up"):format(qs.sent, qs.retried, qs.dropped, qs.failed))
  -- only this version's errors: ones from before an update were fixed or are no longer relevant
  local errs, older = {}, 0
  local now = GL.Version()
  for _, e in ipairs(GL.db.errors or {}) do if e.v == now then errs[#errs + 1] = e else older = older + 1 end end
  line(("Errors logged in %s: %d%s"):format(now, #errs, older > 0 and ("  (%d from older versions not shown; Home > Tools > Clear errors removes them)"):format(older) or ""))
  for i = math.max(1, #errs - 4), #errs do
    local e = errs[i]
    local stamp = date and date("%m-%d %H:%M", e.t)
    line(("  %s  %s"):format(type(stamp) == "string" and stamp or tostring(e.t), e.msg))
  end
  line(missing == 0 and "Result: every game function Gilded Ledger uses is present."
    or ("Result: %d game functions are missing; the features that use them will not work."):format(missing))
  return table.concat(out, "\n"), missing
end

-- A tiny live check: one commodity search for Linen Cloth, timed.
function Diag:LiveTest(done)
  local A = C_AuctionHouse
  if not (GL.ahOpen and A and A.SendSearchQuery) then return done("Live search: skipped (open the auction house to test it)") end
  if GL.Scanner.state ~= "idle" then return done("Live search: skipped (a scan is running)") end
  local started, finished = GetTime(), false
  local run = {}
  self.run = run
  local key = { itemID = 2589, itemLevel = 0, itemSuffix = 0, battlePetSpeciesID = 0 }
  self.waiting = function(itemID)
    if finished or itemID ~= 2589 then return end
    finished = true; self.waiting = nil
    local n = A.GetNumCommoditySearchResults and A.GetNumCommoditySearchResults(2589) or 0
    done(("Live search: answered in %.1f s with %d price levels for Linen Cloth"):format(GetTime() - started, n))
  end
  C_Timer.After(8, function()
    if finished or self.run ~= run then return end
    finished = true; self.waiting = nil
    done("Live search: NO ANSWER within 8 seconds")
  end)
  GL.AHQ:Send({ owner = "diag", timeout = 8, retries = 0,
    send = function()
      A.SendSearchQuery(key, { { sortOrder = (Enum and Enum.AuctionHouseSortOrder and Enum.AuctionHouseSortOrder.Price) or 0, reverseSort = false } }, false)
    end,
    done = function(event, a) return event == "COMMODITY_SEARCH_RESULTS_UPDATED" and a == 2589 end,
    fail = function(why)
      if finished or self.run ~= run then return end
      finished = true; self.waiting = nil
      done(why == "error" and "Live search: the game refused the search" or "Live search: NO ANSWER within 8 seconds")
    end })
end
GL:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(itemID) if Diag.waiting then Diag.waiting(itemID) end end)

-- the report in a window, selected so Ctrl+C copies it
function Diag:Show(text, heading)
  local f = self.frame
  if not f then
    f = CreateFrame("Frame", "GildedLedgerDiagnose", UIParent, "BackdropTemplate")
    f:SetSize(620, 360); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
    if f.SetBackdrop then
      f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
      f:SetBackdropColor(0.06, 0.05, 0.04, 0.97); f:SetBackdropBorderColor(0.8, 0.65, 0.3, 1)
    end
    f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge"); title:SetPoint("TOPLEFT", 14, -12)
    f.title = title
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -2, -2)
    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -40); scroll:SetPoint("BOTTOMRIGHT", -32, 14)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true); edit:SetAutoFocus(true); edit:SetWidth(560)
    if ChatFontNormal then edit:SetFontObject(ChatFontNormal) end
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    scroll:SetScrollChild(edit)
    f.edit = edit
    tinsert(UISpecialFrames, "GildedLedgerDiagnose")
    self.frame = f
  end
  f.title:SetText((heading or "Gilded Ledger diagnostics") .. " - press Ctrl+C to copy")
  f.edit:SetText(text)
  f.edit:SetFocus()
  f.edit:HighlightText()
  f:Show()
end

function Diag:Run()
  GL:Print("Running diagnostics...")
  self:LiveTest(function(live)
    local text, missing = self:Report(live)
    self.last = text
    GL:Print(missing == 0 and "Diagnostics done: everything Gilded Ledger needs is present." or
      ("Diagnostics done: %d game functions are missing. See the report window."):format(missing))
    self:Show(text)
  end)
end

-- ------------------------------------------------------------------ /gl mouse (2.64.0)
-- What's under the cursor right now, for "I can't click that NPC / object": point at it, type /gl mouse, press
-- Enter (typing doesn't move the mouse). Lists the frames that would get the click, whose they are, what the mouse
-- buttons are bound to and anything that changes a click (a spell waiting for a target, an item on the cursor).
local function fname(f)
  if not f then return "nil" end
  local ok, n = pcall(function() return f.GetDebugName and f:GetDebugName() or f:GetName() end)
  n = ok and n or nil
  if not n or n == "" then n = (f.GetObjectType and f:GetObjectType() or "frame") .. " (no name)" end
  return n
end
local function owner(f)
  local hops = 0
  while f and hops < 12 do
    local ok, n = pcall(function() return f:GetName() end)
    if ok and n then
      if n:find("^GildedLedger") then return "Gilded Ledger" end
      if n == "WorldFrame" then return "the game world" end
      if n == "UIParent" then return nil end
    end
    local okp, p = pcall(function() return f:GetParent() end)
    f = okp and p or nil; hops = hops + 1
  end
end
function Diag.MouseReport()
  local out = { "Gilded Ledger " .. (GL.Version and GL.Version() or "") .. " - mouse check" }
  local foci = {}
  if GetMouseFoci then foci = GetMouseFoci() or {}
  elseif GetMouseFocus then foci = { GetMouseFocus() } end
  if #foci == 0 then out[#out + 1] = "under the cursor: nothing (the click goes to the game world)" end
  for i, f in ipairs(foci) do
    local n = fname(f)
    local strata = pcall(function() return f:GetFrameStrata() end) and f:GetFrameStrata() or "?"
    local whose = owner(f)
    out[#out + 1] = ("under the cursor %d: %s  [%s%s]%s"):format(i, n, tostring(strata),
      (f.IsForbidden and f:IsForbidden()) and ", game-protected" or "",
      whose and ("  - " .. whose) or "")
    if f == WorldFrame then out[#out + 1] = "  (that's the game world itself: no frame is in the way)" end
  end
  local mo = UnitExists and UnitExists("mouseover")
  out[#out + 1] = ("mouseover unit: %s"):format(mo and tostring(UnitName("mouseover")) or "none")
  local si = UnitExists and UnitExists("softinteract")
  out[#out + 1] = ("soft-interact target: %s"):format(si and tostring(UnitName("softinteract")) or "none")
  for _, b in ipairs({ "BUTTON1", "BUTTON2" }) do
    local base = GetBindingAction and GetBindingAction(b) or "?"
    local now = GetBindingAction and GetBindingAction(b, true) or "?"
    out[#out + 1] = ("%s bound to: %s%s"):format(b == "BUTTON1" and "left button" or "right button",
      now ~= "" and now or "(normal click)", now ~= base and ("  (normally " .. (base ~= "" and base or "a normal click") .. ")") or "")
  end
  local targeting = SpellIsTargeting and SpellIsTargeting()
  out[#out + 1] = ("spell waiting for a target: %s"):format(targeting and "YES (clicks pick a target for it)" or "no")
  local ct = GetCursorInfo and GetCursorInfo()
  out[#out + 1] = ("on the cursor: %s"):format(ct and tostring(ct) or "nothing")
  local FB = GL.Fishing
  if FB then out[#out + 1] = ("fishing keys: %s, double-click armed: %s"):format(tostring(FB.keyMode or "off"), FB.armed and "yes" or "no") end
  out[#out + 1] = "in combat: " .. ((InCombatLockdown and InCombatLockdown()) and "yes" or "no")
  return table.concat(out, "\n")
end
function Diag:Mouse()
  local text = Diag.MouseReport()   -- read first: the window would be under the cursor afterwards
  self:Show(text, "Mouse check")
end
