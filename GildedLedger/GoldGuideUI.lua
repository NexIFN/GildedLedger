-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Home > Gold guide: the chapters of GoldGuide.lua on the left, the open one on the right, every item with your
-- realm's price. "For you" picks the farms for your level, professions and class; the box above searches it all.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, G = GL.UI, GL.GoldGuide
local kit = UI.kit
local C, text, tex, icon, input = kit.C, kit.text, kit.tex, kit.icon, kit.input
local GGU = {}
GL.GoldGuideUI = GGU
local LW, RW, PH = 214, 668, 498 -- chapter list width, reader width, height
local CW = RW - 28                -- what the text gets

-- ---------------------------------------------------------------- items: name -> your realm's price
local resolved = {}
function G.Resolve(name)
  local r = resolved[name]
  if r ~= nil then return r or nil end
  local id
  local hint = G.IDS[name]
  if hint then
    local n = GL.ItemName(hint)
    if n == name or n == ("Item " .. hint) then id = hint end
  end
  if not id and GL.Collect and GL.Collect.ItemIdByName then id = GL.Collect.ItemIdByName(name) end
  if id then resolved[name] = id end -- not found: try again next time (the item may load later)
  return id
end
function G.PriceText(name)
  local id = G.Resolve(name)
  local p = id and GL.AuctionPrice and GL.AuctionPrice(id)
  if p and p > 0 then return GL.Money(p, true), p, id end
  return nil, nil, id
end

-- ---------------------------------------------------------------- For you: farms for your level, skills and class
local function myProfs()
  local out = {}
  if GetProfessions and GetProfessionInfo then
    for _, i in ipairs({ GetProfessions() }) do
      local name = i and GetProfessionInfo(i)
      if name then out[name] = true end
    end
  end
  return out
end
function G.ForYou(level, profs, class)
  level = level or (UnitLevel and UnitLevel("player")) or 1
  profs = profs or myProfs()
  if not class and UnitClass then class = select(2, UnitClass("player")) end
  local blocks = {}
  local names = {}
  for p in pairs(profs) do names[#names + 1] = p end
  table.sort(names)
  blocks[#blocks + 1] = { "p", ("Level %d%s%s. These are the farms from the guide that fit you now; prices are your realm's."):format(level,
    class and (" " .. (UnitClass and UnitClass("player") or class)) or "", #names > 0 and (", " .. table.concat(names, ", ")) or "") }
  local picks, seen = {}, {}
  for _, ch in ipairs(G.chapters) do
    for _, b in ipairs(ch.blocks) do
      if b[1] == "s" and not seen[b.n .. (b.z or "")] then
        local lo, hi = b.l and b.l[1] or 1, b.l and b.l[2] or 60
        local fitsLevel = level >= lo - 2 and level <= hi + 4 or (level >= 60 and hi >= 58)
        local fitsProf = not b.prof or profs[b.prof]
        local fitsClass = not b.class or b.class == class
        if fitsLevel and fitsProf and fitsClass then
          seen[b.n .. (b.z or "")] = true
          picks[#picks + 1] = { b = b, ch = ch.title, mine = (b.prof and profs[b.prof]) or (b.class and b.class == class) }
        end
      end
    end
  end
  -- your professions and class first, then the order of the guide
  table.sort(picks, function(a, b) if (a.mine and 1 or 0) ~= (b.mine and 1 or 0) then return a.mine and true or false end return false end)
  if #picks == 0 then blocks[#blocks + 1] = { "p", "Nothing in the guide is marked for your level yet: see Gold by level." } end
  local lastCh
  for i, p in ipairs(picks) do
    if i > 18 then break end
    if p.ch ~= lastCh and not p.mine then blocks[#blocks + 1] = { "h", p.ch }; lastCh = p.ch end
    if p.mine and i == 1 then blocks[#blocks + 1] = { "h", "For your professions and class" } end
    blocks[#blocks + 1] = p.b
  end
  blocks[#blocks + 1] = { "h", "Also for you" }
  if level < 40 then blocks[#blocks + 1] = { "b", "Below 40 the quest log pays best: quest, loot everything, sell raw materials, save 100g for riding at 40." }
  elseif level < 48 then blocks[#blocks + 1] = { "b", "From quest level 48 most quests pay extra gold." }
  else blocks[#blocks + 1] = { "b", "Quests of level 48+ pay extra gold; there's no XP-to-gold at 60." } end
  if class == "ROGUE" then blocks[#blocks + 1] = { "b", "You're a rogue: see Rogue pickpocketing - Blackrock Depths from 56." } end
  if not (profs.Herbalism or profs.Mining or profs.Skinning) then blocks[#blocks + 1] = { "b", "No gathering profession: Fungal Vale (EPL) and the elemental camps need none." } end
  if profs.Tailoring then blocks[#blocks + 1] = { "b", "Tailoring: Mooncloth is one of the best cooldowns (Professions > Cooldowns)." } end
  if profs.Alchemy then blocks[#blocks + 1] = { "b", "Alchemy: Arcanite and Legionite transmutes, flasks and Mongoose for raid week." } end
  return blocks
end

-- ---------------------------------------------------------------- search
function G.Search(q)
  q = (q or ""):lower()
  local out = {}
  if #q < 3 then return out end
  local function has(...) for i = 1, select("#", ...) do local v = select(i, ...); if type(v) == "string" and v:lower():find(q, 1, true) then return true end end end
  for _, ch in ipairs(G.chapters) do
    local first = true
    for _, b in ipairs(ch.blocks) do
      local hit
      if b[1] == "s" then hit = has(b.n, b.z, b.note, b.g, b.prof) or (b.it and has(unpack(b.it)))
      elseif b[1] ~= "h" then hit = has(b[2], b[3]) end
      if hit then
        if first then out[#out + 1] = { "h", ch.title }; first = false end
        out[#out + 1] = b
      end
    end
  end
  if #out == 0 then out[1] = { "p", ("Nothing in the guide mentions \"%s\"."):format(q) } end
  return out
end

-- ---------------------------------------------------------------- drawing the reader
local function hOf(fs, size, width, s)
  local h = fs.GetStringHeight and fs:GetStringHeight()
  if h and h > 1 then return h end
  local per = math.max(1, math.floor(width / (size * 0.52)))
  return math.ceil(math.max(1, #(s or "")) / per) * (size + 3)
end
local pool = { fs = {}, tex = {}, chips = {} }
local used = { fs = 0, tex = 0, chips = 0 }
local function getFS(parent, size, color, justify)
  used.fs = used.fs + 1
  local fs = pool.fs[used.fs]
  if not fs then fs = text(parent, 12, C.text); pool.fs[used.fs] = fs; if fs.SetWordWrap then fs:SetWordWrap(true) end end
  if fs.SetFont then fs:SetFont(STANDARD_TEXT_FONT, size, "") end
  fs:SetTextColor(unpack(color)); if fs.SetJustifyH then fs:SetJustifyH(justify or "LEFT") end
  fs:ClearAllPoints(); fs:Show()
  return fs
end
local function getTex(parent, color)
  used.tex = used.tex + 1
  local t = pool.tex[used.tex]
  if not t then t = tex(parent, color, "BACKGROUND"); pool.tex[used.tex] = t end
  t:SetColorTexture(unpack(color)); t:ClearAllPoints(); t:Show()
  return t
end
local function getChip(parent)
  used.chips = used.chips + 1
  local b = pool.chips[used.chips]
  if not b then
    b = CreateFrame("Button", nil, parent); b:SetSize(150, 20)
    b.icon = icon(b, 16); b.icon:SetPoint("LEFT", 2, 0)
    b.name = text(b, 11, C.text); b.name:SetPoint("LEFT", 22, 0); b.name:SetWidth(126); if b.name.SetWordWrap then b.name:SetWordWrap(false) end
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if self.id then GameTooltip:SetItemByID(self.id) else GameTooltip:AddLine(self.item, 1, 1, 1) end
      local p = G.PriceText(self.item)
      GameTooltip:AddLine(p and ("Your realm: " .. p) or "No auction price yet - scan the auction house.", 0.98, 0.8, 0.4)
      GameTooltip:AddLine("Click: look it up at the auction house. Shift-click: link it.", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self)
      local link = self.id and select(2, GL.ItemInfo(self.id))
      if kit.findInAH then kit.findInAH(self.item, link) end
    end)
    pool.chips[used.chips] = b
  end
  b:ClearAllPoints(); b:Show()
  return b
end

function GGU.Render(page, blocks)
  local host = page.content
  for _, k in ipairs({ "fs", "tex", "chips" }) do for _, v in ipairs(pool[k]) do v:Hide() end; used[k] = 0 end
  local y = -4
  local alt = false
  for _, b in ipairs(blocks) do
    local kind = b[1]
    if kind == "h" then
      y = y - 8
      local fs = getFS(host, 15, C.gold); fs:SetWidth(CW); fs:SetPoint("TOPLEFT", 0, y); fs:SetText(b[2])
      y = y - hOf(fs, 15, CW, b[2]) - 6
      alt = false
    elseif kind == "p" or kind == "b" or kind == "w" then
      local indent = kind == "p" and 0 or 14
      if kind ~= "p" then
        local dot = getFS(host, 12, kind == "w" and C.amber or C.gold); dot:SetWidth(12); dot:SetPoint("TOPLEFT", 0, y)
        dot:SetText(kind == "w" and "!" or "-")
      end
      local fs = getFS(host, 12, kind == "w" and C.amber or C.text); fs:SetWidth(CW - indent); fs:SetPoint("TOPLEFT", indent, y); fs:SetText(b[2])
      y = y - hOf(fs, 12, CW - indent, b[2]) - (kind == "p" and 8 or 4)
    elseif kind == "r" then
      local lw = math.floor(CW * 0.52)
      local l = getFS(host, 12, C.text); l:SetWidth(lw - 8); l:SetPoint("TOPLEFT", 6, y - 3); l:SetText(b[2])
      local r = getFS(host, 12, C.gold); r:SetWidth(CW - lw - 6); r:SetPoint("TOPLEFT", lw, y - 3); r:SetText(b[3])
      local h = math.max(hOf(l, 12, lw - 8, b[2]), hOf(r, 12, CW - lw - 6, b[3])) + 6
      local bg = getTex(host, alt and C.rowAlt or C.row); bg:SetPoint("TOPLEFT", 0, y); bg:SetSize(CW, h)
      alt = not alt
      y = y - h - 1
    elseif kind == "s" then
      local top = y
      y = y - 6
      local name = getFS(host, 13, C.gold); name:SetWidth(CW - 190); name:SetPoint("TOPLEFT", 8, y); name:SetText(b.n)
      local gph = getFS(host, 12, C.green, "RIGHT"); gph:SetWidth(176); gph:SetPoint("TOPRIGHT", host, "TOPLEFT", CW - 8, y); gph:SetText(b.g or "")
      y = y - math.max(hOf(name, 13, CW - 190, b.n), 14) - 2
      local where = {}
      if b.z and b.z ~= "" then where[#where + 1] = b.z end
      if b.l then where[#where + 1] = b.l[1] == b.l[2] and ("level " .. b.l[1]) or ("level " .. b.l[1] .. "-" .. b.l[2]) end
      if b.prof then where[#where + 1] = b.prof end
      if b.class then where[#where + 1] = (LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[b.class]) or (b.class:sub(1, 1) .. b.class:sub(2):lower()) end
      local wfs = getFS(host, 11, C.muted); wfs:SetWidth(CW - 16); wfs:SetPoint("TOPLEFT", 8, y); wfs:SetText(table.concat(where, "  -  "))
      y = y - 14
      if b.note then
        local nfs = getFS(host, 11, C.text); nfs:SetWidth(CW - 16); nfs:SetPoint("TOPLEFT", 8, y - 2); nfs:SetText(b.note)
        y = y - hOf(nfs, 11, CW - 16, b.note) - 4
      end
      if b.it and #b.it > 0 then
        local x = 6
        y = y - 2
        for _, item in ipairs(b.it) do
          if x + 154 > CW then x = 6; y = y - 22 end
          local chip = getChip(host); chip:SetPoint("TOPLEFT", x, y)
          local price, _, id = G.PriceText(item)
          chip.item, chip.id = item, id
          chip.icon:SetTexture(id and GL.ItemIcon(id) or "Interface\\Icons\\INV_Misc_QuestionMark")
          chip.name:SetText(price and ("%s |cffe6c98c%s|r"):format(item, price) or ("%s |cff8a7a62-|r"):format(item))
          x = x + 156
        end
        y = y - 22
      end
      y = y - 4
      local bg = getTex(host, { 0, 0, 0, 0.28 }); bg:SetPoint("TOPLEFT", 0, top); bg:SetSize(CW, top - y)
      local edge = getTex(host, C.goldDim); edge:SetPoint("TOPLEFT", 0, top); edge:SetSize(2, top - y)
      y = y - 6
    end
  end
  host:SetHeight(math.max(PH, -y + 10))
  if page.scroll.SetVerticalScroll then page.scroll:SetVerticalScroll(0) end
  if page.scroll.UpdateScrollChildRect then page.scroll:UpdateScrollChildRect() end
  page.blocks = blocks
end

-- ---------------------------------------------------------------- the page
local state = { key = "foryou", q = "" }
GGU.state = state
local function chapters()
  local out = { { key = "foryou", title = "For you", blurb = "Farms for your level, professions and class" } }
  for _, ch in ipairs(G.chapters) do out[#out + 1] = ch end
  -- "For you" sits right after "Read me first"
  out[1], out[2] = out[2], out[1]
  return out
end
GGU.Chapters = chapters

function UI.BuildGoldGuide(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Gold guide")
  page.asof = text(page, 11, C.muted); page.asof:SetPoint("TOPLEFT", 130, -9); page.asof:SetWidth(420)
  page.asof:SetText("What WoW Forever players reported, up to " .. G.ASOF .. ". Prices are your realm's.")
  page.find = input(page, 220, "Search the guide...", function(v)
    state.q = v or ""
    UI:RefreshGoldGuide()
  end)
  page.find:SetPoint("TOPRIGHT", 0, -2)
  page.list = kit.list(page, LW, 29, 17, function(r)
    r.name = text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 10, -4); r.name:SetWidth(LW - 24)
    r.sub = text(r, 9, C.muted); r.sub:SetPoint("TOPLEFT", 10, -16); r.sub:SetWidth(LW - 24)
    r:SetScript("OnClick", function(self)
      state.key, state.q = self.key, ""
      page.find:SetText(""); if page.find.hint then page.find.hint:Show() end
      UI:RefreshGoldGuide()
    end)
  end, function(r, ch)
    r.key = ch.key
    r.name:SetText(ch.title); r.sub:SetText(ch.blurb or "")
    local on = ch.key == state.key and state.q == ""
    r.name:SetTextColor(unpack(on and C.gold or C.text))
  end)
  page.list:SetPoint("TOPLEFT", 0, -34)
  -- the reader
  local frame = CreateFrame("Frame", nil, page); frame:SetSize(RW, PH); frame:SetPoint("TOPLEFT", LW + 10, -34)
  local back = tex(frame, { 0.04, 0.03, 0.02, 0.45 }, "BACKGROUND"); back:SetAllPoints()
  local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 10, -8); scroll:SetPoint("BOTTOMRIGHT", -26, 8)
  local content = CreateFrame("Frame", nil, scroll); content:SetSize(CW, PH)
  scroll:SetScrollChild(content)
  page.scroll, page.content = scroll, content
  page.heading = text(page, 11, C.muted, "RIGHT"); page.heading:SetPoint("BOTTOMRIGHT", 0, 2); page.heading:SetWidth(600)
end

function UI:RefreshGoldGuide()
  local page = self.pages.goldguide
  if not page or not page.list then return end
  local list = chapters()
  page.list:Set(list, true)
  local blocks, what
  if #(state.q or "") >= 3 then
    blocks, what = G.Search(state.q), ("Search: %s"):format(state.q)
  elseif state.key == "foryou" then
    blocks, what = G.ForYou(), "For you"
  else
    for _, ch in ipairs(G.chapters) do if ch.key == state.key then blocks, what = ch.blocks, ch.title end end
  end
  if not blocks then state.key = "start"; blocks, what = G.chapters[1].blocks, G.chapters[1].title end
  GGU.Render(page, blocks)
  page.heading:SetText(what .. "  -  hover an item for its price, click to look it up at the auction house")
end
function GGU.Open(key)
  if key then state.key, state.q = key, "" end
  UI:Show("goldguide")
end

UI.AddPage("goldguide", "Gold guide", "ledger", UI.BuildGoldGuide, function() UI:RefreshGoldGuide() end)
