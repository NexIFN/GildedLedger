-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The looks of the quest glow (2.104.0): eight small scenes that float just above a quest thing and leave the thing itself in
-- plain sight. The pictures are our own (Media/FX/Quest, drawn by tools/questfx.py).
-- FX.Build(parent, look, scale) gives a frame whose middle sits on top of the thing: :Tint(color or "rainbow"), :SetLabel(name,
-- progress), :Play(), :Stop(). Everything moves in one small OnUpdate, only while it's shown.
local _, GL = ...
local FX = {}
GL.QuestFX = FX
local PIC = "Interface\\AddOns\\GildedLedger\\Media\\FX\\Quest\\"
local sin, cos, abs, floor, max, min, pi = math.sin, math.cos, math.abs, math.floor, math.max, math.min, math.pi

FX.STYLES = {
  { key = "arrow", name = "Bouncy arrow", text = "Bounces like a ball." },
  { key = "bang", name = "Big news", text = "A quest mark that can't sit still." },
  { key = "hand", name = "This one!", text = "A glove that taps twice." },
  { key = "saucer", name = "Abduction", text = "They want it too." },
  { key = "balloon", name = "Party balloon", text = "Tied on, swaying in the wind." },
  { key = "bugs", name = "Fireflies", text = "Three friends keeping it company." },
  { key = "lock", name = "Locked on", text = "Four corners closing in." },
  { key = "spot", name = "Spotlight", text = "Quiet and clean: light and dust." },
}
FX.COLORS = { { "gold", "Gold", { 1, 0.8, 0.26 } }, { "green", "Green", { 0.45, 0.95, 0.5 } }, { "blue", "Blue", { 0.4, 0.75, 1 } },
  { "pink", "Pink", { 1, 0.52, 0.78 } }, { "red", "Red", { 1, 0.4, 0.34 } }, { "white", "White", { 1, 1, 1 } }, { "rainbow", "Rainbow", { 1, 1, 1 } } }
FX.SIZES = { { 0.75, "Small" }, { 1, "Medium" }, { 1.35, "Large" } }
function FX.Color(key)
  for _, c in ipairs(FX.COLORS) do if c[1] == key then return key == "rainbow" and "rainbow" or c[3] end end
  return FX.COLORS[1][3]
end
function FX.Known(key) for _, s in ipairs(FX.STYLES) do if s.key == key then return key end end return "arrow" end
local function hue(t) -- a soft color wheel
  local function c(o) return 0.68 + 0.32 * sin(t * 1.6 + o) end
  return c(0), c(2.1), c(4.2)
end

-- each look: make(f) hangs its pictures on f, move(f, t, s) puts them in place (t seconds, s the scale); top = its height
local LOOKS = {}
LOOKS.arrow = { top = 84,
  make = function(f) f.halo = f:Pic("dot", 70, true); f.a = f:Pic("arrow", 64) ; f.ring = f:Pic("ring", 40, true) end,
  move = function(f, t, s)
    local b = abs(sin(t * 3.1))                -- 0 on the thing, 1 at the top
    local sq = b < 0.3 and (0.3 - b) / 0.3 or 0 -- squashed as it lands
    f:Put(f.a, 0, 30 + 18 * b - 5 * sq, 64 * (1 + 0.16 * sq), 64 * (1 - 0.18 * sq))
    f:Put(f.halo, 0, 32 + 18 * b); f.halo:SetAlpha(0.28)
    local w = 1 - b
    f:Put(f.ring, 0, 0, 18 + 34 * b, 6 + 10 * b); f.ring:SetAlpha(0.7 * w)
  end }
LOOKS.bang = { top = 86,
  make = function(f) f.halo = f:Pic("dot", 74, true); f.a = f:Pic("bang", 66); f.tw = { f:Pic("twinkle", 26, true), f:Pic("twinkle", 20, true) } end,
  move = function(f, t)
    local p = (t % 1.9) / 1.9
    local y, turn = 0, 0
    if p < 0.28 then local q = p / 0.28; y = 24 * 4 * q * (1 - q); turn = 0.22 * sin(q * pi * 2)  -- a hop with a twist
    elseif p < 0.6 then local q = (p - 0.28) / 0.32; turn = 0.2 * (1 - q) * sin(q * pi * 6) end     -- and a wobble
    f:Put(f.a, 0, 34 + y); f.a:SetRotation(turn)
    f:Put(f.halo, 0, 34 + y); f.halo:SetAlpha(0.3)
    for i, w in ipairs(f.tw) do
      local a = max(0, sin(t * 2.2 + i * 2.4)); f:Put(w, i == 1 and -24 or 22, i == 1 and 52 or 30, (i == 1 and 26 or 20) * (0.5 + 0.5 * a)); w:SetAlpha(a)
    end
  end }
LOOKS.hand = { top = 84,
  make = function(f) f.ring = f:Pic("ring", 40, true); f.cuff = f:Pic("cuff", 68); f.a = f:Pic("hand", 68); f.a.keep = true end,
  move = function(f, t)
    local p = t % 1.8
    local d = 0                                  -- two taps, then a rest
    for _, at in ipairs({ 0.15, 0.5 }) do local q = (p - at) / 0.3; if q > 0 and q < 1 then d = sin(q * pi) end end
    local y = 44 - 13 * d
    f:Put(f.a, 2, y); f:Put(f.cuff, 2, y)
    local r = 0
    for _, at in ipairs({ 0.3, 0.65 }) do local q = (p - at) / 0.5; if q > 0 and q < 1 then r = q end end
    f:Put(f.ring, 0, 1, 12 + 46 * r, 4 + 15 * r); f.ring:SetAlpha(r > 0 and (1 - r) * 0.9 or 0)
  end }
LOOKS.saucer = { top = 108,
  make = function(f) f.beam = f:Pic("beam", 64, true); f.ring = f:Pic("ring", 50, true); f.a = f:Pic("saucer", 66); f.a.keep = true
    f.dots, f.up = {}, {}
    for i = 1, 3 do f.dots[i] = f:Pic("dot", 12, true); f.up[i] = f:Pic("twinkle", 14, true) end end,
  move = function(f, t)
    local x, y = 7 * sin(t * 1.3), 76 + 3 * sin(t * 2.1)
    f:Put(f.a, x, y); f.a:SetRotation(-0.13 * cos(t * 1.3))
    f:Put(f.beam, x * 0.5, y / 2 - 3, 62, y - 4); f.beam:SetAlpha(0.42 + 0.1 * sin(t * 5))
    f:Put(f.ring, 0, 2, 48, 14); f.ring:SetAlpha(0.55 + 0.2 * sin(t * 5))
    for i, d in ipairs(f.dots) do -- its lights, one after the other
      f:Put(d, x + (i - 2) * 18, y - (i == 2 and 7.5 or 6.5)); d:SetAlpha(floor(t * 4) % 3 == i - 1 and 1 or 0.25)
    end
    for i, u in ipairs(f.up) do -- what the beam lifts
      local q = (t * 0.45 + i / 3) % 1
      f:Put(u, (1 - q) * 14 * sin(t * 2 + i * 2) + x * 0.5 * q, 6 + q * (y - 24)); u:SetAlpha(sin(q * pi))
    end
  end }
LOOKS.balloon = { top = 104,
  make = function(f) f.str = {}; for i = 1, 7 do f.str[i] = f:Pic("dot", 7); f.str[i].keep = true end; f.a = f:Pic("balloon", 62) end,
  move = function(f, t)
    local x, y = 9 * sin(t * 1.1) + 3 * sin(t * 2.7), 72 + 3 * sin(t * 1.7)
    f:Put(f.a, x, y); f.a:SetRotation(-0.016 * x)
    local kx, ky = x - 0.3 * x, y - 27
    for i, d in ipairs(f.str) do local q = (i - 1) / 6; f:Put(d, kx * q + 3 * sin(q * pi) * sin(t * 2), 2 + (ky - 2) * q) ; d:SetAlpha(0.95) end
  end }
LOOKS.bugs = { top = 72,
  make = function(f) f.bug = {}; for i = 1, 3 do f.bug[i] = { f:Pic("dot", 46, true), f:Pic("bug", 30) }; f.bug[i][2].keep = true end end,
  move = function(f, t)
    for i, b in ipairs(f.bug) do
      local a = t * (0.9 + i * 0.13) + i * 2.1
      local x, y = 30 * cos(a), 34 + (i - 2) * 11 + 7 * sin(a * 2) + 2 * sin(t * 9 + i)
      local right = -sin(a) > 0
      f:Put(b[2], x, y); b[2]:SetTexCoord(right and 0 or 1, right and 1 or 0, 0, 1)
      f:Put(b[1], x + (right and -7 or 7), y - 1); b[1]:SetAlpha(0.45 + 0.4 * sin(t * 2.3 + i * 1.9))
    end
  end }
LOOKS.lock = { top = 50, center = true,
  make = function(f) f.c = {}; for i = 1, 4 do f.c[i] = f:Pic("corner", 26) end; f.halo = f:Pic("dot", 60, true) end,
  move = function(f, t)
    local p = (t % 2.2) / 2.2
    local r, turn                                 -- snaps shut, then breathes
    if p < 0.18 then local q = 1 - p / 0.18; r, turn = 27 + 15 * q * q, 0.8 * q * q else r, turn = 27 + 1.8 * sin((p - 0.18) * 20), 0 end
    for i, c in ipairs(f.c) do
      local a = pi * 0.75 - (i - 1) * pi / 2 - turn
      f:Put(c, r * 1.25 * cos(a), r * 1.25 * sin(a)); c:SetRotation(-(i - 1) * pi / 2 - turn)
    end
    f:Put(f.halo, 0, 0, 74); f.halo:SetAlpha(0.14 + 0.06 * sin(t * 3))
  end }
LOOKS.spot = { top = 104,
  make = function(f) f.beam = f:Pic("beam", 64, true); f.ring = f:Pic("ring", 60, true); f.m = {}; for i = 1, 6 do f.m[i] = f:Pic("dot", 7, true) end end,
  move = function(f, t)
    local k = 0.5 + 0.5 * sin(t * 1.6)
    f:Put(f.beam, 0, 50, 74, 104); f.beam:SetAlpha(0.45 + 0.12 * k)
    f:Put(f.ring, 0, 1, 58, 17); f.ring:SetAlpha(0.6 + 0.2 * k)
    for i, m in ipairs(f.m) do
      local q = (t * (0.11 + i * 0.012) + i * 0.37) % 1
      f:Put(m, (4 + 18 * q) * sin(i * 2.4 + t * 0.6), 96 - 92 * q); m:SetAlpha(sin(q * pi))
    end
  end }
FX.LOOKS = LOOKS

-- the name over it: a small dark pill, the progress in the glow's color
local function pill(f)
  local p = CreateFrame("Frame", nil, f); p:SetSize(80, 20)
  p.bg = GL.Art.nine(p, "pill", 0.48, 10, "BACKGROUND", 0); p.bg:Tint(0.04, 0.035, 0.03, 0.78)
  p.name = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.prog = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  for _, t in ipairs({ p.name, p.prog }) do t:SetShadowOffset(1, -1); t:SetWordWrap(false) end
  p:Hide()
  return p
end

function FX.Build(parent, key, scale)
  key = FX.Known(key)
  local look = LOOKS[key]
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(1, 1); f.style, f.scale, f.look, f.tint = key, scale or 1, look, {}
  f.t = math.random() * 3 -- (several mobs don't move in step)
  local n = 0
  function f:Pic(file, size, light)
    n = n + 1
    local t = self:CreateTexture(nil, "ARTWORK", nil, min(7, n - 4))
    t:SetTexture(PIC .. file .. ".png"); t.size = size
    if light and t.SetBlendMode then t:SetBlendMode("ADD") end
    self.tint[#self.tint + 1] = t
    return t
  end
  function f:Put(t, x, y, w, h)
    local s = self.scale * (self.grow or 1)
    w = w or t.size; h = h or w
    t:SetSize(max(1, w * s), max(1, h * s)); t:SetPoint("CENTER", self, "CENTER", x * s, y * s)
  end
  look.make(f)
  f.pill = pill(f)
  function f:Tint(c)
    self.rainbow = c == "rainbow"
    if self.rainbow then c = { hue(self.t) } end
    self.color = c
    for _, t in ipairs(self.tint) do if not t.keep then t:SetVertexColor(c[1], c[2], c[3]) end end
    self.pill.prog:SetTextColor(c[1], c[2], c[3])
  end
  function f:SetLabel(name, progress)
    local p = self.pill
    name, progress = name or "", progress or ""
    if name == "" and progress == "" then p:Hide(); return end
    p.name:SetText(name); p.prog:SetText(progress)
    local a, b = p.name:GetStringWidth(), p.prog:GetStringWidth()
    a, b = name ~= "" and (type(a) == "number" and a or 60) or 0, progress ~= "" and (type(b) == "number" and b or 20) or 0
    local gap = a > 0 and b > 0 and 7 or 0
    p:SetWidth(a + b + gap + 22)
    p.name:ClearAllPoints(); p.name:SetPoint("LEFT", 11, 0); p.prog:ClearAllPoints(); p.prog:SetPoint("LEFT", 11 + a + gap, 0)
    p:ClearAllPoints(); p:SetPoint("BOTTOM", self, "CENTER", 0, look.top * self.scale + 2)
    p:Show()
  end
  local function move(self, dt)
    self.t = self.t + dt
    if self.pop then -- it pops in: a little too big, then right
      self.pop = self.pop + dt * 3.2
      local q = self.pop
      if q >= 1 then self.pop, self.grow = nil, 1 else self.grow = max(0.05, 1 + 1.9 * (q - 1) ^ 3 + 0.9 * (q - 1) ^ 2) end
      self:SetAlpha(min(1, q * 3))
    end
    if self.rainbow then
      local r, g, b = hue(self.t)
      for _, t in ipairs(self.tint) do if not t.keep then t:SetVertexColor(r, g, b) end end
      self.pill.prog:SetTextColor(r, g, b)
    end
    look.move(self, self.t, self.scale)
  end
  f:SetScript("OnUpdate", move)
  function f:Pop() self.pop = 0 end
  function f:Play() if not self:IsShown() then self:Pop() end; self:Show(); move(self, 0) end
  function f:Stop() self:Hide() end
  -- shown but still (Home's strip: only the one you picked and the one under the mouse move, the rest cost nothing)
  function f:Still(still)
    self:Show(); self.pop, self.grow = nil, 1; self:SetAlpha(1)
    self:SetScript("OnUpdate", not still and move or nil)
    move(self, 0)
  end
  f:Hide()
  return f
end
