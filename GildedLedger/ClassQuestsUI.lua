-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- World > Class quests: every chain for your class (or any class, to look at) with what's done, the step to do now
-- and what follows; Track, and Follow with the arrow. Plus a small on-screen tracker of the chains you track.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, CQ = GL.UI, GL.ClassQuests
local kit = UI.kit
local C, text, button, check = kit.C, kit.text, kit.button, kit.check
local view = { class = nil, key = nil }
CQ.view = view

local STATE = {
  done = { "Done", C.green }, active = { "In progress", C.gold }, ready = { "Ready to start", C.text },
  later = { "Later", C.muted },
}
local function stateText(c, st)
  if c.class ~= CQ.MyClass() then return ("Level %d%s - %d quest%s"):format(c.min, c.max > c.min and ("-" .. c.max) or "", #c.quests, #c.quests == 1 and "" or "s") end
  local s = STATE[st.state]
  local extra = st.state == "later" and st.needLevel and (" (level " .. st.needLevel .. ")") or ""
  return ("|cff%02x%02x%02x%s%s|r - %d/%d - level %d%s"):format(s[2][1] * 255, s[2][2] * 255, s[2][3] * 255, s[1], extra,
    st.count, st.total, c.min, c.max > c.min and ("-" .. c.max) or "")
end

-- ---------------------------------------------------------------- the page
function UI.BuildClassQuests(page)
  page.head = UI.WorldHead(page, "INV_Misc_Note_01", "Class quests")
  page.note = page.head.line
  -- class buttons
  page.classes = {}
  for i, c in ipairs(CQ.CLASSES) do
    local b = button(page, c.name, 96, 22, function() view.class, view.key = c.id, nil; UI:RefreshClassQuests() end)
    b:SetPoint("TOPLEFT", (i - 1) * 101.5, -62)
    b.id = c.id
    page.classes[i] = b
  end
  page.auto = check(page, "Track chains by themselves when I reach their level", "classQuestAuto", function() CQ:Changed(true) end)
  page.auto:SetWidth(360); page.auto:SetPoint("TOPLEFT", 0, -91)
  page.win = check(page, "Tracker window", "classQuestTracker", function() CQ.RefreshWindow() end)
  page.win:SetWidth(150); page.win:SetPoint("TOPLEFT", 370, -91)
  page.chat = check(page, "Say the next step in chat", "classQuestChat")
  page.chat:SetWidth(220); page.chat:SetPoint("TOPLEFT", 530, -91)
  -- the chains
  page.list = kit.list(page, 330, 43, 10, function(r)
    r.name = text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 50, -4); r.name:SetWidth(272)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("TOPLEFT", 50, -19); r.sub:SetWidth(272)
    r.bar = UI.Bar(r, 262, 7); r.bar:SetPoint("BOTTOMLEFT", 50, 3)
    r.mark = text(r, 14, C.gold); r.mark:SetPoint("LEFT", 4, 0); r.mark:SetWidth(14)
    r.icon = kit.icon(r, 26); r.icon:SetPoint("LEFT", 18, 0)
    r:SetScript("OnClick", function(self) view.key = self.key; UI:RefreshClassQuests() end)
  end, function(r, e)
    r.key = e.chain.key
    r.icon:SetTexture(e.chain.icon or "Interface\\Icons\\INV_Misc_Book_09")
    r.icon:SetDesaturated(e.status.state == "done" or e.status.state == "later")
    r.name:SetText(e.chain.title)
    r.name:SetTextColor(unpack(e.chain.key == view.key and C.gold or C.text))
    r.sub:SetText(stateText(e.chain, e.status))
    local mine = e.chain.class == CQ.MyClass() and (e.status.total or 0) > 0
    r.bar:SetShown(mine); if mine then r.bar:Set(e.status.count / e.status.total) end
    local d = CQ:Data()
    r.mark:SetText(d.follow == e.chain.key and ">" or d.tracked[e.chain.key] and "*" or "")
  end)
  page.list:SetPoint("TOPLEFT", 0, -118)
  -- the chain you picked
  local R = 344
  page.chain = text(page, 15, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.chain:SetPoint("TOPLEFT", R, -118); page.chain:SetWidth(380)
  page.chainSub = text(page, 11, C.muted); page.chainSub:SetPoint("TOPLEFT", R, -140); page.chainSub:SetWidth(560)
  page.track = button(page, "Track", 80, 24, function()
    if view.key then CQ:Track(view.key) end
  end)
  page.track:SetPoint("TOPRIGHT", page, "TOPLEFT", 908 - 152, -116)
  page.follow = button(page, "Arrow", 70, 24, function()
    if not view.key then return end
    if CQ:Data().follow == view.key then CQ:Follow(nil) else CQ:Follow(view.key) end
  end)
  page.follow:SetPoint("TOPRIGHT", page, "TOPLEFT", 908 - 76, -116)
  page.open = button(page, "Window", 72, 24, function() GL.settings.classQuestTracker = true; CQ.RefreshWindow() end)
  page.open:SetPoint("TOPRIGHT", page, "TOPLEFT", 908, -116)
  for _, b in ipairs({ { page.track, "Keep this chain on the tracker." }, { page.follow, "The arrow shows the way to the step to do now, and moves on by itself." },
                       { page.open, "Show the small tracker window." } }) do
    b[1]:HookScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(b[2], 1, 1, 1, true); GameTooltip:Show() end)
    b[1]:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end
  page.steps = kit.list(page, 564, 31, 12, function(r)
    r.icon = text(r, 13, C.green); r.icon:SetPoint("TOPLEFT", 6, -4); r.icon:SetWidth(18)
    r.name = text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 26, -3); r.name:SetWidth(440)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("TOPLEFT", 26, -17); r.sub:SetWidth(530)
    r.go = text(r, 10, C.gold, "RIGHT"); r.go:SetPoint("TOPRIGHT", -8, -4); r.go:SetWidth(90)
    r:SetScript("OnClick", function(self)
      local s = self.step
      if s and s.points and #s.points > 0 then
        GL.db.trip = { name = s.text, title = "class quest", points = s.points, text = s.text }
        GL.settings.arrow = true
        GL:Fire("TRIP_CHANGED")
      end
    end)
    r:HookScript("OnEnter", function(self)
      local s = self.step
      if not s then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(s.text, 1, 0.82, 0.3, true)
      if s.sub then GameTooltip:AddLine(s.sub, 1, 1, 1, true) end
      if s.warn then GameTooltip:AddLine(s.warn, 1, 0.6, 0.3) end
      if s.points and #s.points > 0 then GameTooltip:AddLine("Click: the arrow points there (right-click the arrow to stop).", 0.6, 0.6, 0.6, true) end
      GameTooltip:Show()
    end)
    r:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end, function(r, s)
    r.step = s
    r.icon:SetText(s.done and "+" or s.current and ">" or "")
    r.icon:SetTextColor(unpack(s.done and C.green or C.gold))
    r.name:SetText(s.text)
    r.name:SetTextColor(unpack(s.done and C.muted or s.current and C.gold or s.later and C.muted or C.text))
    local sub = s.sub or ""
    if s.warn then sub = (sub ~= "" and (sub .. "  ") or "") .. "|cffffb347" .. s.warn .. "|r" end
    r.sub:SetText(sub)
    r.go:SetText(s.points and #s.points > 0 and not s.done and "Arrow" or "")
  end)
  page.steps:SetPoint("TOPLEFT", R, -160)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("CENTER", 0, -20); page.empty:SetWidth(700)
end

function UI:RefreshClassQuests()
  local page = self.pages.classquests
  if not page or not page.list then return end
  page.auto:Refresh(); page.win:Refresh(); page.chat:Refresh()
  local mine = CQ.MyClass()
  view.class = view.class or mine or 1
  for _, b in ipairs(page.classes) do
    b:SetActive(b.id == view.class)
    b.label:SetText(CQ.ClassName(b.id) .. (b.id == mine and " *" or ""))
  end
  local function blank(msg)
    page.empty:SetText(msg); page.empty:Show()
    page.list:Set({}); page.steps:Set({})
    page.chain:SetText(""); page.chainSub:SetText("")
    page.track:Hide(); page.follow:Hide(); page.open:Hide()
  end
  if CQ.state[view.class] ~= "ready" then
    CQ.Build(view.class)
    page.head:Set("", "")
    blank(("Reading %s quests from Questie... %d%%"):format(CQ.ClassName(view.class), math.floor((CQ.progress[view.class] or 0) * 100)))
    C_Timer.After(0.5, function() if UI.current == "classquests" then UI:RefreshClassQuests() end end)
    return
  end
  page.empty:Hide()
  local isMine = view.class == mine
  local chains = CQ.Chains(view.class, isMine and CQ.MyRace() or nil) or {}
  local rows = {}
  local done = 0
  for _, c in ipairs(chains) do
    local st = CQ.Status(c)
    if st.state == "done" and isMine then done = done + 1 end
    rows[#rows + 1] = { chain = c, status = st }
  end
  local from = CQ.source == "builtin" and "  Built-in list of the main milestones - install Questie for every class quest." or "  From Questie: every class quest."
  page.head:Set("", isMine and ("%d of %d chains done"):format(done, #chains) or "", isMine and #chains > 0 and done / #chains or nil)
  page.note:SetText((isMine and ("* tracked,  > the arrow follows it."):format()
    or ("%d %s chains (all races) - to look at; progress shows for your own class."):format(#chains, CQ.ClassName(view.class))) .. from)
  page.list:Set(rows, true)
  local pick
  for _, e in ipairs(rows) do if e.chain.key == view.key then pick = e end end
  if not pick then
    -- your followed chain, else the first one not done
    local d = CQ:Data()
    for _, e in ipairs(rows) do if isMine and e.chain.key == d.follow then pick = e end end
    if not pick then for _, e in ipairs(rows) do if e.status.state ~= "done" then pick = e; break end end end
    pick = pick or rows[1]
    view.key = pick and pick.chain.key
    page.list:Set(rows, true)
  end
  if not pick then blank("No class quests found for this class in Questie's database."); return end
  local c, st = pick.chain, pick.status
  page.chain:SetText(c.title)
  page.chainSub:SetText(("Starts with %s - %d quest%s - level %d%s%s"):format(c.first, #c.quests, #c.quests == 1 and "" or "s", c.min,
    c.max > c.min and ("-" .. c.max) or "", isMine and (" - " .. STATE[st.state][1]:lower()) or ""))
  local d = CQ:Data()
  page.track:SetShown(isMine and st.state ~= "done"); page.follow:SetShown(isMine and st.state ~= "done"); page.open:SetShown(isMine)
  page.track.label:SetText(d.tracked[c.key] and "Untrack" or "Track")
  page.follow.label:SetText(d.follow == c.key and "Arrow off" or "Arrow")
  page.steps:Set((CQ.Steps(c, st)))
end
UI.AddPage("classquests", "Class quests", "world", UI.BuildClassQuests, function() UI:RefreshClassQuests() end)
GL:On("CLASSQUESTS_CHANGED", function() if UI.current == "classquests" and UI.frame and UI.frame:IsShown() then UI:RefreshClassQuests() end end)

-- ---------------------------------------------------------------- the on-screen tracker
local W, f = 270, nil
local lines = {}
local function build()
  f = CreateFrame("Frame", "GildedLedgerClassQuests", UIParent, "BackdropTemplate")
  f:SetSize(W, 40); f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(0.06, 0.05, 0.04, 0.82); f:SetBackdropBorderColor(0.8, 0.65, 0.3, 0.9)
  end
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local p, _, rp, x, y = self:GetPoint(); GL.db.classQuestPos = { p, rp, x, y } end)
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); f.title:SetPoint("TOPLEFT", 8, -6); f.title:SetText("Class quests")
  f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); f.close:SetSize(20, 20); f.close:SetPoint("TOPRIGHT", 0, 0)
  f.close:SetScript("OnClick", function() GL.settings.classQuestTracker = false; f:Hide() end)
  local pos = GL.db.classQuestPos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("RIGHT", UIParent, "RIGHT", -60, -60) end
end
local function line(i)
  local r = lines[i]
  if r then return r end
  r = CreateFrame("Button", nil, f); r:SetSize(W - 12, 40)
  r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); r.name:SetPoint("TOPLEFT", 2, -2); r.name:SetWidth(W - 16); r.name:SetJustifyH("LEFT")
  r.step = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.step:SetPoint("TOPLEFT", 10, -15); r.step:SetWidth(W - 24); r.step:SetJustifyH("LEFT")
  if r.step.SetWordWrap then r.step:SetWordWrap(true) end
  r:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then view.class, view.key = CQ.MyClass(), self.key; UI:Show("classquests"); return end
    if CQ:Data().follow == self.key then CQ:Follow(nil) else CQ:Follow(self.key) end
  end)
  r:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine(self.chainTitle or "", 1, 0.82, 0.3)
    if self.full then GameTooltip:AddLine(self.full, 1, 1, 1, true) end
    GameTooltip:AddLine("Click: the arrow follows this chain (click again to stop).  Right-click: open it.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  lines[i] = r
  return r
end
CQ.MAX_LINES = 5
function CQ.RefreshWindow()
  if not GL.db then return end
  local list = (GL.settings.classQuestTracker ~= false) and CQ.Mine() and CQ:Tracked() or {}
  if #list == 0 then if f then f:Hide() end return end
  if not f then build() end
  local d = CQ:Data()
  local y = -24
  for i = 1, math.max(#list, #lines) do
    local e = list[i]
    if e and i <= CQ.MAX_LINES then
      local r = line(i)
      local c, st = e.chain, e.status
      local steps, now = CQ.Steps(c, st)
      local s = now and steps[now]
      r.key, r.chainTitle = c.key, c.title
      r.name:SetText((d.follow == c.key and "> " or "") .. c.title .. ("  |cff8a7a62%d/%d|r"):format(st.count, st.total))
      local stepText = s and s.text or "-"
      if st.state == "later" and st.needLevel then stepText = ("At level %d: %s"):format(st.needLevel, stepText:gsub("^Then: ", "")) end
      r.step:SetText(stepText)
      r.full = s and (s.text .. (s.sub and ("\n" .. s.sub) or "")) or nil
      local h = 15 + math.max(13, (r.step.GetStringHeight and r.step:GetStringHeight() or 13)) + 4
      r:SetHeight(h)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, y)
      r:Show()
      y = y - h
    elseif lines[i] then lines[i]:Hide() end
  end
  if #list > CQ.MAX_LINES then
    f.more = f.more or f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    f.more:ClearAllPoints(); f.more:SetPoint("TOPLEFT", 8, y - 2); f.more:SetText(("+%d more (World > Class quests)"):format(#list - CQ.MAX_LINES)); f.more:Show()
    y = y - 16
  elseif f.more then f.more:Hide() end
  f:SetHeight(-y + 6)
  f:Show()
end
GL:On("CLASSQUESTS_CHANGED", function() CQ.RefreshWindow() end)
