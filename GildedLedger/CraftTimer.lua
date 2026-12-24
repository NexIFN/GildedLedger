-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Crafting several in a row: "12 left - 0:36" above your cast bar, worked out again at the start of each craft
-- (crafts left x this craft's cast time), gone when the last one finishes or you stop. Settings: craftTimer.
-- The Forever client calls the count C_TradeSkillUI.GetRemainingRecasts; older names are asked too, the largest counts.
local _, GL = ...
local T = {}
GL.CraftTimer = T

local NAMES = { "GetRemainingRecasts", "GetRecipeRepeatCount" }
local function plain(v) return not (issecretvalue and issecretvalue(v)) and v or nil end
function T.Count()
  local n = 0
  local function take(fn)
    if type(fn) ~= "function" then return end
    local ok, v = pcall(fn)
    v = ok and plain(v)
    if type(v) == "number" and v > n then n = v end
  end
  local api = rawget(_G, "C_TradeSkillUI")
  if type(api) == "table" then for _, k in ipairs(NAMES) do take(api[k]) end end
  take(rawget(_G, "GetTradeskillRepeatCount"))
  return n
end

local frame
local function build()
  frame = CreateFrame("Frame", "GildedLedgerCraftTimer", UIParent)
  frame:SetSize(220, 18); frame:SetFrameStrata("HIGH")
  frame.text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  frame.text:SetPoint("CENTER")
  frame.text:SetTextColor(1, 0.85, 0.45)
  local acc = 0
  frame:SetScript("OnUpdate", function(self, dt)
    acc = acc + dt
    if acc < 0.25 then return end
    acc = 0
    T.Paint()
  end)
  frame:Hide()
end

function T.Text()
  if not T.finish then return nil end
  local left = math.max(0, T.finish - GetTime())
  return ("%d left - %d:%02d"):format(T.left or 0, math.floor(left / 60), math.floor(left % 60))
end

function T.Paint()
  if not frame then return end
  if not T.finish or GetTime() - T.finish > 0.5 then T.Stop(); return end
  frame.text:SetText(T.Text())
end

function T.Stop()
  T.finish, T.left = nil, nil
  if frame then frame:Hide() end
end

function T.Start()
  if GL.settings.craftTimer == false then return end
  local n = T.Count()
  if n < 2 then T.Stop(); return end
  local _, _, _, s, e = UnitCastingInfo("player")
  s, e = plain(s), plain(e)
  if not (s and e and e > s) then return end
  T.left, T.finish = n, GetTime() + n * (e - s) / 1000
  if not frame then build() end
  local bar = rawget(_G, "PlayerCastingBarFrame") or rawget(_G, "CastingBarFrame")
  frame:ClearAllPoints()
  if type(bar) == "table" and bar.IsShown then frame:SetPoint("BOTTOM", bar, "TOP", 0, 8)
  else frame:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 200) end
  frame:Show()
  T.Paint()
end

GL:On("UNIT_SPELLCAST_START", function(unit) if unit == "player" then T.Start() end end)
GL:On("UNIT_SPELLCAST_INTERRUPTED", function(unit) if unit == "player" then T.Stop() end end)
