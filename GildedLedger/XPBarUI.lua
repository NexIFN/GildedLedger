-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Settings window for the percent XP bar.
local _, GL = ...
local UI, XP = GL.UI, GL.XP
local kit = UI.kit
local C, box, text, button, input = kit.C, kit.box, kit.text, kit.button, kit.input

local COLORS = {
  { 0.58, 0.0, 0.55 }, { 0.16, 0.46, 0.94 }, { 0.98, 0.72, 0.18 }, { 0.22, 0.78, 0.32 }, { 0.86, 0.22, 0.22 }, { 0.15, 0.78, 0.78 },
}
local RESTED = { { 0.0, 0.39, 0.88 }, { 0.6, 0.3, 0.9 }, { 0.9, 0.9, 0.9 }, { 0.2, 0.75, 0.35 } }

local function changed() XP:Layout(); UI:RefreshXP() end

-- Blizzard's colour picker, on old and new clients
local function pick(color)
  local CP = ColorPickerFrame
  if not CP then return end
  local r, g, b = color[1], color[2], color[3]
  local function apply()
    local nr, ng, nb = CP:GetColorRGB()
    color[1], color[2], color[3] = nr, ng, nb; changed()
  end
  local function cancel() color[1], color[2], color[3] = r, g, b; changed() end
  if CP.SetupColorPickerAndShow then
    CP:SetupColorPickerAndShow({ r = r, g = g, b = b, swatchFunc = apply, cancelFunc = cancel, hasOpacity = false })
  else
    CP.func, CP.cancelFunc, CP.hasOpacity, CP.previousValues = apply, cancel, false, { r, g, b }
    CP:SetColorRGB(r, g, b); CP:Hide(); CP:Show()
  end
end

local function swatches(p, x, y, list, target)
  for i, c in ipairs(list) do
    local b = CreateFrame("Button", nil, p); b:SetSize(22, 22); b:SetPoint("TOPLEFT", x + (i - 1) * 26, y)
    local t = b:CreateTexture(nil, "ARTWORK"); t:SetPoint("TOPLEFT", 3, -3); t:SetPoint("BOTTOMRIGHT", -3, 3); t:SetColorTexture(c[1], c[2], c[3], 1)
    local ring = GL.Art.image(b, "iconframe", "OVERLAY"); ring:SetAllPoints()
    b:SetScript("OnClick", function() local s = XP:S()[target]; s[1], s[2], s[3] = c[1], c[2], c[3]; changed() end)
  end
  local custom = button(p, "Custom...", 80, 22, function() pick(XP:S()[target]) end)
  custom:SetPoint("TOPLEFT", x + #list * 26 + 6, y)
  local current = p:CreateTexture(nil, "ARTWORK"); current:SetSize(18, 18); current:SetPoint("TOPLEFT", x + #list * 26 + 92, y - 2)
  return current
end

local function cycle(p, x, y, w, get, step)
  local b = button(p, "", w, 22, function() step(); changed() end)
  b:SetPoint("TOPLEFT", x, y); b.get = get
  return b
end

local function build()
  local main = UI.frame
  local shade = CreateFrame("Frame", nil, main)
  shade:SetPoint("TOPLEFT", 1, -55); shade:SetPoint("BOTTOMRIGHT", -1, 1)
  shade:SetFrameLevel(main:GetFrameLevel() + 40); shade:EnableMouse(true); shade:EnableMouseWheel(true)
  shade:SetScript("OnMouseWheel", function() end)
  local dim = shade:CreateTexture(nil, "BACKGROUND"); dim:SetAllPoints(); dim:SetColorTexture(0, 0, 0, 0.6)
  local p = box(shade, 700, 470, "window"); p:SetPoint("CENTER")
  local title = text(p, 20, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); title:SetPoint("TOPLEFT", 24, -16); title:SetText("Experience bar")
  local done = button(p, "Done", 70, 26, function() shade:Hide() end); done:SetPoint("TOPRIGHT", -20, -16)
  local function label(t, x, y) local l = text(p, 11, C.muted); l:SetPoint("TOPLEFT", x, y - 4); l:SetText(t); return l end
  local function tick(t, key, x, y)
    local c = CreateFrame("Button", nil, p); c:SetSize(300, 18); c:SetPoint("TOPLEFT", x, y)
    local sq = box(c, 15, 15, "field"); sq:SetPoint("LEFT")
    local fill = sq:CreateTexture(nil, "OVERLAY"); fill:SetPoint("CENTER"); fill:SetSize(8, 8); fill:SetColorTexture(1, 1, 1, 1); GL.Art.tint(fill, C.gold)
    local fs = text(c, 11, C.text); fs:SetPoint("LEFT", sq, "RIGHT", 6, 0); fs:SetText(t)
    c:SetScript("OnClick", function() local s = XP:S(); s[key] = not s[key]; changed() end)
    c.Refresh = function() fill:SetShown(XP:S()[key]) end
    p.ticks = p.ticks or {}; p.ticks[#p.ticks + 1] = c
    return c
  end
  local function number(x, y, w, key, lo, hi)
    local e = input(p, w, "", function(v) local n = tonumber(v); if n then XP:S()[key] = math.max(lo, math.min(n, hi)); XP:Layout() end end, true)
    e:SetPoint("TOPLEFT", x, y + 4); e.key = key
    p.numbers = p.numbers or {}; p.numbers[#p.numbers + 1] = e
    return e
  end

  tick("Show the percent XP bar", "enabled", 24, -56)
  tick("Hide Blizzard's XP bar (and what shares its spot)", "hideDefault", 24, -78)
  tick("Lock position (untick, then drag the bar)", "locked", 24, -100)
  local reset = button(p, "Reset position", 120, 22, function() XP:S().point = { "BOTTOM", "BOTTOM", 0, 6 }; changed() end)
  reset:SetPoint("TOPLEFT", 360, -98)
  tick("Thin border", "border", 360, -56)
  tick("Text only when hovering", "hoverText", 360, -78)

  label("Width", 24, -136); number(90, -136, 60, "width", 100, 3000)
  label("Height", 170, -136); number(230, -136, 46, "height", 4, 60)
  label("Text size", 300, -136); number(370, -136, 40, "fontSize", 7, 30)

  label("Bar colour", 24, -172); p.cur1 = swatches(p, 120, -168, COLORS, "color")
  label("Rested colour", 24, -204); p.cur2 = swatches(p, 120, -200, RESTED, "rested")

  label("Texture", 24, -240)
  p.tex = cycle(p, 120, -236, 110, function() return XP.TEXTURES[XP:S().texture][1] end,
    function() local s = XP:S(); s.texture = s.texture % #XP.TEXTURES + 1 end)
  label("Tick marks", 260, -240)
  p.tick = cycle(p, 340, -236, 110, function() local n = XP:S().ticks; return n == 0 and "Off" or ("Every %d%%"):format(100 / n) end,
    function() local s = XP:S(); local i = 1; for k, v in ipairs(XP.TICKS) do if v == s.ticks then i = k end end; s.ticks = XP.TICKS[i % #XP.TICKS + 1] end)
  label("Background", 480, -240)
  p.bg = cycle(p, 560, -236, 90, function() return ("%d%%"):format(XP:S().bgAlpha * 100) end,
    function() local s = XP:S(); s.bgAlpha = s.bgAlpha >= 0.9 and 0 or s.bgAlpha + 0.3 end)

  label("Text", 24, -276)
  p.fmt = cycle(p, 120, -272, 400, function()
      local s = XP:S(); return s.format == 0 and "Custom (below)" or XP.FORMATS[s.format]
    end, function() local s = XP:S(); s.format = (s.format + 1) % (#XP.FORMATS + 1) end)
  label("Decimals", 24, -308)
  p.dec = cycle(p, 120, -304, 60, function() return tostring(XP:S().decimals) end, function() local s = XP:S(); s.decimals = (s.decimals + 1) % 3 end)
  label("Text position", 200, -308)
  p.align = cycle(p, 300, -304, 90, function() local a = XP:S().align; return a == "HIDE" and "Hidden" or a:sub(1, 1) .. a:sub(2):lower() end,
    function() local s = XP:S(); local i = 1; for k, v in ipairs(XP.ALIGN) do if v == s.align then i = k end end; s.align = XP.ALIGN[i % #XP.ALIGN + 1] end)
  tick("Keep showing at max level", "showAtMax", 420, -304)

  label("Custom text", 24, -344)
  p.custom = input(p, 400, "{pct} - {left} to go", function(v) XP:S().custom = v; XP:S().format = 0; XP:Layout(); UI:RefreshXP(true) end)
  p.custom:SetPoint("TOPLEFT", 120, -338)
  local help = text(p, 10, C.muted); help:SetPoint("TOPLEFT", 24, -370); help:SetWidth(650); help:SetWordWrap(true)
  help:SetText("Tokens: {pct} percent, {cur} XP, {max} XP for the level, {left} XP to go, {leftpct}, {rest} rested XP, {restpct}, " ..
    "{lvl} level, {next} next level, {perhour} XP per hour this session, {ttl} time to level at that pace.")
  p.preview = text(p, 12, C.text); p.preview:SetPoint("TOPLEFT", 24, -410); p.preview:SetWidth(650)
  p.shade = shade
  UI.xpPanel = p
  return p
end

function UI:RefreshXP(typing)
  local p = self.xpPanel
  if not p then return end
  local s = XP:S()
  for _, c in ipairs(p.ticks) do c:Refresh() end
  for _, e in ipairs(p.numbers) do e:SetText(tostring(s[e.key])) end
  for _, b in ipairs({ p.tex, p.tick, p.bg, p.fmt, p.dec, p.align }) do b.label:SetText(b.get()) end
  p.cur1:SetColorTexture(s.color[1], s.color[2], s.color[3], 1)
  p.cur2:SetColorTexture(s.rested[1], s.rested[2], s.rested[3], 1)
  if not typing then p.custom:SetText(s.custom) end
  p.preview:SetText("Shows now:  " .. XP:Text(XP:Values(), XP:Format()))
end

function UI:ToggleXP()
  if not self.frame then self:Build() end
  if not self.frame:IsShown() then self:Show() end
  local p = self.xpPanel or build()
  if p.shade:IsShown() and p.opened then p.shade:Hide() return end
  p.opened = true
  if self.settingsPanel then self.settingsPanel.shade:Hide() end
  p.shade:Show()
  self:RefreshXP()
end
