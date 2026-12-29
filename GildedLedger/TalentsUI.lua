-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Talents page (under More): three trees side by side, left-click adds a point, right-click takes one away.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, Art = GL.UI, GL.Art
local T = GL.Talents
local kit = UI.kit
local C, box, text, tex, icon, button, input = kit.C, kit.box, kit.text, kit.tex, kit.icon, kit.button, kit.input

local state = { class = nil }
local TREE_W, TREE_H, CELL = 292, 430, 64
local CLASS_ICONS = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"

local function current()
  state.class = state.class or T.MyClass() or 8
  return state.class
end

local function nodeButton(panel)
  local b = CreateFrame("Button", nil, panel); b:SetSize(36, 36)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.icon = icon(b, 34); b.icon:SetPoint("CENTER")
  b.rank = text(b, 11, C.text, "RIGHT"); b.rank:SetPoint("BOTTOMRIGHT", 6, -6); b.rank:SetWidth(30)
  b.glow = Art.image(b, "glow", "OVERLAY"); b.glow:SetPoint("CENTER"); b.glow:SetSize(52, 52); b.glow:SetBlendMode("ADD"); b.glow:Hide()
  b:SetScript("OnClick", function(self, mouse)
    local lay, plan = state.lay, state.plan
    if not (lay and self.node) then return end
    if mouse == "RightButton" then
      local ok, why = T.CanRemove(lay, plan, self.node)
      if ok then T.Remove(lay, plan, self.node) elseif why then GL:Print(why .. ".") end
    else
      local ok, why = T.CanAdd(lay, plan, self.node)
      if ok then T.Add(lay, plan, self.node) elseif why then GL:Print(why .. ".") end
    end
    UI:RefreshTalents(); if self:IsMouseOver() and self:GetScript("OnEnter") then self:GetScript("OnEnter")(self) end
  end)
  b:SetScript("OnEnter", function(self)
    local n = self.node
    if not n then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if n.spell and GameTooltip.SetSpellByID then GameTooltip:SetSpellByID(n.spell) else GameTooltip:AddLine(n.name, 1, 0.82, 0) end
    local r = state.plan.ranks[n.id] or 0
    GameTooltip:AddLine(("Rank %d / %d"):format(r, n.max), 1, 1, 1)
    local ok, why = T.CanAdd(state.lay, state.plan, n)
    if not ok and why and why ~= "Full" then GameTooltip:AddLine(why, 1, 0.35, 0.35) end
    GameTooltip:AddLine("Left-click: add a point.  Right-click: take one away.", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

function UI.BuildTalents(page)
  page.classes = {}
  for i, c in ipairs(T.CLASSES) do
    local b = CreateFrame("Button", nil, page); b:SetSize(26, 26); b:SetPoint("TOPLEFT", (i - 1) * 30, -2)
    b.icon = b:CreateTexture(nil, "ARTWORK"); b.icon:SetAllPoints(); b.icon:SetTexture(CLASS_ICONS)
    local tc = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[c[2]]
    if tc then b.icon:SetTexCoord(unpack(tc)) end
    b.ring = Art.image(b, "glow", "OVERLAY"); b.ring:SetPoint("CENTER"); b.ring:SetSize(40, 40); b.ring:SetBlendMode("ADD"); b.ring:Hide()
    b:SetScript("OnClick", function() state.class = c[1]; state.importing = false; UI:RefreshTalents() end)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(c[3]); GameTooltip:Show() end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b.classID = c[1]
    page.classes[i] = b
  end
  page.summary = text(page, 13, C.text); page.summary:SetPoint("TOPLEFT", 284, -8); page.summary:SetWidth(320)
  local x = 0
  local function action(label, w, fn, tip)
    local b = button(page, label, w, 24, fn)
    b:SetPoint("TOPRIGHT", -x, -2); x = x + w + 6
    if tip then
      b:HookScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(tip, 1, 1, 1, true); GameTooltip:Show() end)
      b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return b
  end
  page.learn = action("Learn", 64, function()
    local ok, res = T.Learn(state.lay, state.plan)
    GL:Print(ok and ("Learned %d talent point%s."):format(res, res == 1 and "" or "s") or res)
    UI:RefreshTalents()
  end, "Learn the planned points you have free right now, in the plan's order.")
  page.export = action("Export", 64, function() GL.Export.Copy("Your build - Ctrl+C to copy", T.Encode(state.lay, state.plan)) end)
  page.import = action("Import", 64, function() state.importing = not state.importing; UI:RefreshTalents() end,
    "Paste a build link from talentsforever.com or wowforevertalents.com, or a Gilded Ledger build string.")
  page.clear = action("Clear", 56, function()
    if not state.clearArmed then state.clearArmed = true; UI:RefreshTalents(); return end
    state.clearArmed = false; T.Clear(state.plan); UI:RefreshTalents()
  end)
  page.mine = action("My talents", 84, function()
    local ok, n = T.ReadMine(state.lay, state.plan)
    GL:Print(ok and ("Read your %d talent points into the plan."):format(n) or "Your talents can't be read right now.")
    UI:RefreshTalents()
  end, "Start the plan from the talents you have now.")

  page.trees = {}
  for t = 1, 3 do
    local p = box(page, TREE_W, TREE_H, "card"); p:SetPoint("TOPLEFT", (t - 1) * (TREE_W + 8), -36)
    p.title = text(p, 15, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); p.title:SetPoint("TOPLEFT", 14, -10); p.title:SetWidth(200)
    p.pointsText = text(p, 13, C.text, "RIGHT"); p.pointsText:SetPoint("TOPRIGHT", -14, -12); p.pointsText:SetWidth(60)
    p.buttons, p.lines = {}, {}
    page.trees[t] = p
  end
  page.orderTitle = text(page, 12, C.gold); page.orderTitle:SetPoint("TOPLEFT", 0, -476); page.orderTitle:SetText("Next points")
  page.order = text(page, 11, C.text); page.order:SetPoint("TOPLEFT", 90, -476); page.order:SetWidth(810); page.order:SetWordWrap(true)
  page.importBox = input(page, 640, "Paste a build link here", function() end)
  page.importBox:SetPoint("TOPLEFT", 0, -470)
  page.importGo = button(page, "Use this build", 130, 24, function()
    local classID, trees = T.Parse(page.importBox:GetText())
    if not classID then GL:Print(trees); return end
    state.class = classID
    local lay = T.Load(classID)
    if not lay then GL:Print("Those talent trees can't be read on this client yet."); return end
    local ok, why = T.Apply(lay, T.Plan(classID), trees)
    GL:Print(ok and (why or "Build imported.") or why)
    if ok then state.importing = false; page.importBox:SetText("") end
    UI:RefreshTalents()
  end)
  page.importGo:SetPoint("LEFT", page.importBox, "RIGHT", 8, 0)
  page.empty = text(page, 14, C.muted, "CENTER"); page.empty:SetPoint("TOP", 0, -200); page.empty:SetWidth(600); page.empty:SetWordWrap(true)
end

local function line(p, i)
  local l = p.lines[i]
  if not l then l = tex(p, C.goldDim, "BORDER"); p.lines[i] = l end
  l:Show()
  return l
end

function UI:RefreshTalents()
  local page = self.pages and self.pages.talents
  if not page or not page:IsShown() then return end
  local classID = current()
  for _, b in ipairs(page.classes) do b.ring:SetShown(b.classID == classID); b.icon:SetDesaturated(b.classID ~= classID) end
  local lay = T.Load(classID)
  local plan = T.Plan(classID)
  state.lay, state.plan = lay, plan
  page.empty:SetShown(lay == nil)
  for _, p in ipairs(page.trees) do p:SetShown(lay ~= nil) end
  for _, w in ipairs({ page.learn, page.export, page.clear, page.mine }) do w:SetShown(lay ~= nil) end
  if not lay then
    page.empty:SetText("The talent trees can't be read on this client. The planner needs WoW Forever's talent system (the trait trees).")
    page.summary:SetText(""); page.order:SetText(""); return
  end
  page.learn:SetShown(classID == T.MyClass()); page.mine:SetShown(classID == T.MyClass())
  page.clear.label:SetText(state.clearArmed and "Sure?" or "Clear")
  local spent = T.Spent(plan)
  local per = {}
  for t = 1, 3 do per[t] = T.Spent(plan, t, lay) end
  local info = T.ClassInfo(classID)
  page.summary:SetText(("%s  |cffe6c98c%d / %d|r   %d / %d / %d%s"):format(info and info[3] or "", spent, T.MAX_POINTS, per[1], per[2], per[3],
    spent > 0 and ("   |cffb39e7dlevel %d|r"):format(T.FIRST_LEVEL + spent - 1) or ""))
  for t, p in ipairs(page.trees) do
    local tree = lay.trees[t]
    for _, b in ipairs(p.buttons) do b:Hide() end
    for _, l in ipairs(p.lines) do l:Hide() end
    if tree then
      p.title:SetText(tree.name); p.pointsText:SetText(per[t])
      local step = math.min(CELL, (TREE_H - 60) / math.max(tree.rows, 1))
      local function pos(n) return 30 + (n.col - 1) * 66 + 18, -44 - (n.row - 1) * step - 18 end
      local li = 0
      for i, n in ipairs(tree.nodes) do
        local b = p.buttons[i] or nodeButton(p)
        p.buttons[i] = b
        b.node = n
        local cx, cy = pos(n)
        b:ClearAllPoints(); b:SetPoint("CENTER", p, "TOPLEFT", cx, cy)
        b.icon:SetTexture(n.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        local r = plan.ranks[n.id] or 0
        local can = T.CanAdd(lay, plan, n)
        b.rank:SetText(("%d/%d"):format(r, n.max))
        b.rank:SetTextColor(unpack(r >= n.max and C.gold or (r > 0 or can) and C.green or C.muted))
        b.icon:SetDesaturated(r == 0 and not can)
        b.glow:SetShown(r >= n.max)
        b:Show()
        -- arrows from what it needs
        for _, pre in ipairs(n.needs or {}) do
          local s = lay.byId[pre]
          if s and s.tree == t then
            local sx, sy = pos(s)
            local done = (plan.ranks[pre] or 0) >= s.max
            li = li + 1
            local l = line(p, li)
            l:ClearAllPoints()
            Art.tint(l, done and C.gold or C.goldDim)
            if s.col == n.col then l:SetPoint("TOP", p, "TOPLEFT", sx, sy - 18); l:SetSize(3, math.max(2, sy - cy - 36))
            else
              l:SetPoint("LEFT", p, "TOPLEFT", math.min(sx, cx) + (sx < cx and 18 or 0), sy)
              l:SetSize(math.max(2, math.abs(cx - sx) - 18), 3)
              if s.row ~= n.row then
                li = li + 1
                local v = line(p, li); v:ClearAllPoints(); Art.tint(v, done and C.gold or C.goldDim)
                v:SetPoint("TOP", p, "TOPLEFT", cx, sy); v:SetSize(3, math.max(2, sy - cy - 18))
              end
            end
          end
        end
      end
    end
  end
  -- the next points from your level on
  page.importBox:SetShown(state.importing); page.importGo:SetShown(state.importing)
  page.order:SetShown(not state.importing); page.orderTitle:SetShown(not state.importing)
  local order = T.Order(lay, plan)
  local myLevel = (classID == T.MyClass() and UnitLevel and UnitLevel("player")) or T.FIRST_LEVEL
  local bits = {}
  for _, o in ipairs(order) do
    if o.level > myLevel - 1 and #bits < 12 then bits[#bits + 1] = ("|cffe6c98c%d|r %s %d"):format(o.level, o.node.name, o.rank) end
  end
  page.order:SetText(#bits > 0 and table.concat(bits, "   ") or (#order > 0 and "Every planned point is at or below your level." or
    "Click talents to plan them. The order you click is the order you'll learn them in."))
end

UI.AddPage("talents", "Talents", "level", UI.BuildTalents, function() UI:RefreshTalents() end)

function UI.ShowTalents(classID) if classID then state.class = classID end; UI:Show("talents"); UI:RefreshTalents() end
