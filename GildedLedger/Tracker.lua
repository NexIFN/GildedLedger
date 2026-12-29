-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Item tracker: a small window counting what you're collecting ("Copper Ore 12 / 20"), with a bar, - / + (Shift: 10)
-- and a pop-up when a goal is reached. Add from a recipe's card, the shopping list, "/gl track 20 Copper Ore", or
-- Alt + left-click an item anywhere. At the auction house, clicking a line searches for it.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local TR = {}
GL.Tracker = TR
GL.defaults.trackerShown = true

function TR.List()
  GL.db.tracker = GL.db.tracker or {}
  return GL.MyEntry(GL.db.tracker, function() return { items = {}, order = {} } end)
end
function TR.Set(id, goal)
  if not id then return end
  local l = TR.List()
  if goal and goal > 0 then
    if not l.items[id] then l.order[#l.order + 1] = id end
    l.items[id] = { goal = goal, done = GL.Owned(id) >= goal }
  else
    l.items[id] = nil
    for i = #l.order, 1, -1 do if l.order[i] == id then table.remove(l.order, i) end end
  end
  GL.settings.trackerShown = true
  TR.Refresh()
end
function TR.Add(id, n)
  if not id then return end
  local cur = TR.List().items[id]
  TR.Set(id, (cur and cur.goal or 0) + (n or 1))
end
-- a recipe's materials for n crafts
function TR.AddRecipe(r, n)
  for _, m in ipairs(r.mats or {}) do TR.Add(m[1], m[2] * (n or 1)) end
  GL:Print(("Tracking the materials for %d x %s."):format(n or 1, r.name or "that recipe"))
end
function TR.Clear() local l = TR.List(); wipe(l.items); wipe(l.order); TR.Refresh() end
function TR.Rows()
  local out, l = {}, TR.List()
  for _, id in ipairs(l.order) do
    local e = l.items[id]
    if e then out[#out + 1] = { id = id, goal = e.goal, have = GL.Owned(id) } end
  end
  return out
end
-- goals reached since the last look: one line in chat and on screen
function TR.Check()
  local l = TR.List()
  for id, e in pairs(l.items) do
    local have = GL.Owned(id)
    if have >= e.goal and not e.done then
      e.done = true
      local text = ("Tracker: you have all %d %s."):format(e.goal, GL.ItemName(id))
      GL:Print(text)
      if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo.SYSTEM) end
      if PlaySound and SOUNDKIT and SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01 then pcall(PlaySound, SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01) end
    elseif have < e.goal then e.done = false end
  end
end

-- ------------------------------------------------------------------ the window
local f, rows = nil, {}
local ROW = 20
local function build()
  f = CreateFrame("Frame", "GildedLedgerTracker", UIParent, "BackdropTemplate")
  f:SetSize(240, 40); f:SetFrameStrata("HIGH"); f:SetClampedToScreen(true)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(0.06, 0.05, 0.04, 0.88); f:SetBackdropBorderColor(0.8, 0.65, 0.3, 0.9)
  end
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local p, _, rp, x, y = self:GetPoint(); GL.db.trackerPos = { p, rp, x, y } end)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); f.title:SetPoint("TOPLEFT", 8, -6); f.title:SetText("Tracking")
  f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); f.close:SetSize(20, 20); f.close:SetPoint("TOPRIGHT", 0, 0)
  f.close:SetScript("OnClick", function() GL.settings.trackerShown = false; f:Hide() end)
  f.clear = CreateFrame("Button", nil, f); f.clear:SetSize(40, 14); f.clear:SetPoint("TOPRIGHT", -24, -4)
  f.clear.text = f.clear:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); f.clear.text:SetAllPoints(); f.clear.text:SetText("Clear")
  f.clear:SetScript("OnClick", function(self)
    if self.armed then self.armed = false; TR.Clear() else self.armed = true; self.text:SetText("Sure?"); C_Timer.After(3, function() self.armed = false; self.text:SetText("Clear") end) end
  end)
  local pos = GL.db.trackerPos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("RIGHT", UIParent, "RIGHT", -60, 120) end
end
local function row(i)
  local r = rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, f); r:SetSize(228, ROW - 2); r:SetPoint("TOPLEFT", 6, -22 - (i - 1) * ROW)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.bar = r:CreateTexture(nil, "BACKGROUND"); r.bar:SetPoint("LEFT"); r.bar:SetHeight(ROW - 4); r.bar:SetColorTexture(0.8, 0.6, 0.2, 0.25)
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(14, 14); r.icon:SetPoint("LEFT", 2, 0)
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.name:SetPoint("LEFT", 20, 0); r.name:SetWidth(120); r.name:SetJustifyH("LEFT")
  r.count = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.count:SetPoint("RIGHT", -34, 0); r.count:SetJustifyH("RIGHT")
  r.minus = CreateFrame("Button", nil, r); r.minus:SetSize(14, 14); r.minus:SetPoint("RIGHT", -16, 0)
  r.minus.t = r.minus:CreateFontString(nil, "OVERLAY", "GameFontNormal"); r.minus.t:SetAllPoints(); r.minus.t:SetText("-")
  r.plus = CreateFrame("Button", nil, r); r.plus:SetSize(14, 14); r.plus:SetPoint("RIGHT", 0, 0)
  r.plus.t = r.plus:CreateFontString(nil, "OVERLAY", "GameFontNormal"); r.plus.t:SetAllPoints(); r.plus.t:SetText("+")
  local function step(d) return (IsShiftKeyDown and IsShiftKeyDown()) and d * 10 or d end
  r.minus:SetScript("OnClick", function() TR.Set(r.id, (TR.List().items[r.id] and TR.List().items[r.id].goal or 0) - step(1)) end)
  r.plus:SetScript("OnClick", function() TR.Add(r.id, step(1)) end)
  r:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then TR.Set(self.id, nil); return end
    GL.UI.kit.findInAH(GL.ItemName(self.id), select(2, GL.ItemInfo(self.id)))
  end)
  r:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetItemByID(self.id)
    GameTooltip:AddLine("Click: search the auction house.  Right-click: stop tracking.", 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = r
  return r
end
function TR.Refresh()
  TR.Check()
  local list = TR.Rows()
  if #list == 0 or GL.settings.trackerShown == false then if f then f:Hide() end return end
  if not f then build() end
  for i, d in ipairs(list) do
    local r = row(i)
    r.id = d.id
    r.icon:SetTexture(GL.ItemIcon(d.id))
    r.name:SetText(GL.ItemName(d.id))
    local full = d.have >= d.goal
    r.count:SetText((full and "|cff73e68c%d / %d|r" or "%d / %d"):format(math.min(d.have, d.goal), d.goal))
    r.bar:SetWidth(math.max(1, 228 * math.min(1, d.have / math.max(d.goal, 1))))
    r:Show()
  end
  for i = #list + 1, #rows do rows[i]:Hide() end
  f:SetHeight(28 + #list * ROW)
  f:Show()
  TR.shown = #list
end
local pending
GL:On("BAG_UPDATE_DELAYED", function()
  if pending then return end
  pending = true
  C_Timer.After(0.5, function() pending = false; TR.Refresh() end)
end)
GL:On("READY", function()
  C_Timer.After(3, TR.Refresh)
  -- Alt + left-click an item link (bags, chat, auction house): track 1 more of it
  if hooksecurefunc and rawget(_G, "HandleModifiedItemClick") then
    hooksecurefunc("HandleModifiedItemClick", function(link)
      if not (link and IsAltKeyDown and IsAltKeyDown() and not (IsShiftKeyDown and IsShiftKeyDown())) then return end
      if GetMouseButtonClicked and GetMouseButtonClicked() ~= "LeftButton" then return end
      local id = tonumber(tostring(link):match("item:(%d+)"))
      if id then TR.Add(id, 1); GL:Print(("Tracking %s."):format(GL.ItemName(id))) end
    end)
  end
end)

-- "/gl track 20 Copper Ore" or "/gl track Copper Ore"
function TR.Slash(rest)
  rest = (rest or ""):match("^%s*(.-)%s*$")
  if rest == "" then GL.settings.trackerShown = not (f and f:IsShown()); TR.Refresh(); return end
  local n, name = rest:match("^(%d+)%s+(.+)$")
  name = name or rest
  local id = tonumber(name:match("item:(%d+)")) or (GL.Collect and GL.Collect.ItemIdByName(name))
  if not id then GL:Print("I don't know an item called " .. name .. ". Shift-click it in, or Alt-click it in your bags."); return end
  TR.Add(id, tonumber(n) or 1)
end
