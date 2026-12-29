-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Get ready for a dungeon (2.75.0): all its quests at once. Before you go in: every quest picked up, the quests before
-- them done, and everything that can be done outside finished. Then the entrance; inside, what's left in there; after,
-- who to hand them in to. A small window keeps the list and the arrow points at the nearest thing to do.
-- The places are Data\DungeonQuestGuide.lua (Questie isn't needed; a quest only Questie knows is asked there).
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local Nav, WD, Guide, Route = GL.Nav, GL.World, GL.Guide, GL.Route
local P = {}
GL.Prep = P
GL.defaults.prepWindow = true -- the window, while a dungeon is being prepared
GL.Register("QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "QUEST_REMOVED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA")

local function rec(q) return GL.DUNGEON_QUEST_GUIDE and GL.DUNGEON_QUEST_GUIDE[q] end
P.Rec = rec
local done, inLog, ready = Guide.Completed, Guide.InLog, Guide.ReadyToTurnIn
local function level() return UnitLevel and UnitLevel("player") or 60 end
local function bit(mask, n) return math.floor(mask / 2 ^ (n - 1)) % 2 == 1 end

-- ------------------------------------------------------------------ is it for you
function P.Mine(q)
  local r = rec(q)
  if not r then return Guide.ForMe(q) or not (GL.GearSources and GL.GearSources:Available()) end
  if r.ra and r.ra ~= 0 then
    local race = UnitRace and select(3, UnitRace("player"))
    local ok
    if race and race <= 8 then ok = bit(r.ra, race)
    else -- (Forever's Skyborne, or no race: go by your side)
      local f = UnitFactionGroup and UnitFactionGroup("player")
      local low = r.ra % 256
      local a, h = bit(low, 1) or bit(low, 3) or bit(low, 4) or bit(low, 7), bit(low, 2) or bit(low, 5) or bit(low, 6) or bit(low, 8)
      ok = (not f) or (f == "Alliance" and a) or (f == "Horde" and h) or not (a or h)
    end
    if not ok then return false end
  end
  local class = UnitClass and select(3, UnitClass("player"))
  if r.c and r.c ~= 0 and class and not bit(r.c, class) then return false end
  return true
end
-- closed for good: a quest that shuts this one out has been done
local function closed(q)
  local r = rec(q)
  for _, x in ipairs(r and r.x or {}) do if done(x) then return true end end
  return false
end
-- the quests still to do up to q, oldest first
function P.Chain(q)
  local out, seen = {}, {}
  local function walk(id, depth)
    if seen[id] or depth > 25 or done(id) then return end
    seen[id] = true
    local r = rec(id)
    if r and not inLog(id) then -- (already have it: whatever came before is behind you)
      for _, p in ipairs(r.g or {}) do if P.Mine(p) then walk(p, depth + 1) end end
      local any, first = false, nil
      for _, p in ipairs(r.p or {}) do
        if done(p) then any = true elseif not first and P.Mine(p) and not closed(p) then first = p end
        if inLog(p) then first = p end
      end
      if not any and first then walk(first, depth + 1) end
    end
    out[#out + 1] = id
  end
  walk(q, 0)
  return out
end

-- ------------------------------------------------------------------ one quest: where it stands
local function points(list)
  local out = {}
  for _, p in ipairs(list or {}) do out[#out + 1] = { map = p[1], x = p[2] / 100, y = p[3] / 100 } end
  return out
end
local function title(r, q) return r and r.n or ("Quest " .. q) end
-- an objective's line in your quest log: by its name, or by its place when there are as many of them
local function progress(q, r, i)
  local L = C_QuestLog and C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(q)
  if type(L) ~= "table" then return nil end
  local name = r.o[i][2]
  for _, o in ipairs(L) do if type(o.text) == "string" and o.text:lower():find(name:lower(), 1, true) then return o end end
  if #L == #r.o then return L[i] end
end
local function count(o) return o and (o.numRequired or 0) > 1 and ("  %d/%d"):format(o.numFulfilled or 0, o.numRequired) or "" end

-- { id, name, level, phase, tasks (outside, to do now), inside (what's left in the dungeon), chain (how many quests before it
--   are left), need (level) }.  phase: "before" something to do outside first, "inside" ready for the dungeon, "after" to hand
--   in, "level" too low, "closed", "done"
function P.Status(q, info)
  local r = rec(q)
  local s = { id = q, name = title(r, q), level = r and r.l or info and info.level, tasks = {}, inside = {}, chain = 0 }
  if not r and info then s.name = info.name or s.name end
  if done(q) then s.phase = "done" return s end
  if closed(q) then s.phase = "closed" return s end
  local function task(kind, id, text, sub, pts) s.tasks[#s.tasks + 1] = { kind = kind, quest = id, of = q, text = text, sub = sub, points = pts } end
  if not r then return P.FromQuestie(q, s, task) end
  local chain = P.Chain(q)
  s.chain = math.max(0, #chain - 1)
  local id = chain[1] or q
  local c = rec(id)
  local last = id == q
  local lead = not last and ("for " .. s.name) or nil
  s.at = id
  if not c then s.phase = "before"; task("pickup", id, "Do " .. (c and c.n or id == q and s.name or title(c, id)), lead, {}) return s end
  if not inLog(id) then
    if (c.r or 0) > level() then s.phase, s.need = "level", c.r return s end
    local st = c.s
    if st and st.in_ then s.phase = "inside"; s.inside[1] = ("Pick up %s from %s"):format(c.n, st[1]) return s end
    s.phase = "before"
    task("pickup", id, st and st.item and ("%s: starts from the item %s"):format(c.n, st[1]) or ("Pick up %s%s"):format(c.n, st and (" from " .. st[1]) or info and info.giver and (" from " .. info.giver) or ""),
      lead, points(st and st[2]))
    return s
  end
  if ready(id) then
    local e = c.e
    if e and e.in_ then s.phase = "inside"; s.inside[1] = ("Hand in %s to %s"):format(c.n, e[1]) return s end
    s.phase = last and "after" or "before"
    task("turnin", id, ("Hand in %s%s"):format(c.n, e and (" to " .. e[1]) or ""), lead, points(e and e[2]))
    return s
  end
  for i, o in ipairs(c.o or {}) do
    local g = progress(id, c, i)
    if not (g and g.finished) then
      local text = (o[1] == "Do" and o[2] or (o[1] .. " " .. o[2])) .. count(g)
      if o.in_ then s.inside[#s.inside + 1] = text else task("do", id, text, last and c.n or (c.n .. ", " .. lead), points(o[3])) end
    end
  end
  if #s.tasks > 0 then s.phase = "before"
  elseif #s.inside > 0 then s.phase = "inside"
  elseif c.e and not last or c.e and #(c.o or {}) == 0 then -- (nothing to do but talk to someone)
    if c.e.in_ then s.phase = "inside"; s.inside[1] = ("Bring %s to %s"):format(c.n, c.e[1])
    else s.phase = last and "after" or "before"; task("turnin", id, ("Finish %s with %s"):format(c.n, c.e[1]), lead, points(c.e[2])) end
  else s.phase = "inside"; s.inside[1] = c.t or c.n end
  return s
end
-- a quest our own list doesn't have: Questie's steps
function P.FromQuestie(q, s, task)
  local steps = {}
  local ok = pcall(function()
    for _, id in ipairs(Guide.Chain(q)) do
      if not done(id) then Guide.QuestSteps(id, steps); s.at = id break end
    end
  end)
  for _, st in ipairs(ok and steps or {}) do
    if not st.done then
      if st.points and st.points[1] and st.points[1].dungeon then s.inside[#s.inside + 1] = st.text
      else task(inLog(s.at) and (ready(s.at) and "turnin" or "do") or "pickup", s.at or q, st.text, st.sub, st.points or {}) end
    end
  end
  s.phase = #s.tasks > 0 and (ready(q) and "after" or "before") or "inside"
  if #s.tasks == 0 and #s.inside == 0 then s.inside[1] = s.name end
  return s
end

-- ------------------------------------------------------------------ the dungeon
function P:Data() GL.db.prep = GL.db.prep or {}; return (GL.MyEntry(GL.db.prep, function() return { skip = {} } end)) end
-- every quest of a dungeon that is yours, where each stands, and what can be done now
local RANK = { before = 1, after = 2, inside = 3, level = 4, done = 5, closed = 6, skip = 7 }
function P.Plan(dg)
  local plan = { dungeon = dg, rows = {}, tasks = {}, n = { before = 0, after = 0, inside = 0, level = 0, done = 0, closed = 0, skip = 0 }, total = 0 }
  local skip, seen, seenQ = P:Data().skip, {}, {}
  for _, q in ipairs(dg and dg.quests or {}) do
    if q.id and q.id ~= 0 and not seenQ[q.id] and P.Mine(q.id) then
      seenQ[q.id] = true
      local s = P.Status(q.id, q)
      s.info = q
      if skip[q.id] and s.phase ~= "done" then s.skipped, s.phase = true, "skip" end
      plan.n[s.phase] = plan.n[s.phase] + 1
      if s.phase ~= "closed" and s.phase ~= "skip" then plan.total = plan.total + 1 end
      if s.phase == "before" or s.phase == "after" then
        for _, t in ipairs(s.tasks) do -- (two quests may wait on the same one before them)
          local key = t.quest .. t.text
          if not seen[key] then seen[key] = t; t.key = key; t.phase = s.phase; plan.tasks[#plan.tasks + 1] = t end
        end
      end
      plan.rows[#plan.rows + 1] = s
    end
  end
  table.sort(plan.rows, function(a, b)
    if RANK[a.phase] ~= RANK[b.phase] then return RANK[a.phase] < RANK[b.phase] end
    if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
    return a.id < b.id
  end)
  return plan
end
-- done and all of a dungeon's quests, for the list
function P.Count(dg)
  local d, n, seen = 0, 0, {}
  for _, q in ipairs(dg and dg.quests or {}) do
    if q.id and q.id ~= 0 and not seen[q.id] and P.Mine(q.id) and (done(q.id) or not closed(q.id)) then
      seen[q.id] = true; n = n + 1; if done(q.id) then d = d + 1 end
    end
  end
  return d, n
end
function P.InIt(dg)
  if not (IsInInstance and IsInInstance()) then return false end
  local name, _, _, _, _, _, _, id
  if GetInstanceInfo then name, _, _, _, _, _, _, id = GetInstanceInfo() end
  local info = dg and dg.info
  return (info and info.instanceID and id == info.instanceID) or (dg and name == dg.name) or false
end

-- in the air, or standing on something that moves (a ship, a zeppelin, the tram)
local lastPos
function P.Riding()
  if UnitOnTaxi and UnitOnTaxi("player") then return "fly" end
  local map, x, y = Nav.Player()
  local c, n, w
  if map then c, n, w = Nav.World(map, x, y) end
  local was, now = lastPos, GetTime()
  if not (c and n) then return nil end
  if was and now - was.t < 1 then return was.riding end
  lastPos = { t = now, c = c, n = n, w = w }
  if was and was.c == c and now - was.t < 12 and GetUnitSpeed then
    local speed = GL.QoL.Plain((GetUnitSpeed("player")))
    local moved = math.sqrt((n - was.n) ^ 2 + (w - was.w) ^ 2)
    if speed == 0 and moved > 15 and moved < 600 then lastPos.riding = "ship" end
  end
  return lastPos.riding
end
-- the way to a task: its steps (nil when there's nothing but walking), and how long it takes
local function travel(t, tree)
  t.legs, t.secs = nil, nil
  if not tree then return t end
  local secs, p, last = Route.Best(tree, t.points)
  if not secs then return t end
  t.target, t.secs = p, secs
  local legs = Route.Legs(tree, p, last, t.text)
  if last then
    t.legs = legs
    t.secs = 0; for _, l in ipairs(legs) do t.secs = t.secs + (l.secs or 0) end
  end
  return t
end
P.Travel = travel
-- on board: what's left after this ride
local function aboard(t, old)
  if old.riding then old.of, old.phase = t.of or old.of, t.phase or old.phase return old end -- (the same ride)
  local legs = {}
  local on
  for i, l in ipairs(old.legs or {}) do
    if on then legs[#legs + 1] = l elseif l.kind ~= "walk" and l.kind ~= "hearth" then on = l end
  end
  if not on then return nil end
  t.riding, t.legs, t.target, t.also = on.dest or on.to.name or "?", legs, old.target, old.also
  t.secs = 0; for _, l in ipairs(legs) do t.secs = t.secs + (l.secs or 0) end
  return t
end
P.Aboard = aboard

-- what to do now: the first stop of the shortest round (worked out in the background: Route.lua), until then the one
-- reached soonest; a pick of yours goes first. Then the entrance, else nothing left.
-- It stays with what it chose until something else is clearly closer, so the arrow doesn't flip between two.
function P.Next(plan)
  local dg = plan.dungeon
  if P.InIt(dg) and plan.n.inside > 0 then
    local lines = {}
    for _, s in ipairs(plan.rows) do if s.phase == "inside" then for _, t in ipairs(s.inside) do lines[#lines + 1] = t end end end
    return { kind = "inside", text = lines[1], sub = #lines > 1 and ("and %d more in here"):format(#lines - 1) or nil, points = {} }
  end
  local old = P.next
  if old and (old.legs or old.riding) and P.plan and P.plan.dungeon == dg and P.Riding() then
    for _, t in ipairs(plan.tasks) do if t.key == old.key then local r = aboard(t, old); if r then return r end end end
    if old.kind == "enter" then local r = aboard({ kind = "enter", text = old.text, sub = old.sub, points = old.points }, old); if r then return r end end
  end
  local tree = Route.From(nil, true)
  local best, bestD, kept, keptD, first, alive = nil, nil, nil, nil, nil, {}
  for _, t in ipairs(plan.tasks) do
    if not P.pick or t.of == P.pick then
      local p, d = Nav.Nearest(t.points)
      t.target, t.dist = p, d
      local s = tree and Route.Best(tree, t.points) or (not tree and d and d / 7) or nil -- (seconds)
      t.secs = s
      if s then alive[t.key] = t end
      if s and (not bestD or s < bestD) then best, bestD = t, s end
      if t.key == P.chosen then kept, keptD = t, s end
      if not first or (#first.points == 0 and #t.points > 0) then first = t end
    end
  end
  local t = best or first
  if best and P.order and not P.pick then
    for _, key in ipairs(P.order) do
      if alive[key] then
        if bestD > 25 or alive[key].secs <= bestD * 3 then t = alive[key] end -- (something right beside you is taken along)
        break
      end
    end
  elseif kept and keptD and bestD and keptD <= bestD * 1.4 + 10 then t = kept end
  if t then
    P.chosen = t.key
    travel(t, tree)
    -- others at the same spot
    t.also = 0
    if t.target then for _, o in ipairs(plan.tasks) do
      local a, b = t.target, o.target
      if o ~= t and b and a.map == b.map and math.abs(a.x - b.x) < 0.006 and math.abs(a.y - b.y) < 0.006 then t.also = t.also + 1 end
    end end
    return t
  end
  if P.pick then P.pick = nil return P.Next(plan) end
  if plan.n.inside > 0 then
    local pts = WD.EntrancePoints(dg)
    return travel({ kind = "enter", text = "Go to " .. dg.name, points = pts, target = pts[1] and Nav.Nearest(pts),
      sub = ("%d quest%s ready to finish inside"):format(plan.n.inside, plan.n.inside == 1 and "" or "s") }, tree)
  end
end
-- the shortest round through everything there is to do, anew when that changes (or after a long way)
local orderFor
function P.Reorder(plan)
  local keys, stops = {}, {}
  for _, t in ipairs(plan.tasks) do if #t.points > 0 then keys[#keys + 1] = t.key; stops[#stops + 1] = { key = t.key, points = t.points } end end
  table.sort(keys)
  local sig = plan.dungeon.name .. "|" .. table.concat(keys, "|")
  if sig == orderFor and P.order then return end
  if P.order and orderFor then -- (only something ticked off: the order still holds)
    local have = {}; for _, k in ipairs(P.order) do have[k] = true end
    local new
    for _, k in ipairs(keys) do if not have[k] then new = true end end
    if not new and orderFor:sub(1, #plan.dungeon.name + 1) == plan.dungeon.name .. "|" then orderFor = sig return end
  end
  orderFor = sig
  if #stops < 2 then P.order = nil return end
  Route.Order(stops, (plan.n.before > 0 or plan.n.inside > 0) and WD.EntrancePoints(plan.dungeon) or nil, function(order)
    if orderFor ~= sig then return end
    P.order = order
    if P.Active() and P.plan and not P.working then P.next = P.Next(P.plan); GL:Fire("PREP_CHANGED") end
  end)
end

-- ------------------------------------------------------------------ following one
function P.Find(name)
  for _, d in pairs(WD.index and WD.index.dungeons or {}) do if d.name == name then return d end end
end
function P.Active() local d = GL.db and P:Data(); return d and d.name or nil end
function P.Start(dg)
  local d = P:Data()
  d.name, d.follow, d.told = dg.name, true, nil
  P.pick, P.chosen, P.order, orderFor = nil, nil, nil, nil
  GL.db.arrowFollow = "prep"
  GL.settings.arrow = true
  if GL.db.trip then GL.db.trip = nil end
  P:Changed(true)
  local plan = P.plan
  if plan and plan.total == 0 then GL:Print(("%s has no quests I know of for you."):format(dg.name)); P.Stop(true) return end
  GL:Print(("Getting ready for %s: %d quest%s for you. The arrow takes you round the shortest way."):format(dg.name, plan and plan.total or 0, plan and plan.total == 1 and "" or "s"))
end
function P.Stop(quiet)
  local d = P:Data()
  local was = d.name
  d.name, d.follow, P.plan, P.next, P.pick, P.chosen, P.order = nil, nil, nil, nil, nil, nil, nil
  if GL.db.arrowFollow == "prep" then GL.db.arrowFollow = "hunt" end
  GL:Fire("PREP_CHANGED")
  if was and not quiet then GL:Print("Stopped tracking " .. was .. ". Dungeons > Get ready starts it again.") end
end
function P.Skip(q, on) P:Data().skip[q] = on or nil; if P.pick == q then P.pick = nil end; P:Changed(true) end
function P.Pick(q) P.pick = P.pick ~= q and q or nil; P.chosen = nil; P:Data().follow = true; GL.db.arrowFollow = "prep"; GL.settings.arrow = true; GL.db.trip = nil; P:Changed(true) end

-- the leg to do now of a way with several: text, step for the arrow; nil when there's only walking left
function P.StepOf(t)
  local l, after = t.legs and t.legs[1], t.legs and t.legs[2]
  if t.riding then
    local text = "On the way to " .. t.riding
    return text, { text = text, sub = l and ("then: " .. l.text) or nil, points = l and l.points or {} }
  end
  if not (l and after) then return nil end
  if l.kind == "walk" and (Nav.Measure(l.points[1]) or 1e5) < 15 then l, after = after, t.legs[3] end -- (you're standing there)
  local text = l.kind == "fly" and l.from and ("Talk to %s: fly to %s"):format(l.from.master, l.to.name) or l.kind == "walk" and "Go to " .. l.text:gsub("^%u", string.lower) or l.text
  return text, { text = text, sub = after and ("then: " .. after.text) or nil, points = l.points }
end
-- for the arrow: { what it's for }, text, step
function P.ArrowTarget()
  local d = GL.db and P:Data()
  local t = P.next
  if not (d and d.name and d.follow and t) then return nil end
  local sub = t.sub
  if (t.also or 0) > 0 then sub = (sub and sub .. "  " or "") .. ("+%d more here"):format(t.also) end
  local who = { name = d.name, link = d.name .. " quests", prep = true }
  local text, step = P.StepOf(t)
  if step then return who, text, step end
  return who, t.text, { text = t.text, sub = sub, points = t.points }
end

local function work()
  local d = P:Data()
  if not d.name then return end
  local dg = P.Find(d.name)
  if not dg then
    if not WD.index then WD.Build(function() if P.Active() then P:Changed(true) end end) end
    return
  end
  local plan = P.Plan(dg)
  P.working = true; P.Reorder(plan); P.working = nil
  P.next = P.Next(plan); P.plan = plan
  local n = plan.n
  if n.before == 0 and n.inside > 0 and d.told ~= "ready" and not P.InIt(dg) then
    if d.told == "before" then
      GL:Print(("|cff73e68cReady for %s.|r Every quest you can take is picked up and done as far as it goes outside. To the entrance!"):format(d.name))
      if GL.Art.sound then GL.Art.sound("done") end
    end
    d.told = "ready"
  elseif n.before > 0 then d.told = "before" end
  if plan.total > 0 and n.before + n.after + n.inside == 0 then
    if n.level == 0 then GL:Print(("|cff73e68cAll done with the quests of %s.|r"):format(d.name)); P.Stop(true) return end
  end
  GL:Fire("PREP_CHANGED")
end
function P:Changed(now)
  if now then work() return end
  if self.pending or not P.Active() then return end
  self.pending = true
  C_Timer.After(0.6, function() self.pending = nil; if GL.db then work() end end)
end
for _, e in ipairs({ "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "QUEST_REMOVED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
  GL:On(e, function() if GL.db then P:Changed() end end)
end
-- the nearest one changes as you walk
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(self, dt)
  self.t = (self.t or 0) + dt
  if self.t < 4 then return end
  self.t = 0
  if not (GL.db and P.plan and P.Active()) then return end
  local function sign(t) return t and (t.key or t.kind) .. "/" .. (t.riding or "") .. "/" .. (t.legs and #t.legs .. (P.StepOf(t) or t.legs[1].text) or "") end
  local was = P.shown or sign(P.next)
  P.next = P.Next(P.plan)
  P.shown = sign(P.next)
  if P.shown ~= was then GL:Fire("PREP_CHANGED") elseif P.frame and P.frame:IsShown() then local was = P.frame.wayHigh; P.PaintNext(); if P.frame.wayHigh ~= was then P.Paint() end end
end)

-- ------------------------------------------------------------------ the window
P.ICON = { pickup = "Interface\\GossipFrame\\AvailableQuestIcon", turnin = "Interface\\GossipFrame\\ActiveQuestIcon", ["do"] = "Interface\\GossipFrame\\IncompleteQuestIcon",
  inside = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull", enter = "Interface\\Icons\\INV_Misc_Key_14", done = "Interface\\RaidFrame\\ReadyCheck-Ready",
  level = "Interface\\RaidFrame\\ReadyCheck-NotReady", skip = "Interface\\RaidFrame\\ReadyCheck-NotReady", closed = "Interface\\RaidFrame\\ReadyCheck-NotReady" }
-- a quest's picture and its line: what's next for it
function P.Line(s)
  if s.phase == "before" or s.phase == "after" then
    local t = s.tasks[1]
    return P.ICON[t.kind], t.text .. (#s.tasks > 1 and ("  (+%d)"):format(#s.tasks - 1) or ""), t
  elseif s.phase == "inside" then return P.ICON.inside, "Inside: " .. (s.inside[1] or "finish it") .. (#s.inside > 1 and ("  (+%d)"):format(#s.inside - 1) or "")
  elseif s.phase == "level" then return P.ICON.level, ("You can take it at level %d"):format(s.need or 0)
  elseif s.phase == "done" then return P.ICON.done, "Done"
  elseif s.phase == "closed" then return P.ICON.closed, "Closed: you did a quest that rules it out"
  end
  return P.ICON.skip, "Left out"
end
P.COLOR = { before = "ffffd36a", after = "ff8cc8ff", inside = "ff73e68c", level = "ffb39e7d", done = "ff73e68c", closed = "ff8a7a62", skip = "ff8a7a62" }
local function yards(d) return d and (d >= 1000 and ("%.1f km"):format(d / 1093.6) or ("%d yd"):format(d)) end
function P.Where(t)
  local p = t and t.target
  if not p then return t and t.kind ~= "inside" and "No exact spot known" or "" end
  local _, d = nil, t.dist
  if not d then d = Nav.Measure(p) end
  return ("%s  %s%s"):format(Nav.MapName(p) or "?", Nav.Coords(p), t.secs and ((t.legs or t.riding) or t.secs > 90) and ("  -  " .. Route.Time(t.secs)) or d and ("  -  " .. yards(d)) or "")
end
-- the way there, a line each: "1. Go to Devrak...  (320 yd)"
P.LEG_ICON = { walk = "Interface\\Icons\\Ability_Rogue_Sprint", fly = "Interface\\Icons\\Ability_Mount_WyvernMount", ship = "Interface\\Icons\\INV_Misc_Anchor", zeppelin = "Interface\\Icons\\INV_Misc_EngGizmos_03",
  airship = "Interface\\Icons\\INV_Misc_EngGizmos_03", tram = "Interface\\Icons\\INV_Misc_Gear_01", hearth = "Interface\\Icons\\INV_Misc_Rune_01" }
function P.Way(t)
  local out = {}
  if not (t and (t.legs and #t.legs > 1 or t.riding)) then return out end
  if t.riding then out[1] = { P.LEG_ICON.fly, "|cff73e68cOn the way to " .. t.riding .. "|r", "" } end
  for _, l in ipairs(t.legs or {}) do
    local fare = l.kind == "fly" and l.from and l.to and GL.Flights and GL.Flights.Cost(l.from.stop, l.to.stop)
    out[#out + 1] = { P.LEG_ICON[l.kind], l.last and "Then on foot to the spot" or fare and ("%s (%s)"):format(l.text, GL.Money(fare, true)) or l.text, l.kind == "walk" and l.yards and yards(l.yards) or (Route.Time(l.secs):gsub("^about ", "")),
      maybe = l.maybe }
  end
  return out
end
-- rows for it: rows:Fill(t) returns how many it needs
function P.WayRows(parent, width, most)
  local kit = GL.UI.kit
  local rows = {}
  for i = 1, most do
    local r = CreateFrame("Frame", nil, parent); r:SetSize(width, 17)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(13, 13); r.icon:SetPoint("LEFT", 0, 0); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    r.text = kit.text(r, 11, kit.C.text); r.text:SetPoint("LEFT", 19, 0); r.text:SetWidth(width - 80)
    r.far = kit.text(r, 10, kit.C.muted, "RIGHT"); r.far:SetPoint("RIGHT", 0, 0); r.far:SetWidth(60)
    if r.EnableMouse then r:EnableMouse(true) end
    r:SetScript("OnEnter", function(self)
      if not self.d then return end
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(self.d[2], 1, 0.82, 0.3)
      if self.d.maybe then GameTooltip:AddLine("I can't tell yet if you know that flight path: open the flight map once.", 1, 1, 1, true) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    rows[i] = r
  end
  function rows:At(x, y) for i, r in ipairs(self) do r:ClearAllPoints(); r:SetPoint("TOPLEFT", x, y - (i - 1) * 17) end end
  function rows:Fill(t)
    local way = P.Way(t)
    for i, r in ipairs(self) do
      local w = way[i]
      r.d = w; r:SetShown(w ~= nil)
      if w then r.icon:SetTexture(w[1]); r.text:SetText(w[2] .. (w.maybe and " |cffb39e7d(?)|r" or "")); r.far:SetText(w[3]) end
    end
    return math.min(#way, #self)
  end
  return rows
end
function P.Tip(owner, s, anchor)
  GameTooltip:SetOwner(owner, anchor or "ANCHOR_LEFT")
  GameTooltip:AddLine(s.name .. (s.level and ("  (" .. s.level .. ")") or ""), 1, 0.82, 0.3)
  local r = rec(s.id)
  if r and r.t then GameTooltip:AddLine(r.t, 1, 1, 1, true) end
  if s.phase ~= "done" and s.phase ~= "closed" then
    local chain = P.Chain(s.id)
    if #chain > 1 then
      GameTooltip:AddLine(" "); GameTooltip:AddLine("Quests before it", 0.9, 0.79, 0.55)
      for i, id in ipairs(chain) do
        if id ~= s.id and i <= 12 then GameTooltip:AddDoubleLine((rec(id) or {}).n or id, inLog(id) and "in your log" or "to do", 1, 1, 1, 0.8, 0.8, 0.6) end
      end
    end
    for _, t in ipairs(s.tasks) do GameTooltip:AddLine("- " .. t.text, 1, 0.83, 0.42, true) end
    for _, t in ipairs(s.inside) do GameTooltip:AddLine("- inside: " .. t, 0.45, 0.9, 0.55, true) end
  end
  local e = r and r.e
  if e and s.phase ~= "done" then GameTooltip:AddLine(("Hand in to %s%s"):format(e[1], e.in_ and " (inside)" or e[2][1] and (", " .. (Nav.MapName({ map = e[2][1][1] }) or "")) or ""), 0.7, 0.7, 0.7) end
end

local W, MAX = 290, 12
local function build()
  local kit = GL.UI.kit
  local C, text, box, button, tex = kit.C, kit.text, kit.box, kit.button, kit.tex
  local f = box(UIParent, W, 200, "window")
  P.frame = f
  _G.GildedLedgerPrepFrame = f
  f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local a, _, b, x, y = self:GetPoint(1); GL.db.prepPos = { a, b, x, y } end)
  local pos = GL.db.prepPos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("RIGHT", UIParent, "RIGHT", -40, 60) end
  f.title = text(f, 15, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.title:SetPoint("TOPLEFT", 12, -10); f.title:SetWidth(W - 84)
  f.close = button(f, "X", 20, 20, function() P.Stop() end); f.close:SetPoint("TOPRIGHT", -8, -8)
  f.fold = button(f, "-", 20, 20, function() P:Data().folded = not P:Data().folded; P.Paint() end); f.fold:SetPoint("RIGHT", f.close, "LEFT", -4, 0)
  f.sub = text(f, 11, C.muted); f.sub:SetPoint("TOPLEFT", 12, -30); f.sub:SetWidth(W - 24)
  f.track = tex(f, { 0, 0, 0, 0.5 }); f.track:SetPoint("TOPLEFT", 12, -46); f.track:SetSize(W - 24, 4)
  f.bar = tex(f, C.gold, "OVERLAY"); f.bar:SetPoint("TOPLEFT", 12, -46); f.bar:SetSize(1, 4)
  -- the next thing to do
  local n = box(f, W - 16, 58, "card", "Button"); n:SetPoint("TOPLEFT", 8, -56)
  f.next = n
  n.icon = n:CreateTexture(nil, "ARTWORK"); n.icon:SetSize(24, 24); n.icon:SetPoint("LEFT", 8, 0)
  n.text = text(n, 12, C.text); n.text:SetPoint("TOPLEFT", 40, -7); n.text:SetWidth(W - 66); n.text:SetWordWrap(true)
  n.where = text(n, 10, C.gold); n.where:SetPoint("BOTTOMLEFT", 40, 6); n.where:SetWidth(W - 66)
  n:SetScript("OnClick", function() local t = P.next; if t and t.target then Nav.ShowOnMap(t.target, t.text) end end)
  n:SetScript("OnEnter", function(self)
    local t = P.next
    if not t then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine("Next", 1, 0.82, 0.3); GameTooltip:AddLine(t.text, 1, 1, 1, true)
    if t.sub then GameTooltip:AddLine(t.sub, 0.8, 0.8, 0.8, true) end
    GameTooltip:AddLine("Click: show it on the world map.", 0.6, 0.6, 0.6); GameTooltip:Show()
  end)
  n:SetScript("OnLeave", function() GameTooltip:Hide() end)
  f.way = P.WayRows(f, W - 28, 8); f.way:At(14, -120)
  f.lines = {}
  for i = 1, MAX do
    local r = CreateFrame("Button", nil, f); r:SetSize(W - 16, 30); r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.hi = tex(r, { 1, 0.85, 0.4, 0.10 }, "BACKGROUND"); r.hi:SetAllPoints(); r.hi:Hide()
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(16, 16); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12); r.name:SetPoint("TOPLEFT", 28, -2); r.name:SetWidth(W - 50)
    r.info = text(r, 10, C.muted); r.info:SetPoint("BOTTOMLEFT", 28, 3); r.info:SetWidth(W - 50)
    r:SetScript("OnClick", function(self, mouse)
      if mouse == "RightButton" then P.Skip(self.s.id, true); GL:Print(("%s left out. Tick it again under Dungeons > Quests."):format(self.s.name)) return end
      if self.s.phase == "before" or self.s.phase == "after" then P.Pick(self.s.id) end
    end)
    r:SetScript("OnEnter", function(self)
      self.hi:Show(); P.Tip(self, self.s)
      GameTooltip:AddLine("Click: the arrow goes to this one first (again: the nearest).  Right-click: leave it out.", 0.6, 0.6, 0.6, true); GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function(self) self.hi:SetShown(P.pick == self.s.id); GameTooltip:Hide() end)
    f.lines[i] = r
  end
  f.more = text(f, 10, C.muted); f.more:SetWidth(W - 24)
end
function P.PaintNext()
  local f, t = P.frame, P.next
  if not f then return end
  local n = f.next
  n.icon:SetTexture(t and P.ICON[t.kind] or P.ICON.done)
  n.text:SetText(t and t.text or "Nothing left to do for now")
  local where = t and P.Where(t) or ""
  if t and t.kind == "inside" then where = t.sub or "" end
  local lines = f.way:Fill(t)
  f.wayHigh = lines > 0 and lines * 17 + 8 or 0
  n.where:SetText(where .. (t and (t.also or 0) > 0 and ("  |cff73e68c+%d here|r"):format(t.also) or ""))
end
function P.Headline(plan)
  local n = plan.n
  if P.InIt(plan.dungeon) then return ("Inside: %d quest%s to finish"):format(n.inside, n.inside == 1 and "" or "s") end
  if n.before > 0 then return ("Before you go in: %d of %d ready"):format(n.inside + n.after + n.done, plan.total - n.level) end
  if n.after > 0 then return ("%d to hand in%s"):format(n.after, n.inside > 0 and (", %d left inside"):format(n.inside) or "") end
  if n.inside > 0 then return "|cff73e68cReady! Go in and finish them.|r" end
  return n.level > 0 and ("%d for a higher level"):format(n.level) or "All done"
end
function P.Paint()
  local on = GL.db and P.Active() and P.plan and GL.settings.prepWindow ~= false
  if not on then if P.frame then P.frame:Hide() end return end
  if not P.frame then build() end
  local f, plan, folded = P.frame, P.plan, P:Data().folded
  f.title:SetText(plan.dungeon.name); f.fold.label:SetText(folded and "+" or "-")
  f.sub:SetText(P.Headline(plan))
  local n = plan.n
  local part = (n.inside + n.after + n.done) / math.max(1, plan.total - n.level)
  f.bar:SetWidth(math.max(1, (W - 24) * math.min(1, part)))
  P.PaintNext()
  local y, i, rest = -120 - (f.wayHigh or 0), 0, 0
  if not folded then
    for _, s in ipairs(plan.rows) do
      if s.phase ~= "done" and s.phase ~= "closed" and s.phase ~= "skip" then
        if i < MAX then
          i = i + 1
          local r = f.lines[i]
          local pic, line = P.Line(s)
          r.s = s
          r.icon:SetTexture(pic); r.name:SetText(("|c%s%s|r"):format(P.COLOR[s.phase], s.name)); r.info:SetText(line)
          r.hi:SetShown(P.pick == s.id)
          r:ClearAllPoints(); r:SetPoint("TOPLEFT", 8, y); r:Show(); y = y - 31
        else rest = rest + 1 end
      end
    end
  end
  for k = i + 1, MAX do f.lines[k]:Hide() end
  local bits = {}
  if rest > 0 then bits[#bits + 1] = ("+%d more"):format(rest) end
  if n.done > 0 then bits[#bits + 1] = ("%d done"):format(n.done) end
  if n.skip > 0 then bits[#bits + 1] = ("%d left out"):format(n.skip) end
  f.more:SetText(folded and "" or table.concat(bits, "  -  ")); f.more:ClearAllPoints(); f.more:SetPoint("TOPLEFT", 14, y - 3)
  if #bits > 0 and not folded then y = y - 18 end
  f:SetHeight(-y + 6)
  f:Show()
end
GL:On("PREP_CHANGED", function() P.Paint(); if GL.Arrow then GL.Arrow:Refresh() end end)
GL:On("READY", function() C_Timer.After(6, function() if GL.db and P.Active() then P:Changed(true) end end) end)
function P.Slash()
  if P.Active() then GL.settings.prepWindow = not (P.frame and P.frame:IsShown()); P:Changed(true)
  else GL.UI:Show("dungeons"); GL:Print("Pick a dungeon and press Get ready.") end
end
