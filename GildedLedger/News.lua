-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- What's new (2.97.0): once after an update, a window with what changed. The text is in Data\News.lua.
local _, GL = ...
local N = {}
GL.NewsWindow = N
GL.defaults.news = true
local W, PAD, HEAD, MAX, GAP, ROWS, ROW = 790, 18, 104, 6, 6, 11, 40
local LW = 226                       -- the updates, down the left
local RW = W - PAD * 2 - LW - 16     -- what the picked one changed
local BODY = ROWS * ROW
local f, pick, top0, before = nil, 1, 0, nil

-- every update, newest first
function N.All()
  local out = {}
  if GL.NEWS then out[1] = GL.NEWS end
  for _, e in ipairs(GL.NEWS_PAST or {}) do if not (GL.NEWS and e.version == GL.NEWS.version) then out[#out + 1] = e end end
  return out
end
-- is version a later than b ("2.98.4" < "2.103.0")
function N.Later(a, b)
  local x, y = {}, {}
  for n in tostring(a):gmatch("%d+") do x[#x + 1] = tonumber(n) end
  for n in tostring(b):gmatch("%d+") do y[#y + 1] = tonumber(n) end
  for i = 1, math.max(#x, #y) do local p, q = x[i] or 0, y[i] or 0; if p ~= q then return p > q end end
  return false
end
local function isNew(e) return before ~= nil and N.Later(e.version, before) end

-- 2.100.1: a banner in your theme's own picture, then a card for each change. 2.111.0: the updates before this one down the left,
-- the ones since you last played marked, so nobody who skipped a few is out of the loop.
local function build()
  local UI, Art = GL.UI, GL.Art
  local kit = UI.kit
  local C, text, button = kit.C, kit.text, kit.button
  local H = HEAD + 16 + BODY + 60
  f = kit.box(UIParent, W, H, "window"); f:SetPoint("CENTER", 0, 20); f:SetFrameStrata("DIALOG"); f:SetClampedToScreen(true); f:Hide()
  f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  _G.GildedLedgerNews = f
  if UISpecialFrames then table.insert(UISpecialFrames, "GildedLedgerNews") end -- (Esc closes)

  local MEDIA = "Interface\\AddOns\\GildedLedger\\Media\\"
  local banner = Art.Banner(f, W - 2, HEAD, "BORDER", 3); banner:SetPoint("TOPLEFT", 1, -1)
  local dark = f:CreateTexture(nil, "BORDER", nil, 4); dark:SetTexture(MEDIA .. "fade.png"); dark:SetVertexColor(0, 0, 0, 0.85); dark:SetSize(520, HEAD); dark:SetPoint("TOPLEFT", banner)
  local under = f:CreateTexture(nil, "BORDER", nil, 5); under:SetTexture(MEDIA .. "fadeup.png"); under:SetPoint("BOTTOMLEFT", banner); under:SetSize(W - 2, 30); Art.tint(under, C.bg)
  local rule = kit.tex(f, C.goldDim, "ARTWORK"); rule:SetPoint("TOPLEFT", 1, -HEAD - 1); rule:SetSize(W - 2, 1)

  local top = CreateFrame("Frame", nil, f); top:SetAllPoints(); top:SetFrameLevel(f:GetFrameLevel() + 5)
  local em = Art.image(top, "emblem", "ARTWORK"); em:SetPoint("TOPLEFT", 18, -19); em:SetSize(66, 66)
  f.title = text(top, 26, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.title:SetPoint("TOPLEFT", 98, -26); f.title:SetWidth(440); f.title:SetText("What's New")
  f.sub = text(top, 12, C.text); f.sub:SetPoint("TOPLEFT", 99, -58); f.sub:SetWidth(460)
  local x = button(top, "X", 24, 24, function() f:Hide() end); x:SetPoint("TOPRIGHT", -14, -14)

  -- the updates
  local y0 = -HEAD - 14
  f.rows = {}
  for i = 1, ROWS do
    local r = CreateFrame("Button", nil, f); r:SetSize(LW, ROW - 3); r:SetPoint("TOPLEFT", PAD, y0 - (i - 1) * ROW)
    r.back = r:CreateTexture(nil, "BACKGROUND"); r.back:SetTexture(MEDIA .. "fade.png"); r.back:SetAllPoints()
    r.bar = kit.tex(r, C.gold, "ARTWORK"); r.bar:SetPoint("LEFT"); r.bar:SetSize(3, ROW - 7)
    r.ver = text(r, 10, C.muted); r.ver:SetPoint("TOPLEFT", 12, -5); r.ver:SetWidth(130)
    r.new = text(r, 10, C.green, "RIGHT"); r.new:SetPoint("TOPRIGHT", -8, -5); r.new:SetWidth(60)
    r.name = text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 12, -18); r.name:SetWidth(LW - 20)
    r:SetScript("OnEnter", function(self) self.over = true; N.Paint() end)
    r:SetScript("OnLeave", function(self) self.over = false; N.Paint() end)
    r:SetScript("OnClick", function(self) if self.i then pick = self.i; Art.sound("click"); N.Paint() end end)
    f.rows[i] = r
  end
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, way) top0 = math.max(0, math.min(top0 - way, #N.All() - ROWS)); N.Paint() end)
  f.more = text(f, 10, C.muted); f.more:SetPoint("TOPLEFT", PAD + 12, y0 - BODY + 1); f.more:SetWidth(LW - 20)
  local side = kit.tex(f, C.line or C.edge, "ARTWORK"); side:SetPoint("TOPLEFT", PAD + LW + 7, y0); side:SetSize(1, BODY)

  local RX = PAD + LW + 16
  f.head = text(f, 18, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.head:SetPoint("TOPLEFT", RX + 2, y0 - 2); f.head:SetWidth(RW - 10)
  f.cards = {}
  for i = 1, MAX do
    local b = CreateFrame("Button", nil, f); b:SetSize(RW, 56)
    local r = kit.box(b, RW, 56, "card"); r:SetAllPoints(); r:EnableMouse(false)
    local over = CreateFrame("Frame", nil, b); over:SetAllPoints(); over:SetFrameLevel(r:GetFrameLevel() + 2)
    b.icon = kit.icon(over, 36); b.icon:SetPoint("TOPLEFT", 10, -10)
    b.name = text(over, 13, C.gold); b.name:SetPoint("TOPLEFT", 58, -9); b.name:SetWidth(RW - 130)
    b.open = text(over, 11, C.gold, "RIGHT"); b.open:SetPoint("TOPRIGHT", -12, -10); b.open:SetWidth(60); b.open:SetText("Open >")
    b.text = text(over, 12, C.text); b.text:SetPoint("TOPLEFT", 58, -27); b.text:SetWidth(RW - 72); b.text:SetWordWrap(true); b.text:SetSpacing(2)
    b.glow = over:CreateTexture(nil, "BACKGROUND"); b.glow:SetPoint("TOPLEFT", 2, -2); b.glow:SetPoint("BOTTOMRIGHT", -2, 2); b.glow:SetColorTexture(1, 0.85, 0.4, 0.07); b.glow:Hide()
    b:SetScript("OnEnter", function(self) self.glow:SetShown(self.page ~= nil) end)
    b:SetScript("OnLeave", function(self) self.glow:Hide() end)
    b:SetScript("OnClick", function(self) if self.page then f:Hide(); UI:Show(self.page) end end)
    f.cards[i] = b
  end
  f.keep = kit.check(f, "Show this after updates", "news"); f.keep:SetPoint("BOTTOMLEFT", PAD, 16)
  f.open = button(f, "Open Gilded Ledger", 150, 28, function() f:Hide(); UI:Show() end); f.open:SetPoint("BOTTOMRIGHT", -PAD, 15)
  f.close = button(f, "Got it", 90, 28, function() f:Hide() end); f.close:SetPoint("RIGHT", f.open, "LEFT", -8, 0)
  N.frame = f
end

function N.Paint()
  if not f then return end
  local C, all = GL.UI.kit.C, N.All()
  local e = all[pick] or all[1]
  if not e then return end
  for i, r in ipairs(f.rows) do
    local d = all[i + top0]
    r.i = d and i + top0; r:SetShown(d ~= nil)
    if d then
      local mine = d == e
      r.ver:SetText(d.version .. (d.date and (",  " .. d.date) or "")); r.name:SetText(d.title or "")
      r.new:SetText(isNew(d) and "New" or "")
      r.bar:SetShown(mine); r.back:SetShown(mine or r.over or false); r.back:SetVertexColor(C.gold[1], C.gold[2], C.gold[3], mine and 0.26 or 0.12)
      r.name:SetTextColor(unpack(mine and C.gold or C.text))
    end
  end
  f.more:SetText(#all > ROWS and (top0 + ROWS < #all and "Scroll for older updates" or "Scroll for newer updates") or "")
  f.head:SetText(e.title or "")
  local y = HEAD + 44
  for i, b in ipairs(f.cards) do
    local d = e.lines[i]
    b:SetShown(d ~= nil)
    if d then
      b.page = d[4]
      b.icon:SetTexture("Interface\\Icons\\" .. d[1]); b.name:SetText(d[2]); b.text:SetText(d[3]); b.open:SetShown(d[4] ~= nil)
      local h = b.text:GetStringHeight()
      h = math.max(56, math.ceil(27 + (type(h) == "number" and h > 0 and h or math.ceil(#d[3] / 68) * 14) + 10))
      b:SetHeight(h); b:ClearAllPoints(); b:SetPoint("TOPLEFT", PAD + LW + 16, -y); y = y + h + GAP
    end
  end
end
-- since: the version you had before this one, to mark what's new to you
function N.Show(since)
  if not GL.NEWS then return end
  if not f then build() end
  before = since or before
  pick, top0 = 1, 0
  local n = 0
  for _, e in ipairs(N.All()) do if isNew(e) then n = n + 1 end end
  f.sub:SetText("Gilded Ledger " .. GL.NEWS.version .. (n > 1 and (".  %d updates since you were last here."):format(n) or ".  Earlier updates are on the left."))
  f:Show() -- (first: text has no height until it is on screen)
  N.Paint()
  f.keep:Refresh()
end
GL:On("READY", function()
  local n = GL.NEWS
  if not n or GL.db.newsSeen == n.version then return end
  local first = GL.db.newsSeen == nil and next(GL.db.markets or {}) == nil and next(GL.db.chars or {}) == nil -- (just installed: nothing is news)
  local had = GL.db.newsSeen
  GL.db.newsSeen = n.version
  if first or GL.settings.news == false then return end
  local function show()
    if InCombatLockdown and InCombatLockdown() then return C_Timer.After(20, show) end
    N.Show(had)
  end
  C_Timer.After(6, show)
end)
