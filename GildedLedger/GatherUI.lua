-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Leveling page's two extra views:
--   * Gathering (Mining, Herbalism, Skinning): the node ladder with each node's colour and chance at your skill,
--     "Where to farm" (the zones where gathering gives you points now, best first) and an arrow to them.
--   * Missing recipes (crafting): every recipe you haven't learned, the skill it needs and where to get it.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local C, box, text, icon, button, list, tex = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.list, kit.tex
local G, RF = GL.Gather, GL.RecipeFinder

local function pct(p) return ("%d%%"):format(math.floor(p * 100 + 0.5)) end
local function colourText(c, s) local v = G.COLOURS[c] or C.text; return ("|cff%02x%02x%02x%s|r"):format(v[1] * 255, v[2] * 255, v[3] * 255, s) end

function UI.BuildGather(page, W)
  local g = CreateFrame("Frame", nil, page); g:SetPoint("TOPLEFT", 0, -72); g:SetSize(W, 378); g:Hide()
  page.gather = g
  local TW = 360
  -- the ladder
  local head = text(g, 11, C.muted); head:SetPoint("TOPLEFT", 8, 0); head:SetText("Node")
  local h2 = text(g, 11, C.muted, "RIGHT"); h2:SetPoint("TOPLEFT", 196, 0); h2:SetWidth(50); h2:SetText("Needs")
  local h3 = text(g, 11, C.muted, "RIGHT"); h3:SetPoint("TOPLEFT", 250, 0); h3:SetWidth(90); h3:SetText("Skill-up")
  g.ladder = list(g, TW, 34, 10, function(r)
    r.icon = icon(r, 22); r.icon:SetPoint("LEFT", 4, 0)
    r.name = text(r, 12); r.name:SetPoint("TOPLEFT", 32, -3); r.name:SetWidth(160)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("BOTTOMLEFT", 32, 3); r.sub:SetWidth(170)
    r.need = text(r, 12, C.text, "RIGHT"); r.need:SetPoint("LEFT", 196, 0); r.need:SetWidth(50)
    r.chance = text(r, 12, C.text, "RIGHT"); r.chance:SetPoint("LEFT", 250, 0); r.chance:SetWidth(90)
  end, function(r, d)
    r.icon:SetTexture(d.item and GL.ItemIcon(d.item) or ("Interface\\Icons\\" .. (G.ICON[d.prof] or "INV_Misc_QuestionMark")))
    r.name:SetText(d.name)
    r.name:SetTextColor(unpack((d.colour == "red" or d.colour == "grey") and C.muted or C.text)) -- (the skill-up column has the color)
    local sub = d.sub or d.spots > 0 and ("%d spots known%s"):format(d.spots, d.mine > 0 and (", " .. d.mine .. " yours") or "") or ""
    r.sub:SetText(sub)
    r.name:ClearAllPoints(); if sub ~= "" then r.name:SetPoint("TOPLEFT", 32, -3) else r.name:SetPoint("LEFT", 32, 0) end
    r.need:SetText(d.need)
    r.chance:SetText(d.text or d.colour == "red" and colourText("red", "can't yet") or d.colour == "grey" and colourText("grey", "none") or colourText(d.colour, pct(d.chance)))
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if d.item then GameTooltip:SetItemByID(d.item); GameTooltip:AddLine(" ") end
      GameTooltip:AddLine(d.name, 1, 0.82, 0.3)
      if d.sub then -- a guide step
        GameTooltip:AddLine(d.sub, 1, 1, 1, true)
        GameTooltip:Show()
        return
      end
      GameTooltip:AddLine(("Needs %s %d%s"):format(d.prof, d.need, d.own and " (your game said so)" or " (the usual number; your game's word replaces it)"), 1, 1, 1, true)
      GameTooltip:AddLine(("Orange until %d, yellow until %d, green until %d, grey from %d."):format(d.need + 25, d.need + 50, d.need + 100, d.need + 100), 0.8, 0.8, 0.8, true)
      GameTooltip:Show()
    end
  end)
  g.ladder:SetPoint("TOPLEFT", 0, -18)

  -- where to farm
  local RW = W - TW - 12
  local card = box(g, RW, 374, "card"); card:SetPoint("TOPLEFT", TW + 12, 0)
  g.card = card
  local t = UI.caps(card, "Where to farm now", 16); t:SetPoint("TOPLEFT", 16, -12)
  g.note = text(card, 11, C.muted); g.note:SetPoint("TOPLEFT", 16, -38); g.note:SetWidth(RW - 32); g.note:SetWordWrap(true)
  g.zones = {}
  for i = 1, 5 do
    local z = CreateFrame("Frame", nil, card); z:SetSize(RW - 32, 40); z:SetPoint("TOPLEFT", 16, -102 - (i - 1) * 44)
    z.rank = text(z, 18, C.gold, "CENTER", "Fonts\\MORPHEUS.TTF"); z.rank:SetPoint("LEFT", 0, 0); z.rank:SetWidth(24)
    z.name = text(z, 13); z.name:SetPoint("TOPLEFT", 32, -3); z.name:SetWidth(RW - 170)
    z.nodes = text(z, 10, C.muted); z.nodes:SetPoint("BOTTOMLEFT", 32, 3); z.nodes:SetWidth(RW - 170)
    z.go = button(z, "Go", 54, 24, function() if z.map then G.Go(page.gatherProf, z.map) end end); z.go:SetPoint("RIGHT", 0, 0)
    z.go.label:SetWidth(50)
    local rule = tex(z, C.goldDim, "BORDER"); rule:SetPoint("BOTTOMLEFT", 32, -2); rule:SetSize(RW - 64, 1); rule:SetAlpha(0.2)
    g.zones[i] = z
  end
  g.empty = text(card, 12, C.muted); g.empty:SetPoint("TOPLEFT", 16, -140); g.empty:SetWidth(RW - 32); g.empty:SetWordWrap(true)
  g.next = text(card, 11, C.text); g.next:SetPoint("BOTTOMLEFT", 16, 14); g.next:SetWidth(RW - 32); g.next:SetWordWrap(true)
end

function UI:RefreshGather(page, prof)
  local g = page.gather
  page.gatherProf = prof
  local skill = G.Skill(prof) or 1
  local rows = {}
  if G.GUIDE_ONLY[prof] then
    rows = G.GuideLadder(prof, skill)
  elseif prof == "Skinning" then
    for _, level in ipairs({ 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60 }) do
      local need, own = G.SkinNeed(level)
      rows[#rows + 1] = { name = ("Level %d creatures"):format(level), need = need, own = own, spots = 0, mine = 0, prof = prof,
                          colour = G.Colour(need, skill), chance = G.Chance(need, skill) }
    end
  else
    for _, r in ipairs(G.Ladder(prof, skill)) do r.prof = prof; rows[#rows + 1] = r end
  end
  g.ladder:Set(rows, true)
  -- scroll to the nodes around your skill
  local first = 1
  for i, r in ipairs(rows) do if r.chance > 0 then first = i; break end end
  g.ladder.offset = math.max(0, first - 2); g.ladder:Render()

  local zones = G.WhereToFarm(prof, skill, #g.zones)
  for i, z in ipairs(g.zones) do
    local d = zones[i]
    z:SetShown(d ~= nil); z.map = d and d.map
    if d then
      z.rank:SetText(tostring(i)); z.name:SetText(d.name); z.name:ClearAllPoints(); z.name:SetPoint("TOPLEFT", 32, -3)
      local bits = {}
      for k, n in ipairs(d.nodes) do
        if k > 3 then break end
        bits[#bits + 1] = n.colour and colourText(n.colour, n.name) or n.name
      end
      z.nodes:SetText(table.concat(bits, ", "))
    end
  end
  local any = #zones > 0
  -- no spots known yet: the guide's zones for your skill instead
  local guideLine, step = G.GuideLine(prof, skill)
  if not any and step and #step.zones > 0 then
    for i, z in ipairs(g.zones) do
      local name = step.zones[i]
      z:SetShown(name ~= nil)
      if name then
        z.map = GL.Nav.MapByName(name)
        z.rank:SetText(tostring(i)); z.name:SetText(name); z.nodes:SetText(""); z.name:ClearAllPoints(); z.name:SetPoint("LEFT", 32, 0); z.go:SetShown(z.map ~= nil)
      end
    end
    any = true
  else
    for _, z in ipairs(g.zones) do z.go:Show() end
  end
  g.empty:SetShown(not any)
  if not any then
    g.empty:SetText(prof == "Skinning" and "Skin a few creatures and the zones where you skinned them show here, best first."
      or (GL.GearSources and GL.GearSources:Available() and "No known spots give you skill-ups yet. Gather a few nodes (they're remembered)."
        or "No known spots give you skill-ups yet. Gather a few nodes (they're remembered), or install Questie (with QuestieDB on) for every spawn."))
  end
  g.note:SetText(guideLine or prof == "Skinning" and ("At %d you get points from creatures up to level %d; a sure point up to level %d."):format(skill, math.floor((skill + 99) / 5), math.floor((skill + 24) / 5))
    or "Zones ranked by how many spots of nodes that give you points they have, and how likely each point is.")
  local nxt = prof ~= "Skinning" and not G.GUIDE_ONLY[prof] and G.NextNeed(prof, skill)
  local s = G.Session(prof)
  page.steps:SetText(nxt and ("Next node: %s at %d"):format(nxt.name, nxt.need) or "")
  local line = ""
  if s and (s.gained > 0 or s.worth > 0) then
    line = line .. ("This session: +%d points%s%s."):format(s.gained, s.perHour and (", about " .. s.perHour .. " an hour") or "",
      s.worth > 0 and (", gathered ~" .. GL.Money(s.worth, true) .. (s.goldHour and (" (" .. GL.Money(s.goldHour, true) .. " an hour)") or "")) or "")
  end
  g.next:SetText(line)
end

-- ---------------------------------------------------------------- missing recipes
function UI.BuildRecipes(page, W)
  local f = CreateFrame("Frame", nil, page); f:SetPoint("TOPLEFT", 0, -48); f:SetSize(W, 402); f:Hide()
  page.recipes = f
  f.summary = text(f, 12, C.text); f.summary:SetPoint("TOPLEFT", 0, 0); f.summary:SetWidth(W - 200)
  f.now = kit.check(f, "Only ones I can learn now", "finderNow", function() UI:RefreshLevel(true) end)
  f.now:SetWidth(200); f.now:SetPoint("TOPRIGHT", 0, 4)
  f.list = list(f, W, 40, 9, function(r)
    r.icon = icon(r, 26); r.icon:SetPoint("LEFT", 6, 0)
    UI.ItemHover(r, r.icon, function() return r.d and r.d.item end) -- (what it makes; the row shows the recipe itself)
    r.name = text(r, 13); r.name:SetPoint("TOPLEFT", 40, -4); r.name:SetWidth(W - 250)
    r.where = text(r, 10, C.muted); r.where:SetPoint("BOTTOMLEFT", 40, 4); r.where:SetWidth(W - 250)
    r.skill = text(r, 13, C.text, "RIGHT"); r.skill:SetPoint("RIGHT", -96, 0); r.skill:SetWidth(60)
    r.go = button(r, "Go", 60, 24, function() if r.d and not RF.Go(page.recipeProf, r.d) and r.d.src.item then
      kit.findInAH(GL.ItemName(r.d.src.item)) end end)
    r.go:SetPoint("RIGHT", -16, 0); r.go.label:SetWidth(56)
  end, function(r, d)
    r.d = d
    r.icon:SetTexture(d.item and GL.ItemIcon(d.item) or "Interface\\Icons\\INV_Scroll_03")
    r.name:SetText(d.name)
    local col = { trainer = "|cffe6e6e6", vendor = "|cffffd140", auction = "|cff73e68c", drop = "|cffb894ff", unknown = "|cff8c8c8c" }
    r.where:SetText((col[d.src.kind] or "") .. d.src.where .. "|r")
    r.skill:SetText(d.skill and tostring(d.skill) or "?")
    r.skill:SetTextColor(unpack(not d.skill and C.muted or d.now and C.green or C.red))
    r.go:SetShown(#d.src.points > 0 or d.src.kind == "auction")
    r.go.label:SetText(#d.src.points > 0 and "Go" or "AH")
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if d.src.item then GameTooltip:SetItemByID(d.src.item) else GameTooltip:AddLine(d.name, 1, 1, 1) end
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(d.src.where, 1, 0.82, 0.3, true)
      if d.skill then GameTooltip:AddLine(("Needs %s %d"):format(page.recipeProf, d.skill), 0.8, 0.8, 0.8) end
      if #d.src.points > 0 then GameTooltip:AddLine("Go: the arrow points to the nearest one.", 0.5, 0.75, 1) end
      GameTooltip:Show()
    end
  end)
  f.list:SetPoint("TOPLEFT", 0, -24)
  f.empty = text(f, 12, C.muted, "CENTER"); f.empty:SetPoint("TOP", 0, -120); f.empty:SetWidth(W - 100)
end

function UI:RefreshRecipes(page, prof)
  local f = page.recipes
  page.recipeProf = prof
  local skill = G.Skill(prof)
  if RF.index == nil then RF:Index(function() if UI.current == "level" then UI:RefreshLevel(true) end end) end
  local m = RF:Missing(prof, skill)
  local rows = {}
  for _, r in ipairs(m.rows) do if not GL.settings.finderNow or r.now then rows[#rows + 1] = r end end
  f.list:Set(rows, true)
  f.now:Refresh()
  f.summary:SetText(("You know %d of %d %s recipes. %d to find%s."):format(m.known, m.total, prof, #m.rows,
    RF.building and " (still reading Questie's recipe items...)" or ""))
  f.empty:SetShown(#rows == 0)
  f.empty:SetText(#m.rows == 0 and ("You know every %s recipe in the list."):format(prof) or "None you can learn at your skill right now.")
end
