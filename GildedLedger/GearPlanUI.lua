-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gear > Best in slot, 2.52.0: three views - Upgrades (the slot lists), Level path (what to pick up at which level up
-- to 60) and Sets (saved sets and the planner's wish list) - plus Compare and Try on in an item's detail.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, Gear, Sets = GL.UI, GL.Gear, GL.GearSets
local kit = UI.kit
local C, text, icon, button, list = kit.C, kit.text, kit.icon, kit.button, kit.list
local state = UI.gearState
state.view = state.view or "up"

local function colored(name, quality)
  local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
  return q and (q.hex .. (name or "?") .. "|r") or (name or "?")
end
local function pct(x) return ("%+d%%"):format(math.floor(x * 100 + 0.5)) end
local function itemName(id, link)
  if link and link:find("%[") then return link:match("%[(.-)%]") end
  local rec = GL.ItemDB.Get(id)
  return (rec and rec.name) or GL.ItemName(id) or ("Item " .. tostring(id))
end
local function itemQuality(id, link)
  local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local q = link and select(3, getInfo(link))
  local rec = GL.ItemDB.Get(id)
  return q or (rec and rec.quality) or 1
end
function UI.TryOn(link)
  if not link then return end
  if DressUpItemLink then DressUpItemLink(link) end
end

-- ---------------------------------------------------------------- building
function UI.BuildGearPlan(page)
  -- the three views, in the top row
  page.views = {}
  local x = -76
  for _, v in ipairs({ { "sets", "Sets" }, { "path", "Level path" }, { "up", "Upgrades" } }) do
    local w = v[1] == "path" and 92 or 80
    local b = button(page, v[2], w, 26, function()
      state.view = v[1]; state.open = nil
      UI:RefreshGear(true)
    end)
    b:SetPoint("TOPRIGHT", x, 0); x = x - w - 4
    page.views[v[1]] = b
  end
  page.legend:Hide() -- (what the pictures mean is in each row's tooltip now)

  -- Level path
  local P = CreateFrame("Frame", nil, page); P:SetPoint("TOPLEFT", 0, -34); P:SetSize(908, 500); P:Hide()
  page.pathView = P
  P.title = text(P, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); P.title:SetPoint("TOPLEFT", 0, -2); P.title:SetWidth(700)
  P.sub = text(P, 11, C.muted); P.sub:SetPoint("TOPLEFT", 0, -22); P.sub:SetWidth(860)
  P.list = list(P, 908, 34, 12, function(r)
    r.lv = text(r, 13, C.gold, "CENTER"); r.lv:SetPoint("LEFT", 2, 0); r.lv:SetWidth(54)
    r.slot = text(r, 11, C.muted); r.slot:SetPoint("LEFT", 60, 0); r.slot:SetWidth(76)
    r.icon = icon(r, 24); r.icon:SetPoint("LEFT", 140, 0)
    r.name = text(r, 12); r.name:SetPoint("TOPLEFT", 172, -4); r.name:SetWidth(330)
    r.src = text(r, 10, C.muted); r.src:SetPoint("BOTTOMLEFT", 172, 4); r.src:SetWidth(520)
    r.gain = text(r, 13, C.green, "RIGHT"); r.gain:SetPoint("RIGHT", -10, 0); r.gain:SetWidth(150)
    r:SetScript("OnClick", function(self)
      local e = self.e
      if not e then return end
      if IsShiftKeyDown() and e.item.link then GL.InsertLink(e.item.link); return end
      if IsControlKeyDown() then UI.TryOn(e.item.link or ("item:" .. e.item.id)); return end
      -- open it in the slot's detail, with its steps and Hunt it
      state.view, state.slot = "up", e.slot
      state.open = { id = e.item.id, name = e.item.name, link = e.item.link, quality = e.item.quality, minLevel = e.item.req or 0,
        score = e.score, sources = e.item.sources, fromPath = true }
      state.way = 1
      UI:RefreshGear(true)
    end)
  end, function(r, e)
    r.e = e
    r.lv:SetText(e.start and "Now" or ("Lv " .. e.level))
    r.slot:SetText(Gear.Slots[e.slot][1])
    r.icon:SetTexture(GL.ItemIcon(e.item.id))
    local name = colored(e.item.name, e.item.quality)
    local bags = GL.Owned(e.item.id) > 0 and "  |cff73e68c(you have it)|r" or ""
    local hunting = GL.Hunts and GL.Hunts:IsHunted(e.item.id) and "  |cffffd36a(hunting)|r" or ""
    r.name:SetText(name .. bags .. hunting)
    local s = e.item.sources[1]
    local prev = e.prev and (e.prev.name or itemName(e.prev.id, e.prev.link))
    r.src:SetText((s and Gear.Describe(s) or "") .. (prev and ("  |cff8a7a62replaces " .. prev .. "|r") or ""))
    r.gain:SetText(e.pct and pct(e.pct) or "new slot")
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if e.item.link then GameTooltip:SetHyperlink(e.item.link) else GameTooltip:SetItemByID(e.item.id) end
      GameTooltip:AddLine(" ")
      for _, src in ipairs(e.item.sources) do GameTooltip:AddLine(Gear.Describe(src), 1, 1, 1, true) end
      GameTooltip:AddLine("Click: its steps and Hunt it.  Ctrl-click: try it on.", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end
  end)
  P.list:SetPoint("TOPLEFT", 0, -44)
  P.empty = text(P, 13, C.muted, "CENTER"); P.empty:SetPoint("TOP", 0, -180); P.empty:SetWidth(700); P.empty:SetWordWrap(true)

  -- Sets
  local S = CreateFrame("Frame", nil, page); S:SetPoint("TOPLEFT", 0, -34); S:SetSize(908, 500); S:Hide()
  page.setsView = S
  local head = text(S, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); head:SetPoint("TOPLEFT", 0, -2); head:SetText("Gear sets")
  S.sets = list(S, 262, 30, 9, function(r)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 10, 4); r.name:SetWidth(240)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("LEFT", 10, -8); r.sub:SetWidth(240)
    r:SetScript("OnClick", function(self) state.set = self.i; UI:RefreshGearSets() end)
  end, function(r, d)
    r.i = d.i
    r.name:SetText((state.set == d.i and "|cffffd36a" or "") .. d.set.name .. (state.set == d.i and "|r" or ""))
    local have, all = 0, 0
    for inv, link in pairs(d.set.items) do
      all = all + 1
      local w = Sets:Where(inv, link)
      if w == "worn" or w == "bags" then have = have + 1 end
    end
    r.sub:SetText(("%s%s  -  %d of %d pieces with you"):format(d.set.kind == "plan" and "wish list" or "saved", d.set.role and (", " .. d.set.role) or "", have, all))
  end)
  S.sets:SetPoint("TOPLEFT", 0, -26)
  local by = -26 - 9 * 30 - 8
  S.saveWorn = button(S, "Save what I wear", 262, 26, function()
    local roles = Gear.Roles[Gear.PlayerClass()]
    state.set = Sets:SaveWorn(nil, roles[state.role] and roles[state.role][1])
    UI:RefreshGearSets()
  end)
  S.saveWorn:SetPoint("TOPLEFT", 0, by)
  S.saveBest = button(S, "Save the planner's picks", 262, 26, function()
    local roles = Gear.Roles[Gear.PlayerClass()]
    local lv = state.levelUsed or (UnitLevel and UnitLevel("player")) or 60
    state.set = Sets:SaveBest(state.cache, ("Best at %d"):format(lv), roles[state.role] and roles[state.role][1])
    UI:RefreshGearSets()
  end)
  S.saveBest:SetPoint("TOPLEFT", 0, by - 30)
  S.equip = button(S, "Put it on", 128, 26, function() if state.set then Sets:Equip(state.set); C_Timer.After(1, function() UI:RefreshGearSets() end) end end)
  S.equip:SetPoint("TOPLEFT", 0, by - 60)
  S.tryAll = button(S, "Try it on", 130, 26, function()
    local set = state.set and Sets:List()[state.set]
    if not set then return end
    if DressUpFrame and ShowUIPanel then ShowUIPanel(DressUpFrame) end
    for _, link in pairs(set.items) do UI.TryOn(link) end
  end)
  S.tryAll:SetPoint("TOPLEFT", 132, by - 60)
  S.del = button(S, "Delete", 128, 26, function() if state.set then Sets:Delete(state.set); state.set = nil; UI:RefreshGearSets() end end)
  S.del:SetPoint("TOPLEFT", 0, by - 90)
  S.rename = kit.input(S, 130, "", function(v) if state.set then Sets:Rename(state.set, v); UI:RefreshGearSets() end end)
  S.rename:SetPoint("TOPLEFT", 132, by - 90)
  -- the chosen set, slot by slot
  S.title = text(S, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); S.title:SetPoint("TOPLEFT", 280, -2); S.title:SetWidth(620)
  S.rows = list(S, 628, 27, 17, function(r)
    r.slot = text(r, 11, C.muted); r.slot:SetPoint("LEFT", 8, 0); r.slot:SetWidth(72)
    r.icon = icon(r, 20); r.icon:SetPoint("LEFT", 82, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 108, 0); r.name:SetWidth(290)
    r.where = text(r, 11, C.muted); r.where:SetPoint("LEFT", 402, 0); r.where:SetWidth(110)
    r.gain = text(r, 12, C.green, "RIGHT"); r.gain:SetPoint("RIGHT", -10, 0); r.gain:SetWidth(100)
    r:SetScript("OnClick", function(self) if self.d and self.d.link then UI.TryOn(self.d.link) end end)
  end, function(r, d)
    r.d = d
    r.slot:SetText(d.slot)
    if d.id then
      r.icon:SetTexture(GL.ItemIcon(d.id)); r.icon:Show()
      r.name:SetText(colored(itemName(d.id, d.link), itemQuality(d.id, d.link)))
    else r.icon:Hide(); r.name:SetText("|cff8a7a62nothing saved|r") end
    local W = { worn = "|cff73e68cworn|r", bags = "|cff73e68cin your bags|r", bank = "|cffffd36ain the bank|r", missing = "|cfff26b6bstill to get|r", empty = "" }
    r.where:SetText(W[d.where] or "")
    if d.id and d.worn > 0 and d.where ~= "worn" then
      r.gain:SetText(pct((d.score - d.worn) / d.worn)); r.gain:SetTextColor(unpack(d.score >= d.worn and C.green or C.red))
    elseif d.id and d.worn <= 0 and d.where ~= "worn" then r.gain:SetText("new"); r.gain:SetTextColor(unpack(C.green))
    else r.gain:SetText("") end
    r.tip = function(self)
      if not d.link then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(d.link:find("|H") and d.link:match("|H(.-)|h") or d.link)
      GameTooltip:AddLine("Click: try it on.", 0.6, 0.6, 0.6); GameTooltip:Show()
    end
  end)
  S.rows:SetPoint("TOPLEFT", 280, -26)
  S.total = text(S, 12, C.text, "RIGHT"); S.total:SetPoint("BOTTOMRIGHT", -10, 2); S.total:SetWidth(600)
  S.empty = text(S, 13, C.muted, "CENTER"); S.empty:SetPoint("TOPLEFT", 300, -180); S.empty:SetWidth(590); S.empty:SetWordWrap(true)

  -- Compare, inside an item's detail: its stats against what you wear
  local d = page.detail
  local cmp = CreateFrame("Frame", nil, d); cmp:SetPoint("TOPLEFT", 12, -150); cmp:SetSize(612, 270); cmp:SetFrameLevel(d:GetFrameLevel() + 5); cmp:Hide()
  local under = cmp:CreateTexture(nil, "BACKGROUND"); under:SetAllPoints(); under:SetColorTexture(0.03, 0.03, 0.035, 0.96)
  d.cmp = cmp
  cmp.head = text(cmp, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); cmp.head:SetPoint("TOPLEFT", 4, -4); cmp.head:SetWidth(600)
  cmp.cols = {}
  for k, def in ipairs({ { "Stat", 4, "LEFT", 200 }, { "This", 210, "RIGHT", 90 }, { "Yours", 310, "RIGHT", 90 }, { "Change", 410, "RIGHT", 90 } }) do
    local h = text(cmp, 10, C.muted, def[3]); h:SetPoint("TOPLEFT", def[2], -26); h:SetWidth(def[4]); h:SetText(def[1]); cmp.cols[k] = h
  end
  cmp.lines = {}
  for i = 1, 12 do
    local l = {}
    l.label = text(cmp, 12); l.label:SetPoint("TOPLEFT", 4, -42 - (i - 1) * 17); l.label:SetWidth(200)
    l.new = text(cmp, 12, C.text, "RIGHT"); l.new:SetPoint("TOPLEFT", 210, -42 - (i - 1) * 17); l.new:SetWidth(90)
    l.old = text(cmp, 12, C.muted, "RIGHT"); l.old:SetPoint("TOPLEFT", 310, -42 - (i - 1) * 17); l.old:SetWidth(90)
    l.diff = text(cmp, 12, C.green, "RIGHT"); l.diff:SetPoint("TOPLEFT", 410, -42 - (i - 1) * 17); l.diff:SetWidth(90)
    cmp.lines[i] = l
  end
  cmp.fx = text(cmp, 11, C.muted); cmp.fx:SetPoint("BOTTOMLEFT", 4, 4); cmp.fx:SetWidth(600); cmp.fx:SetWordWrap(true)
  d.compare = button(d, "Compare", 92, 28, function() state.compare = not state.compare; UI:RefreshGearDetail() end)
  d.compare:SetPoint("TOPRIGHT", -80, -12)
  d.tryon = button(d, "Try on", 70, 28, function() local it = state.open; if it then UI.TryOn(it.link or ("item:" .. it.id)) end end)
  d.tryon:SetPoint("TOPRIGHT", -176, -12)
  d.wish = UI.WishStar(d, 24, function() return state.open and state.open.id end); d.wish:SetPoint("TOPRIGHT", -254, -14)
  d.name:SetWidth(296); d.sub:SetWidth(560)
  d.extra = text(d, 11, C.text); d.extra:SetPoint("TOPLEFT", 14, -136); d.extra:SetWidth(606)
end

-- ---------------------------------------------------------------- Compare
function UI:FillGearCompare()
  local page = self.pages.gear
  local d, item = page.detail, state.open
  local cmp = d.cmp
  local show = state.compare and item ~= nil
  cmp:SetShown(show)
  if not show then for _, l in ipairs(d.steps) do l.main:SetShown(true); l.sub:SetShown(true) end end
  d.compare:SetActive(show and true or false)
  if not show then return end
  -- against the worn item of this slot (rings and trinkets: the weaker one, as the list compares)
  local slotList = state.cache and state.cache[state.slot]
  local wornLink = slotList and slotList.wornLink
  local wornId = wornLink and tonumber(tostring(wornLink):match("item:(%d+)"))
  local rows = Gear.Compare(item.id, item.link, wornId, wornLink)
  cmp.head:SetText(wornLink and ("Against what you wear: " .. itemName(wornId, wornLink)) or "Against an empty slot")
  for _, l in ipairs(d.steps) do l.main:SetShown(false); l.sub:SetShown(false) end
  for i, l in ipairs(cmp.lines) do
    local r = rows[i]
    if r then
      l.label:SetText(r.label)
      local fmt = (r.key == "dps") and "%.1f" or "%d"
      l.new:SetText(fmt:format(r.new)); l.old:SetText(fmt:format(r.old))
      l.diff:SetText((r.diff > 0 and "+" or "") .. fmt:format(r.diff))
      l.diff:SetTextColor(unpack(r.diff > 0 and C.green or r.diff < 0 and C.red or C.muted))
    else l.label:SetText(""); l.new:SetText(""); l.old:SetText(""); l.diff:SetText("") end
  end
  local rec = GL.ItemDB.Get(item.id)
  local fx = Gear.EffectText(rec)
  local notes = {}
  if fx then notes[#notes + 1] = "Effect: " .. fx end
  if item.random then notes[#notes + 1] = "Random roll: the stats above are without its suffix; the score uses the average of what it can roll." end
  local _, liveOk = Gear.StatsOf(item.id, item.link)
  if not liveOk and rec then notes[#notes + 1] = "|cff8a7a62From the planner's database until the game sends this item.|r" end
  cmp.fx:SetText(table.concat(notes, "  "))
end

-- ---------------------------------------------------------------- Level path
local pathState = {}
function UI:RefreshGearPath()
  local page = self.pages.gear
  local P = page.pathView
  local class = Gear.PlayerClass()
  local roles = Gear.Roles[class]
  local from = math.max(1, math.min(60, state.level or (UnitLevel and UnitLevel("player")) or 1))
  local key = table.concat({ class, state.role, from, Gear.FilterKey() }, ":")
  local roleName = roles[state.role] and roles[state.role][1] or ""
  P.title:SetText(("Your upgrade path, level %d to 60 - %s"):format(from, roleName))
  P.sub:SetText("Each row is the next better piece for a slot and the level you can wear it. Your filters apply. Click one for its steps.")
  local function show(path)
    local rows = {}
    for _, e in ipairs(path.events) do rows[#rows + 1] = e end
    P.list:Set(rows, pathState.shownKey == key)
    pathState.shownKey = key
    P.empty:SetShown(#rows == 0)
    P.empty:SetText("Nothing better to pick up between here and 60 with these filters. Try Filters, or another spec.")
  end
  if pathState.key == key and pathState.path then show(pathState.path); return end
  P.list:Set({}, false)
  P.empty:Show(); P.empty:SetText("Working out your path to 60...")
  if pathState.pending == key then return end
  pathState.pending = key
  GL.Run("gearpath", function()
    local path = Gear:Path(class, state.role, from, 60)
    pathState.key, pathState.path, pathState.pending = key, path, nil
    if page:IsShown() and state.view == "path" then show(path) end
  end)
end
GL:On("PLAYER_LEVEL_UP", function() pathState.key = nil end)
GL:On("PLAYER_EQUIPMENT_CHANGED", function() pathState.key = nil end)
GL:On("GEAR_SOURCES_READY", function() pathState.key = nil end)

-- ---------------------------------------------------------------- Sets
function UI:RefreshGearSets()
  local page = self.pages.gear
  local S = page.setsView
  local sets = Sets:List()
  if state.set and not sets[state.set] then state.set = nil end
  if not state.set and sets[1] then state.set = 1 end
  local rows = {}
  for i, set in ipairs(sets) do rows[#rows + 1] = { i = i, set = set } end
  S.sets:Set(rows, true)
  S.equip:SetShown(state.set ~= nil); S.del:SetShown(state.set ~= nil); S.rename:SetShown(state.set ~= nil); S.tryAll:SetShown(state.set ~= nil)
  S.saveBest:SetShown(state.cache ~= nil)
  local set = state.set and sets[state.set]
  S.empty:SetShown(set == nil)
  S.empty:SetText("No sets yet.\n\nSave what you wear (for each spec you play), or save the planner's picks as a wish list: each piece then says whether you have it, and Put it on swaps everything you carry in one click.")
  S.rows:SetShown(set ~= nil)
  if not set then S.title:SetText(""); S.total:SetText(""); return end
  S.title:SetText(set.name)
  if not S.rename:HasFocus() then S.rename:SetText(set.name) end
  local class = Gear.PlayerClass()
  Gear.UseSpecs()
  local weights = (Gear.Roles[class][state.role] or Gear.Roles[class][1])[2]
  local lv = state.levelUsed or (UnitLevel and UnitLevel("player")) or 60
  local cmpRows, total, wornTotal = Sets:Compare(state.set, weights, lv, class)
  S.rows:Set(cmpRows, true)
  S.total:SetText(wornTotal > 0 and ("This set against what you wear: |cff%s%s|r"):format(total >= wornTotal and "73e68c" or "f26b6b", pct((total - wornTotal) / wornTotal)) or "")
end
GL:On("GEAR_SETS_CHANGED", function() if UI.frame and UI.frame:IsShown() and UI.current == "gear" and state.view == "sets" then UI:RefreshGearSets() end end)
GL:On("BAG_UPDATE_DELAYED", function() if UI.frame and UI.frame:IsShown() and UI.current == "gear" and state.view == "sets" then UI:RefreshGearSets() end end)

-- which view shows
function UI:GearView()
  local page = self.pages.gear
  local v = state.view
  for k, b in pairs(page.views) do b:SetActive(k == v) end
  local up = v == "up"
  page.doll:SetView(up)
  page.huntButton:SetShown(up)
  if not up then page.list:Hide(); page.detail:Hide(); page.empty:Hide() end
  page.pathView:SetShown(v == "path")
  page.setsView:SetShown(v == "sets")
  page.foot:SetShown(up)
  if v == "path" then self:RefreshGearPath() elseif v == "sets" then self:RefreshGearSets() end
  return up
end
