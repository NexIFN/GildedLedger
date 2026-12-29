-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Price watch page and the price graph (Watch.lua, 2.96.0).
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, W = GL.UI, GL.Watch
local kit = UI.kit
local C, box, text, icon, button, input, list, check = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.input, kit.list, kit.check
local LW = 520

-- ------------------------------------------------------------------ the graph
-- history: { time, price, listed, ... } -> at most n points { time, price, listed } evenly over the time it covers
function W.Points(h, n)
  local all = {}
  for i = 1, #h, 3 do all[#all + 1] = { h[i], h[i + 1], h[i + 2] } end
  if #all <= n then return all end
  local out, from, step = {}, all[1][1], (all[#all][1] - all[1][1]) / n
  local i = 1
  for k = 1, n do
    local sum, qty, c, till = 0, 0, 0, from + k * step
    while i <= #all and (all[i][1] <= till or k == n) do sum, qty, c = sum + all[i][2], qty + all[i][3], c + 1; i = i + 1 end
    if c > 0 then out[#out + 1] = { till - step / 2, math.floor(sum / c), math.floor(qty / c) } end
  end
  return out
end
local function ago(t)
  local s = time() - t
  return s < 5400 and ("%d min ago"):format(math.max(1, s / 60)) or s < 86400 * 2 and ("%d hours ago"):format(s / 3600) or ("%d days ago"):format(s / 86400)
end
function UI.PriceGraph(parent, w, h)
  local f = box(parent, w, h, "card")
  local L, R, T, B = 62, 12, 14, 26
  local pw, ph = w - L - R, h - T - B
  f.lines, f.dots, f.hits = {}, {}, {}
  f.grid, f.scale = {}, {}
  for i = 1, 4 do
    local y = B + (i - 1) / 3 * ph
    local g = f:CreateTexture(nil, "ARTWORK"); g:SetColorTexture(1, 1, 1, 0.06); g:SetSize(pw, 1); g:SetPoint("BOTTOMLEFT", L, y); f.grid[i] = g
    local s = text(f, 10, C.muted, "RIGHT"); s:SetPoint("RIGHT", f, "BOTTOMLEFT", L - 6, y); s:SetWidth(L - 10); f.scale[i] = s
  end
  f.usual = f:CreateTexture(nil, "ARTWORK", nil, 1); f.usual:SetColorTexture(0.70, 0.62, 0.49, 0.55); f.usual:SetSize(pw, 1)
  f.usualText = text(f, 10, C.muted, "RIGHT"); f.usualText:SetWidth(120)
  f.from = text(f, 10, C.muted); f.from:SetPoint("BOTTOMLEFT", L, 8); f.from:SetWidth(150)
  f.to = text(f, 10, C.muted, "RIGHT"); f.to:SetPoint("BOTTOMRIGHT", -R, 8); f.to:SetWidth(150); f.to:SetText("now")
  f.none = text(f, 12, C.muted, "CENTER"); f.none:SetPoint("CENTER"); f.none:SetWidth(w - 40); f.none:SetWordWrap(true)
  local mark = f:CreateTexture(nil, "OVERLAY"); mark:SetColorTexture(1, 0.82, 0, 0.35); mark:SetSize(1, ph); mark:Hide()
  local over = CreateFrame("Frame", nil, f); over:SetPoint("BOTTOMLEFT", L, B); over:SetSize(pw, ph); over:EnableMouse(true)
  local function hover()
    local p = f.curve
    if not p or #p < 2 then return end
    local x = GetCursorPosition()
    x = x / over:GetEffectiveScale() - over:GetLeft()
    local best
    for _, q in ipairs(p) do if not best or math.abs(q.x - x) < math.abs(best.x - x) then best = q end end
    if best == f.at then return end
    f.at = best
    mark:ClearAllPoints(); mark:SetPoint("BOTTOMLEFT", L + best.x, B); mark:Show()
    GameTooltip:SetOwner(over, "ANCHOR_CURSOR"); GameTooltip:AddLine(GL.Money(best[2]), 1, 1, 1)
    GameTooltip:AddLine(("%s, %d listed"):format(ago(best[1]), best[3]), 0.75, 0.7, 0.6); GameTooltip:Show()
  end
  over:SetScript("OnEnter", function() over:SetScript("OnUpdate", hover) end)
  over:SetScript("OnLeave", function() over:SetScript("OnUpdate", nil); mark:Hide(); f.at = nil; GameTooltip:Hide() end)
  function f:Set(id, mine)
    local h2 = id and W.History(id) or {}
    local p = #h2 > 0 and W.Points(h2, 60) or {}
    self.curve = p
    local ok = #p >= 2
    self.none:SetShown(not ok)
    self.none:SetText(not id and "Pick an item to see its price over time." or "Two scans on different hours are needed to draw its price over time.")
    for _, t in ipairs({ self.lines, self.dots }) do for _, l in ipairs(t) do l:Hide() end end
    for i = 1, 4 do self.grid[i]:SetShown(ok); self.scale[i]:SetShown(ok) end
    self.usual:SetShown(ok); self.usualText:SetShown(ok); self.from:SetShown(ok); self.to:SetShown(ok)
    if not ok then return end
    -- the scale leaves out the wildest twentieth, so one silly listing doesn't flatten the rest
    local v = {}
    for _, q in ipairs(p) do v[#v + 1] = q[2] end
    table.sort(v)
    local usual = v[math.ceil(#v / 2)]
    local top = math.max(v[math.ceil(#v * 0.95)], usual, mine or 0)
    local low = math.min(v[1], mine or v[1])
    local pad = math.max(1, (top - low) * 0.12, top * 0.03)
    low, top = math.max(0, low - pad), top + pad
    local t0, t1 = p[1][1], p[#p][1]
    local function y(c) return math.max(0, math.min(1, (c - low) / (top - low))) * ph end
    for i = 1, 4 do self.scale[i]:SetText(GL.Money(math.floor(low + (i - 1) / 3 * (top - low)), true)) end
    for i, q in ipairs(p) do
      q.x, q.y = t1 > t0 and (q[1] - t0) / (t1 - t0) * pw or 0, y(q[2])
      if i > 1 then
        local l = self.lines[i]
        if not l then l = self:CreateLine(nil, "OVERLAY"); l:SetThickness(2); self.lines[i] = l end
        l:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.95)
        l:SetStartPoint("TOPLEFT", self, L + p[i - 1].x, B + p[i - 1].y - h); l:SetEndPoint("TOPLEFT", self, L + q.x, B + q.y - h); l:Show()
      end
    end
    local d = self.dots[1]
    if not d then d = self:CreateTexture(nil, "OVERLAY", nil, 2); d:SetSize(6, 6); self.dots[1] = d end
    d:SetColorTexture(1, 1, 1, 1); d:ClearAllPoints(); d:SetPoint("CENTER", self, "BOTTOMLEFT", L + p[#p].x, B + p[#p].y); d:Show()
    self.usual:ClearAllPoints(); self.usual:SetPoint("BOTTOMLEFT", L, B + y(usual))
    self.usualText:ClearAllPoints(); self.usualText:SetPoint("BOTTOMRIGHT", self, "BOTTOMRIGHT", -R, B + y(usual) + 3); self.usualText:SetText("usual")
    self.from:SetText(ago(t0)); self.to:SetText(time() - t1 < 5400 and "now" or ago(t1))
  end
  return f
end

-- what's known about one item, in lines
local function facts(id)
  local p = GL.Prices.Info(id)
  if not p then return "Not seen on the auction house yet." end
  local out = { ("Now %s"):format(GL.Money(p.price, true)) .. (p.n and p.n > 0 and ("  -  %d listed"):format(p.n) or "") }
  if p.usual then out[#out + 1] = "Usually " .. GL.Money(math.floor(p.usual), true) end
  local rate = GL.MarketInfo.RateText(p)
  if rate then out[#out + 1] = rate:sub(1, 1):upper() .. rate:sub(2) end
  out[#out + 1] = ("|cff8a7a62From %s, %s ago|r"):format(GL.Prices.WORDS[p.from] or p.from, GL.MarketInfo.Age(p.age or 0))
  return table.concat(out, "\n")
end
local function trust(id)
  local l, why = W.Trust(id)
  if not l then return "" end
  local parts = {}
  for _, x in ipairs(why) do parts[#parts + 1] = (x[1] and "|cff73e68c" or "|cfffab84d") .. x[2] .. "|r" end
  return ("How sure is this price: %s%s|r\n%s"):format(W.TRUST_COLOR[l], W.TRUST[l], table.concat(parts, ", "))
end

-- ------------------------------------------------------------------ one item in a window of its own
local win
function UI.PriceWindow(id)
  if not id then return end
  if not win then
    win = box(UIParent, 480, 330, "window"); win:SetPoint("CENTER", 0, 60); win:SetFrameStrata("DIALOG"); win:SetClampedToScreen(true)
    win:EnableMouse(true); win:SetMovable(true); win:RegisterForDrag("LeftButton"); win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
    win.icon = icon(win, 32); win.icon:SetPoint("TOPLEFT", 14, -14)
    UI.ItemHover(win, win.icon, function() return win.id end)
    win.name = text(win, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); win.name:SetPoint("TOPLEFT", 58, -20); win.name:SetWidth(370)
    win.close = button(win, "x", 20, 18, function() win:Hide() end); win.close:SetPoint("TOPRIGHT", -10, -10)
    win.graph = UI.PriceGraph(win, 452, 170); win.graph:SetPoint("TOPLEFT", 14, -54)
    win.facts = text(win, 12, C.text); win.facts:SetPoint("TOPLEFT", 16, -234); win.facts:SetWidth(200); win.facts:SetWordWrap(true)
    win.trust = text(win, 11, C.text); win.trust:SetPoint("TOPLEFT", 222, -234); win.trust:SetWidth(244); win.trust:SetWordWrap(true)
    win.watch = button(win, "Watch this price", 140, 24, function() W.Add(win.id); win:Hide(); UI:Show("watch"); UI.PickWatch(win.id) end); win.watch:SetPoint("BOTTOMRIGHT", -14, 12)
    UI.priceWindow = win
  end
  win.id = id
  win.icon:SetTexture(GL.ItemIcon(id)); win.name:SetText(GL.ItemName(id))
  win.graph:Set(id); win.facts:SetText(facts(id)); win.trust:SetText(trust(id))
  win.watch.label:SetText(W.DB()[id] and "On your watch list" or "Watch this price")
  win:Show()
end

-- ------------------------------------------------------------------ the page
local st = { found = nil }
function UI.PickWatch(id) st.id = id; UI:RefreshWatch() end
local function split(c) c = c or 0; return math.floor(c / 10000), math.floor(c / 100) % 100, c % 100 end
local function readMax(p)
  local v = (tonumber(p.g:GetText()) or 0) * 10000 + (tonumber(p.s:GetText()) or 0) * 100 + (tonumber(p.c:GetText()) or 0)
  return v > 0 and v or nil
end
local function addFromCursor()
  local kind, id = GetCursorInfo()
  if kind == "item" and id then ClearCursor(); W.Add(id); st.id, st.found = id, nil; UI:RefreshWatch(); return true end
end
function UI.BuildWatch(page)
  local PW = page:GetWidth() > 0 and page:GetWidth() or 908
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Price watch")
  page.sub = text(page, 11, C.muted); page.sub:SetPoint("TOPLEFT", 110, -8); page.sub:SetWidth(410)
  page.sub:SetText("Tells you when something is listed at your price or less.")
  page.find = input(page, LW - 10, "Add an item: type its name, or drop it here from your bags", function(v)
    st.typed = GetTime()
    local q = v
    C_Timer.After(0.3, function()
      if GetTime() - st.typed < 0.28 then return end
      if #q < 3 then st.found = nil; return UI:RefreshWatch() end
      GL.Run("watchfind", function() st.found = W.Find(q, 12); UI:RefreshWatch() end)
    end)
  end)
  page.find:SetPoint("TOPLEFT", 0, -30)
  page.find:SetScript("OnReceiveDrag", function() addFromCursor() end)
  page.find:HookScript("OnMouseDown", function(self) if addFromCursor() then self:ClearFocus() end end)
  page.list = list(page, LW, 38, 12, function(r)
    r.icon = icon(r, 26); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12); r.name:SetPoint("TOPLEFT", 42, -4); r.name:SetWidth(210)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("TOPLEFT", 42, -20); r.sub:SetWidth(210)
    r.now = text(r, 12, C.text, "RIGHT"); r.now:SetPoint("RIGHT", -150, 0); r.now:SetWidth(100)
    r.max = text(r, 12, C.muted, "RIGHT"); r.max:SetPoint("RIGHT", -38, 0); r.max:SetWidth(108)
    r.x = button(r, "x", 20, 18, function() local id = r.d.id; if r.d.add then W.Add(id); st.id, st.found = id, nil; page.find:SetText(""); page.find:ClearFocus() else W.Remove(id); if st.id == id then st.id = nil end end; UI:RefreshWatch() end)
    r.x:SetPoint("RIGHT", -6, 0)
    r:SetScript("OnClick", function(self) if UI.ItemClick(self.d.id) then return end st.id = self.d.id; if self.d.add then W.Add(self.d.id); st.found = nil; page.find:SetText(""); page.find:ClearFocus() end; UI:RefreshWatch() end)
  end, function(r, d)
    r.d = d
    r.icon:SetTexture(GL.ItemIcon(d.id)); r.name:SetText(d.name)
    r.hi:SetShown(not d.add and d.id == st.id)
    local p = GL.Prices.Info(d.id)
    r.now:SetText(p and GL.Money(p.price, true) or "|cff8a7a62not listed|r")
    r.x.label:SetText(d.add and "+" or "x")
    if d.add then r.sub:SetText("Click to watch"); r.max:SetText("")
    else
      r.max:SetText(d.e.max and ("up to " .. GL.Money(d.e.max, true)) or "|cfffab84dset a price|r")
      local hit = d.e.max and p and p.price <= d.e.max
      r.now:SetTextColor(unpack(hit and C.green or C.text))
      r.sub:SetText(p and ("%s, %s ago"):format(GL.Prices.WORDS[p.from] or p.from, GL.MarketInfo.Age(p.age or 0)) or "waiting for a scan")
    end
    r.tip = function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(d.id); GameTooltip:Show() end
  end)
  page.list:SetPoint("TOPLEFT", 0, -64)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOP", page.list, "TOP", 0, -150); page.empty:SetWidth(400); page.empty:SetWordWrap(true)
  page.live = check(page, "Keep looking while the auction house is open", "watchLive", function() end); page.live:SetWidth(300); page.live:SetPoint("BOTTOMLEFT", 0, 4)
  page.sound = check(page, "Sound", "watchSound", function() end); page.sound:SetWidth(100); page.sound:SetPoint("BOTTOMLEFT", 320, 4)
  -- the picked item
  local RW = PW - LW - 6
  local s = box(page, RW, 520, "card"); s:SetPoint("TOPLEFT", LW + 6, -30); page.side = s
  s.icon = icon(s, 32); s.icon:SetPoint("TOPLEFT", 12, -12)
  UI.ItemHover(s, s.icon, function() return st.id end)
  s.name = text(s, 15, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); s.name:SetPoint("TOPLEFT", 54, -18); s.name:SetWidth(RW - 66)
  s.graph = UI.PriceGraph(s, RW - 24, 190); s.graph:SetPoint("TOPLEFT", 12, -54)
  s.facts = text(s, 12, C.text); s.facts:SetPoint("TOPLEFT", 14, -256); s.facts:SetWidth(RW - 28); s.facts:SetWordWrap(true)
  s.trust = text(s, 11, C.text); s.trust:SetPoint("TOPLEFT", 14, -326); s.trust:SetWidth(RW - 28); s.trust:SetWordWrap(true)
  s.label = text(s, 11, C.muted); s.label:SetPoint("TOPLEFT", 14, -396); s.label:SetText("Tell me at this price each, or less")
  local function set() local e = W.DB()[st.id or 0]; if e then e.max = readMax(s); e.told = nil; UI:RefreshWatch(true) end end
  local function coin(x, suffix, w, max)
    local e = input(s, w, "0", set, true); e:SetPoint("TOPLEFT", x, -412); e:SetMaxLetters(max)
    local t = text(s, 11, C.muted); t:SetPoint("LEFT", e, "RIGHT", 3, 0); t:SetText(suffix); return e
  end
  s.g, s.s, s.c = coin(14, "g", 58, 6), coin(94, "s", 38, 2), coin(154, "c", 38, 2)
  s.off = button(s, "20% under usual", 116, 26, function() local e = W.DB()[st.id or 0]; if e then e.max = W.Suggest(st.id) or e.max; e.told = nil; UI:RefreshWatch() end end); s.off:SetPoint("TOPLEFT", 214, -412)
  s.buy = button(s, "Look and buy", RW - 28, 30, function() if st.id then GL.Buy:Open(W.Deal(st.id)) end end); s.buy:SetPoint("BOTTOMLEFT", 14, 14)
end
function UI:RefreshWatch(typing)
  local page = self.pages and self.pages.watch
  if not page or not page.list or not page:IsShown() then return end
  local rows, db = {}, W.DB()
  if st.found then for _, f in ipairs(st.found) do rows[#rows + 1] = { id = f[1], name = f[2], add = true } end
  else
    for id, e in pairs(db) do rows[#rows + 1] = { id = id, name = GL.ItemName(id), e = e } end
    table.sort(rows, function(a, b) return a.name < b.name end)
    if not (st.id and db[st.id]) then st.id = rows[1] and rows[1].id end
  end
  page.list:Set(rows, true)
  page.empty:SetShown(#rows == 0)
  page.empty:SetText(st.found and "Nothing with that name has been seen on the auction house." or "Nothing here yet. Add materials you buy often or something you're waiting for: while the auction house is open, Gilded Ledger keeps looking and tells you when the price is right.")
  page.live:Refresh(); page.sound:Refresh()
  local s, id = page.side, st.id
  s:SetShown(id ~= nil)
  if not id then return end
  local e = db[id]
  s.icon:SetTexture(GL.ItemIcon(id)); s.name:SetText(GL.ItemName(id))
  s.graph:Set(id, e and e.max); s.facts:SetText(facts(id)); s.trust:SetText(trust(id))
  if not typing then
    local g, sv, c = split(e and e.max)
    s.g:SetText(g > 0 and tostring(g) or ""); s.s:SetText(sv > 0 and tostring(sv) or ""); s.c:SetText(c > 0 and tostring(c) or "")
  end
end
UI.AddPage("watch", "Price watch", "flips", UI.BuildWatch, function() UI:RefreshWatch() end)
GL:On("WATCH_CHANGED", function() if UI.current == "watch" and UI.frame and UI.frame:IsShown() then UI:RefreshWatch(true) end end)
GL:On("ITEM_LOADED", function() if UI.current == "watch" and UI.frame and UI.frame:IsShown() and not st.wait then st.wait = true; C_Timer.After(0.5, function() st.wait = nil; UI:RefreshWatch(true) end) end end)
