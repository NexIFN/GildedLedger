-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Price watch (2.96.0): items you want at your price. While the auction house is open they are looked up one at a time, a
-- few seconds apart and only when nothing else is asking it something; every scan and shared price is read too. Also here:
-- how far a price can be trusted, price answers in chat, and a word when a vendor just got something the auction house pays
-- more for.
local _, GL = ...
local W = {}
GL.Watch = W
GL.defaults.watchLive, GL.defaults.watchSound, GL.defaults.watchPopup = true, true, true
GL.defaults.priceChat, GL.defaults.vendorWarn = false, true
W.MAX, W.EVERY, W.AGAIN = 40, 5, 15 * 60
local Plain = function(v) return GL.QoL.Plain(v) end

-- { [item id] = { max = copper each, now, at, told, toldAt } }, one list for all your characters
function W.DB() GL.db.watch = GL.db.watch or {}; return GL.db.watch end
function W.Count() local n = 0; for _ in pairs(W.DB()) do n = n + 1 end; return n end
local function changed() GL:Fire("WATCH_CHANGED") end
-- a price to start from: a fifth under the usual one, rounded to something readable
function W.Suggest(id)
  local p = GL.Prices.Info(id)
  local v = p and (p.usual or p.price)
  if not v then return nil end
  v = math.floor(v * 0.8)
  local step = v >= 100000 and 1000 or v >= 10000 and 100 or v >= 1000 and 10 or 1
  return math.max(1, math.floor(v / step) * step)
end
function W.Add(id, max)
  id = tonumber(id)
  local db = W.DB()
  if not id then return nil end
  if not db[id] and W.Count() >= W.MAX then GL:Print(("The watch list holds %d items. Take one off first."):format(W.MAX)); return nil end
  db[id] = db[id] or {}
  db[id].max = max or db[id].max or W.Suggest(id) or nil
  db[id].told, db[id].toldAt = nil, nil
  GL.Load(id); changed()
  return db[id]
end
function W.Remove(id) W.DB()[id] = nil; changed() end

-- a price was seen: worth telling?
function W.See(id, price, qty, quiet)
  local e = W.DB()[id]
  if not (e and price) then return end
  e.now, e.at, e.qty = price, time(), qty
  if not e.max or price > e.max then e.told = nil; return end
  -- once per price: again only when it got cheaper still, or after a while
  if e.told and price >= e.told and time() - (e.toldAt or 0) < W.AGAIN then return end
  e.told, e.toldAt = price, time()
  if not quiet then W.Tell(id, price, qty) end
  return true
end
function W.Deal(id)
  local e = W.DB()[id]
  local own = GL.Lowest(id)
  return { kind = "Materials", need = 100000, units = 1, cap = e and e.max, maxUnit = e and e.max or 0, key = own and GL.KeyOf(own) or tostring(id), itemID = id,
    itemKey = GL.ItemKey(own or { itemID = id }), needsKey = own and own.needsKey, name = GL.ItemName(id), link = own and own.link or select(2, GL.ItemInfo(id)),
    icon = GL.ItemIcon(id), quality = select(3, GL.ItemInfo(id)) or 1, detail = "From your price watch" }
end

-- ------------------------------------------------------------------ the pop-up
W.STAY = 12
local pop
local function build()
  local kit = GL.UI.kit
  local f = kit.box(UIParent, 330, 92, "window"); f:Hide()
  f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
  local at = GL.settings.watchPopPos
  if at then f:SetPoint(at[1], UIParent, at[2], at[3], at[4]) else f:SetPoint("TOP", UIParent, "TOP", 0, -120) end
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local a, _, b, x, y = self:GetPoint(); GL.settings.watchPopPos = { a, b, x, y } end)
  f.icon = kit.icon(f, 36); f.icon:SetPoint("TOPLEFT", 14, -14)
  GL.UI.ItemHover(f, f.icon, function() return f.id end)
  f.name = kit.text(f, 14, kit.C.text); f.name:SetPoint("TOPLEFT", 62, -13); f.name:SetWidth(230)
  f.sub = kit.text(f, 12, kit.C.gold); f.sub:SetPoint("TOPLEFT", 62, -33); f.sub:SetWidth(250)
  f.close = kit.button(f, "x", 20, 18, function() f:Hide() end); f.close:SetPoint("TOPRIGHT", -8, -8)
  f.buy = kit.button(f, "Look and buy", 120, 24, function() f:Hide(); GL.UI:Show("watch"); GL.Buy:Open(W.Deal(f.id)) end); f.buy:SetPoint("BOTTOMLEFT", 62, 9)
  f.list = kit.button(f, "Watch list", 90, 24, function() f:Hide(); GL.UI:Show("watch") end); f.list:SetPoint("LEFT", f.buy, "RIGHT", 6, 0)
  f:SetScript("OnUpdate", function(self, dt)
    if self:IsMouseOver() then self.left = math.max(self.left, 2) end
    self.left = self.left - dt
    if self.left <= 0 then self:Hide() else self:SetAlpha(math.min(1, self.left)) end
  end)
  return f
end
function W.Tell(id, price, qty)
  local name = GL.ItemName(id)
  local link = select(2, GL.ItemInfo(id)) or name
  GL:Print(("Price watch: %s for %s each%s (you wanted %s or less)."):format(link, GL.Money(price, true),
    qty and qty > 1 and (", " .. qty .. " listed") or "", GL.Money(W.DB()[id].max, true)))
  if GL.settings.watchSound ~= false and PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.UI_70_ARTIFACT_FORGE_TRAIT_GOLD_TRAIT or SOUNDKIT.READY_CHECK, "Master") end
  if GL.settings.watchPopup == false or not GL.ahOpen or (InCombatLockdown and InCombatLockdown()) then return end
  pop = pop or build(); W.pop = pop
  pop.id, pop.left = id, W.STAY
  pop.icon:SetTexture(GL.ItemIcon(id)); pop.name:SetText(name)
  pop.sub:SetText(("%s each%s"):format(GL.Money(price, true), qty and qty > 1 and ("  -  %d listed"):format(qty) or ""))
  pop:SetAlpha(1); pop:Show()
end

-- ------------------------------------------------------------------ looking
-- cheapest listing that isn't yours, and how many at your price or less
local function answer(id, itemKey)
  local A, low, n = C_AuctionHouse, nil, 0
  local max = (W.DB()[id] or {}).max or 0
  local function row(unit, q)
    if q <= 0 or not unit then return end
    if not low or unit < low then low = unit end
    if unit <= max then n = n + q end
  end
  if itemKey then
    for i = 1, A.GetNumItemSearchResults(itemKey) do
      local r = A.GetItemSearchResultInfo(itemKey, i)
      if r and r.buyoutAmount and not r.containsOwnerItem then local unit, q = GL.ItemRow(r, id); row(unit, q) end
    end
  else
    if GL.AHQ.AllZeroCommodity(id) then return nil end
    for i = 1, A.GetNumCommoditySearchResults(id) do
      local r = A.GetCommoditySearchResultInfo(id, i)
      if r then row(r.unitPrice, r.quantity - (r.numOwnerItems or 0)) end
    end
  end
  return low, n
end
-- (any answer counts, also to a search of your own)
GL:On("COMMODITY_SEARCH_RESULTS_UPDATED", function(id)
  if GL.db and W.DB()[id] then local low, n = answer(id); if low then W.See(id, low, n); changed() end end
end)
GL:On("ITEM_SEARCH_RESULTS_UPDATED", function(key)
  local id = type(key) == "table" and key.itemID
  if id and GL.db and W.DB()[id] then local low, n = answer(id, key); if low then W.See(id, low, n); changed() end end
end)

local order, at = {}, 0
function W.Idle()
  return GL.ahOpen and GL.settings.watchLive ~= false and GL.Scanner.state == "idle" and GL.FullScan.state == "idle" and not GL.AHQ:Busy()
    and GetTime() >= GL.AHQ.foreignUntil + 2 and not (GL.Buy.panel and GL.Buy.panel.shade:IsShown())
    and not (GL.Sell.state == "checking" or GL.Sell.state == "posting" or GL.Sell.state == "warned")
end
function W.Next()
  if not W.Idle() then return end
  local db = W.DB()
  at = at + 1
  if at > #order then
    order, at = {}, 1
    for id, e in pairs(db) do if e.max then order[#order + 1] = id end end
    table.sort(order, function(a, b) return (db[a].at or 0) < (db[b].at or 0) end)
  end
  local id = order[at]
  if not (id and db[id]) then return end
  local own = GL.Lowest(id)
  local key = GL.ItemKey(own or { itemID = id })
  W.asking = id
  GL.AHQ:Send({ owner = "watch", timeout = 6, retries = 0,
    send = function()
      local info = C_AuctionHouse.GetItemKeyInfo and C_AuctionHouse.GetItemKeyInfo(key)
      local E = Enum and Enum.AuctionHouseSortOrder
      C_AuctionHouse.SendSearchQuery(key, { { sortOrder = (info and not info.isCommodity) and (E and E.Buyout or 4) or (E and E.Price or 0), reverseSort = false } }, false)
    end,
    done = function(event, a)
      return (event == "COMMODITY_SEARCH_RESULTS_UPDATED" and a == id) or (event == "ITEM_SEARCH_RESULTS_UPDATED" and type(a) == "table" and a.itemID == id)
    end })
  return id
end
local ticker
GL:On("AUCTION_HOUSE_SHOW", function()
  if ticker then ticker:Cancel() end
  ticker = C_Timer.NewTicker(W.EVERY, function() if next(W.DB()) then W.Next() end end)
end)
GL:On("AUCTION_HOUSE_CLOSED", function() if ticker then ticker:Cancel(); ticker = nil end; order, at = {}, 0 end)
-- after a scan: the whole list at once
GL:On("SCAN_DONE", function()
  local told = 0
  for id in pairs(W.DB()) do
    local e = GL.Lowest(id)
    if e and e.min and time() - (e.t or 0) < 3600 and W.See(id, e.min, nil, told >= 5) then told = told + 1 end
  end
  changed()
end)

-- One price a day, kept for two months, for the things worth following that long: materials and whatever you watch. (The
-- ordinary history holds the last scans of everything; a month of all 25,000 things would swell the saved file.)
W.DAYS = 60
function W.NoteDay(m, id, price, qty)
  m.daily = m.daily or {}
  local day, l = math.floor(time() / 86400), m.daily[id] or ""
  local last, was, wasQ = l:match("(%d+):(%d+):(%d+)$")
  if tonumber(last) == day then -- (again the same day: the lower half counts, a price seen twice isn't two days)
    l = l:gsub("%s?%d+:%d+:%d+$", "")
    price, qty = math.floor((tonumber(was) + price) / 2), math.max(tonumber(wasQ), qty)
  end
  l = (l ~= "" and l .. " " or "") .. ("%.0f:%.0f:%.0f"):format(day, price, qty)
  local _, n = l:gsub(":%d+:", "%0")
  if n > W.DAYS then l = l:gsub("^%S+%s", "") end
  m.daily[id] = l
end
function W.NoteDays()
  local m, now = GL:Market(), time()
  local function note(id)
    local e = GL.Lowest(id)
    if e and e.min and now - (e.t or 0) < 3600 then W.NoteDay(m, id, e.min, e.qty or 1) end
  end
  local n = 0
  for id in pairs(GL.Items) do note(id); n = n + 1; if n % 50 == 0 then GL.Yield() end end
  for id in pairs(W.DB()) do if not GL.Items[id] then note(id) end end
end
GL:On("SCAN_DONE", function() C_Timer.After(4, function() GL.Run("watchdays", W.NoteDays, true) end) end)
-- the prices of an item over time: a point a day, then the last scans one by one: { time, price, listed, ... }
function W.History(id)
  local m, e = GL:Market(), GL.Lowest(id)
  local h = e and m.history[GL.KeyOf(e) or ""]
  h = h and GL.FlatHistory(h) or {}
  local from, out = h[1] or math.huge, {}
  for day, price, qty in (m.daily and m.daily[id] or ""):gmatch("(%d+):(%d+):(%d+)") do
    local t = day * 86400 + 43200
    if t < from - 43200 and t > (out[#out - 2] or 0) then out[#out + 1] = t; out[#out + 1] = tonumber(price); out[#out + 1] = tonumber(qty) end
  end
  for i = 1, #h do out[#out + 1] = h[i] end
  return out
end

-- finding an item by a piece of its name among everything seen on the auction house
function W.Find(q, limit)
  q = (q or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  local out = {}
  if #q < 3 then return out end
  GL.Lowest(0)
  local byId = C_Item and C_Item.GetItemNameByID
  local map = GL.idIndex and GL.idIndex.map or {}
  if W.names == nil or W.namesFor ~= map then W.names, W.namesFor = {}, map end
  local done = {}
  local function try(id, name)
    if done[id] or type(name) ~= "string" then return end
    local at = name:lower():find(q, 1, true)
    if at then done[id] = true; out[#out + 1] = { id, name, at } end
  end
  for id, it in pairs(GL.Items) do try(id, it.n) end
  local n = 0
  for id in pairs(map) do
    local name = W.names[id]
    if not name and byId then
      name = Plain(byId(id)); if name == "" then name = nil end
      W.names[id] = name
    end
    if name then try(id, name) end
    n = n + 1
    if n % 200 == 0 then GL.Yield() end
  end
  table.sort(out, function(a, b) if a[3] ~= b[3] then return a[3] < b[3] end if #a[2] ~= #b[2] then return #a[2] < #b[2] end return a[1] < b[1] end)
  for i = #out, (limit or 8) + 1, -1 do out[i] = nil end
  return out
end

-- ------------------------------------------------------------------ how far to trust a price
-- An asking price nobody pays looks like a bargain's "usual price". What speaks for one: many scans over several days,
-- things really selling, a steady price, and another source that says the same.
W.TRUST = { "Shaky", "Fair", "Solid" }
W.TRUST_COLOR = { "|cfff26b6b", "|cfffab84d", "|cff73e68c" }
function W.Trust(id, key)
  local p = GL.Prices.Info(id)
  if not p then return nil end
  local e = GL.Lowest(id)
  key = key or e and GL.KeyOf(e)
  local s, why = 0, {}
  local function say(n, text) s = s + n; why[#why + 1] = { n > 0, text } end
  local h
  if e and key == GL.KeyOf(e) then h = W.History(id)
  else h = key and GL:Market().history[key]; h = h and GL.FlatHistory(h) or {} end
  local n = #h / 3
  local days = n > 1 and (h[#h - 2] - h[1]) / 86400 or 0
  if n >= 10 then say(2, ("%d scans"):format(n)) elseif n >= 4 then say(1, ("%d scans"):format(n)) else say(-1, n == 0 and "never scanned by you" or n == 1 and "one scan" or n .. " scans") end
  if days >= 3 then say(1, ("over %d days"):format(days)) end
  if (p.perDay or 0) >= 5 then say(2, "sells every day") elseif (p.perDay or 0) >= 1 then say(1, "sells now and then") elseif p.perDay then say(-1, "hardly ever sells") end
  if n >= 5 then
    local v = {}
    for i = 2, #h, 3 do v[#v + 1] = h[i] end
    table.sort(v)
    local a, b, mid = v[math.max(1, math.floor(#v * 0.25))], v[math.ceil(#v * 0.75)], v[math.ceil(#v / 2)]
    local spread = mid > 0 and (b - a) / mid or 0
    if spread <= 0.35 then say(1, "steady price") elseif spread >= 1 then say(-2, "jumps up and down") end
  end
  local o = GL.Prices.Outside(id)
  local usual, theirs = p.usual or p.price, o and (o.usual or o.price)
  if theirs and n >= 1 and usual and usual > 0 then
    local r = theirs / usual
    if r > 0.65 and r < 1.55 then say(2, o.from .. " agrees") elseif r < 0.4 then say(-3, ("%s says %s"):format(o.from, GL.Money(theirs, true))) end
  end
  return s >= 4 and 3 or s >= 1 and 2 or 1, why, s
end
function W.TrustText(id, key)
  local l = W.Trust(id, key)
  return l and (W.TRUST_COLOR[l] .. W.TRUST[l] .. "|r") or nil
end

-- ------------------------------------------------------------------ "?price Linen Cloth" in guild, party or a whisper
-- Answers once per question. With several Gilded Ledgers in the guild only the first one answers: the others see it and stay
-- quiet.
local function plainMoney(c)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  if g > 0 then return s > 0 and g < 100 and ("%dg %ds"):format(g, s) or g .. "g" end
  if s > 0 then return k > 0 and ("%ds %dc"):format(s, k) or s .. "s" end
  return k .. "c"
end
W.PlainMoney = plainMoney
function W.Reply(id)
  local p = GL.Prices.Info(id)
  local name = select(2, GL.ItemInfo(id)) or GL.ItemName(id)
  if not p then return ("%s: no price yet (Gilded Ledger)"):format(name) end
  local t = ("%s: %s each now"):format(name, plainMoney(p.price))
  if p.usual and math.abs(p.usual - p.price) > p.price * 0.05 then t = t .. (", usually %s"):format(plainMoney(math.floor(p.usual))) end
  local rate = GL.MarketInfo.RateText(p)
  if rate then t = t .. ", " .. rate end
  return ("%s (Gilded Ledger, %s old)"):format(t, GL.MarketInfo.Age(p.age or 0))
end
local ASK = { GUILD = "GUILD", PARTY = "PARTY", PARTY_LEADER = "PARTY", RAID = "RAID", RAID_LEADER = "RAID", WHISPER = "WHISPER" }
local lastSay, pending = 0, {}
function W.Asked(kind, msg, who)
  msg, who = Plain(msg), Plain(who)
  if type(msg) ~= "string" then return end
  -- someone else's Gilded Ledger was quicker
  local told = msg:find("(Gilded Ledger", 1, true) and pending[kind]
  if told then told.off = true; pending[kind] = nil end
  if GL.settings.priceChat ~= true then return end
  local q = msg:match("^[!?][Pp]rice%s+(.+)$") or msg:match("^[!?][Pp][Cc]%s+(.+)$")
  if not q or GetTime() - lastSay < 5 or (InCombatLockdown and InCombatLockdown()) then return end
  local ask = { kind = kind, who = who }
  pending[kind] = ask
  local function say(id)
    local wait = kind == "WHISPER" and 0.3 or 0.5 + math.random() * 2.5
    C_Timer.After(wait, function()
      if ask.off or not id then return end
      pending[kind] = nil; lastSay = GetTime()
      local send = C_ChatInfo and C_ChatInfo.SendChatMessage or SendChatMessage
      W.saidAt = GetTime()
      if send then pcall(send, W.Reply(id), kind, nil, kind == "WHISPER" and who or nil) end
    end)
  end
  local id = tonumber(q:match("item:(%d+)"))
  if id then return say(id) end
  GL.Run("pricechat", function() local f = W.Find(q, 1)[1]; say(f and f[1]) end)
end
-- (other addons saw WoW Forever refuse chat lines that no click sent: then this turns itself off instead of asking for trouble again)
GL:On("ADDON_ACTION_BLOCKED", function(addon)
  if addon ~= "GildedLedger" or not W.saidAt or GetTime() - W.saidAt > 1 or GL.settings.priceChat ~= true then return end
  GL.settings.priceChat = false
  GL:Print("The game doesn't let addons answer in chat by themselves. Price answers are switched off.")
end)
for ev in pairs(ASK) do GL.Register("CHAT_MSG_" .. ev); GL:On("CHAT_MSG_" .. ev, function(msg, who) W.Asked(ASK[ev], msg, who) end) end

-- ------------------------------------------------------------------ sold to a vendor what the auction house pays more for
function W.VendorLoss(id, count, link)
  local vendor = GL.SellPrice(id) or 0
  local p = GL.Prices.Info(id, link)
  if vendor <= 0 or not p then return nil end
  local price = math.min(p.price, p.usual or p.price)
  local ah = math.floor(price * (1 - GL.Cut() / 100))
  -- (worth a word: half as much again, and at least 20 silver; not on a price that says little)
  if ah < vendor * 1.5 or (ah - vendor) * count < 2000 or (p.perDay and p.perDay < 0.5) then return nil end
  return (ah - vendor) * count, ah, vendor
end
-- What you just sold is read from the merchant's buyback list. (Up to 2.97.1 the game's own "use this item" was listened to: that is
-- the function every click on a bag item runs, and an addon's hook on it can make the game refuse the click.)
local buyback, shopAt -- (the list last seen; when the merchant opened)
local function backList()
  local l = {}
  for i = 1, GetNumBuybackItems and GetNumBuybackItems() or 0 do
    local _, _, price, count, _, _, bound = GetBuybackItemInfo(i)
    local link = GetBuybackItemLink and GetBuybackItemLink(i)
    if link then l[#l + 1] = { link = link, count = count or 1, bound = bound, key = link .. ":" .. (count or 1) .. ":" .. (price or 0) } end
  end
  return l
end
function W.Sold()
  if not GL.db or not shopAt then return end
  local now, had = backList(), {}
  for _, e in ipairs(buyback or now) do had[e.key] = (had[e.key] or 0) + 1 end
  local first = not buyback or GetTime() - shopAt < 1 -- (the list of your last visit can come in late)
  buyback = now
  if first or GL.settings.vendorWarn == false then return end
  for _, e in ipairs(now) do
    if (had[e.key] or 0) > 0 then had[e.key] = had[e.key] - 1
    elseif not e.bound then
      local id = tonumber(e.link:match("item:(%d+)"))
      local lost, ah, vendor = nil, nil, nil
      if id then lost, ah, vendor = W.VendorLoss(id, e.count, e.link) end
      if lost then
        GL:Print(("You sold %s to the vendor for %s each; the auction house pays about %s. |cfffab84dBuy it back on the Buyback tab if that wasn't meant.|r")
          :format(e.link, GL.Money(vendor, true), GL.Money(ah, true)))
      end
    end
  end
end
GL.Register("MERCHANT_UPDATE")
GL:On("MERCHANT_SHOW", function() buyback, shopAt = nil, GetTime(); W.Sold() end)
GL:On("MERCHANT_UPDATE", function() W.Sold() end)
GL:On("BAG_UPDATE_DELAYED", function() if shopAt then W.Sold() end end)
GL:On("MERCHANT_CLOSED", function() buyback, shopAt = nil, nil end)
