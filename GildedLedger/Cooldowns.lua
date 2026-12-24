-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Profession cooldowns (transmutes, Mooncloth, salt...) on every character: noted each time a profession window shows a
-- recipe on cooldown, with a line in chat when one is ready again.
local _, GL = ...
local CD = {}
GL.Cooldowns = CD
GL.defaults.cdAlerts = true

function CD.All() GL.db.cooldowns = GL.db.cooldowns or {}; return GL.db.cooldowns end
function CD.Mine() return GL.MyEntry(CD.All(), function() return {} end) end

-- read the open profession window
function CD.Read()
  local T = rawget(_G, "C_TradeSkillUI")
  if not (T and T.GetAllRecipeIDs and T.GetRecipeCooldown and T.GetRecipeInfo) then return end
  if T.IsTradeSkillLinked and T.IsTradeSkillLinked() then return end
  local mine, now = CD.Mine(), time()
  for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
    local ok, cd = pcall(T.GetRecipeCooldown, id)
    if ok and type(cd) == "number" then
      local info = T.GetRecipeInfo(id)
      if info and info.learned then
        if cd > 0 or mine[id] then
          mine[id] = { name = info.name, ready = now + math.max(cd, 0), told = cd <= 0 and (mine[id] and mine[id].told) or false }
        end
      end
    end
  end
end
GL:On("TRADE_SKILL_LIST_UPDATE", function() pcall(CD.Read) end)

-- every cooldown: { who, name, ready (seconds from now, <= 0 = ready) }
function CD.Rows()
  local out, now = {}, time()
  for key, list in pairs(CD.All()) do
    local c = GL.db.chars and GL.db.chars[key]
    for id, e in pairs(list) do
      out[#out + 1] = { key = key, who = c and c.name or tostring(key):match("^[^-]+") or "?", id = id, name = e.name or ("Recipe " .. id), left = e.ready - now }
    end
  end
  table.sort(out, function(a, b) if a.left ~= b.left then return a.left < b.left end return a.name < b.name end)
  return out
end
function CD.Ready()
  local n = 0
  for _, r in ipairs(CD.Rows()) do if r.left <= 0 then n = n + 1 end end
  return n
end
function CD.Check()
  if GL.settings.cdAlerts == false then return end
  local now = time()
  for key, list in pairs(CD.All()) do
    for _, e in pairs(list) do
      if e.ready <= now and not e.told then
        e.told = true
        local c = GL.db.chars and GL.db.chars[key]
        GL:Print(("Ready again: %s%s."):format(e.name or "a cooldown", c and c.name and (" on " .. c.name) or ""))
      end
    end
  end
end
GL:On("READY", function()
  C_Timer.After(15, CD.Check)
  if C_Timer.NewTicker then C_Timer.NewTicker(60, CD.Check) end
end)
function CD.Left(s)
  if s <= 0 then return "|cff73e68cready|r" end
  if s >= 86400 then return ("%dd %dh"):format(math.floor(s / 86400), math.floor(s % 86400 / 3600)) end
  if s >= 3600 then return ("%dh %dm"):format(math.floor(s / 3600), math.floor(s % 3600 / 60)) end
  return ("%dm"):format(math.ceil(s / 60))
end
