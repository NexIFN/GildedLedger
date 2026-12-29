-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Professions > Lockpicking: your skill and how it's going, the route with the stop for you, each stop's box spots
-- (click one for the arrow), the training quests, junkboxes, keyed doors and tips. And a small tracker window.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, LG, R = GL.UI, GL.LockGuide, GL.LOCK_ROUTE
local kit = UI.kit
local C, text, button, tex = kit.C, kit.text, kit.button, kit.tex
local view = { key = nil, tab = "stop" }
LG.view = view
local PINS = { now = { "Map pins: the stop for you", "all" }, all = { "Map pins: every stop", "off" }, off = { "Map pins: off", "now" } }
local function yards(d) return d and ("%d yd"):format(d) or "" end

function UI.BuildLockpicking(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Lockpicking")
  page.note = text(page, 11, C.muted); page.note:SetPoint("TOPLEFT", 130, -9); page.note:SetWidth(760)
  page.note:SetText("The best route in WoW Forever - your stop, its boxes on the map, and the arrow to the nearest one.")
  -- how it's going
  page.skill = text(page, 15, C.text); page.skill:SetPoint("TOPLEFT", 0, -34); page.skill:SetWidth(460)
  page.typed = kit.input(page, 60, "skill", nil, true)
  page.typed:SetPoint("TOPLEFT", 205, -32)
  local function setIt()
    local n = tonumber(page.typed:GetText())
    if n then LG.SetSkill(n, "typed"); page.typed:SetText(""); page.typed:ClearFocus() end
    UI:RefreshLockpicking()
  end
  page.setBtn = button(page, "Set", 52, 24, setIt)
  page.setBtn:SetPoint("LEFT", page.typed, "RIGHT", 6, 0)
  page.typed:SetScript("OnEnterPressed", setIt)
  page.check = button(page, "Skill check", 96, 24, function() GL.Diag:Show(LG.SkillReport(), "Lockpicking skill check") end)
  page.check:SetPoint("LEFT", page.setBtn, "RIGHT", 6, 0)
  page.barBack = tex(page, { 0, 0, 0, 0.45 }, "ARTWORK"); page.barBack:SetPoint("TOPLEFT", 0, -56); page.barBack:SetSize(460, 10)
  page.barFill = tex(page, { 0.95, 0.75, 0.3, 0.9 }, "OVERLAY"); page.barFill:SetPoint("TOPLEFT", page.barBack, "TOPLEFT"); page.barFill:SetSize(1, 10)
  page.barCap = tex(page, { 1, 1, 1, 0.8 }, "OVERLAY"); page.barCap:SetSize(2, 14)
  page.session = text(page, 11, C.muted); page.session:SetPoint("TOPLEFT", 0, -72); page.session:SetWidth(480)
  page.next = text(page, 12, C.gold); page.next:SetPoint("TOPLEFT", 0, -90); page.next:SetWidth(480)
  page.go = button(page, "Start box run", 150, 26, function()
    if LG.Running() then LG.StopRun() else LG.GoTo() end
    UI:RefreshLockpicking()
  end)
  page.go:SetPoint("TOPRIGHT", page, "TOPLEFT", 908, -32)
  page.map = button(page, "Show on map", 120, 26, function()
    local s = LG.Best() or (view.key and LG.Find(view.key))
    local p = s and LG.Spots(s, nil, true)[1]
    if p and GL.Nav.ShowOnMap then GL.Nav.ShowOnMap(p, s.place) end
  end)
  page.map:SetPoint("TOPRIGHT", page.go, "TOPLEFT", -6, 0)
  page.bcheck = button(page, "Beacon check", 120, 24, function() GL.Diag:Show(GL.NodeGlow.BeaconReport(), "Beacon check") end)
  page.bcheck:SetPoint("TOPRIGHT", page.map, "TOPLEFT", -6, 0)
  page.pins = button(page, "", 276, 24, function()
    GL.settings.lockPins = PINS[GL.settings.lockPins or "now"][2]
    if GL.MapPins then GL.MapPins.Refresh() end
    UI:RefreshLockpicking()
  end)
  page.pins:SetPoint("TOPRIGHT", page, "TOPLEFT", 908, -62)
  page.tracker = button(page, "", 276, 24, function()
    GL.settings.lockTracker = GL.settings.lockTracker == false
    LG.RefreshWindow(); UI:RefreshLockpicking()
  end)
  page.tracker:SetPoint("TOPRIGHT", page, "TOPLEFT", 908, -90)
  -- the route
  page.list = kit.list(page, 360, 36, 11, function(r)
    r.mark = text(r, 14, C.gold); r.mark:SetPoint("LEFT", 6, 0); r.mark:SetWidth(14)
    r.name = text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 24, -4); r.name:SetWidth(330)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("TOPLEFT", 24, -20); r.sub:SetWidth(330)
    r:SetScript("OnClick", function(self) view.key, view.tab = self.key, "stop"; UI:RefreshLockpicking() end)
  end, function(r, e)
    r.key = e.stop.key
    r.mark:SetText(e.now and ">" or e.done and "+" or "")
    r.mark:SetTextColor(unpack(e.done and C.green or C.gold))
    r.name:SetText(("%d - %d   %s"):format(e.stop.lo, e.stop.hi, e.stop.place))
    r.name:SetTextColor(unpack(e.stop.key == view.key and C.gold or e.done and C.muted or C.text))
    r.sub:SetText(e.sub)
  end)
  page.list:SetPoint("TOPLEFT", 0, -124)
  -- the right side: a stop, or the other topics
  local X = 372
  page.tabs = {}
  for i, t in ipairs({ { "stop", "The stop" }, { "quests", "Training quests" }, { "boxes", "Junkboxes and doors" }, { "tips", "Tips" } }) do
    local b = button(page, t[2], 128, 22, function() view.tab = t[1]; UI:RefreshLockpicking() end)
    b:SetPoint("TOPLEFT", X + (i - 1) * 134, -124)
    b.tab = t[1]
    page.tabs[i] = b
  end
  page.head = text(page, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.head:SetPoint("TOPLEFT", X, -154); page.head:SetWidth(536)
  page.desc = text(page, 11, C.text); page.desc:SetPoint("TOPLEFT", X, -174); page.desc:SetWidth(536)
  if page.desc.SetWordWrap then page.desc:SetWordWrap(true) end; page.desc:SetHeight(46); page.desc:SetJustifyV("TOP")
  page.respawn = button(page, "", 262, 22, function()
    local cur, nxt = GL.settings.lockRespawn or "auto", LG.RESPAWNS[1]
    for i, v in ipairs(LG.RESPAWNS) do if v == cur then nxt = LG.RESPAWNS[i % #LG.RESPAWNS + 1] end end
    GL.settings.lockRespawn = nxt; LG.Update(); UI:RefreshLockpicking()
  end)
  page.respawn:SetPoint("TOPLEFT", X, -222)
  page.respawn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine("Box comes back after", 1, 0.82, 0.3)
    GameTooltip:AddLine("How long the run skips a box you picked or found gone. By its kind: seconds on the ship and at the mill, 3 to 10 minutes elsewhere. Click to change.", 1, 1, 1, true); GameTooltip:Show()
  end)
  page.respawn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.auto = button(page, "", 262, 22, function()
    GL.settings.lockArrowAuto = GL.settings.lockArrowAuto == false
    UI:RefreshLockpicking()
  end)
  page.auto:SetPoint("TOPLEFT", X + 274, -222)
  page.beacon = button(page, "", 262, 22, function()
    -- off -> soft -> medium -> bright -> off
    if GL.settings.lockBeacon == false then GL.settings.lockBeacon, GL.settings.lockBeaconLook = true, "soft"
    elseif (GL.settings.lockBeaconLook or "soft") == "soft" then GL.settings.lockBeaconLook = "medium"
    elseif GL.settings.lockBeaconLook == "medium" then GL.settings.lockBeaconLook = "bright"
    else GL.settings.lockBeacon = false end
    if GL.NodeGlow then GL.NodeGlow.Apply() end
    UI:RefreshLockpicking()
  end)
  page.beacon:SetPoint("TOPLEFT", X, -250)
  page.range = button(page, "", 262, 22, function()
    local R2 = GL.NodeGlow.BEACON_RANGES
    local cur, nxt = GL.settings.lockBeaconRange or 30, R2[1]
    for i, v in ipairs(R2) do if v == cur then nxt = R2[i % #R2 + 1] end end
    GL.settings.lockBeaconRange = nxt
    GL.NodeGlow.Apply()
    UI:RefreshLockpicking()
  end)
  page.range:SetPoint("TOPLEFT", X + 274, -250)
  page.range:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine("Beacon reach", 1, 0.82, 0.3)
    GameTooltip:AddLine("How far the game looks for a box to light up during the run. The game may cap it.", 1, 1, 1, true); GameTooltip:Show()
  end)
  page.range:SetScript("OnLeave", function() GameTooltip:Hide() end)
  page.rows = kit.list(page, 536, 30, 8, function(r)
    r.name = text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 8, -3); r.name:SetWidth(420)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("TOPLEFT", 8, -17); r.sub:SetWidth(520)
    r.right = text(r, 11, C.gold, "RIGHT"); r.right:SetPoint("TOPRIGHT", -8, -4); r.right:SetWidth(110)
    r:SetScript("OnClick", function(self)
      local e = self.entry
      if e and e.point then
        GL.db.trip = { name = e.point.box, title = "lockpicking", points = { e.point }, text = "Pick the " .. e.point.box, sub = "Right-click: stop" }
        GL.settings.arrow = true; GL:Fire("TRIP_CHANGED")
      end
    end)
  end, function(r, e)
    r.entry = e
    r.name:SetText(e.name); r.name:SetTextColor(unpack(e.colour or C.text))
    r.sub:SetText(e.sub or ""); r.right:SetText(e.right or "")
  end)
  page.rows:SetPoint("TOPLEFT", X, -282)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("CENTER", 0, -20); page.empty:SetWidth(700)
end


function UI:RefreshLockpicking()
  local page = self.pages.lockpicking
  if not page or not page.list then return end
  if not LG.IsRogue() then
    page.empty:SetText("Lockpicking is a rogue's skill: log in on a rogue for its guide."); page.empty:Show()
    for _, w in ipairs({ page.skill, page.session, page.next, page.go, page.map, page.pins, page.tracker, page.head, page.desc, page.barBack, page.barFill, page.barCap, page.respawn, page.auto, page.beacon, page.range }) do w:Hide() end
    for _, b in ipairs(page.tabs) do b:Hide() end
    page.list:Set({}); page.rows:Set({})
    return
  end
  page.empty:Hide()
  for _, w in ipairs({ page.skill, page.session, page.next, page.go, page.map, page.pins, page.tracker, page.head, page.desc, page.barBack, page.barFill, page.barCap }) do w:Show() end
  page.respawn:SetShown(view.tab == "stop"); page.auto:SetShown(view.tab == "stop")
  page.beacon:SetShown(view.tab == "stop"); page.range:SetShown(view.tab == "stop")
  for _, b in ipairs(page.tabs) do b:Show(); b:SetActive(b.tab == view.tab) end
  local skill, cap = LG.Skill(), LG.Cap()
  local level = UnitLevel and UnitLevel("player") or 1
  -- skill and cap
  local saved = LG.Saved()
  local unknown = skill == 0 or (saved.how and saved.how ~= "game")
  page.typed:SetShown(unknown); page.setBtn:SetShown(unknown); page.check:SetShown(unknown)
  if skill == 0 and level >= 16 then
    page.skill:SetText("Your Lockpicking:")
  elseif unknown then
    page.skill:SetText(("Lockpicking |cffffd16e%d|r |cff8a7a62(%s)|r"):format(skill, saved.how == "chat" and "from chat" or "typed"))
  elseif skill == 0 then
    page.skill:SetText("Lockpicking: not learned yet - train Pick Lock at level 16")
  else
    page.skill:SetText(("Lockpicking |cffffd16e%d|r / 300   %s"):format(skill,
      skill >= cap and skill < 300 and ("|cffffb347at your cap (%d) - level %d raises it to %d|r"):format(cap, level + 1, math.min(300, cap + 5))
      or skill >= 300 and "|cff73e68cdone|r" or ("cap %d at level %d"):format(cap, level)))
  end
  page.barFill:SetWidth(math.max(1, 460 * math.min(1, skill / 300)))
  page.barCap:ClearAllPoints(); page.barCap:SetPoint("CENTER", page.barBack, "LEFT", 460 * math.min(1, cap / 300), 0)
  local s = LG:Session()
  local ph = LG.PerHour()
  local dry = s.dry or 0
  page.session:SetText(("This session: %s%d|r points from %d picks%s.  Picks since your last point: %s%d|r%s"):format(
    s.gained > 0 and "|cff73e68c+" or "|cffd9d9d9+", s.gained, s.picks, ph and (", about %d an hour"):format(ph) or "",
    LG.Stuck() and "|cffffb347" or "|cffd9d9d9", dry, LG.Stuck() and " - move on" or ""))
  local best = LG.Best(skill)
  if skill >= 300 then page.next:SetText("Lockpicking is maxed.")
  elseif best then
    local d, way = LG.Distance(best), LG.WayTo(best)
    page.next:SetText(("Go to: %s, %s%s"):format(best.place, best.zone, way and ("  (%s away)"):format(GL.Route.Time(way.secs)) or d and ("  (%s)"):format(yards(d)) or ""))
  else page.next:SetText(skill == 0 and "Start: see Training quests." or "No stop for this skill on your side yet.") end
  page.pins.label:SetText(PINS[GL.settings.lockPins or "now"][1])
  local run = LG.Running()
  page.go.label:SetText(run and "Stop box run" or "Start box run")
  local LOOK = { soft = "Soft", medium = "Medium", bright = "Bright" }
  page.beacon.label:SetText("Beacon over boxes: " .. (GL.settings.lockBeacon ~= false and ("|cff73e68c" .. (LOOK[GL.settings.lockBeaconLook or "soft"] or "Soft") .. "|r") or "|cff8a7a62Off|r"))
  page.range.label:SetText(("Beacon reach: %d yd"):format(GL.settings.lockBeaconRange or 30))
  page.respawn.label:SetText("Box comes back after: " .. (type(GL.settings.lockRespawn) == "number" and ("%d min"):format(GL.settings.lockRespawn / 60) or "|cff73e68cby its kind|r"))
  page.auto.label:SetText("Start the run when I arrive: " .. (GL.settings.lockArrowAuto ~= false and "|cff73e68cOn|r" or "|cff8a7a62Off|r"))
  page.tracker.label:SetText("Tracker window: " .. (GL.settings.lockTracker ~= false and "|cff73e68cOn|r" or "|cff8a7a62Off|r"))
  -- the route
  local rows = {}
  for _, st in ipairs(LG.Stops()) do
    local tiers = {}
    for _, t in ipairs(st.tiers) do tiers[#tiers + 1] = ("%s %d"):format(t[2]:gsub(" Footlocker", ""):gsub("Buccaneer's ", ""), t[1]) end
    local done = skill >= st.hi
    local now = best and best.key == st.key
    local sub = st.zone .. " - " .. table.concat(tiers, ", ")
    if not done and st.lo > cap then sub = sub .. ("  |cffffb347(level %d)|r"):format(math.ceil(st.lo / 5)) end
    if st.water then sub = sub .. "  |cff73b6ffunder water|r" end
    rows[#rows + 1] = { stop = st, done = done, now = now, sub = sub }
  end
  view.key = view.key or (best and best.key) or (rows[1] and rows[1].stop.key)
  page.list:Set(rows, true)
  -- the right side
  local out = {}
  if view.tab == "stop" then
    local st = LG.Find(view.key) or (rows[1] and rows[1].stop)
    if st then
      page.head:SetText(("%s, %s"):format(st.place, st.zone))
      page.desc:SetText(("Skill %d to %d%s. %s"):format(st.lo, st.hi, st.mobs and (", enemies " .. st.mobs) or "", st.note or ""))
      for _, t in ipairs(st.tiers) do
        local can = t[1] <= math.max(skill, 1)
        for _, p in ipairs(t[3]) do
          local pt = { map = LG.MapOf(st.zone), x = p[1] / 100, y = p[2] / 100, box = t[2], label = t[2], skill = t[1], back = st.back and st.back[t[1]] or nil }
          local d = pt.map and GL.Nav.Measure(pt)
          local back = pt.map and LG.Back(pt)
          out[#out + 1] = { name = ("%s  |cffb39e7d(%d)|r"):format(t[2], t[1]), point = pt.map and pt or nil,
            sub = ("%.1f, %.1f%s%s"):format(p[1], p[2], p[3] == 1 and "  under water" or "", back and ("  - picked, back in about " .. LG.Clock(back))
              or can and "  - " .. LG.ChanceText(t[1], skill) .. ", click for the arrow" or "  - too hard for you yet"),
            right = d and yards(d) or "", colour = (can and not back and LG.Chance(t[1], skill) > 0) and C.text or C.muted, d = d, can = can and LG.Chance(t[1], skill) > 0, tier = t[1] }
        end
      end
      -- boxes you can open first, then nearest first
      table.sort(out, function(a, b)
        if a.can ~= b.can then return a.can and true or false end
        if (a.d ~= nil) ~= (b.d ~= nil) then return a.d ~= nil end
        if a.d and b.d and a.d ~= b.d then return a.d < b.d end
        return (a.tier or 0) > (b.tier or 0)
      end)
      page.desc:SetText(page.desc:GetText() .. ("  |cffb39e7d%d box spots.|r"):format(#out))
      -- far away: how to get there comes first
      local way = LG.WayTo(st)
      if way then
        local steps = GL.Prep.Way(way)
        for i, w in ipairs(steps) do
          table.insert(out, i, { name = ("|T%s:14:14:0:0:64:64:5:59:5:59|t  %d. %s"):format(w[1], i, w[2]), right = w[3], colour = C.gold,
            sub = w.maybe and "I can't tell yet if you know that flight path: open the flight map once."
              or i == 1 and (LG.Running() and "The arrow shows this step now." or "The way there. Start box run and the arrow leads you step by step.") or "" })
        end
      end
      local extra = LG.extra[st.key] or {}
      if #extra > 0 then out[#out + 1] = { name = ("+ %d more box spawns from Questie"):format(#extra), sub = "On the world map as smaller pins, and part of the run.", colour = C.muted } end
      if #out == 0 then out[1] = { name = "No coordinates for this stop yet", sub = "With Questie, its boxes show on the world map.", colour = C.muted } end
    end
  elseif view.tab == "quests" then
    page.head:SetText("Training quests (level 16)")
    page.desc:SetText("Learn Pick Lock from your rogue trainer at 16, then follow your race's chain for the Thieves' Tools.")
    for i, l in ipairs(R.quests[LG.Side()] or {}) do out[#out + 1] = { name = ("%d. %s"):format(i, l:sub(1, 80) .. (#l > 80 and "..." or "")), sub = #l > 80 and l:sub(81) or nil } end
  elseif view.tab == "boxes" then
    page.head:SetText("Junkboxes and doors")
    page.desc:SetText("Pick Pocket humanoids for junkboxes: picking them counts like any lock. Doors give points too.")
    for _, j in ipairs(R.junkboxes) do
      out[#out + 1] = { name = j[1], sub = ("From mobs of level %s"):format(j[3]), right = ("opens at %d"):format(j[2]), colour = skill >= j[2] and C.text or C.muted }
    end
    for _, b in ipairs(R.lockboxes) do out[#out + 1] = { name = b[1], sub = "From enemies", right = ("opens at %d"):format(b[2]), colour = skill >= b[2] and C.text or C.muted } end
    for _, dd in ipairs(R.doors) do out[#out + 1] = { name = dd[1]:sub(1, 70), sub = #dd[1] > 70 and dd[1]:sub(71) or nil, right = ("%d"):format(dd[2]), colour = skill >= dd[2] and C.text or C.muted } end
  else
    page.head:SetText("Tips")
    page.desc:SetText("What changed in Forever, and how to level it fastest.")
    for _, l in ipairs(R.tips) do out[#out + 1] = { name = l:sub(1, 78) .. (#l > 78 and "..." or ""), sub = #l > 78 and ("..." .. l:sub(79)) or nil } end
  end
  page.rows:Set(out, true)
end
UI.AddPage("lockpicking", "Lockpicking", "profs", UI.BuildLockpicking, function() UI:RefreshLockpicking() end)
GL:On("LOCK_GUIDE", function() if UI.current == "lockpicking" and UI.frame and UI.frame:IsShown() then UI:RefreshLockpicking() end end)

-- ---------------------------------------------------------------- the tracker window
local f
function LG.RefreshWindow()
  if not GL.db then return end
  local want = LG.IsRogue() and GL.settings.lockTracker ~= false and LG.Skill() > 0 and LG.Skill() < 300
  if not want then if f then f:Hide() end return end
  if not f then
    f = CreateFrame("Button", "GildedLedgerLockTracker", UIParent, "BackdropTemplate")
    LG.window = f
    f:SetSize(250, 78); f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true)
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    if f.SetBackdrop then
      f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
      f:SetBackdropColor(0.06, 0.05, 0.04, 0.82); f:SetBackdropBorderColor(0.8, 0.65, 0.3, 0.9)
    end
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local p, _, rp, x, y = self:GetPoint(); GL.db.lockPos = { p, rp, x, y } end)
    f.l1 = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); f.l1:SetPoint("TOPLEFT", 8, -6); f.l1:SetWidth(234); f.l1:SetJustifyH("LEFT")
    f.l2 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.l2:SetPoint("TOPLEFT", 8, -24); f.l2:SetWidth(234); f.l2:SetJustifyH("LEFT")
    f.l3 = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); f.l3:SetPoint("TOPLEFT", 8, -40); f.l3:SetWidth(234); f.l3:SetJustifyH("LEFT")
    f.l4 = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); f.l4:SetPoint("TOPLEFT", 8, -56); f.l4:SetWidth(234); f.l4:SetJustifyH("LEFT")
    f:SetScript("OnClick", function(_, mouse)
      if mouse == "RightButton" then UI:Show("lockpicking")
      elseif IsShiftKeyDown and IsShiftKeyDown() and LG.Running() then LG.Skip()
      elseif LG.Running() then LG.StopRun()
      else LG.GoTo() end
    end)
    f:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:AddLine("Lockpicking", 1, 0.82, 0.3)
      GameTooltip:AddLine("Click: start or stop the box run. Shift-click: skip this box. Right-click: the guide. Drag: move.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local pos = GL.db.lockPos
    if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("RIGHT", UIParent, "RIGHT", -60, 120) end
  end
  local skill, cap = LG.Skill(), LG.Cap()
  local s = LG:Session()
  f.l1:SetText(("Lockpicking %d / %d%s"):format(skill, cap, s.gained > 0 and ("  |cff73e68c+%d|r"):format(s.gained) or ""))
  local best = LG.Best(skill)
  local top
  if best then for _, t in ipairs(best.tiers) do if t[1] <= skill then top = t end end end
  f.l2:SetText(best and ("%s - %s%s"):format(best.place, top and top[2] or best.tiers[1][2], top and (" (" .. top[1] .. ")") or "") or (skill >= cap and "At your cap: level up for more" or "-"))
  local dry = s.dry or 0
  f.l3:SetText(skill >= cap and ("Cap %d at level %d"):format(cap, UnitLevel and UnitLevel("player") or 1)
    or LG.Stuck() and ("|cffffb347%d picks without a point - move on|r"):format(dry)
    or ("%d pick%s since your last point"):format(dry, dry == 1 and "" or "s"))
  local run = LG.Running()
  local way = best and LG.WayTo(best)
  local step = run and GL.Way and GL.Way.now and GL.Prep.StepOf(GL.Way.now)
  f.l4:SetText(step and ("|cffffd16e" .. step .. "|r") or run and run.text and ("|cffffd16e" .. run.text .. "|r")
    or way and ("|cff8a7a62Click for the way there (%s)|r"):format(GL.Route.Time(way.secs):gsub("^about ", "")) or "|cff8a7a62Click to start the box run|r")
  f:Show()
end
GL:On("LOCK_GUIDE", LG.RefreshWindow)
GL:On("READY", function() C_Timer.After(3, LG.RefreshWindow) end)
