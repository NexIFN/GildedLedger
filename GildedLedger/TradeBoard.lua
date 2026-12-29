-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Trade board: every WTS and WTB post from Trade chat in one list, the same post again counted on one line, with the
-- auction house price of the item it links. When someone wants something one of your characters can craft, a line in
-- chat tells you (click their name to whisper).
local _, GL = ...
local Q = GL.QoL
local TB = { posts = {} }
GL.TradeBoard = TB
GL.Register("CHAT_MSG_CHANNEL")
GL.defaults.tradeBoard = true
GL.defaults.tradeAlerts = true

local SELL = { "wts", "selling", "sell ", "wtt" }
local BUY = { "wtb", "buying", "lf crafter", "lfc", "lf ", "looking for", "need " }
local SKIP = { "summon", "portal", "port to", "lfg", "lfm", "guild", "recruit" }
function TB.Kind(text)
  local low = " " .. text:lower():gsub("|c%x+|H.-|h(.-)|h|r", "%1") .. " "
  for _, w in ipairs(SKIP) do if low:find(w, 1, true) then return nil end end
  for _, w in ipairs(SELL) do if low:find("[^%a]" .. w) then return "WTS" end end
  for _, w in ipairs(BUY) do if low:find("[^%a]" .. w) then return "WTB" end end
  return nil
end
local function items(text)
  local out = {}
  for id in text:gmatch("|Hitem:(%d+)") do out[#out + 1] = tonumber(id) end
  return out
end
-- can one of your characters craft this item?
local makers
function TB.CanCraft(id)
  if not makers then
    makers = {}
    local known = GL.db.known or {}
    for _, r in ipairs(GL.Profit:All()) do
      if r.item then
        for key, list in pairs(known) do
          if list[r.spell] then local c = GL.db.chars and GL.db.chars[key]; makers[r.item] = c and c.name or "you" end
        end
      end
    end
  end
  return makers[id]
end
GL:On("TRADE_SKILL_LIST_UPDATE", function() makers = nil end)

function TB.Add(text, sender, now)
  text, sender = Q.Plain(text), Q.Plain(sender)
  if type(text) ~= "string" or type(sender) ~= "string" then return end
  local kind = TB.Kind(text)
  if not kind then return end
  local who = GL.FullName(sender)
  if TB.hidden and TB.hidden[who] and TB.hidden[who] > (now or time()) then return end
  local ids = items(text)
  local key = who .. ":" .. (ids[1] or text:sub(1, 40):lower())
  local p = TB.posts[key]
  if p then p.n, p.t, p.text = p.n + 1, now or time(), text
  else
    p = { key = key, who = who, kind = kind, text = text, items = ids, t = now or time(), n = 1 }
    TB.posts[key] = p
  end
  -- trim to the newest 150
  local list = TB.List()
  for i = 151, #list do TB.posts[list[i].key] = nil end
  -- a customer for you
  if kind == "WTB" and GL.settings.tradeAlerts ~= false and p.n == 1 and not GL.IsMe(who) then
    for _, id in ipairs(ids) do
      local maker = TB.CanCraft(id)
      if maker then
        GL:Print(("|Hplayer:%s|h[%s]|h wants %s - %s can make it."):format(sender, who, select(2, GL.ItemInfo(id)) or GL.ItemName(id), maker))
        TB.lastAlert = who
        break
      end
    end
  end
  GL:Fire("TRADE_BOARD_CHANGED")
  return p
end
GL:On("CHAT_MSG_CHANNEL", function(text, sender, _, channel, _, _, _, _, base)
  if GL.settings.tradeBoard == false then return end
  local name = Q.Plain(base) or Q.Plain(channel)
  if type(name) ~= "string" or not name:find("Trade", 1, true) then return end
  TB.Add(text, sender)
end)
function TB.List(filter)
  local out = {}
  for _, p in pairs(TB.posts) do
    if not filter or ((not filter.kind or p.kind == filter.kind) and (not filter.mine or (p.items[1] and TB.CanCraft(p.items[1])))) then out[#out + 1] = p end
  end
  table.sort(out, function(a, b) return a.t > b.t end)
  return out
end
function TB.Hide(who)
  TB.hidden = TB.hidden or {}
  TB.hidden[who] = time() + 3600
  for k, p in pairs(TB.posts) do if p.who == who then TB.posts[k] = nil end end
  GL:Fire("TRADE_BOARD_CHANGED")
end
function TB.Ago(t)
  local s = time() - t
  if s < 60 then return "now" elseif s < 3600 then return ("%dm ago"):format(math.floor(s / 60)) end
  return ("%dh ago"):format(math.floor(s / 3600))
end
