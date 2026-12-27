-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Prices shared between players (2.94.0). Everyone with Gilded Ledger on your ruleset sits in one hidden chat channel. Every 20
-- seconds or so each of them says about 25 prices from their newest scan, skipping what somebody else just said, so with a few
-- players online everyone ends up with a whole auction house without scanning it. Nothing is asked for and nobody waits.
-- Only prices are sent: item, lowest, going price, how many, how old. Settings > Prices switches it off (then nothing is sent
-- and nothing is read). A shared price is never bought at: buying always asks the auction house first.
-- The way of packing numbers and the pace are after BetterAHDB by Alvaro Castro (MIT, see THIRD_PARTY_LICENSES.txt).
local _, GL = ...
local SH = { players = {}, sent = 0, got = 0, bad = 0 }
GL.Share = SH
GL.defaults.sharePrices = true
SH.PREFIX, SH.VERSION, SH.EVERY, SH.MAX = "GildedLedgerP", 1, 20, 250
SH.KEEP = 7 * 86400        -- older shared prices are forgotten
SH.RESEND = 2 * 3600       -- said by anyone this recently: not said again
SH.EPOCH = 1767225600      -- 1 January 2026: times are sent as minutes since then
local SIDES = { [0] = "Alliance", [1] = "Horde", [2] = "Blackwater", Alliance = 0, Horde = 1, Blackwater = 2 }

-- ---------------------------------------------------------------- numbers as text: base 127, the last digit under 128, never byte 0
local function put(out, n)
  n = math.max(0, math.floor(n))
  local d = {}
  repeat d[#d + 1] = n % 127; n = math.floor(n / 127) until n == 0
  for i = #d, 2, -1 do out[#out + 1] = string.char(128 + d[i]) end
  out[#out + 1] = string.char(d[1] + 1)
end
local function get(s, at)
  local n = 0
  for _ = 1, 8 do
    local b = s:byte(at)
    if not b or b == 255 or b == 0 then return nil end
    at = at + 1
    if b < 128 then return n * 127 + b - 1, at end
    n = n * 127 + b - 128
  end
end
-- list: { id, min, mid, qty, time } ... for one auction house -> the text, and how many of them fit
function SH.Encode(side, list)
  table.sort(list, function(a, b) return a[1] < b[1] end)
  local base = 0
  for _, e in ipairs(list) do base = math.max(base, math.floor((e[5] - SH.EPOCH) / 60)) end
  local out = {}
  put(out, SH.VERSION); put(out, SIDES[side] or 0); put(out, base)
  local size, last, n = #table.concat(out), 0, 0
  for _, e in ipairs(list) do
    local one = {}
    put(one, e[1] - last); put(one, e[2]); put(one, math.max(0, e[3] - e[2])); put(one, math.min(e[4], 9999))
    put(one, base - math.floor((e[5] - SH.EPOCH) / 60))
    local text = table.concat(one)
    if size + #text > SH.MAX then break end
    out[#out + 1] = text; size, last, n = size + #text, e[1], n + 1
  end
  return table.concat(out), n
end
function SH.Decode(s)
  local v, at = get(s, 1)
  if v ~= SH.VERSION then return nil end
  local side, base
  side, at = get(s, at); if not (side and SIDES[side]) then return nil end
  base, at = get(s, at); if not base then return nil end
  local list, id = {}, 0
  while at <= #s do
    local d, min, more, qty, ago
    d, at = get(s, at); if not d then return nil end
    min, at = get(s, at); if not min then return nil end
    more, at = get(s, at); if not more then return nil end
    qty, at = get(s, at); if not qty then return nil end
    ago, at = get(s, at); if not ago then return nil end
    id = id + d
    list[#list + 1] = { id, min, min + more, qty, (base - ago) * 60 + SH.EPOCH }
  end
  return SIDES[side], list
end

-- ---------------------------------------------------------------- the prices we were told
local function market(side)
  local r = GL.Ruleset()
  if not r then return end
  local key = r .. ":" .. side
  local m = GL.db.markets[key]
  if not m then m = { items = {}, history = {}, scanned = 0 }; GL.db.markets[key] = m end
  return m
end
function SH.On() return GL.settings.sharePrices ~= false end
function SH.Get(id)
  if not SH.On() then return nil end
  local m = GL:Market()
  local s = m.shared and m.shared[id]
  if not s then return nil end
  local min, mid, qty, t = s:match("^(%d+),(%d+),(%d+),(%d+)")
  t = tonumber(t) * 60
  if time() - t > SH.KEEP then return nil end
  return { min = tonumber(min), mid = tonumber(mid), qty = tonumber(qty), t = t }
end
function SH.Has() return SH.On() and GL.db and GL:Market().shared ~= nil and next(GL:Market().shared) ~= nil end
-- one price from one player; a price far from what we know has to come from a second player before it counts
SH.odd = {}
function SH.Take(m, e, who)
  local id, min, mid, qty, t = e[1], e[2], e[3], e[4], e[5]
  local now = time()
  if min <= 0 or id <= 0 or min > 1e9 or t > now + 300 or t < now - SH.KEEP then return false end
  m.shared = m.shared or {}
  local old = m.shared[id]
  local omin, _, _, ot = (old or ""):match("^(%d+),(%d+),(%d+),(%d+)")
  if ot and tonumber(ot) * 60 >= t - 60 then return false end
  local own = m.items[tostring(id)]
  local known = own and own.min and now - (own.t or 0) < 3 * 86400 and own.min or tonumber(omin)
  if known and (min > known * 5 or min < known / 5) then
    local o = SH.odd[id]
    if not (o and o.who ~= who and min < o.min * 2 and min > o.min / 2) then SH.odd[id] = { who = who, min = min }; return false end
  end
  SH.odd[id] = nil
  m.shared[id] = ("%d,%d,%d,%d"):format(min, mid, qty, math.floor(t / 60))
  return true
end
SH.heard = {} -- [side .. id] = { when it was said, how old it was }
function SH.Read(text, who)
  local side, list = SH.Decode(text)
  if not side then SH.bad = SH.bad + 1 return end
  SH.players[who] = GetTime()
  local m = market(side)
  if not m then return end
  local new = 0
  for _, e in ipairs(list) do
    SH.heard[side .. e[1]] = { GetTime(), e[5] }
    if SH.Take(m, e, who) then new = new + 1 end
  end
  SH.got = SH.got + new
  if new > 0 and not SH.telling then
    SH.telling = true
    C_Timer.After(5, function() SH.telling = false; GL.Prices.Forget(); GL:Fire("SHARED_PRICES") end)
  end
end

-- ---------------------------------------------------------------- saying ours
-- what there is to say: our last scan's plain items (an ending like "of the Bear" has no number everyone agrees on), newest
-- scan first, then what others told us, in an order of our own so two players don't say the same things
function SH.Collect()
  local side = GL.blackwater and "Blackwater" or UnitFactionGroup("player")
  local m = market(side)
  if not m then return end
  local list, now, own = {}, time(), {}
  local all = GL.ListOf(m.items, true)
  for i, e in ipairs(all) do
    if i % 200 == 0 then GL.Yield() end
    if e.min and e.min < 1e9 and not e.itemSuffix and not e.itemLevel and now - (e.t or 0) < 12 * 3600 then list[#list + 1] = { e.itemID, e.t }; own[e.itemID] = list[#list] end
  end
  for id, s in pairs(m.shared or {}) do
    local t = (tonumber(s:match("(%d+)$")) or 0) * 60
    -- (each item once: whichever price is newer)
    local o = own[id]
    if o then if t > o[2] then o[2], o[3] = t, true end
    elseif now - t < 24 * 3600 then list[#list + 1] = { id, t, true } end
  end
  for i = #list, 2, -1 do local j = math.random(i); list[i], list[j] = list[j], list[i] end
  SH.list, SH.at, SH.side, SH.made = list, 0, side, GetTime()
end
function SH.Next()
  local list, side = SH.list, SH.side
  local m = list and market(side)
  if not m then return nil end
  local out, now = {}, GetTime()
  while SH.at < #list and #out < 32 do
    SH.at = SH.at + 1
    local id, t, shared = unpack(list[SH.at])
    local h = SH.heard[side .. id]
    if not (h and now - h[1] < SH.RESEND and h[2] >= t - 600) then
      if shared then
        local min, mid, qty, at = (m.shared and m.shared[id] or ""):match("^(%d+),(%d+),(%d+),(%d+)")
        if min then out[#out + 1] = { id, tonumber(min), tonumber(mid), tonumber(qty), at * 60, true } end
      else
        local e = m.items[tostring(id)]
        if e and e.min then out[#out + 1] = { id, e.min, math.max(e.min, (GL.Worth(e)) or e.min), e.qty or 1, e.t or time() } end
      end
    end
  end
  if #out == 0 then return nil end
  local text, n = SH.Encode(side, out)
  for i = 1, n do SH.heard[side .. out[i][1]] = { now, out[i][5] } end
  for i = n + 1, #out do list[#list + 1] = { out[i][1], out[i][5], out[i][6] } end -- (what didn't fit goes to the back of the line)
  return text, n
end

-- ---------------------------------------------------------------- the channel
function SH.Channel() local r = GL.Ruleset(); return r and ("GildedLedger" .. r) or nil end
local function channelId()
  local c = SH.Channel()
  local id = c and GetChannelName and GetChannelName(c)
  return type(id) == "number" and id > 0 and id or nil
end
local function quiet() -- nobody talks there: it isn't shown in the chat windows
  local U = rawget(_G, "ChatFrame_RemoveChannel")
  for i = 1, NUM_CHAT_WINDOWS or 10 do
    local f = rawget(_G, "ChatFrame" .. i)
    if f and f.RemoveChannel then pcall(f.RemoveChannel, f, SH.Channel()) elseif f and U then pcall(U, f, SH.Channel()) end
  end
end
function SH.Join()
  if not SH.On() or channelId() or not SH.Channel() then return end
  local join = JoinTemporaryChannel or JoinChannelByName
  if join then pcall(join, SH.Channel()); C_Timer.After(2, function() pcall(quiet) end) end
end
function SH.Leave() if channelId() and LeaveChannelByName then pcall(LeaveChannelByName, SH.Channel()) end end
function SH.Ready()
  if not SH.On() or not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
  if InCombatLockdown and InCombatLockdown() then return false end
  if IsInInstance and IsInInstance() then return false end
  return not (C_ChatInfo.InChatMessagingLockdown and C_ChatInfo.InChatMessagingLockdown())
end
SH.mine = {}
function SH.Say()
  if not SH.Ready() then return end
  local id = channelId()
  if not id then return SH.Join() end
  if (not SH.list or SH.at >= #SH.list) and not GL.jobs.sharelist and (not SH.made or GetTime() - SH.made > 600 or SH.fresh) then
    SH.fresh = nil
    GL.Run("sharelist", SH.Collect, true)
    return
  end
  local text, n = SH.Next()
  if not text then -- (nothing new to say: a short hello, so others can count the players)
    if SH.hello and GetTime() - SH.hello < 60 then return end
    SH.hello = GetTime()
    text, n = (SH.Encode(UnitFactionGroup("player") or "Horde", {})), 0
  end
  SH.mine[text] = true
  local ok = pcall(C_ChatInfo.SendAddonMessage, SH.PREFIX, text, "CHANNEL", id)
  if ok then SH.sent = SH.sent + n end
end
-- players heard in the last two minutes
function SH.Players()
  local n, now = 0, GetTime()
  for who, t in pairs(SH.players) do if now - t > 120 then SH.players[who] = nil else n = n + 1 end end
  return n
end
function SH.Status()
  if not SH.On() then return "Off. Only your own scans and other addons are used." end
  if not channelId() then return "Swaps prices with other Gilded Ledger players. Connecting..." end
  local n = SH.Players()
  return ("Swaps prices with other Gilded Ledger players. %s online, %d new prices this session."):format(n == 0 and "Nobody else" or n == 1 and "1 other" or n .. " others", SH.got)
end
function SH.Switch() if SH.On() then SH.Join() else SH.Leave() end; GL.Prices.Forget() end

GL.Register("CHAT_MSG_ADDON")
GL:On("CHAT_MSG_ADDON", function(prefix, text, kind, sender)
  if prefix ~= SH.PREFIX or kind ~= "CHANNEL" or not SH.On() then return end
  if issecretvalue and (issecretvalue(text) or issecretvalue(sender)) then return end
  if SH.mine[text] then SH.mine[text] = nil return end
  SH.Read(text, tostring(sender))
end)
GL:On("DATA_CHANGED", function(what) if what ~= "one" and GL.Scanner.state == "idle" and SH.made and (GL:Market().scanned or 0) > (SH.scan or 0) then SH.scan, SH.fresh, SH.list = GL:Market().scanned, true, nil end end)
GL:On("READY", function()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, SH.PREFIX) end
  -- (15 seconds in: General, Trade and the others keep their numbers)
  C_Timer.After(15, SH.Join)
  local function again() C_Timer.After(SH.EVERY * (0.75 + math.random() / 2), again); pcall(SH.Say) end
  C_Timer.After(30, again)
  C_Timer.After(40, function() GL.Run("shareclean", function()
    for _, m in pairs(GL.db.markets or {}) do
      for id, s in pairs(m.shared or {}) do
        GL.Yield()
        if time() - (tonumber(s:match("(%d+)$")) or 0) * 60 > SH.KEEP then m.shared[id] = nil end
      end
    end
  end, true) end)
end)
