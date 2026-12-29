-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The full scan: every single auction in one list (C_AuctionHouse.ReplicateItems), which the game allows once in 15 minutes.
-- The page scan stays the everyday one. The full scan adds what pages can't show: how much is listed at each price of every
-- item, a price for each "of the Bear" kind, and which auctions went since the last one, which is how sales are counted.
--
-- An early version (2.24) froze the game while the list came in: the list's event fires again and again as it grows, and every
-- time everything was read. Now the event is listened to once, the list is left alone until it has stopped growing, and it's
-- read a little per frame. The game doesn't always send that event, so the list is also looked at once a second (learned from
-- Forever Flip and GlassHouse); a list that is an exact number of 1,024s is still on its way.
local _, GL = ...
local FS = { state = "idle" }
GL.FullScan = FS
FS.WAIT = 15 * 60 + 20   -- between two full scans, for the whole account
FS.GIVE_UP = 10 * 60     -- no list by then: the game isn't going to answer
FS.LOTS = 40             -- cheapest auctions of an item kept to follow its sales
FS.STEPS = 12            -- price levels kept
FS.SOLD_SHARE = 0.85     -- of the auctions that went and couldn't have run out, about this many were sold, the rest taken down
FS.HALF_LIFE = 48        -- hours: older sales count half
local LEFT = { 0, 0.5, 2, 12 } -- a time-left word (short, medium, long, very long) means at least this many hours
GL.defaults.fullAuto = false

local function itemLevel(link)
  local fn = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
  return fn and fn(link) or 0
end
local function linkParts(link)
  local s = type(link) == "string" and link:match("item:[%-%d:]+")
  if not s then return end
  local f = {}
  for v in (s .. ":"):gmatch("([^:]*):") do f[#f + 1] = v end
  local bonuses = {}
  for i = 1, tonumber(f[14]) or 0 do bonuses[#bonuses + 1] = f[14 + i] or "" end
  return tonumber(f[2]), tonumber(f[8]) or 0, bonuses
end

-- Gear is filed per variant: item level, random suffix, and any bonus IDs ("of the Eagle" on some clients).
function FS.Variant(link, id)
  local _, suffix, bonuses = linkParts(link)
  if not suffix then return end
  local base = { itemID = id, itemLevel = itemLevel(link) or 0, itemSuffix = suffix, battlePetSpeciesID = 0 }
  if #bonuses == 0 then return GL.Key(base), base end
  -- the auction house's item keys don't carry bonus IDs, so this one is looked up by name when bought
  base.needsKey = true
  return GL.Key(base) .. ":b" .. table.concat(bonuses, "."), base
end

-- The random ending of a gear link ("of the Bear"): its number in the links (a bonus ID), or nil
FS.FIRST, FS.LAST = 12600, 13300
function FS.Ending(link)
  local _, suffix, bonuses = linkParts(link)
  for _, b in ipairs(bonuses or {}) do
    local n = tonumber(b)
    if n and n >= FS.FIRST and n <= FS.LAST then return n end
  end
  return suffix and suffix ~= 0 and suffix or nil
end
-- the auction house has its own numbers for the same endings: learned from its sample links, else the step between the two
-- lists that every pair seen so far has
FS.STEP = 1580
function FS.SuffixOf(ending)
  if not ending then return nil end
  return (GL.db.suffixOf or {})[ending] or (ending >= FS.FIRST and ending <= FS.LAST and ending + FS.STEP) or ending
end
function FS.LearnEnding(itemKey)
  local suffix = itemKey and itemKey.itemSuffix or 0
  if suffix == 0 or not (C_AuctionHouse and C_AuctionHouse.GetItemKeySampleLink) then return end
  GL.db.suffixOf = GL.db.suffixOf or {}
  FS.known = FS.known or {}
  if not FS.known.done then FS.known.done = true; for _, s in pairs(GL.db.suffixOf) do FS.known[s] = true end end
  if FS.known[suffix] then return end
  local ok, link = pcall(C_AuctionHouse.GetItemKeySampleLink, itemKey)
  local ending = ok and link and FS.Ending(link)
  if ending then GL.db.suffixOf[ending] = suffix; FS.known[suffix] = true end
end

-- ---------------------------------------------------------------- asking for the list
function FS.Has() return C_AuctionHouse and C_AuctionHouse.ReplicateItems and C_AuctionHouse.GetNumReplicateItems and C_AuctionHouse.GetReplicateItemInfo and true or false end
function FS.Left() return math.max(0, FS.WAIT - (time() - (GL.db.fullAt or 0))) end
local function status(text) FS.text = text; GL:Fire("FULL_SCAN", text) end
local function finish(text)
  FS.state = "idle"
  if FS.ticker then FS.ticker:Cancel(); FS.ticker = nil end
  if GL.jobs then GL.jobs.fullscan = nil end
  status(text)
end
function FS.Start(quiet)
  if FS.state ~= "idle" then return false end
  if not GL.ahOpen then if not quiet then GL:Print("Open the auction house first.") end return false end
  if not FS.Has() then if not quiet then GL:Print("This game doesn't give addons the full list.") end return false end
  if FS.Left() > 0 then
    if not quiet then GL:Print(("The game allows one full scan in 15 minutes: %d min to go."):format(math.ceil(FS.Left() / 60))) end
    return false
  end
  FS.state, FS.asked, FS.count, FS.same = "waiting", GetTime(), 0, 0
  FS.market = GL.MarketKey()
  GL.db.fullAt = time()
  status("Full scan: waiting for the list...")
  FS.ticker = C_Timer.NewTicker(1, FS.Look)
  local ok = pcall(C_AuctionHouse.ReplicateItems)
  if not ok then finish("The game refused the full scan.") return false end
  return true
end
function FS.Stop(why) if FS.state ~= "idle" then finish(why or "Full scan stopped.") end end
-- once a second: has the list stopped growing?
function FS.Look()
  if FS.state ~= "waiting" then return end
  local n = C_AuctionHouse.GetNumReplicateItems() or 0
  if n ~= FS.count then FS.count, FS.same = n, 0 else FS.same = FS.same + 1 end
  if n > 0 then status(("Full scan: %s auctions so far..."):format(BreakUpLargeNumbers and BreakUpLargeNumbers(n) or n)) end
  if n > 0 and FS.same >= (n % 1024 == 0 and 8 or 2) then return FS.Read(n) end
  if GetTime() - FS.asked > FS.GIVE_UP then finish("The game didn't send the full list. Try again later.") end
end

-- ---------------------------------------------------------------- reading it, a little per frame
local function lots(t) -- { unit, count, band, n } ... -> text, cheapest first
  local out = {}
  for i = 1, math.min(#t, FS.LOTS) do out[i] = ("%.0f,%.0f,%.0f,%.0f"):format(t[i][1], t[i][2], t[i][3], t[i][4]) end
  return table.concat(out, ";"), t[math.min(#t, FS.LOTS)] and t[math.min(#t, FS.LOTS)][1] or 0
end
function FS.Read(n)
  FS.state = "reading"
  if FS.ticker then FS.ticker:Cancel(); FS.ticker = nil end
  local A, started = C_AuctionHouse, time()
  GL.Run("fullscan", function()
    local plain, gear = {}, {} -- item -> { [unit price] = units }, and item:ending -> the same
    local seen, names = {}, {}
    local bad = 0
    for i = 0, n - 1 do
      if i % 25 == 0 then
        GL.Yield()
        if FS.state ~= "reading" then return end
        if i % 5000 == 0 then status(("Full scan: reading, %d%%"):format(i / n * 100)) end
      end
      local _, _, count, _, _, _, _, _, _, buyout, _, _, _, _, _, _, id = A.GetReplicateItemInfo(i)
      if id and count and count > 0 and buyout and buyout > 0 then
        local unit = math.ceil(buyout / count)
        local class = GL.ItemClass(id)
        local into, key = plain, id
        if class == 2 or class == 4 then
          local link = A.GetReplicateItemLink and A.GetReplicateItemLink(i)
          local ending = link and FS.Ending(link)
          if ending then into, key = gear, id .. ":" .. ending elseif not link then bad = bad + 1; key = nil end
        end
        if key then
          local t = into[key]
          if not t then t = {}; into[key] = t end
          t[unit] = (t[unit] or 0) + count
          if into == plain then -- (each auction, to see which are gone next time)
            local band = A.GetReplicateItemTimeLeft and A.GetReplicateItemTimeLeft(i) or 0
            local s = seen[id]
            if not s then s = {}; seen[id] = s end
            local sig = unit * 1000 + math.min(count, 999)
            local l = s[sig]
            if l then l[4] = l[4] + 1; l[3] = math.min(l[3], band) else s[sig] = { unit, count, band, 1 } end
          end
        end
      end
    end
    status("Full scan: working out prices...")
    FS.Keep(plain, gear, started)
    FS.Follow(seen, started)
    finish(("Full scan done: %s auctions."):format(BreakUpLargeNumbers and BreakUpLargeNumbers(n) or n))
    GL.idIndex = nil
    GL:Fire("DATA_CHANGED")
  end)
end

-- price levels: the cheapest FS.STEPS, the going price (the middle of the cheapest quarter) and how many there are
local function levels(t)
  local p, total = {}, 0
  for unit, q in pairs(t) do p[#p + 1] = unit; total = total + q end
  table.sort(p)
  local out, sum, mid = {}, 0, p[1]
  for i = 1, #p do
    if i <= FS.STEPS then out[i] = { p[i], t[p[i]] } end
    if sum < total / 8 then mid = p[i] end
    sum = sum + t[p[i]]
  end
  return out, mid, total
end
function FS.Keep(plain, gear, at)
  local m = GL.db.markets[FS.market] or GL:Market()
  for id, t in pairs(plain) do
    GL.Yield()
    local ladder, _, total = levels(t)
    local key = tostring(id)
    local e = m.items[key]
    if ladder[1] and (not e or at - (e.t or 0) > 60 or e.min == ladder[1][1]) then
      -- (the full list leaves out some of the stackable goods: a page scan's own amount stays when the price is the same)
      if not e then e = { itemID = id }; m.items[key] = e end
      if e.min ~= ladder[1][1] or not e.qty then e.min, e.qty = ladder[1][1], total else e.qty = math.max(e.qty, total) end
      e.t, e.depth, e.depthAt = at, ladder, at
      GL.AddHistory(m.history, key, e.min, e.qty, at)
    end
  end
  m.variants = m.variants or {}
  for key, t in pairs(gear) do
    GL.Yield()
    local ladder, mid, total = levels(t)
    m.variants[key] = ("%.0f,%.0f,%.0f,%.0f"):format(ladder[1][1], mid, total, math.floor(at / 60))
  end
  for key, v in pairs(m.variants) do
    GL.Yield()
    if not gear[key] and (tonumber(v:match("(%d+)$")) or 0) * 60 < at - 14 * 86400 then m.variants[key] = nil end
  end
  m.full = at
end

-- ---------------------------------------------------------------- what was sold since the last full scan
-- An auction that's gone and had more time left than has passed since was bought or taken down.
FS.before = {} -- [market] = { t = when, items = { [item] = text, ... }, top = { [item] = highest price kept } } (this session)
function FS.Gone(old, new, top, hours)
  local now, gone = {}, 0
  for unit, count, _, n in new:gmatch("(%d+),(%d+),(%d+),(%d+)") do now[unit .. "," .. count] = tonumber(n) end
  for unit, count, band, n in old:gmatch("(%d+),(%d+),(%d+),(%d+)") do
    if (LEFT[tonumber(band)] or 0) >= hours and (top == 0 or tonumber(unit) <= top) then
      local less = tonumber(n) - (now[unit .. "," .. count] or 0)
      if less > 0 then gone = gone + less * tonumber(count) end
    end
  end
  return gone
end
function FS.Follow(seen, at)
  local m = GL.db.markets[FS.market] or GL:Market()
  local was, is = FS.before[FS.market], { t = at, items = {}, top = {} }
  for id, s in pairs(seen) do
    GL.Yield()
    local list = {}
    for _, l in pairs(s) do list[#list + 1] = l end
    table.sort(list, function(a, b) if a[1] ~= b[1] then return a[1] < b[1] end return a[2] < b[2] end)
    local text, top = lots(list)
    is.items[id], is.top[id] = text, #list > FS.LOTS and top or 0
  end
  local hours = was and (at - was.t) / 3600
  if was and hours > 0.1 and hours <= 12 then
    m.sold = m.sold or {}
    for id, old in pairs(was.items) do
      GL.Yield()
      FS.Note(m, id, FS.Gone(old, is.items[id] or "", is.top[id] or 0, hours), hours, at)
    end
  end
  FS.before[FS.market] = is
end
-- units sold and hours watched, older ones fading: "units,hours,minute"
function FS.Note(m, id, units, hours, at)
  local u, h, t = (m.sold[id] or ""):match("([%d%.]+),([%d%.]+),(%d+)")
  local fade = t and 0.5 ^ math.max(0, (at / 3600 - t / 60) / FS.HALF_LIFE) or 0
  u, h = (tonumber(u) or 0) * fade + units, (tonumber(h) or 0) * fade + hours
  if u < 0.05 and h > 6 then u = 0 end
  m.sold[id] = ("%.1f,%.1f,%d"):format(u, h, math.floor(at / 60))
end
-- how many sell a day by the auctions followed (nil until an hour has been watched), and the hours
function FS.PerDay(id, m)
  local rec = ((m or GL:Market()).sold or {})[id]
  if not rec then return end
  local u, h, t = rec:match("([%d%.]+),([%d%.]+),(%d+)")
  u, h = tonumber(u), tonumber(h)
  if not h or h < 1 or time() - t * 60 > 7 * 86400 then return end
  return u / h * 24 * FS.SOLD_SHARE, h
end
-- a gear variant's price from the last full scan: lowest, going price, how many, when
function FS.Price(id, ending, m)
  local v = ending and ((m or GL:Market()).variants or {})[id .. ":" .. ending]
  if not v then return end
  local low, mid, n, t = v:match("(%d+),(%d+),(%d+),(%d+)")
  return tonumber(low), tonumber(mid), tonumber(n), tonumber(t) * 60
end

GL:On("AUCTION_HOUSE_CLOSED", function() FS.Stop("Full scan stopped: the auction house closed.") end)
GL:On("AUCTION_HOUSE_SHOW", function()
  if GL.settings.fullAuto then C_Timer.After(3, function() if GL.ahOpen and GL.Scanner.state == "idle" then FS.Start(true) end end) end
end)
