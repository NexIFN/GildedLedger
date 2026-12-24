-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Class quests: every quest chain for a class, read from Questie's database in the game (nothing copied), linked
-- into chains by their "comes after" and "leads to" fields. For your own character it knows what's done (the game's
-- completed-quest flags; a step you skipped counts as done once a later one is), what's in your log and what you
-- can pick up, and moves on by itself: accept, finish or turn in a quest and the next step, the tracker and the
-- arrow follow. Chains you reach the level for are tracked by themselves (unless you untrack them).
local _, GL = ...
local CQ = { built = {}, state = {}, progress = {}, chains = {} }
GL.ClassQuests = CQ
local Src, Guide = GL.GearSources, GL.Guide
GL.defaults.classQuestAuto = true     -- track chains by themselves once you reach their level
GL.defaults.classQuestTracker = true  -- the small on-screen window
GL.defaults.classQuestChat = true     -- a line in chat when a step is done

CQ.CLASSES = {
  { id = 1, key = "WARRIOR", name = "Warrior" }, { id = 2, key = "PALADIN", name = "Paladin" },
  { id = 3, key = "HUNTER", name = "Hunter" }, { id = 4, key = "ROGUE", name = "Rogue" },
  { id = 5, key = "PRIEST", name = "Priest" }, { id = 7, key = "SHAMAN", name = "Shaman" },
  { id = 8, key = "MAGE", name = "Mage" }, { id = 9, key = "WARLOCK", name = "Warlock" },
  { id = 11, key = "DRUID", name = "Druid" },
}
function CQ.MyClass() return UnitClass and select(3, UnitClass("player")) or nil end
function CQ.MyRace() return UnitRace and select(3, UnitRace("player")) or nil end
function CQ.ClassName(id) for _, c in ipairs(CQ.CLASSES) do if c.id == id then return c.name end end return "?" end

local get = function(kind, id, key) return Src.Get(kind, id, key) end
local hasBit = Src.HasBit
local function bits(mask)
  local n = 0
  for i = 0, 11 do if math.floor(mask / 2 ^ i) % 2 == 1 then n = n + 1 end end
  return n
end
-- placeholder and removed quests in the database
local function junkName(n)
  return n:find("UNUSED", 1, true) or n:find("DEPRECATED", 1, true) or n:find("zzOLD", 1, true) or n:find("[TEST]", 1, true)
    or n:find("^%s*[%[<]") or n:find("NYI", 1, true) or n:find("REUSE", 1, true)
end
local function list(v)
  if type(v) == "number" then return { v } end
  return type(v) == "table" and v or {}
end

-- ---------------------------------------------------------------- the built-in list (Data\ClassQuests.lua, from OneForAll)
-- the main milestones of each class with their quests, givers and places: used without Questie, and to name chains
local function classKey(id) for _, c in ipairs(CQ.CLASSES) do if c.id == id then return c.key end end end
local function parseBuiltin(id, s)
  local f = {}
  for v in (tostring(s) .. "|"):gmatch("([^|]*)|") do f[#f + 1] = v end
  local q = { id = id, name = f[1], req = tonumber(f[2]) or 1, races = tonumber(f[3]) or 0, pre = {}, all = {}, builtin = true,
              giver = f[6] ~= "" and f[6] or nil }
  q.level = q.req
  for v in (f[4] or ""):gmatch("%d+") do q.pre[#q.pre + 1] = tonumber(v) end
  for v in (f[5] or ""):gmatch("%d+") do q.all[#q.all + 1] = tonumber(v) end
  q.points = {}
  if tonumber(f[7]) then q.points[1] = { map = tonumber(f[7]), x = (tonumber(f[8]) or 0) / 100, y = (tonumber(f[9]) or 0) / 100, label = q.giver } end
  for other in (f[10] or ""):gmatch("[^~]+") do
    local n, m, x, y = other:match("^(.-);(%d+);([%d%.]+);([%d%.]+)$")
    if m then q.points[#q.points + 1] = { map = tonumber(m), x = tonumber(x) / 100, y = tonumber(y) / 100, label = n } end
  end
  return q
end
-- quest id -> { name, level, icon } of its milestone, per class
function CQ.Milestones(classId)
  CQ.milestoneOf = CQ.milestoneOf or {}
  if CQ.milestoneOf[classId] then return CQ.milestoneOf[classId] end
  local out = {}
  local data = GL.CLASS_QUESTS
  for _, m in ipairs(data and data.milestones[classKey(classId) or ""] or {}) do
    for v in m[4]:gmatch("%d+") do out[tonumber(v)] = { name = m[1], level = m[2], icon = "Interface\\Icons\\" .. m[3] } end
  end
  CQ.milestoneOf[classId] = out
  return out
end
function CQ.Builtin(classId)
  local out = {}
  local data = GL.CLASS_QUESTS
  for id in pairs(CQ.Milestones(classId)) do
    local s = data and data.quests[id]
    if s then out[id] = parseBuiltin(id, s) end
  end
  return out
end

-- ---------------------------------------------------------------- reading Questie
-- every quest for one class: { [id] = { id, name, level, req, races, pre (any one of), all (all of), nxt } }
function CQ.Build(classId)
  classId = classId or CQ.MyClass()
  if not classId then return end
  if CQ.state[classId] == "building" or CQ.state[classId] == "ready" then return end
  if not Src:Available() then
    -- no Questie: the built-in milestones
    CQ.built[classId], CQ.source = CQ.Builtin(classId), "builtin"
    CQ.chains = {}
    CQ.state[classId] = "ready"
    GL:Fire("CLASSQUESTS_READY", classId)
    CQ:Changed()
    return
  end
  CQ.state[classId] = "building"
  GL.Run("classquests" .. classId, function()
    local L = Src.Lib()
    local ok, ids = pcall(L.Quest and L.Quest.GetAllIds or error, true)
    if not ok or type(ids) ~= "table" then
      ids = {}
      for i = 1, 40000 do ids[i] = i end -- no list: look at every quest number
    end
    local total, seen = 0, 0
    for _ in pairs(ids) do total = total + 1 end
    local out = {}
    for k, v in pairs(ids) do
      seen = seen + 1
      if seen % 200 == 0 then CQ.progress[classId] = seen / math.max(1, total) end
      GL.Yield()
      local id = type(v) == "number" and v or k
      local mask = get("Quest", id, "requiredClasses")
      if type(mask) == "number" and mask > 0 and hasBit(mask, classId) and bits(mask) <= 3 then
        local name = get("Quest", id, "name")
        if type(name) == "string" and not junkName(name) then
          out[id] = { id = id, name = name, level = get("Quest", id, "questLevel"), req = get("Quest", id, "requiredLevel"),
                      races = get("Quest", id, "requiredRaces"), pre = list(get("Quest", id, "preQuestSingle")),
                      all = list(get("Quest", id, "preQuestGroup")), nxt = get("Quest", id, "nextQuestInChain") }
        end
      end
    end
    -- the built-in milestones Questie doesn't have
    for id, q in pairs(CQ.Builtin(classId)) do
      if out[id] then out[id].points = q.points; out[id].giver = q.giver else out[id] = q end
    end
    CQ.built[classId], CQ.source = out, "questie"
    CQ.chains = {}
    CQ.state[classId] = "ready"
    GL:Fire("CLASSQUESTS_READY", classId)
    CQ:Changed()
  end)
end

-- ---------------------------------------------------------------- chains
-- the quests for a class (and race: your own version of race-only steps), grouped into chains in the order to do them
function CQ.Chains(classId, raceId)
  local key = classId .. ":" .. tostring(raceId or "all")
  if CQ.chains[key] then return CQ.chains[key] end
  local all = CQ.built[classId]
  if not all then return nil end
  local S = {}
  for id, q in pairs(all) do if not raceId or hasBit(q.races, raceId) then S[id] = q end end
  -- links inside the set: before[q] = { any = {...}, all = {...} }
  local parent = {}
  local function find(x) while parent[x] ~= x do parent[x] = parent[parent[x]]; x = parent[x] end return x end
  local function union(a, b) parent[find(a)] = find(b) end
  for id in pairs(S) do parent[id] = id end
  local before, after = {}, {}
  for id in pairs(S) do before[id] = { any = {}, all = {} }; after[id] = {} end
  local function link(p, q, kind)
    if not S[p] or not S[q] or p == q then return end
    for _, v in ipairs(before[q][kind]) do if v == p then return end end
    table.insert(before[q][kind], p); table.insert(after[p], q); union(p, q)
  end
  for id, q in pairs(S) do
    for _, p in ipairs(q.pre) do link(p, id, "any") end
    for _, p in ipairs(q.all) do link(p, id, "all") end
    if q.nxt and S[q.nxt] then
      local known
      for _, v in ipairs(before[q.nxt].any) do if v == id then known = true end end
      for _, v in ipairs(before[q.nxt].all) do if v == id then known = true end end
      if not known then link(id, q.nxt, "any") end
    end
  end
  -- quests of one milestone are one chain, even when the data doesn't link them (lead-ins from other givers)
  local firstOf = {}
  for id in pairs(S) do
    local m = CQ.Milestones(classId)[id]
    if m then if firstOf[m.name] then union(id, firstOf[m.name]) else firstOf[m.name] = id end end
  end
  local groups = {}
  for id in pairs(S) do local r = find(id); groups[r] = groups[r] or {}; table.insert(groups[r], id) end
  local out = {}
  local function lv(id) local q = S[id]; return (q.req or q.level or 0), (q.level or 0), id end
  for _, ids in pairs(groups) do
    -- in order: a quest after everything it needs; ties by level, then id
    local need, order, ready = {}, {}, {}
    for _, id in ipairs(ids) do need[id] = #before[id].any + #before[id].all; if need[id] == 0 then ready[#ready + 1] = id end end
    local function cmp(a, b)
      local ra, la = lv(a); local rb, lb = lv(b)
      if ra ~= rb then return ra < rb end
      if la ~= lb then return la < lb end
      return a < b
    end
    while #ready > 0 do
      table.sort(ready, cmp)
      local id = table.remove(ready, 1)
      order[#order + 1] = id
      for _, n in ipairs(after[id]) do
        need[n] = need[n] - 1
        if need[n] == 0 then ready[#ready + 1] = n end
      end
    end
    if #order < #ids then -- a loop in the data: put the rest at the end
      local placed = {}
      for _, id in ipairs(order) do placed[id] = true end
      local rest = {}
      for _, id in ipairs(ids) do if not placed[id] then rest[#rest + 1] = id end end
      table.sort(rest, cmp)
      for _, id in ipairs(rest) do order[#order + 1] = id end
    end
    -- the final quests: the deepest ones nothing else in the chain follows (lead-ins from other givers aren't)
    local depth, deepest = {}, 0
    for _, id in ipairs(order) do
      local dd = 0
      for _, p in ipairs(before[id].any) do dd = math.max(dd, (depth[p] or 0) + 1) end
      for _, p in ipairs(before[id].all) do dd = math.max(dd, (depth[p] or 0) + 1) end
      depth[id] = dd; deepest = math.max(deepest, dd)
    end
    local finals = {}
    local side = {}
    for _, id in ipairs(order) do
      if #after[id] == 0 and depth[id] == deepest then finals[#finals + 1] = id
      elseif #after[id] == 0 then side[id] = true end -- another way in: not needed once you're on the chain
    end
    local lo, hi = 99, 0
    for _, id in ipairs(order) do
      local r, l = lv(id)
      local v = (r > 0 and r) or l
      if v > 0 then lo = math.min(lo, v); hi = math.max(hi, l > 0 and l or v) end
    end
    local first, last = S[order[1]], S[order[#order]]
    -- named after its milestone when it has one (Summon Voidwalker, Whirlwind Axe ...)
    local ms, votes = CQ.Milestones(classId), {}
    local mname, micon, best = nil, nil, 0
    for _, id in ipairs(order) do
      local m = ms[id]
      if m then votes[m.name] = (votes[m.name] or 0) + 1; if votes[m.name] > best then best, mname, micon = votes[m.name], m.name, m.icon end end
    end
    local key = order[1]
    for _, id in ipairs(order) do if id < key then key = id end end
    out[#out + 1] = { key = key, class = classId, quests = order, q = S, before = before, title = mname or last.name, icon = micon,
                      milestone = mname ~= nil, finals = finals, side = side,
                      first = first.name, min = lo < 99 and lo or 1, max = hi > 0 and hi or lo }
  end
  table.sort(out, function(a, b) if a.min ~= b.min then return a.min < b.min end return a.title < b.title end)
  for _, c in ipairs(out) do CQ.byKey = CQ.byKey or {}; CQ.byKey[c.key] = c end
  CQ.chains[key] = out
  return out
end
function CQ.Mine()
  local c = CQ.MyClass()
  if not c then return nil end
  if not CQ.built[c] then CQ.Build(c); return nil end
  return CQ.Chains(c, CQ.MyRace())
end
function CQ.Find(key)
  local mine = CQ.Mine()
  for _, c in ipairs(mine or {}) do if c.key == key then return c end end
end

-- ---------------------------------------------------------------- where you are in a chain
-- done[q]: finished, or a later quest needing it is; returns a status table
function CQ.Status(chain)
  local mine = chain.class == CQ.MyClass()
  local done, inLog = {}, {}
  for _, id in ipairs(chain.quests) do
    done[id] = mine and Guide.Completed(id) or false
    inLog[id] = mine and Guide.InLog(id) or false
  end
  -- a later step done means the earlier ones are behind you (breadcrumbs, alternatives you didn't take)
  for i = #chain.quests, 1, -1 do
    local id = chain.quests[i]
    if done[id] or inLog[id] then
      local b = chain.before[id]
      for _, p in ipairs(b.all) do done[p] = true end
      for _, p in ipairs(b.any) do done[p] = true end
    end
  end
  -- a final quest done: the whole chain is behind you, lead-ins you didn't take included
  for _, id in ipairs(chain.finals or {}) do
    if done[id] then for _, q in ipairs(chain.quests) do done[q] = true end; break end
  end
  local level = UnitLevel and UnitLevel("player") or 1
  local function open(id)
    local b = chain.before[id]
    for _, p in ipairs(b.all) do if not done[p] then return false end end
    if #b.any > 0 then
      local any
      for _, p in ipairs(b.any) do if done[p] then any = true end end
      if not any then return false end
    end
    return true
  end
  local n, current, waiting = 0, nil, nil
  for _, id in ipairs(chain.quests) do if done[id] then n = n + 1 end end
  -- once you're on the chain, the other ways in drop out
  local skip, total = {}, #chain.quests
  local anyLog = false
  for _, v in pairs(inLog) do if v then anyLog = true end end
  if n > 0 or anyLog then
    for id in pairs(chain.side or {}) do if not done[id] and not inLog[id] then skip[id] = true; total = total - 1 end end
  end
  -- what to do now: a quest in your log first, then one you can pick up, then the next one at all
  for _, id in ipairs(chain.quests) do if not done[id] and inLog[id] then current = id; break end end
  if not current then
    for _, id in ipairs(chain.quests) do
      if not done[id] and not skip[id] and open(id) then
        local q = chain.q[id]
        if (q.req or 0) <= level then current = id; break end
        waiting = waiting or id
      end
    end
  end
  current = current or waiting
  local st
  if n >= total then st = "done"
  elseif current and inLog[current] then st = "active"
  elseif current and (chain.q[current].req or 0) > level then st = "later"
  elseif n > 0 then st = "active"
  else st = "ready" end
  return { done = done, inLog = inLog, count = n, total = total, skip = skip, current = current, state = st,
           needLevel = current and chain.q[current].req or nil }
end

local function title(q) return q.name .. ((q.level or 0) > 0 and (" (" .. q.level .. ")") or "") end
-- steps from the built-in list and your quest log, for quests Questie doesn't know (or without Questie)
function CQ.SimpleSteps(q, st, steps)
  local level = UnitLevel and UnitLevel("player") or 1
  if not st.inLog[q.id] then
    local p = q.points and q.points[1]
    local zone = p and GL.Nav.MapName(p)
    steps[#steps + 1] = { text = "Pick up " .. title(q) .. (q.giver and (" from " .. q.giver) or ""), sub = zone and ("in " .. zone) or nil,
      points = q.points, quest = q.id, warn = (q.req or 0) > level and ("Needs level " .. q.req) or nil }
    return
  end
  if not Guide.ReadyToTurnIn(q.id) then
    local L = C_QuestLog
    local list = L and L.GetQuestObjectives and L.GetQuestObjectives(q.id) or {}
    for _, o in ipairs(list) do
      steps[#steps + 1] = { text = o.text or "Objective", done = o.finished or false, quest = q.id }
    end
    if #list == 0 then steps[#steps + 1] = { text = "Do " .. title(q), sub = "See your quest log.", quest = q.id } end
    return
  end
  steps[#steps + 1] = { text = "Turn in " .. title(q), sub = "Your quest log says who to.", quest = q.id }
end
-- every step of a chain: done ones, the quest to do now in detail (pick up / objectives / turn in), then the rest
function CQ.Steps(chain, st)
  st = st or CQ.Status(chain)
  local steps = {}
  local mine = chain.class == CQ.MyClass()
  for _, id in ipairs(chain.quests) do
    local q = chain.q[id]
    if st.skip and st.skip[id] then -- another way in you didn't need
    elseif st.done[id] then
      steps[#steps + 1] = { text = title(q), done = true, quest = id }
    elseif mine and (id == st.current or st.inLog[id]) and not (Src:Available() and Src.Get("Quest", id, "name")) then
      CQ.SimpleSteps(q, st, steps)
    elseif mine and (id == st.current or st.inLog[id]) then
      local before = #steps
      Guide.QuestSteps(id, steps)
      for j = before + 1, #steps do steps[j].quest = id end
      if #steps == before then steps[#steps + 1] = { text = title(q), quest = id } end
    else
      local level = UnitLevel and UnitLevel("player") or 1
      steps[#steps + 1] = { text = "Then: " .. title(q), later = true, quest = id,
        warn = mine and (q.req or 0) > level and ("level " .. q.req) or nil }
    end
  end
  local now
  for i, s in ipairs(steps) do if not s.done and not s.later then now = i; break end end
  if now then steps[now].current = true end
  return steps, now
end

-- ---------------------------------------------------------------- what you track
function CQ:Data()
  GL.db.classQuests = GL.db.classQuests or {}
  return (GL.MyEntry(GL.db.classQuests, function() return { tracked = {}, untracked = {}, last = {}, finished = {} } end))
end
function CQ:IsTracked(key) return self:Data().tracked[key] == true end
function CQ:Track(key, on)
  local d = self:Data()
  if on == nil then on = not d.tracked[key] end
  d.tracked[key] = on and true or nil
  d.untracked[key] = (not on) and true or nil
  if not on and d.follow == key then d.follow = nil end
  self:Changed(true)
end
function CQ:Follow(key)
  local d = self:Data()
  d.follow = key
  if key then d.tracked[key] = true; d.untracked[key] = nil end
  GL.db.arrowFollow = key and "quest" or GL.db.arrowFollow
  if key and GL.settings.arrow == false then GL.settings.arrow = true end
  self:Changed(true)
end
-- the chains you track, with their status, by level
function CQ:Tracked()
  local d = self:Data()
  local out = {}
  for _, c in ipairs(CQ.Mine() or {}) do
    if d.tracked[c.key] then
      local st = CQ.Status(c)
      out[#out + 1] = { chain = c, status = st }
    end
  end
  table.sort(out, function(a, b)
    local la, lb = a.status.needLevel or a.chain.min, b.status.needLevel or b.chain.min
    if la ~= lb then return la < lb end
    return a.chain.title < b.chain.title
  end)
  return out
end
function CQ:Followed()
  local d = self:Data()
  if not d.follow then return nil end
  return CQ.Find(d.follow)
end
-- for the arrow: { name, link } and the step to do now
function CQ:ArrowTarget()
  local c = self:Followed()
  if not c then return nil end
  local steps, now = CQ.Steps(c)
  local step = now and steps[now]
  if not step then return nil end
  return { name = c.title, link = "|cffe6c98c" .. c.title .. "|r", classQuest = c.key }, step.text, step
end

-- ---------------------------------------------------------------- moving on by itself
local function say(text)
  if GL.settings.classQuestChat ~= false then GL:Print(text) end
end
function CQ:Update()
  if not GL.db then return end
  local mine = CQ.Mine()
  if not mine then return end
  local d = self:Data()
  local level = UnitLevel and UnitLevel("player") or 1
  for _, c in ipairs(mine) do
    local st = CQ.Status(c)
    local k = c.key
    -- chains you reach the level for are tracked by themselves; finished ones leave the tracker
    if st.state == "done" then
      if d.tracked[k] and not d.finished[k] then
        d.finished[k] = time()
        if d.last[k] then
          say(("Class quest chain done: %s."):format(c.title))
          if GL.Art and GL.Art.sound then GL.Art.sound("done") end
        end
      end
      d.tracked[k] = nil
      if d.follow == k then d.follow = nil end
    else
      d.finished[k] = nil
      local startLevel = st.current and (c.q[st.current].req or c.q[st.current].level or c.min) or c.min
      if GL.settings.classQuestAuto ~= false and not d.untracked[k] and not d.tracked[k] and (startLevel <= level or st.count > 0) then
        d.tracked[k] = true
      end
      -- a step behind you: say what's next
      local was = d.last[k]
      if was and st.current ~= was and st.done[was] and d.tracked[k] then
        local steps, now = CQ.Steps(c, st)
        local s = now and steps[now]
        say(("Class quest: %s done. Next: %s%s"):format(c.q[was] and c.q[was].name or "step",
          s and s.text or "-", s and s.sub and (" (" .. s.sub .. ")") or ""))
      end
    end
    d.last[k] = st.current
  end
  -- the arrow follows a chain you track: the one you picked, else the lowest one when the last finishes
  if d.follow and not d.tracked[d.follow] then d.follow = nil end
  if not d.follow and GL.db.arrowFollow == "quest" then
    local t = self:Tracked()[1]
    if t then d.follow = t.chain.key end
  end
end
function CQ:Changed(now)
  local function go()
    self.pending = nil
    local ok, err = pcall(self.Update, self)
    if not ok and GL.LogError then GL.LogError("class quests: " .. tostring(err)) end
    GL:Fire("CLASSQUESTS_CHANGED")
  end
  if now then go(); return end
  if self.pending then return end
  self.pending = true
  C_Timer.After(0.5, go)
end
for _, event in ipairs({ "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "PLAYER_LEVEL_UP" }) do
  GL:On(event, function() if GL.db and CQ.built[CQ.MyClass() or 0] then CQ:Changed() end end)
end
-- the game marks a quest done a moment after you turn it in
GL:On("QUEST_TURNED_IN", function() CQ:Changed(); C_Timer.After(1.5, function() CQ:Changed() end) end)
GL:On("READY", function()
  C_Timer.After(6, function() if Src:Available() then CQ.Build(CQ.MyClass()) end end)
end)
GL:On("GEAR_SOURCES_READY", function() if not CQ.state[CQ.MyClass() or 0] then CQ.Build(CQ.MyClass()) end end)
