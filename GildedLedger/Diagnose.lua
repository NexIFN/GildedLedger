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
  -- (2.103.2) each part on its own: one thing that can't be read used to stop the whole report, and no window came up
  local function line(s)
    if issecretvalue and issecretvalue(s) then s = "(the game keeps this line to itself right now)" end
    out[#out + 1] = tostring(s)
  end
  local function part(name, fn)
    local ok, e = pcall(fn)
    if not ok then
      if issecretvalue and issecretvalue(e) then e = "a hidden value" end
      line(("%s: COULD NOT BE READ - %s"):format(name, tostring(e)))
    end
  end
  part("Version", function()
    local version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("GildedLedger", "Version"))
      or (GetAddOnMetadata and GetAddOnMetadata("GildedLedger", "Version")) or "?"
    local build = GetBuildInfo and table.concat({ GetBuildInfo() }, " ") or "?"
    line(("Gilded Ledger %s | client %s | %s"):format(version, build, GetLocale and GetLocale() or "?"))
    line(("Realm %s, %s, level %s"):format(GetRealmName and GetRealmName() or "?",
      UnitFactionGroup and UnitFactionGroup("player") or "?", UnitLevel and UnitLevel("player") or "?"))
  end)
  local missing = 0
  part("Game functions", function()
    for _, group in ipairs(CHECKS) do
      local bad = {}
      for _, path in ipairs(group[2]) do if lookup(path) == nil then bad[#bad + 1] = path; missing = missing + 1 end end
      line(("%s: %s"):format(group[1], #bad == 0 and "all present" or ("MISSING " .. table.concat(bad, ", "))))
    end
  end)
  part("Ruleset", function()
    -- the game values the addon relies on (2.44.0): what the client answers, not only that the function exists
    local E = Enum and Enum.GameRule or {}
    line(("Ruleset: %s (game rules Hardcore %s, PvP %s, RP %s) | market %s"):format(tostring(GL.Ruleset() or "not known yet"),
      tostring(E.HardcoreRuleset), tostring(E.PvPRuleset), tostring(E.RPRuleset), tostring((GL.MarketKey()))))
  end)
  part("Auction house here", function()
    local npc = UnitGUID and GL.NpcIdOf(UnitGUID("npc"))
    local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    line(("Auction house: %s, cut %d%% | auctioneer npc %s, map %s, subzone %s"):format(GL.blackwater and ("Blackwater (" .. GL.blackwater .. ")")
      or "your faction's", GL.Cut(), tostring(npc), tostring(here), tostring(GetSubZoneText and GetSubZoneText() or "?")))
  end)
  part("Auction lengths", function()
    local durs = {}
    for _, d in ipairs(GL.Sell.DURATIONS) do durs[#durs + 1] = d[2] end
    local tabs = GL.QoL.BankBags()
    line(("Auction lengths %s (game: %s / %s / %s) | bags 0-%d | bank containers %s"):format(table.concat(durs, ", "),
      tostring(AUCTION_DURATION_ONE), tostring(AUCTION_DURATION_TWO), tostring(AUCTION_DURATION_THREE), GL.QoL.LastBag(),
      table.concat(tabs, ",")))
  end)
  part("Sale mail", function()
    line(("Sale mail subject: %s | realm name %q, realm id %s"):format(tostring(AUCTION_SOLD_MAIL_SUBJECT),
      tostring(GetRealmName and GetRealmName() or ""), tostring(GetRealmID and GetRealmID() or "?")))
  end)
  part("Mounts", function()
    if GL.Mounts and GL.Mounts.Looks then
      local n, pics = 0, 0
      for _, e in pairs(GL.Mounts.Looks()) do n = n + 1; if e.display and e.display ~= 0 then pics = pics + 1 end end
      local matched = 0
      for _, m in ipairs(GL.MOUNTS or {}) do if GL.Mounts.Look(m) then matched = matched + 1 end end
      line(("Mount pictures: journal %s, %d mounts, %d with a model, %d of our %d matched"):format(C_MountJournal and "yes" or "no",
        n, pics, matched, #(GL.MOUNTS or {})))
    end
  end)
  part("Gear planner", function()
    if GL.ITEMDB and GL.Gear then
      local n = 0
      for _ in pairs(GL.ITEMDB) do n = n + 1 end
      local f = GL.Gear.funnel
      line(("Gear planner: %d items in the database%s"):format(n, f and (", last ranking: %d candidates, %d usable, %d from the database, %d from the game, %d estimated"):format(
        f.candidates or 0, f.usable or 0, f.db or 0, f.scored or 0, f.estimated or 0) or ""))
    end
  end)
  part("Group finder", function()
    local GF = GL.GroupFinder
    if GF then
      local okC, cat = pcall(GF.Category)
      line(("Group finder: board %s (category %s), %d chat posts, %d listings, LookingForGroup channel %s%s"):format(GF.HasBoard() and "readable" or "not readable",
        tostring(okC and cat), #GF.Posts(), #GF.listings, tostring(GetChannelName and GetChannelName("LookingForGroup")), GF.problem and (" | " .. GF.problem) or ""))
    end
  end)
  part("Fishing", function()
    local FB = GL.Fishing
    if FB then
      local fr, fm = FB.Skill()
      local zt, zinfo, zwhere = FB.Zone()
      local ok, soft = pcall(function() return C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("SoftTargetInteract") end)
      line(("Fishing: %s/%s, pole %s, water %s (%s) | key %s mode %s next %s | sound %s | soft interact %s | lure on %s"):format(tostring(fr), tostring(fm),
        tostring((FB.PoleEquipped())), zinfo and (zinfo.cast .. "/" .. zinfo.sure) or "?", tostring(zwhere or zt), table.concat(FB.Keys(), ","),
        tostring(FB.keyMode), tostring(FB.next), FB.SoundMode(), tostring(ok and soft), tostring((FB.LureOn()))))
    end
  end)
  part("Quest glow", function()
    local NG, QG = GL.NodeGlow, GL.QuestGlow
    local set = {}
    for _, k in ipairs(NG.SOFT) do set[#set + 1] = k:gsub("SoftTarget", "") .. " " .. tostring(C_CVar and C_CVar.GetCVar and C_CVar.GetCVar(k)) end
    line(("Quest glow: %s, hide NPC icons %s | %s"):format(GL.settings.questGlow and "on" or "off", tostring(GL.settings.hideNpcIcons), table.concat(set, ", ")))
    local n, m = 0, 0
    for _ in pairs(QG.objects) do n = n + 1 end
    for _ in pairs(QG.Learned()) do m = m + 1 end
    line(("  objects known %d, learned %d, settings set back by something else %d times%s"):format(n, m, NG.fought or 0, NG.foughtOver and (" (last: " .. NG.foughtOver .. ")") or ""))
    for i = 1, math.min(8, #NG.log) do line("  " .. NG.log[i].t .. "  " .. NG.log[i].text) end
  end)
  part("Market", function()
    local m = GL:Market()
    line(("Auction house open: %s | scanner: %s | throttle ready: %s"):format(tostring(GL.ahOpen == true), GL.Scanner.state,
      tostring(C_AuctionHouse and C_AuctionHouse.IsThrottledMessageSystemReady and C_AuctionHouse.IsThrottledMessageSystemReady() or false)))
    line(("Market: %d items, %d with history, last scan %s"):format(count(m.items), count(m.history),
      m.scanned > 0 and (math.floor((time() - m.scanned) / 60) .. " min ago") or "never"))
  end)
  part("Item data", function()
    local name = GL.ItemInfo(2589)
    line("Item data (Linen Cloth): " .. (name and ("loaded as \"" .. name .. "\"") or "not loaded yet (normal on first try)"))
  end)
  part("Saved", function()
    line(("Saved: %d known recipe lists, %d characters' bags, %d ledger entries, theme %s"):format(count(GL.db.known),
      count(GL.db.inv), GL.db.ledger and #GL.db.ledger.entries or 0, GL.Art.Theme().id))
  end)
  part("Live search", function()
    if live then line(live) end
  end)
  part("TSM", function()
    local T = GL.TSM
    if T:Available() then
      local low, mkt = T:Get("lowest", 2589), T:Get("market", 2589)
      line(("TSM: found, auction prices from %s; Linen Cloth min buyout %s, market value %s"):format(GL.settings.prices or "auto",
        low and GL.Money(low, true) or "none", mkt and GL.Money(mkt, true) or "none"))
    else
      line("TSM: not installed")
    end
  end)
  part("Auctionator", function()
    if GL.Auctionator:Available() then
      local v = GL.Auctionator:Get(2589)
      line(("Auctionator: found; Linen Cloth %s"):format(v and GL.Money(v, true) or "not priced yet"))
    else
      line("Auctionator: not installed")
    end
  end)
  part("Questie", function()
    local Src = GL.GearSources
    line(("Questie database: %s%s"):format(Src:Available() and ("found via " .. tostring(Src.via)) or ("not available. " .. (Src:Problem() or "")),
      Src:Available() and (", gear sources " .. Src.state .. (Src.count and (", " .. Src.count .. " items") or "")) or ""))
    if Src.problem then line("  Problem: " .. Src.problem) end
    local k = Src.kinds
    if k then
      line(("  %d items in Questie, %d wearable: %d quest rewards, %d dungeon drops, %d other drops, %d sold by vendors")
        :format(k.total, k.wearable, k.Quest or 0, k.Dungeon or 0, k.Drop or 0, k.Vendor or 0))
    end
  end)
  part("Your position", function()
    local map, px, py = GL.Nav.Player()
    line(("Your position: %s"):format(map and ("map %d at %.1f, %.1f, facing %s"):format(map, px * 100, py * 100,
      tostring(GetPlayerFacing and GetPlayerFacing())) or "unknown here"))
  end)
  part("Following", function()
    local h = GL.Hunts:Followed()
    if h then
      local text, step = GL.Hunts:Now(h)
      line(("Following %s: %s (%d map points)"):format(h.name or h.id, text, step and step.points and #step.points or 0))
    end
  end)
  part("Best in slot", function()
    local f = GL.Gear.funnel
    if f then
      line(("Best in Slot (%s tab, level %d): %d with a matching source, %d your class can use, %d loaded with stats, %d listed from Questie's data while loading, %d without stats, %d above your level")
        :format(f.kind, f.level, f.candidates, f.usable, f.scored, f.estimated, f.noStats, f.tooHigh))
    else
      line("Best in Slot: not opened yet this session (open it, then run diagnostics again)")
    end
  end)
  part("Request queue", function()
    local qs = GL.AHQ.stats
    line(("Request queue: %d sent, %d retried, %d dropped by the server and resent, %d gave up"):format(qs.sent, qs.retried, qs.dropped, qs.failed))
  end)
  part("Errors", function()
    -- only this version's errors: ones from before an update were fixed or are no longer relevant
    local errs, older = {}, 0
    local now = GL.Version()
    for _, e in ipairs(GL.db.errors or {}) do if e.v == now then errs[#errs + 1] = e else older = older + 1 end end
    line(("Errors logged in %s: %d%s"):format(now, #errs, older > 0 and ("  (%d from older versions not shown; Tools > Clear errors removes them)"):format(older) or ""))
    for i = math.max(1, #errs - 4), #errs do
      local e = errs[i]
      local stamp = date and date("%m-%d %H:%M", e.t)
      line(("  %s  %s"):format(type(stamp) == "string" and stamp or tostring(e.t), e.msg))
    end
  end)
  part("Result", function()
    line(missing == 0 and "Result: every game function Gilded Ledger uses is present."
      or ("Result: %d game functions are missing; the features that use them will not work."):format(missing))
  end)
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
    f:SetSize(620, 360); f:SetPoint("CENTER"); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:SetToplevel(true); f:SetClampedToScreen(true)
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
  f:Show(); f:Raise() -- (shown first: a box that's out of sight can't take the keyboard)
  f.title:SetText((heading or "Gilded Ledger diagnostics") .. " - press Ctrl+C to copy")
  f.edit:SetText(text)
  f.edit:SetFocus()
  f.edit:HighlightText()
end

-- the window comes up at once; at the auction house the live search's answer is added when it's there
function Diag:Run()
  local function report(live)
    local ok, text, missing = pcall(self.Report, self, live)
    if not ok then text, missing = "The report itself failed: " .. tostring(text), nil; GL.LogError("diagnostics: " .. text) end
    self.last = text
    self:Show(text)
    return missing
  end
  local answered = false
  local function done(live)
    answered = true
    local missing = report(live)
    GL:Print(missing == nil and "Diagnostics done, with a problem. Please copy the report." or missing == 0 and "Diagnostics done: everything Gilded Ledger needs is present." or
      ("Diagnostics done: %d game functions are missing. See the report window."):format(missing))
  end
  local ok, e = pcall(self.LiveTest, self, function(live)
    if answered then return end
    if self.frame and self.early and not self.frame:IsShown() then answered = true; return end -- (you closed it meanwhile)
    done(live)
  end)
  if not ok then done("Live search: failed - " .. tostring(e))
  elseif not answered then self.early = true; report("Live search: asking the auction house...") end
  if answered then self.early = nil end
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
-- whose frame: the game knows which file made it (Interface/AddOns/<name>/...); its names are the fallback
local function maker(f)
  local ok, src = pcall(function() return f.GetSourceLocation and f:GetSourceLocation() end)
  if ok and GL.QoL and GL.QoL.Plain then src = GL.QoL.Plain(src) end
  local addon = ok and type(src) == "string" and src:match("[Aa]dd[Oo]ns[\\/]([^\\/]+)")
  if not addon then return nil end
  if addon == "GildedLedger" then return "Gilded Ledger", src end
  if addon:find("^Blizzard_") then return "the game", src end
  return "addon: " .. addon, src
end
local function owner(f)
  local hops = 0
  while f and hops < 12 do
    if rawget(f, "glOwn") then return "Gilded Ledger" end
    local ok, n = pcall(function() return f:GetName() end)
    if ok and n then
      if n:find("^GildedLedger") then return "Gilded Ledger" end
      if n == "WorldFrame" then return "the game world" end
      if n == "UIParent" then return nil end
    end
    local who = maker(f)
    if who then return who end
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
  out[#out + 1] = ("mouseover unit: %s"):format(mo and tostring((UnitName("mouseover"))) or "none")
  local si = UnitExists and UnitExists("softinteract")
  out[#out + 1] = ("soft-interact target: %s"):format(si and tostring((UnitName("softinteract"))) or "none")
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

-- ------------------------------------------------------------------ /gl clicks (2.67.0)
-- Records your next clicks: what was under the cursor, whose it was, what the game thought you pointed at, and whether
-- anything opened. Play normally for a bit, then /gl clicks again (or 25 clicks) shows it. Only listens while recording.
local CK = { MAX = 25, WAIT = 1.2 }
Diag.Clicks = CK
local WORKED = { "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "MERCHANT_SHOW", "TRAINER_SHOW",
  "LOOT_OPENED", "MAIL_SHOW", "BANKFRAME_OPENED", "TAXIMAP_OPENED", "AUCTION_HOUSE_SHOW", "UNIT_SPELLCAST_SENT", "PLAYER_TARGET_CHANGED" }
local function hidden(v) if GL.QoL and GL.QoL.Plain then return GL.QoL.Plain(v) end return v end
local function unit(u)
  local ok, e = pcall(UnitExists, u)
  if not ok or not hidden(e) then return nil end
  local okN, n = pcall(UnitName, u)
  n = okN and hidden(n)
  return type(n) == "string" and n or "(hidden name)"
end
function CK.Size(f)
  local ok, w, h = pcall(function() return hidden(f:GetWidth()), hidden(f:GetHeight()) end)
  return ok and type(w) == "number" and type(h) == "number" and (" %dx%d"):format(w, h) or ""
end
function CK.Down(button)
  if not CK.on or (button ~= "LeftButton" and button ~= "RightButton") then return end
  local foci = GetMouseFoci and GetMouseFoci() or GetMouseFocus and { GetMouseFocus() } or {}
  local f = foci[1]
  local world = f == nil or f == WorldFrame
  local tip = GameTooltip and GameTooltip:IsShown() and _G.GameTooltipTextLeft1 and hidden(_G.GameTooltipTextLeft1:GetText())
  CK.list[#CK.list + 1] = { at = GetTime(), button = button == "LeftButton" and "left" or "right", world = world,
    frame = not world and (fname(f) .. CK.Size(f)) or nil, owner = not world and owner(f) or nil, over = unit("mouseover"), soft = unit("softinteract"),
    tip = type(tip) == "string" and tip or nil }
  if #CK.list >= CK.MAX then C_Timer.After(CK.WAIT, function() if CK.on then CK.Stop() end end) end
end
function CK.Opened(event, who)
  if event == "UNIT_SPELLCAST_SENT" and who ~= "player" then return end
  local c = CK.on and CK.list[#CK.list]
  if c and not c.got and GetTime() - c.at <= CK.WAIT then c.got = event end
end
function CK.Report()
  local out = { "Gilded Ledger " .. (GL.Version and GL.Version() or "") .. " - click check" }
  local ours, others, nothing = 0, 0, 0
  for i, c in ipairs(CK.list) do
    if c.owner == "Gilded Ledger" then ours = ours + 1 elseif not c.world then others = others + 1
    elseif not (c.over or c.tip) then nothing = nothing + 1 end
    out[#out + 1] = ("%d. %s click on %s | pointing at %s | tooltip %s | soft target %s | %s%s"):format(i, c.button,
      c.world and "the world" or ("a frame: %s%s"):format(c.frame or "?", c.owner and (" (" .. c.owner .. ")") or ""),
      c.over or "no unit", c.tip or "none", c.soft or "none", c.got and ("then " .. c.got) or "nothing happened", c.swept and " | MINIMAP CHECK RUNNING" or "")
  end
  table.insert(out, 2, ("%d clicks: %d on Gilded Ledger frames, %d on other frames, %d on the world with nothing under the mouse"):format(#CK.list, ours, others, nothing))
  local set = {}
  for _, k in ipairs(GL.NodeGlow and GL.NodeGlow.SOFT or {}) do
    set[#set + 1] = k:gsub("SoftTarget", "") .. " " .. tostring(C_CVar and C_CVar.GetCVar and C_CVar.GetCVar(k))
  end
  out[#out + 1] = "settings: " .. table.concat(set, ", ")
  out[#out + 1] = ("on: quest glow %s, box run %s, double-click fishing %s"):format(tostring(GL.settings.questGlow or false),
    tostring(GL.LockGuide and GL.LockGuide.Running() ~= nil or false), tostring(GL.settings.fishDouble or false))
  return table.concat(out, "\n")
end
function CK.Start()
  if not CK.frame then
    CK.frame = CreateFrame("Frame")
    CK.frame:SetScript("OnEvent", function(_, e, a) if e == "GLOBAL_MOUSE_DOWN" then pcall(CK.Down, a) else pcall(CK.Opened, e, a) end end)
  end
  CK.on, CK.list = true, {}
  pcall(CK.frame.RegisterEvent, CK.frame, "GLOBAL_MOUSE_DOWN")
  for _, e in ipairs(WORKED) do pcall(CK.frame.RegisterEvent, CK.frame, e) end
  GL:Print("Recording your clicks. Click NPCs and quest items as you normally would, then type /gl clicks again to see what got in the way.")
end
function CK.Stop()
  CK.on = false
  CK.frame:UnregisterAllEvents()
  Diag:Show(CK.Report(), "Click check")
end
function CK.Toggle() if CK.on then CK.Stop() else CK.Start() end end

-- ------------------------------------------------------------------ /gl boxes (2.68.0)
-- "It's like there's an invisible box on screen": finds every frame that catches the mouse but shows nothing, draws a
-- red outline round it with a number, and lists whose it is. /gl boxes free 3 lets clicks through number 3 (until the
-- next /reload). Gilded Ledger's own visible frames get a gold outline. /gl boxes again takes the outlines away.
local BX = { MIN = 12, MAX = 60, SECONDS = 60, marks = {}, freed = {} }
Diag.Boxes = BX
local function shows(r) -- a texture or text you could actually see
  if not (r.IsVisible and r:IsVisible()) then return false end
  if (hidden(r:GetAlpha()) or 1) < 0.03 then return false end
  local kind = r.GetObjectType and r:GetObjectType()
  if kind == "FontString" then local t = hidden(r:GetText()); return t == nil or t ~= "" end
  if kind == "Texture" then
    if (r.GetDrawLayer and r:GetDrawLayer()) == "HIGHLIGHT" then return false end
    return (r.GetTexture and r:GetTexture() ~= nil) or (r.GetAtlas and r:GetAtlas() ~= nil) or false
  end
  return kind ~= "MaskTexture" and kind ~= "Line"
end
local PAINTS = { Model = true, PlayerModel = true, ModelScene = true, Cooldown = true, StatusBar = true, MessageFrame = true, ScrollingMessageFrame = true,
  Minimap = true, MovieFrame = true, Browser = true, ArchaeologyDigSiteFrame = true, QuestPOIFrame = true }
local function painted(f, depth)
  if PAINTS[f.GetObjectType and f:GetObjectType() or ""] then return true end
  for _, r in ipairs({ f:GetRegions() }) do if shows(r) then return true end end
  if depth < 5 then
    for _, c in ipairs({ f:GetChildren() }) do
      if not (c.IsForbidden and c:IsForbidden()) and c:IsVisible() and painted(c, depth + 1) then return true end
    end
  end
  return false
end
local function rect(f)
  local l, b, w, h = f:GetScaledRect()
  l, b, w, h = hidden(l), hidden(b), hidden(w), hidden(h)
  if not (type(l) == "number" and type(b) == "number" and type(w) == "number" and type(h) == "number") then return nil end
  local s = UIParent:GetEffectiveScale()
  return l / s, b / s, w / s, h / s
end
function BX.Look(f)
  if (f.IsForbidden and f:IsForbidden()) or f == WorldFrame or f == UIParent or f.glMark then return nil end
  if not f:IsVisible() then return nil end
  local mouse = f.IsMouseClickEnabled and f:IsMouseClickEnabled() or (not f.IsMouseClickEnabled and f:IsMouseEnabled())
  if not hidden(mouse) then return nil end
  local l, b, w, h = rect(f)
  if not l or w < BX.MIN or h < BX.MIN then return nil end
  local W, H = UIParent:GetWidth(), UIParent:GetHeight()
  if l >= W or b >= H or l + w <= 0 or b + h <= 0 then return nil end -- off screen
  local ghost = (f.GetEffectiveAlpha and hidden(f:GetEffectiveAlpha()) or 1) < 0.05
  if not ghost and not painted(f, 0) then
    -- (a see-through button over something you can see, like an icon in a window, is no surprise)
    ghost = true
    local p, hops = f:GetParent(), 0
    while p and p ~= UIParent and p ~= WorldFrame and hops < 8 do
      if p.IsForbidden and p:IsForbidden() then break end
      for _, r in ipairs({ p:GetRegions() }) do if shows(r) then ghost = false end end
      if not ghost then break end
      p, hops = p:GetParent(), hops + 1
    end
  end
  return { f = f, l = l, b = b, w = w, h = h, ghost = ghost, name = fname(f), who = owner(f), src = select(2, maker(f)), strata = hidden(f:GetFrameStrata()) }
end
function BX.Find()
  local ghosts, ours, n = {}, {}, 0
  local f = EnumerateFrames and EnumerateFrames()
  while f do
    local ok, d = pcall(BX.Look, f)
    if ok and d then
      n = n + 1
      if d.ghost then ghosts[#ghosts + 1] = d elseif d.who == "Gilded Ledger" then ours[#ours + 1] = d end
    end
    f = EnumerateFrames(f)
  end
  table.sort(ghosts, function(a, b) return a.w * a.h > b.w * b.h end)
  return ghosts, ours, n
end
local function mark(i)
  local m = BX.marks[i]
  if m then return m end
  m = CreateFrame("Frame", nil, UIParent); m.glMark = true
  m:SetFrameStrata("TOOLTIP"); m:EnableMouse(false)
  m.fill = m:CreateTexture(nil, "BACKGROUND"); m.fill:SetAllPoints()
  m.lines = {}
  for k, p in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" }, { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local t = m:CreateTexture(nil, "OVERLAY"); t:SetPoint(p[1]); t:SetPoint(p[2])
    if k <= 2 then t:SetHeight(2) else t:SetWidth(2) end
    m.lines[k] = t
  end
  m.text = m:CreateFontString(nil, "OVERLAY", "GameFontNormal"); m.text:SetPoint("TOPLEFT", 4, -4)
  BX.marks[i] = m
  return m
end
local function outline(i, d, label, r, g, b)
  local m = mark(i)
  m:ClearAllPoints(); m:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", d.l, d.b); m:SetSize(d.w, d.h)
  m.fill:SetColorTexture(r, g, b, 0.12)
  for _, t in ipairs(m.lines) do t:SetColorTexture(r, g, b, 1) end
  m.text:SetText(label); m.text:SetTextColor(r, g, b); m:Show()
end
function BX.Hide() BX.on = false; for _, m in ipairs(BX.marks) do m:Hide() end end
function BX.Report(ghosts, ours, n)
  local out = { "Gilded Ledger " .. (GL.Version and GL.Version() or "") .. " - invisible boxes",
    ("%d frames catch the mouse right now; %d of them show nothing (red, biggest first)."):format(n, #ghosts),
    "To let clicks through one until the next /reload:  /gl boxes free 1", "" }
  for i, d in ipairs(ghosts) do
    out[#out + 1] = ("%d. %s  [%s]  %dx%d at %d, %d  %s%s"):format(i, d.name, d.who or "unknown", d.w, d.h, d.l, d.b, tostring(d.strata), d.src and ("  " .. d.src) or "")
  end
  if #ghosts == 0 then out[#out + 1] = "None." end
  out[#out + 1] = ""; out[#out + 1] = ("Gilded Ledger's own, visible (gold): %d"):format(#ours)
  for _, d in ipairs(ours) do out[#out + 1] = ("  %s  %dx%d at %d, %d"):format(d.name, d.w, d.h, d.l, d.b) end
  local c = rawget(_G, "GroupLootContainer")
  if c then out[#out + 1] = ("game's loot roll holder: shown %s, catches the mouse %s"):format(tostring(c:IsShown()), tostring(c:IsMouseEnabled())) end
  return table.concat(out, "\n")
end
function BX.Show()
  local ghosts, ours, n = BX.Find()
  BX.Hide(); BX.on, BX.list = true, ghosts
  local k = 0
  for i, d in ipairs(ghosts) do if k < BX.MAX then k = k + 1; outline(k, d, i .. "  " .. (d.who or d.name), 1, 0.2, 0.2) end end
  for _, d in ipairs(ours) do if k < BX.MAX then k = k + 1; outline(k, d, "Gilded Ledger", 1, 0.8, 0.2) end end
  Diag:Show(BX.Report(ghosts, ours, n), "Invisible boxes")
  local turn = {}; BX.turn = turn
  C_Timer.After(BX.SECONDS, function() if BX.turn == turn and BX.on then BX.Hide() end end)
end
function BX.Free(i)
  local d = BX.list and BX.list[i]
  if not d then GL:Print("Type /gl boxes first, then /gl boxes free and the number on the red box."); return end
  if InCombatLockdown and InCombatLockdown() then GL:Print("Not in combat: try again after the fight."); return end
  local ok = pcall(d.f.EnableMouse, d.f, false)
  if BX.marks[i] then BX.marks[i]:Hide() end
  GL:Print(ok and ("Clicks go through %s (%s) now, until the next /reload."):format(d.name, d.who or "unknown") or "The game doesn't allow that for this one.")
end
function BX.Slash(arg)
  local i = arg and tonumber(arg:match("free%s*(%d+)"))
  if i then BX.Free(i) elseif BX.on then BX.Hide() else BX.Show() end
end
