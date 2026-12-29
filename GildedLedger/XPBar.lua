-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- A percent-based experience bar you can shape to taste: colours, size, texture, tick marks, text, position.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local XP = { session = nil }
GL.XP = XP

XP.DEFAULTS = {
  enabled = false, hideDefault = true, locked = true, width = 800, height = 16, point = { "BOTTOM", "BOTTOM", 0, 6 },
  color = { 0.58, 0.0, 0.55 }, rested = { 0.0, 0.39, 0.88 }, bgAlpha = 0.6, texture = 1, ticks = 10, border = true,
  format = 3, custom = "{pct} - {left} to go", decimals = 1, align = "CENTER", fontSize = 11, hoverText = false, showAtMax = false,
}
XP.TEXTURES = {
  { "Smooth", "Interface\\TargetingFrame\\UI-StatusBar" }, { "Flat", "Interface\\Buttons\\WHITE8X8" },
  { "Raid", "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" }, { "Theme", "row" },
}
XP.FORMATS = {
  "{pct}",
  "Level {lvl}  -  {pct}",
  "{pct}  ({cur} / {max})",
  "{pct}  -  {left} to go  -  rested {restpct}",
  "{pct}  -  {perhour} XP/hour  -  level in {ttl}",
}
XP.TICKS = { 0, 4, 5, 10, 20 }
XP.ALIGN = { "CENTER", "LEFT", "RIGHT", "HIDE" }

function XP:S()
  GL.settings.xp = GL.settings.xp or {}
  local s = GL.settings.xp
  for k, v in pairs(self.DEFAULTS) do if s[k] == nil then s[k] = type(v) == "table" and { unpack(v) } or v end end
  return s
end

local function commas(n)
  if BreakUpLargeNumbers then return BreakUpLargeNumbers(n) end
  local s = tostring(math.floor(n))
  return (s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
local function duration(sec)
  if not sec or sec == math.huge or sec <= 0 then return "?" end
  local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
  return h > 0 and ("%dh %dm"):format(h, m) or ("%dm"):format(math.max(m, 1))
end

local function maxLevel()
  return (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or MAX_PLAYER_LEVEL or 60
end

-- XP gained this session, carried across level-ups, for XP per hour
function XP:Track()
  local cur, max = UnitXP("player") or 0, UnitXPMax("player") or 1
  local s = self.session
  if not s then self.session = { start = GetTime(), gained = 0, cur = cur, max = max }; return end
  if cur < s.cur then s.gained = s.gained + (s.max - s.cur) + cur else s.gained = s.gained + (cur - s.cur) end
  s.cur, s.max = cur, max
end

function XP:Values()
  local cur, max = UnitXP("player") or 0, math.max(UnitXPMax("player") or 1, 1)
  local rest = (GetXPExhaustion and GetXPExhaustion()) or 0
  local s = self.session
  local hours = s and (GetTime() - s.start) / 3600 or 0
  local perHour = (s and hours > 0.02) and s.gained / hours or nil
  return { cur = cur, max = max, rest = rest, lvl = UnitLevel and UnitLevel("player") or 1, perHour = perHour, quest = XP.QuestXP(),
           ttl = perHour and perHour > 0 and (max - cur) / perHour * 3600 or nil }
end

-- experience waiting in quests you've finished but not handed in
function XP.QuestXP()
  if GL.settings.qQuestXP == false then return 0, 0 end
  local Q = C_QuestLog
  if not (Q and Q.GetNumQuestLogEntries and Q.GetInfo and GetQuestLogRewardXP) then return 0, 0 end
  local total, n = 0, 0
  for i = 1, Q.GetNumQuestLogEntries() or 0 do
    local info = Q.GetInfo(i)
    if info and not info.isHeader and info.questID and Q.IsComplete and Q.IsComplete(info.questID) then
      local ok, xp = pcall(GetQuestLogRewardXP, info.questID)
      if ok and type(xp) == "number" then total, n = total + xp, n + 1 end
    end
  end
  return total, n
end

function XP:Text(v, fmt)
  local d = self:S().decimals
  local function pct(x) return ("%." .. d .. "f%%"):format(x * 100) end
  local tokens = {
    pct = pct(v.cur / v.max), cur = commas(v.cur), max = commas(v.max), left = commas(v.max - v.cur),
    leftpct = pct(1 - v.cur / v.max), rest = commas(v.rest), restpct = pct(math.min(v.rest, v.max * 1.5) / v.max),
    lvl = tostring(v.lvl), next = tostring(v.lvl + 1), perhour = v.perHour and commas(v.perHour) or "?", ttl = duration(v.ttl),
  }
  return (fmt:gsub("{(%w+)}", function(k) return tokens[k] or ("{" .. k .. "}") end))
end

function XP:Format()
  local s = self:S()
  return s.format == 0 and s.custom or self.FORMATS[s.format] or self.FORMATS[1]
end

-- ---------------------------------------------------------------- the bar
function XP:Build()
  if self.bar then return self.bar end
  local b = CreateFrame("StatusBar", "GildedLedgerXPBar", UIParent)
  b:SetFrameStrata("LOW")
  b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints()
  b.rested = CreateFrame("StatusBar", nil, b); b.rested:SetAllPoints(); b.rested:SetFrameLevel(b:GetFrameLevel())
  b.quest = CreateFrame("StatusBar", nil, b); b.quest:SetAllPoints(); b.quest:SetFrameLevel(b:GetFrameLevel())
  b:SetFrameLevel(b.rested:GetFrameLevel() + 1)
  b.over = CreateFrame("Frame", nil, b); b.over:SetAllPoints(); b.over:SetFrameLevel(b:GetFrameLevel() + 2)
  b.border = GL.Art.nine(b.over, "round_line", 0.25, 5, "BORDER", 0, 1)
  for _, p in ipairs(b.border.parts) do GL.Art.tint(p, GL.UI.kit.C.edge) end
  b.text = b.over:CreateFontString(nil, "OVERLAY")
  b.text:SetShadowOffset(1, -1); b.text:SetShadowColor(0, 0, 0, 1)
  b.ticks = {}
  b.drag = b.over:CreateTexture(nil, "OVERLAY"); b.drag:SetAllPoints(); b.drag:SetColorTexture(0.2, 0.9, 0.3, 0.35)
  b:EnableMouse(true); b:SetMovable(true); b:SetClampedToScreen(true); b:RegisterForDrag("LeftButton")
  b:SetScript("OnDragStart", function(self) if not XP:S().locked then self:StartMoving() end end)
  b:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local point, _, rel, x, y = self:GetPoint()
    XP:S().point = { point, rel, x, y }
  end)
  b:SetScript("OnEnter", function(self)
    if XP:S().hoverText then self.text:Show() end
    local v = XP:Values()
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(("Level %d experience"):format(v.lvl), 1, 0.82, 0)
    GameTooltip:AddDoubleLine("Progress", XP:Text(v, "{pct}  ({cur} / {max})"), 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddDoubleLine("Still to go", XP:Text(v, "{left}  ({leftpct})"), 0.8, 0.8, 0.8, 1, 1, 1)
    if (v.quest or 0) > 0 then
      GameTooltip:AddDoubleLine("In finished quests", ("%s  (%.1f%%)"):format(commas(v.quest), v.quest / v.max * 100), 0.8, 0.8, 0.8, 1, 0.82, 0.3)
    end
    GameTooltip:AddDoubleLine("Rested", v.rest > 0 and XP:Text(v, "{rest}  ({restpct})") or "none", 0.8, 0.8, 0.8, 0.4, 0.6, 1)
    GameTooltip:AddDoubleLine("This session", v.perHour and XP:Text(v, "{perhour} XP/hour, level in {ttl}") or "not enough yet", 0.8, 0.8, 0.8, 1, 1, 1)
    GameTooltip:AddLine("Customize: Gilded Ledger > Settings > Experience bar", 0.6, 0.6, 0.6)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function(self) if XP:S().hoverText then self.text:Hide() end; GameTooltip:Hide() end)
  self.bar = b
  return b
end

-- Apply every setting to the bar (also when a setting changes).
function XP:Layout()
  local s = self:S()
  if not s.enabled then
    if self.bar then self.bar:Hide() end
    self:ShowDefault(true)
    return
  end
  local b = self:Build()
  b:ClearAllPoints()
  b:SetPoint(s.point[1], UIParent, s.point[2], s.point[3], s.point[4])
  b:SetSize(s.width, s.height)
  local tex = self.TEXTURES[s.texture] or self.TEXTURES[1]
  local file = tex[2] == "row" and GL.Art.path("row") or tex[2]
  b:SetStatusBarTexture(file); b.rested:SetStatusBarTexture(file); b.quest:SetStatusBarTexture(file)
  b.quest:SetStatusBarColor(1, 0.75, 0.2, 0.7)
  b:SetStatusBarColor(s.color[1], s.color[2], s.color[3], 1)
  b.rested:SetStatusBarColor(s.rested[1], s.rested[2], s.rested[3], 0.6)
  b.bg:SetColorTexture(0, 0, 0, s.bgAlpha)
  b.border:SetShown(s.border)
  b.text:SetFont(STANDARD_TEXT_FONT, s.fontSize, "OUTLINE")
  b.text:ClearAllPoints()
  if s.align == "LEFT" then b.text:SetPoint("LEFT", 6, 0) elseif s.align == "RIGHT" then b.text:SetPoint("RIGHT", -6, 0) else b.text:SetPoint("CENTER") end
  b.text:SetShown(s.align ~= "HIDE" and not s.hoverText)
  for _, t in ipairs(b.ticks) do t:Hide() end
  for i = 1, (s.ticks or 0) - 1 do
    local t = b.ticks[i]
    if not t then t = b.over:CreateTexture(nil, "ARTWORK"); t:SetColorTexture(1, 1, 1, 0.3); b.ticks[i] = t end
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", s.width * i / s.ticks, 0); t:SetSize(1, s.height); t:Show()
  end
  b.drag:SetShown(not s.locked)
  self:ShowDefault(not s.hideDefault)
  self:Update()
end

function XP:Update()
  local b, s = self.bar, self:S()
  if not (b and s.enabled) then return end
  local v = self:Values()
  local atMax = v.lvl >= maxLevel() or (IsXPUserDisabled and IsXPUserDisabled())
  b:SetShown(not atMax or s.showAtMax or not s.locked)
  b:SetMinMaxValues(0, v.max); b:SetValue(atMax and v.max or v.cur)
  b.rested:SetMinMaxValues(0, v.max); b.rested:SetValue(math.min(v.cur + v.rest, v.max))
  b.quest:SetMinMaxValues(0, v.max); b.quest:SetValue(math.min(v.cur + (v.quest or 0), v.max)); b.quest:SetShown((v.quest or 0) > 0)
  b.text:SetText(not s.locked and "Drag me, then lock the bar in Settings > Experience bar" or atMax and "Max level" or self:Text(v, self:Format()))
end

-- Blizzard's own experience bar (the names differ between client versions)
local DEFAULT_BARS = { "MainStatusTrackingBarContainer", "StatusTrackingBarManager", "MainMenuExpBar", "ExhaustionTick" }
function XP:ShowDefault(show)
  for _, name in ipairs(DEFAULT_BARS) do
    local f = _G[name]
    if f and f.Hide then
      if not show then
        if not GL.Own(f).hooked and f.HookScript then
          GL.Own(f).hooked = true
          -- (its own script, not its Show function: a hook on that marks the game's bar as ours)
          f:HookScript("OnShow", function(self) if XP:S().enabled and XP:S().hideDefault then self:Hide() end end)
        end
        f:Hide()
      elseif GL.Own(f).hooked and f.Show then
        f:Show()
      end
    end
  end
end

GL:On("READY", function() XP:Track(); XP:Layout() end)
GL:On("PLAYER_ENTERING_WORLD", function() XP:Track(); XP:Layout() end)
for _, e in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION" }) do
  GL:On(e, function() XP:Track(); XP:Update() end)
end
local questPending
GL:On("QUEST_LOG_UPDATE", function()
  if questPending then return end
  questPending = true
  C_Timer.After(1, function() questPending = false; XP:Update() end)
end)
