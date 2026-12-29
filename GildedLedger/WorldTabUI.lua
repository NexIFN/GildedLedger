-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The World tab: Zones (where to quest), Library books, Undermine Reals and the boats. Each page has the same heading
-- (what it is, where you stand, a bar) and a place card on the right, with the game's own map of the place picked.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, ZT, CO, Nav = GL.UI, GL.WorldTab, GL.Collect, GL.Nav
local kit = UI.kit
local C, box, text, tex, icon, button, list, check = kit.C, kit.box, kit.text, kit.tex, kit.icon, kit.button, kit.list, kit.check
local W, H, LW = 908, 552, 590
local CX, CW = LW + 12, W - LW - 12
local ICONS = "Interface\\Icons\\"
local MORPH = "Fonts\\MORPHEUS.TTF"
local ART_W, ART_H = 1002, 668 -- the map art in its own units

local function mapName(m) return GL.Transport.MapName(m) end
local function hex(c, s) return ("|cff%02x%02x%02x%s|r"):format(c[1] * 255, c[2] * 255, c[3] * 255, s) end
local function plural(n, one, many) return n .. " " .. (n == 1 and one or many or one .. "s") end
local function horde() return UnitFactionGroup and UnitFactionGroup("player") == "Horde" end
local function wrap(fs) if fs.SetWordWrap then fs:SetWordWrap(true) end; return fs end

-- ------------------------------------------------------------------ the heading of a page
function UI.WorldHead(page, tx, title)
  local h = box(page, W, 54, "panel"); h:SetPoint("TOPLEFT", 0, 0)
  h.icon = icon(h, 32); h.icon:SetPoint("LEFT", 14, 0); h.icon:SetTexture(ICONS .. tx)
  h.title = text(h, 17, C.gold, "LEFT", MORPH); h.title:SetPoint("TOPLEFT", 60, -9); h.title:SetText(title)
  h.line = text(h, 11, C.muted); h.line:SetPoint("TOPLEFT", 60, -32); h.line:SetWidth(530)
  h.bar = UI.Bar(h, 270, 14); h.bar:SetPoint("BOTTOMRIGHT", -14, 9)
  h.barText = text(h, 11, C.text, "RIGHT"); h.barText:SetPoint("TOPRIGHT", -14, -10); h.barText:SetWidth(290)
  function h:Set(line, right, frac, extra)
    self.line:SetText(line or ""); self.barText:SetText(right or "")
    self.bar:SetShown(frac ~= nil); self.line:SetWidth((frac or self.narrow) and 530 or 830)
    if frac then self.bar:Set(frac, extra) end
  end
  return h
end

-- ------------------------------------------------------------------ the map of a zone, drawn from the game's own art
local PIN = {
  flight = { "Interface\\Minimap\\Tracking\\FlightMaster", 15 }, dungeon = { "Interface\\Minimap\\Dungeon", 18, "Dungeon" },
  boat = { ICONS .. "INV_Misc_Anchor", 14 }, zeppelin = { ICONS .. "INV_Misc_Bomb_01", 14 }, air = { ICONS .. "INV_Gizmo_RocketBoot_01", 14 },
  tram = { ICONS .. "INV_Gizmo_02", 14 }, book = { ICONS .. "INV_Misc_Book_09", 18 }, who = { ICONS .. "INV_Misc_Coin_01", 16 },
}
local function pow2(n) local p = 1; while p < n do p = p * 2 end; return math.min(p, 256) end
function UI.ZoneMap(parent, w)
  local h = math.floor(w * ART_H / ART_W + 0.5)
  local m = box(parent, w + 8, h + 8, "field")
  local host = CreateFrame("Frame", nil, m); host:SetSize(w, h); host:SetPoint("CENTER")
  local top = CreateFrame("Frame", nil, m); top:SetSize(w, h); top:SetPoint("CENTER"); top:SetFrameLevel((host:GetFrameLevel() or 1) + 3)
  m.tiles, m.pins, m.used = {}, {}, 0
  m.none = wrap(text(top, 11, C.muted, "CENTER")); m.none:SetPoint("CENTER"); m.none:SetWidth(w - 40)
  m.me = tex(top, { 0.35, 0.85, 1, 1 }, "OVERLAY"); m.me:SetSize(7, 7); m.me:Hide()
  local s = w / ART_W
  local function tile(file, layer, x, y, tw, th, fw, fh)
    m.used = m.used + 1
    local t = m.tiles[m.used]
    if not t then t = host:CreateTexture(nil, "ARTWORK"); m.tiles[m.used] = t end
    t:SetDrawLayer("ARTWORK", layer)
    t:SetTexture(file); t:SetTexCoord(0, tw / fw, 0, th / fh)
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", host, "TOPLEFT", x * s, -y * s); t:SetSize(tw * s, th * s); t:Show()
  end
  local function draw(map)
    for i = 1, m.used do m.tiles[i]:Hide() end
    m.used = 0
    local ok, files = pcall(function() return C_Map.GetMapArtLayerTextures(map, 1) end)
    if not (ok and type(files) == "table" and #files > 0) then return false end
    for i, f in ipairs(files) do
      local x, y = (i - 1) % 4 * 256, math.floor((i - 1) / 4) * 256
      if y < ART_H then tile(f, 0, x, y, math.min(256, ART_W - x), math.min(256, ART_H - y), 256, 256) end
    end
    -- the parts the game only shows once explored: all of them, this is a map to plan with
    local okA, art = pcall(function() return C_Map.GetMapArtID(map) end)
    for _, o in ipairs(GL.MapFog.Parse(okA and art and GL.MAP_OVERLAYS and GL.MAP_OVERLAYS[art] or "")) do
      local cols = math.ceil(o.w / 256)
      for i, f in ipairs(o.files) do
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        local tw, th = math.min(256, o.w - col * 256), math.min(256, o.h - row * 256)
        if tw > 0 and th > 0 then tile(f, 1, o.x + col * 256, o.y + row * 256, tw, th, pow2(tw), pow2(th)) end
      end
    end
    return true
  end
  -- pins: { { kind, x, y (0..1), title, sub, big } }
  function m:Set(map, pins)
    if map ~= self.map then
      self.map = map
      self.none:SetText(draw(map) and "" or "The game didn't share its picture of this map. The pins are still in the right place.")
    end
    for _, p in ipairs(self.pins) do p:Hide() end
    for i, e in ipairs(pins or {}) do
      local p, k = self.pins[i], PIN[e.kind] or PIN.who
      if not p then
        p = CreateFrame("Button", nil, top); p.tex = p:CreateTexture(nil, "OVERLAY"); p.tex:SetAllPoints()
        p.ring = p:CreateTexture(nil, "ARTWORK"); p.ring:SetTexture("Interface\\Minimap\\UI-Minimap-Ping-Center"); p.ring:SetBlendMode("ADD"); p.ring:SetPoint("CENTER")
        p:SetScript("OnEnter", function(self2)
          GameTooltip:SetOwner(self2, "ANCHOR_RIGHT"); GameTooltip:AddLine(self2.e.title or "", 1, 0.82, 0)
          if self2.e.sub then GameTooltip:AddLine(self2.e.sub, 1, 1, 1, true) end
          GameTooltip:Show()
        end)
        p:SetScript("OnLeave", function() GameTooltip:Hide() end)
        self.pins[i] = p
      end
      p.e = e
      local size = k[2] + (e.big and 6 or 0)
      p:SetSize(size, size); p.ring:SetSize(size * 2.2, size * 2.2); p.ring:SetShown(e.big and true or false)
      if not (k[3] and p.tex.SetAtlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(k[3]) and (p.tex:SetAtlas(k[3]) or true)) then
        p.tex:SetTexture(k[1])
        if k[1]:find(ICONS, 1, true) then p.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) else p.tex:SetTexCoord(0, 1, 0, 1) end
      end
      p:ClearAllPoints(); p:SetPoint("CENTER", top, "TOPLEFT", e.x * w, -e.y * h); p:Show()
    end
    -- you, if you're there
    local ok, pos = pcall(function() return C_Map.GetPlayerMapPosition(map, "player") end)
    local x, y
    if ok and pos and pos.GetXY then x, y = pos:GetXY() end
    local here = type(x) == "number" and type(y) == "number" and x > 0 and x < 1 and y > 0 and y < 1
    self.me:SetShown(here and true or false)
    if here then self.me:ClearAllPoints(); self.me:SetPoint("CENTER", top, "TOPLEFT", x * w, -y * h) end
  end
  return m
end

-- the card on the right: the map, a name, lines, and up to two buttons
function UI.PlaceCard(page)
  local c = box(page, CW, H - 62, "panel"); c:SetPoint("TOPLEFT", CX, -62)
  c.map = UI.ZoneMap(c, CW - 24); c.map:SetPoint("TOP", 0, -8)
  local y = -8 - c.map:GetHeight() - 10
  c.name = text(c, 16, C.gold, "LEFT", MORPH); c.name:SetPoint("TOPLEFT", 14, y); c.name:SetWidth(CW - 28)
  c.state = text(c, 11, C.text); c.state:SetPoint("TOPLEFT", 14, y - 21); c.state:SetWidth(CW - 28)
  c.body = wrap(text(c, 11, C.text)); c.body:SetPoint("TOPLEFT", 14, y - 41); c.body:SetWidth(CW - 28)
  if c.body.SetSpacing then c.body:SetSpacing(3) end
  local half = (CW - 34) / 2
  c.go = button(c, "Show me the way", half, 26, function() if c.onGo then c.onGo() end end); c.go:SetPoint("BOTTOMLEFT", 14, 12)
  c.open = button(c, "Open the map", half, 26, function()
    if not c.map.map then return end
    GL.ShowMap(c.map.map)
  end)
  c.open:SetPoint("BOTTOMRIGHT", -14, 12)
  function c:Set(d) -- { map, pins, name, state, lines, go }
    self.map:Set(d.map, d.pins)
    self.name:SetText(d.name or ""); self.state:SetText(d.state or ""); self.body:SetText(table.concat(d.lines or {}, "\n"))
    self.onGo = d.go; self.go:SetShown(d.go ~= nil)
  end
  return c
end

-- pins for everything that matters in a zone
local function zonePins(map)
  local pins = {}
  for _, f in ipairs(ZT.Flights(map)) do pins[#pins + 1] = { kind = "flight", x = f.x, y = f.y, title = f.name, sub = "Flight master" } end
  local ix = GL.World and GL.World.index
  for _, d in ipairs(ZT.Dungeons(map)) do
    for _, p in ipairs(GL.World.EntrancePoints(ix.dungeons[d.area])) do
      if (p.map or Nav.MapFor(p.area)) == map then
        pins[#pins + 1] = { kind = "dungeon", x = p.x, y = p.y, title = d.name, sub = d.min and ("Level %d-%d"):format(d.min, d.max or d.min) or nil }
      end
    end
  end
  local side, seen = horde() and "H" or "A", {}
  for _, d in pairs(ZT.Docks()) do
    local at = d.x .. ":" .. d.y
    if d.map == map and d.side:find(side, 1, true) and not seen[at] then
      seen[at] = true; pins[#pins + 1] = { kind = d.kind, x = d.x, y = d.y, title = d.from or mapName(map), sub = "To " .. d.to }
    end
  end
  return pins
end

local function heading(r) -- a list row that can also be a heading
  r.head = text(r, 12, C.gold); r.head:SetPoint("LEFT", 10, -2); r.head:SetWidth(440)
  r.headRight = text(r, 11, C.muted, "RIGHT"); r.headRight:SetPoint("RIGHT", -10, -2); r.headRight:SetWidth(200)
  r.body = CreateFrame("Frame", nil, r); r.body:SetAllPoints()
  r.sel = tex(r.body, C.gold, "OVERLAY"); r.sel:SetPoint("TOPLEFT"); r.sel:SetPoint("BOTTOMLEFT"); r.sel:SetWidth(3)
end
local function asHeading(r, d)
  local on = d.header ~= nil
  r.head:SetText(d.header or ""); r.headRight:SetText(d.right or "")
  r.body:SetShown(not on); r.bg:SetAlpha(on and 0 or 1)
  return on
end

-- ------------------------------------------------------------------ Zones
local zv = { filter = "fit", pick = nil }
ZT.zones = zv
local FIT = { fit = { "right for you", "green" }, soon = { "soon", "amber" }, hard = { "too high for now", "red" }, easy = { "outleveled", "muted" }, enemy = { "enemy land", "red" } }
local WHO = { A = "Alliance land", H = "Horde land", C = "contested", B = "both sides start here", S = "sanctuary" }
local BAR = 230
function UI.BuildZones(page)
  page.head = UI.WorldHead(page, "INV_Misc_Spyglass_02", "Where to quest")
  page.filters = {}
  local x = 0
  for _, f in ipairs({ { "fit", "For my level", 110 }, { "E", "Eastern Kingdoms", 140 }, { "K", "Kalimdor", 90 }, { "all", "All zones", 90 } }) do
    local b = button(page, f[2], f[3], 24, function() zv.filter = f[1]; UI:RefreshZones() end)
    b:SetPoint("TOPLEFT", x, -62); x = x + f[3] + 6; page.filters[f[1]] = b
  end
  page.list = list(page, LW, 38, 12, function(r)
    r.sel = tex(r, C.gold, "OVERLAY"); r.sel:SetPoint("TOPLEFT"); r.sel:SetPoint("BOTTOMLEFT"); r.sel:SetWidth(3)
    r.name = text(r, 13, C.text); r.name:SetPoint("TOPLEFT", 12, -5); r.name:SetWidth(176)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("TOPLEFT", 12, -21); r.sub:SetWidth(176)
    r.track = box(r, BAR, 10, "field"); r.track:SetPoint("TOPLEFT", 194, -19)
    r.span = tex(r.track, { 1, 1, 1, 1 }); r.span:SetHeight(6)
    r.meLine = tex(r.track, { 1, 1, 1, 0.95 }, "OVERLAY"); r.meLine:SetSize(2, 14)
    r.lv = text(r, 10, C.text, "CENTER"); r.lv:SetWidth(60)
    r.quests = text(r, 11, C.text, "RIGHT"); r.quests:SetPoint("TOPRIGHT", -12, -4); r.quests:SetWidth(130)
    r.bar = UI.Bar(r, 130, 10); r.bar:SetPoint("TOPRIGHT", -12, -19)
    r:SetScript("OnClick", function(self) zv.pick = self.z[1]; UI:RefreshZones(true) end)
  end, function(r, z)
    r.z = z
    local fit = ZT.Fit(z)
    local col = C[FIT[fit][2]] or C.muted
    r.sel:SetShown(zv.pick == z[1])
    r.name:SetText(mapName(z[1])); r.name:SetTextColor(unpack(fit == "easy" and C.muted or C.text))
    r.sub:SetText(hex(col, fit == "soon" and ("in " .. plural(z[3] - ZT.Level(), "level")) or FIT[fit][1]) .. (fit ~= "enemy" and "  " .. WHO[z[5]] or ""))
    local a, b = (z[3] - 1) / 60 * (BAR - 4), z[4] / 60 * (BAR - 4)
    r.span:ClearAllPoints(); r.span:SetPoint("LEFT", 2 + a, 0); r.span:SetWidth(math.max(4, b - a))
    r.span:SetColorTexture(col[1], col[2], col[3], fit == "easy" and 0.45 or 0.9)
    r.lv:ClearAllPoints(); r.lv:SetPoint("BOTTOM", r.track, "TOPLEFT", 2 + math.max(18, math.min(BAR - 22, (a + b) / 2)), 2)
    r.lv:SetText(z[3] .. "-" .. z[4])
    r.meLine:ClearAllPoints(); r.meLine:SetPoint("CENTER", r.track, "LEFT", 2 + (math.min(60, ZT.Level()) - 0.5) / 60 * (BAR - 4), 0)
    local done, all = ZT.Done(z)
    r.quests:SetText(all > 0 and ("%d / %d quests"):format(done, all) or "no quests for you"); r.bar:Set(all > 0 and done / all or 0)
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(mapName(z[1]), 1, 0.82, 0)
      GameTooltip:AddLine("The white line is your level.", 1, 1, 1, true)
      UI.TipNote("Quests are the ones that start in this zone for your side. Class, profession and repeatable quests aren't counted.")
      GameTooltip:Show()
    end
  end)
  page.list:SetPoint("TOPLEFT", 0, -94)
  page.empty = wrap(text(page, 12, C.muted, "CENTER")); page.empty:SetPoint("TOPLEFT", 40, -200); page.empty:SetWidth(LW - 80)
  page.card = UI.PlaceCard(page)
end
local ORDER = { fit = 1, soon = 2 }
function UI:RefreshZones(keep)
  local page = self.pages and self.pages.zones
  if not page or not page:IsShown() then return end
  for k, b in pairs(page.filters) do b:SetActive(k == zv.filter) end
  local rows, doneAll, all = {}, 0, 0
  for _, z in ipairs(GL.ZONES) do
    local d, n = ZT.Done(z); doneAll, all = doneAll + d, all + n
    local fit = ZT.Fit(z)
    if zv.filter == "all" or zv.filter == z[2] or zv.filter ~= "fit" and z[2] == "Z" or zv.filter == "fit" and ORDER[fit] then rows[#rows + 1] = z end
  end
  table.sort(rows, function(a, b)
    if zv.filter == "fit" then
      local fa, fb = ORDER[ZT.Fit(a)], ORDER[ZT.Fit(b)]
      if fa ~= fb then return fa < fb end
      local da, na = ZT.Done(a); local db, nb = ZT.Done(b)
      if na - da ~= nb - db then return na - da > nb - db end
    end
    if a[3] ~= b[3] then return a[3] < b[3] end
    if a[4] ~= b[4] then return a[4] < b[4] end
    return a[1] < b[1]
  end)
  local best = ZT.Picks()[1]
  page.head:Set(best and ("Level %d: %s has the most left for you, %s."):format(ZT.Level(), mapName(best.z[1]), plural(best.left, "quest"))
    or ("You've done every quest in the zones for level %d."):format(ZT.Level()), ("%d of %d zone quests done"):format(doneAll, all), all > 0 and doneAll / all or 0)
  local found
  for _, z in ipairs(rows) do if z[1] == zv.pick then found = z end end
  if not found then found = rows[1]; zv.pick = found and found[1] end
  page.list:Set(rows, keep)
  page.empty:SetText(#rows == 0 and "No zone fits your level. Try All zones." or "")
  local z = found or GL.ZONES[1]
  local map, fit = z[1], ZT.Fit(z)
  local done, n = ZT.Done(z)
  local lines = { ("Level %d-%d, %s"):format(z[3], z[4], WHO[z[5]]), n > 0 and ("%d of %d quests done, %d left"):format(done, n, n - done) or "No quests for your side" }
  local fl = ZT.Flights(map)
  local known = fl[1] and GL.Travel and GL.Travel.Known({ zone = mapName(map) })
  lines[#lines + 1] = fl[1] and ("Flight master: " .. fl[1].name .. (known == true and hex(C.green, "  learned") or known == false and hex(C.red, "  not learned") or ""))
    or "No flight master for your side"
  local dn, more = {}, 0
  for _, d in ipairs(ZT.Dungeons(map)) do
    if #dn < 4 then dn[#dn + 1] = d.name .. (d.min and (" (%d-%d)"):format(d.min, d.max or d.min) or "") else more = more + 1 end
  end
  if #dn > 0 then lines[#lines + 1] = "Dungeons: " .. table.concat(dn, ", ") .. (more > 0 and (" and %d more"):format(more) or "") end
  local side, to, seen = horde() and "H" or "A", {}, {}
  for _, d in pairs(ZT.Docks()) do
    local short = d.to:match("^[^,]+")
    if d.map == map and d.side:find(side, 1, true) and not seen[short] then seen[short] = true; to[#to + 1] = short end
  end
  table.sort(to)
  if #to > 0 then lines[#lines + 1] = "Boats and zeppelins to " .. table.concat(to, ", ") end
  page.card:Set({ map = map, pins = zonePins(map), name = mapName(map), lines = lines,
    state = hex(C[FIT[fit][2]] or C.muted, fit == "soon" and ("fits you in " .. plural(z[3] - ZT.Level(), "level")) or FIT[fit][1]),
    go = function()
      local pts = {}
      for _, f in ipairs(fl) do pts[#pts + 1] = { map = map, x = f.x, y = f.y, label = f.name } end
      if #pts == 0 then pts[1] = { map = map, x = 0.5, y = 0.5, label = mapName(map) } end
      CO.GoTo(mapName(map), pts, "Go to " .. mapName(map))
    end })
end

-- ------------------------------------------------------------------ Library books
local lib = { missingOnly = false }
ZT.library = lib
local STATE = { done = { "turned in", "green" }, bags = { "in your bags", "gold" }, missing = { "", "muted" } }
local function tierBooks(t) return tonumber(t.books:match("%d+")) or 0 end
local function questDone(q) return GL.World and GL.World.Done and GL.World.Done(q) end
function UI.BuildLibrary(page)
  page.head = UI.WorldHead(page, "INV_Misc_Book_05", "Library books")
  -- the librarian's rewards, one card for each step
  page.tiers = {}
  local n = #GL.BOOK_REWARD_TIERS
  local tw = (LW - (n - 1) * 6) / n
  for i, t in ipairs(GL.BOOK_REWARD_TIERS) do
    local b = box(page, tw, 58, "panel"); b:SetPoint("TOPLEFT", (i - 1) * (tw + 6), -62)
    b.name = text(b, 12, C.gold); b.name:SetPoint("TOPLEFT", 10, -7); b.name:SetText(t.books)
    b.state = text(b, 10, C.muted, "RIGHT"); b.state:SetPoint("TOPRIGHT", -8, -8); b.state:SetWidth(76)
    for k, it in ipairs(t.items) do
      local f = CreateFrame("Button", nil, b); f:SetSize(22, 22); f:SetPoint("BOTTOMLEFT", 12 + (k - 1) * 32, 8)
      f.icon = icon(f, 22); f.icon:SetPoint("CENTER"); f.icon:SetTexture(GL.ItemIcon(it[1]))
      f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(it[1])
        UI.TipNote(("Pick one of %d at %s, from level %d."):format(#t.items, t.books, t.req or 1)); GameTooltip:Show()
      end)
      f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    page.tiers[i] = b
  end
  page.alerts = check(page, "Tell me when one is nearby", "bookAlerts", function() CO.ApplyAlerts() end)
  page.alerts:SetWidth(200); page.alerts:SetPoint("TOPLEFT", 2, -131)
  page.filter = button(page, "", 116, 22, function() lib.missingOnly = not lib.missingOnly; UI:RefreshLibrary() end)
  page.filter:SetPoint("TOPRIGHT", page, "TOPLEFT", LW - 10, -128)
  page.near = button(page, "Closest one I need", 138, 22, function()
    local pts, by = {}, {}
    for _, b in ipairs(CO.books or {}) do
      if CO.BookState(b) == "missing" then for _, p in ipairs(b.points) do pts[#pts + 1] = p; by[p] = b end end
    end
    if #pts == 0 then GL:Print("You have every book."); return end
    local b = by[Nav.Nearest(pts) or pts[1]] or by[pts[1]]
    lib.pick = b.quest; CO.GoTo(b.name, b.points, "Pick up " .. b.name); UI:RefreshLibrary(true)
  end)
  page.near:SetPoint("RIGHT", page.filter, "LEFT", -6, 0)
  page.list = list(page, LW, 33, 12, function(r)
    heading(r)
    r.icon = icon(r.body, 22); r.icon:SetPoint("LEFT", 12, 0)
    r.name = text(r.body, 12); r.name:SetPoint("TOPLEFT", 44, -3); r.name:SetWidth(400)
    r.sub = text(r.body, 10, C.muted); r.sub:SetPoint("TOPLEFT", 44, -18); r.sub:SetWidth(430)
    r.state = text(r.body, 11, C.text, "RIGHT"); r.state:SetPoint("RIGHT", -10, 0); r.state:SetWidth(100)
    r:SetScript("OnClick", function(self) if self.d.quest then lib.pick = self.d.quest; UI:RefreshLibrary(true) end end)
  end, function(r, b)
    r.d = b
    r.tip = nil
    if asHeading(r, b) then return end
    local s = CO.BookState(b)
    r.sel:SetShown(lib.pick == b.quest)
    r.icon:SetTexture(GL.ItemIcon(b.item)); if r.icon.SetDesaturated then r.icon:SetDesaturated(s == "done") end
    r.name:SetText(b.name); r.name:SetTextColor(unpack(s == "done" and C.muted or C.text))
    r.sub:SetText(b.points[1] and (hex(C.gold, mapName(b.points[1].map)) .. "  " .. (b.where or "")) or "Nobody has reported where it lies")
    r.state:SetText(hex(C[STATE[s][2]], STATE[s][1]))
    r.tip = function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(b.item); GameTooltip:Show() end
  end)
  page.list:SetPoint("TOPLEFT", 0, -156)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", 0, -260); page.empty:SetWidth(LW)
  page.card = UI.PlaceCard(page)
end
function UI:RefreshLibrary(keep)
  local page = self.pages and self.pages.library
  if not page or not page:IsShown() then return end
  page.alerts:Refresh()
  page.filter.label:SetText(lib.missingOnly and "Show all" or "Only missing")
  CO.Books()
  local books = CO.books
  local got, have, n = CO.BookCounts(books)
  local nextTier
  for _, t in ipairs(GL.BOOK_REWARD_TIERS) do if not nextTier and tierBooks(t) > got then nextTier = t end end
  local who = CO.Librarian()
  page.head:Set((have > 0 and ("Take %s to %s in %s."):format(have == 1 and "the book in your bags" or "the " .. have .. " books in your bags", who, horde() and "Undercity" or "Stormwind"))
    or nextTier and ("%s until the next reward."):format(plural(tierBooks(nextTier) - got, "more book", "more books")) or "Every reward is within reach.",
    ("%d of %d turned in%s"):format(got, n, have > 0 and (", %d in your bags"):format(have) or ""), got / math.max(1, n), have / math.max(1, n))
  for i, b in ipairs(page.tiers) do
    local t = GL.BOOK_REWARD_TIERS[i]
    local need = tierBooks(t)
    b.state:SetText(questDone(t.questID) and hex(C.green, "claimed") or got >= need and (ZT.Level() >= (t.req or 1) and hex(C.gold, "ready") or ("at level " .. t.req)) or (got .. " / " .. need))
    b:SetAlpha(questDone(t.questID) and 0.6 or 1)
  end
  local rows, tier, first = {}, nil, nil
  local count = {}
  for _, b in ipairs(books) do count[b.level] = count[b.level] or { 0, 0 }; count[b.level][2] = count[b.level][2] + 1
    if CO.BookState(b) == "done" then count[b.level][1] = count[b.level][1] + 1 end end
  for _, b in ipairs(books) do
    if not lib.missingOnly or CO.BookState(b) == "missing" then
      if b.level ~= tier then
        tier = b.level
        rows[#rows + 1] = { header = "Up to level " .. tier, right = ("%d of %d"):format(count[tier][1], count[tier][2]) }
      end
      rows[#rows + 1] = b
      if not first and CO.BookState(b) == "missing" then first = b end
    end
  end
  local pick
  for _, b in ipairs(books) do if b.quest == lib.pick then pick = b end end
  pick = pick or first or books[1]
  lib.pick = pick.quest
  page.list:Set(rows, keep)
  page.empty:SetText(#rows == 0 and "You have them all." or "")
  local s = CO.BookState(pick)
  local name, at = CO.Librarian(pick)
  local p = pick.points[1] and (Nav.Nearest(pick.points) or pick.points[1])
  local lines, pins = {}, {}
  if s ~= "missing" and at then p = at end
  local map = p and p.map or at.map
  if s == "bags" then lines[1] = ("Give it to %s in %s (%s)."):format(name, mapName(at.map), Nav.Coords(at))
  elseif s == "done" then lines[1] = "You turned this one in."
  elseif p then
    lines[1] = ("%s, %s"):format(mapName(map), Nav.Coords(p)); lines[2] = pick.where
    local z = ZT.Zone(map)
    if z and ZT.Fit(z) == "enemy" then lines[#lines + 1] = hex(C.amber, "Enemy land: guards may attack you there.") end
    if z and z[3] > ZT.Level() then lines[#lines + 1] = hex(C.amber, ("The zone starts at level %d."):format(z[3])) end
    if #pick.points > 1 then lines[#lines + 1] = plural(#pick.points, "place") .. " to find it, one is enough." end
    lines[#lines + 1] = "Then take it to " .. name .. " in " .. mapName(at.map) .. "."
  else lines[1] = "Nobody has reported where it lies." end
  if s == "missing" then for _, q in ipairs(pick.points) do if q.map == map then pins[#pins + 1] = { kind = "book", x = q.x, y = q.y, title = pick.name, sub = pick.where, big = true } end end
  elseif at then pins[1] = { kind = "who", x = at.x, y = at.y, title = name, sub = "Takes your books", big = true } end
  page.card:Set({ map = map, pins = pins, name = pick.name, state = s == "missing" and hex(C.amber, "not found yet") or hex(C[STATE[s][2]], STATE[s][1]), lines = lines,
    go = s == "missing" and p and function() CO.GoTo(pick.name, pick.points, "Pick up " .. pick.name) end
      or s == "bags" and at and function() CO.GoTo(name, { at }, "Turn in your books") end or nil })
end

-- ------------------------------------------------------------------ Undermine Reals
local rv = { pick = nil, all = false }
ZT.reals = rv
local PIX = { map = 1434, x = 0.284, y = 0.758, label = "Pix Xizzix" }
local CUT = 250
local ARMOR = { WARRIOR = 4, PALADIN = 4, HUNTER = 3, SHAMAN = 3, ROGUE = 2, DRUID = 2, PRIEST = 1, MAGE = 1, WARLOCK = 1 }
local function canUse(id, name)
  local _, _, class = UnitClass("player")
  local G = GL.Gear
  if not (G and G.CanUse and class) then return true end
  if name then -- relics name their class
    for word, c in pairs({ Idol = "DRUID", Libram = "PALADIN", Totem = "SHAMAN" }) do if name:find(word, 1, true) then return c == class end end
  end
  local loc, itemClass, sub = G.Instant(id)
  local rec = not loc and GL.ItemDB and GL.ItemDB.Get(id)
  if rec then loc, itemClass, sub = rec.inv, rec.class, rec.sub end
  if not loc then return true end -- (not known yet: better shown than hidden)
  if itemClass == 4 and sub and sub >= 1 and sub <= 4 and loc ~= "INVTYPE_CLOAK" and sub ~= ARMOR[class] then return false end
  local ok, yes = pcall(G.CanUse, class, 60, id)
  return not ok or yes ~= false
end
function UI.BuildReals(page)
  page.head = UI.WorldHead(page, "INV_Misc_Coin_01", "Tarnished Undermine Reals")
  local function title(x, s) local t = text(page, 13, C.gold); t:SetPoint("TOPLEFT", x, -66); t:SetText(s); return t end
  title(2, "Dungeons today")
  page.dungeons = list(page, CUT, 38, 8, function(r)
    r.sel = tex(r, C.gold, "OVERLAY"); r.sel:SetPoint("TOPLEFT"); r.sel:SetPoint("BOTTOMLEFT"); r.sel:SetWidth(3)
    r.name = text(r, 12); r.name:SetPoint("TOPLEFT", 12, -5); r.name:SetWidth(160)
    r.left = text(r, 11, C.muted, "RIGHT"); r.left:SetPoint("TOPRIGHT", -10, -6); r.left:SetWidth(80)
    r.bar = UI.Bar(r, CUT - 32, 9); r.bar:SetPoint("BOTTOMLEFT", 12, 5)
    r:SetScript("OnClick", function(self) rv.pick = self.d.name; UI:RefreshReals(true) end)
  end, function(r, d)
    r.d = d
    r.sel:SetShown(rv.pick == d.name); r.name:SetText(d.name)
    r.left:SetText(d.left == 0 and hex(C.green, "all done") or d.left .. " left"); r.bar:Set(d.got / math.max(1, d.max or #d.bosses))
  end)
  page.dungeons:SetPoint("TOPLEFT", 0, -88)
  local X = CUT + 12
  local BW = LW - X
  page.bossTitle = title(X + 2, "")
  page.bosses = list(page, BW, 21, 14, function(r)
    r.dot = box(r, 11, 11, "field"); r.dot:SetPoint("LEFT", 8, 0)
    r.fill = tex(r.dot, C.green, "OVERLAY"); r.fill:SetPoint("CENTER"); r.fill:SetSize(7, 7)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 28, 0); r.name:SetWidth(200)
    r.n = text(r, 11, C.gold, "RIGHT"); r.n:SetPoint("RIGHT", -10, 0); r.n:SetWidth(80)
  end, function(r, b)
    r.fill:SetShown(b.got); r.name:SetText(b.name); r.name:SetTextColor(unpack(b.got and C.muted or C.text))
    r.n:SetText(b.got and hex(C.green, "got it") or b.maybe and hex(C.muted, "maybe") or plural(b.n, "Real"))
  end)
  page.bosses:SetPoint("TOPLEFT", X, -88)
  page.maybe = wrap(text(page, 10, C.muted)); page.maybe:SetPoint("TOPLEFT", X + 8, -318); page.maybe:SetWidth(BW - 26)
  -- the weekly quest
  local wk = box(page, LW - 10, 146, "panel"); wk:SetPoint("TOPLEFT", 0, -H + 146 + 4)
  local wt = text(wk, 13, C.gold); wt:SetPoint("TOPLEFT", 12, -10); wt:SetText("This week's In Demand quest")
  local wn = text(wk, 10, C.muted, "RIGHT"); wn:SetPoint("TOPRIGHT", -12, -12); wn:SetText("From Pix at level 60, one of these each week")
  page.weekly = {}
  for i = 1, #GL.REAL_WEEKLY do
    local l = CreateFrame("Frame", nil, wk); l:SetSize(LW - 34, 26); l:SetPoint("TOPLEFT", 12, -4 - i * 27)
    l.name = text(l, 12); l.name:SetPoint("TOPLEFT", 0, 0); l.name:SetWidth(240)
    l.sub = text(l, 10, C.muted); l.sub:SetPoint("TOPLEFT", 0, -14); l.sub:SetWidth(LW - 40)
    l.state = text(l, 11, C.muted, "RIGHT"); l.state:SetPoint("TOPRIGHT", 0, 0); l.state:SetWidth(180)
    page.weekly[i] = l
  end
  -- what they buy
  local t = text(page, 13, C.gold); t:SetPoint("TOPLEFT", CX + 2, -66); t:SetText("What they buy")
  page.mine = button(page, "", 120, 22, function() rv.all = not rv.all; UI:RefreshReals() end); page.mine:SetPoint("TOPRIGHT", 0, -60)
  page.rewards = list(page, CW, 30, 14, function(r)
    r.icon = icon(r, 20); r.icon:SetPoint("LEFT", 8, 0)
    r.name = text(r, 11); r.name:SetPoint("LEFT", 36, 0); r.name:SetWidth(190)
    r.cost = text(r, 12, C.gold, "RIGHT"); r.cost:SetPoint("RIGHT", -10, 0); r.cost:SetWidth(60)
  end, function(r, d)
    r.icon:SetTexture(GL.ItemIcon(d.id))
    local q = d.q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.q]
    r.name:SetText((q and q.hex or "") .. (d.name or GL.ItemName(d.id) or "?") .. (q and "|r" or ""))
    r.cost:SetText(d.cost and hex(d.cost <= rv.have and C.green or C.gold, (d.seen and "" or "~") .. d.cost) or hex(C.muted, "?"))
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetItemByID(d.id)
      if d.cost and d.cost > rv.have then GameTooltip:AddLine(plural(d.cost - rv.have, "more Real", "more Reals") .. " to go", 1, 0.82, 0) end
      if not d.seen then UI.TipNote("~ is the price from players' guides. Open Pix's window once and the real one is kept.") end
      GameTooltip:Show()
    end
  end)
  page.rewards:SetPoint("TOPLEFT", CX, -88)
  page.go = button(page, "Take me to Pix in Booty Bay", CW - 6, 28, function()
    local v = CO.RealsData().vendor
    local pts = v and v.id and Nav.Points("npc", v.id, v.name) or {}
    CO.GoTo("Pix Xizzix", #pts > 0 and pts or { PIX }, "Spend your Reals")
  end)
  page.go:SetPoint("TOPLEFT", CX, -516)
end
function UI:RefreshReals(keep)
  local page = self.pages and self.pages.reals
  if not page or not page:IsShown() then return end
  local n, cap = CO.RealCount()
  rv.have = n
  local ds, open, worth = ZT.Reals()
  local total = CO.MyReals().total
  page.head:Set(ZT.Level() < 55 and "Bosses in the level 55 and up dungeons give one a day. Take Show Me the Money! from Pix first."
    or open == 0 and "You've had every Real there is today." or ("%s still give you one today, %d Reals in all."):format(plural(open, "boss", "bosses"), worth),
    ("You have %s%s%s"):format(hex(C.gold, n), cap and (" of " .. cap) or "", total > 0 and (", +%d today"):format(total) or ""), cap and n / cap or nil)
  local pick
  for _, d in ipairs(ds) do if d.name == rv.pick then pick = d end end
  pick = pick or ds[1]; rv.pick = pick.name
  page.dungeons:Set(ds, true)
  page.maybe:SetText(pick.max and ("%d of these give one a day. The ones marked maybe aren't confirmed yet; loot one and it's remembered."):format(pick.max) or "")
  page.bossTitle:SetText("Bosses in " .. (pick.name:find("^Others") and "other places" or pick.name)); page.bosses:Set(pick.bosses, keep)
  for i, q in ipairs(ZT.Weekly()) do
    local l, parts = page.weekly[i], {}
    for k, it in ipairs(q.items) do parts[k] = it[2] .. hex(C.goldDim or C.muted, " " .. it[3]) end
    l.name:SetText(q.name); l.sub:SetText(table.concat(parts, ",  "))
    l.state:SetText(q.done and hex(C.green, "done this week") or q.on and hex(C.gold, "in your quest log") or "")
  end
  local r, rewards, seen, names = CO.RealsData(), {}, {}, {}
  for _, x in ipairs(GL.REAL_REWARDS or {}) do names[x[1]] = x end
  local function add(id, cost, real)
    if seen[id] then return end
    seen[id] = true
    local x = names[id]
    if rv.all or not x or x[3] ~= "gear" or canUse(id, x[2]) then rewards[#rewards + 1] = { id = id, name = x and x[2], q = x and x[4], cost = cost, seen = real } end
  end
  for id, cost in pairs(r.costs) do add(id, cost, true) end
  for _, x in ipairs(GL.REAL_REWARDS or {}) do add(x[1], x[5], false) end
  table.sort(rewards, function(a, b)
    if (a.cost or 0) ~= (b.cost or 0) then return (a.cost or 0) > (b.cost or 0) end
    return a.id < b.id
  end)
  page.mine.label:SetText(rv.all and "Every class" or "For my class")
  page.rewards:Set(rewards, true)
end

-- ------------------------------------------------------------------ Boats, zeppelins and the tram
local bv = { all = false, pick = nil }
ZT.boats = bv
local function dockName(d) return d.from or mapName(d.map) end
function UI.BuildBoats(page)
  page.head = UI.WorldHead(page, "INV_Misc_Anchor", "Boats and zeppelins")
  page.head.bar:Hide(); page.head.narrow = true
  page.side = button(page, "", 150, 24, function() bv.all = not bv.all; UI:RefreshBoats() end)
  page.side:SetPoint("BOTTOMRIGHT", page.head, "BOTTOMRIGHT", -14, 8)
  page.list = list(page, LW, 44, 11, function(r)
    heading(r)
    r.icon = icon(r.body, 26); r.icon:SetPoint("LEFT", 14, 0)
    r.to = text(r.body, 13); r.to:SetPoint("TOPLEFT", 52, -6); r.to:SetWidth(270)
    r.from = text(r.body, 10, C.muted); r.from:SetPoint("TOPLEFT", 52, -24); r.from:SetWidth(270)
    r.what = text(r.body, 11, C.muted); r.what:SetPoint("TOPLEFT", 336, -8); r.what:SetWidth(120)
    r.clock = text(r.body, 16, C.text, "RIGHT"); r.clock:SetPoint("TOPRIGHT", -12, -4); r.clock:SetWidth(90)
    r.bar = UI.Bar(r.body, 228, 9); r.bar:SetPoint("BOTTOMRIGHT", -12, 7)
    r:SetScript("OnClick", function(self) if self.d.key then bv.pick = self.d.key; UI:RefreshBoats(true) end end)
  end, function(r, d)
    r.d = d
    if asHeading(r, d) then return end
    r.sel:SetShown(bv.pick == d.key)
    r.icon:SetTexture((PIN[d.dock.kind] or PIN.boat)[1])
    r.to:SetText(d.dock.to); r.from:SetText("from " .. dockName(d.dock))
    r.what:SetText(d.docked and hex(C.green, "boarding, leaves in") or "arrives in")
    r.clock:SetText(GL.Transport.Clock(d.docked and d.leave or d.arrive)); r.clock:SetTextColor(unpack(d.docked and C.green or C.text))
    r.bar:Set(d.docked and d.leave / math.max(1, d.stay) or 1 - d.arrive / math.max(1, d.period - d.stay))
  end)
  page.list:SetPoint("TOPLEFT", 0, -64)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", 0, -220); page.empty:SetWidth(LW)
  page.card = UI.PlaceCard(page)
  local wait = 0
  page:HookScript("OnUpdate", function(_, el) wait = wait + (el or 0); if wait >= 1 then wait = 0; UI:RefreshBoats(true) end end)
end
function UI:RefreshBoats(keep)
  local page = self.pages and self.pages.boats
  if not page or not page:IsShown() then return end
  page.side.label:SetText(bv.all and "Showing both sides" or "Showing my side")
  local rows, out, here = ZT.Boats(bv.all), {}, nil
  local pick, soon
  for _, d in ipairs(rows) do
    if d.here ~= here and (d.here or here) then out[#out + 1] = { header = d.here and "Where you are" or "Everywhere else" } end
    here = d.here; out[#out + 1] = d
    if d.key == bv.pick then pick = d end
    if d.here and (not soon or d.leave < soon.leave) then soon = d end
  end
  pick = pick or rows[1]
  bv.pick = pick and pick.key
  page.head:Set(soon and ("Next from here: %s, %s."):format(soon.dock.to:match("^[^,]+"),
      soon.docked and "leaves in " .. GL.Transport.Clock(soon.leave) or "arrives in " .. GL.Transport.Clock(soon.arrive))
    or "Nothing leaves from the zone you're in. Times follow the server clock.")
  page.list:Set(out, keep)
  page.empty:SetText(#rows == 0 and "The game didn't give the server time." or "")
  page.card:SetShown(pick ~= nil)
  if not pick then return end
  local d, clock = pick.dock, GL.Transport.Clock
  local lines = { "To " .. d.to, pick.docked and ("At the dock now, leaves in " .. clock(pick.leave)) or ("Arrives in %s, leaves %s later"):format(clock(pick.arrive), clock(pick.stay)),
    "Comes back every " .. clock(pick.period), ("Dock at %s"):format(Nav.Coords({ map = d.map, x = d.x, y = d.y })) }
  if (pick.q or 0) >= 10 then lines[#lines + 1] = hex(C.muted, ("This one can be off by up to %d seconds."):format(pick.q)) end
  if d.side ~= "AH" and d.side ~= (horde() and "H" or "A") then lines[#lines + 1] = hex(C.red, "The other side's dock.") end
  page.card:Set({ map = d.map, pins = { { kind = d.kind, x = d.x, y = d.y, title = dockName(d), sub = "To " .. d.to, big = true } }, name = dockName(d), state = mapName(d.map), lines = lines,
    go = function() CO.GoTo(dockName(d), { { map = d.map, x = d.x, y = d.y, label = dockName(d) } }, "To the dock") end })
end

UI.AddPage("zones", "Zones", "world", UI.BuildZones, function(keep) UI:RefreshZones(keep) end)
UI.AddPage("library", "Library books", "list", UI.BuildLibrary, function(keep) UI:RefreshLibrary(keep) end)
UI.AddPage("reals", "Undermine Reals", "sell", UI.BuildReals, function(keep) UI:RefreshReals(keep) end)
UI.AddPage("boats", "Boats", "hunt", UI.BuildBoats, function(keep) UI:RefreshBoats(keep) end)
GL:On("REALS_CHANGED", function() if UI.current == "reals" then UI:RefreshReals(true) end end)
GL:On("QUEST_TURNED_IN", function() if UI.current == "zones" then UI:RefreshZones(true) elseif UI.current == "library" then UI:RefreshLibrary(true) end end)
