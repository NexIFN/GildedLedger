-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Step by step: how to get one item from one of its sources. Quest rewards follow the whole chain (pick up,
-- objectives, turn in) using your quest log; drops and vendors point to the nearest spawn; dungeon bosses to
-- the entrance. Locations come from Questie's database when it is installed.
local _, GL = ...
local Guide = {}
GL.Guide = Guide
local Nav = GL.Nav

local function get(kind, id, key) local Src = GL.GearSources; return Src and Src.Get(kind, id, key) end

function Guide.Completed(q)
  local Q = C_QuestLog or {}
  if Q.IsQuestFlaggedCompleted then return Q.IsQuestFlaggedCompleted(q) == true end
  return IsQuestFlaggedCompleted and IsQuestFlaggedCompleted(q) == true or false
end
function Guide.InLog(q)
  local Q = C_QuestLog or {}
  local i = (Q.GetLogIndexForQuestID and Q.GetLogIndexForQuestID(q)) or (GetQuestLogIndexByID and GetQuestLogIndexByID(q))
  return (i or 0) > 0
end
function Guide.ReadyToTurnIn(q)
  local Q = C_QuestLog or {}
  if Q.IsComplete then return Q.IsComplete(q) == true end
  return IsQuestComplete and IsQuestComplete(q) == true or false
end

local function hasBit(mask, n)
  if not mask or mask == 0 or not n then return true end
  local v = 2 ^ (n - 1)
  return math.floor(mask / v) % 2 == 1
end
-- quests your race and class can take
function Guide.ForMe(q)
  if not get("Quest", q, "name") then return false end
  local race = UnitRace and select(3, UnitRace("player"))
  local class = UnitClass and select(3, UnitClass("player"))
  return hasBit(get("Quest", q, "requiredRaces"), race) and hasBit(get("Quest", q, "requiredClasses"), class)
end

-- the quests to do, oldest first, ending with q
function Guide.Chain(q)
  local out, seen = {}, {}
  local function walk(id, depth)
    if seen[id] or depth > 15 then return end
    seen[id] = true
    if not Guide.Completed(id) then
      for _, p in ipairs(get("Quest", id, "preQuestGroup") or {}) do if Guide.ForMe(p) then walk(p, depth + 1) end end
      local single = get("Quest", id, "preQuestSingle")
      if type(single) == "table" and #single > 0 then
        local done
        for _, p in ipairs(single) do if Guide.Completed(p) then done = p; break end end
        if done then walk(done, depth + 1) -- shown as done, so you see how far along the chain you are
        else
          for _, p in ipairs(single) do if Guide.ForMe(p) then walk(p, depth + 1); break end end
        end
      end
    end
    out[#out + 1] = id
  end
  walk(q, 0)
  return out
end

local function npcName(id)
  local n = GL.GearSources.Npc(id)
  return n and n.name or ("NPC " .. id)
end
local function objectName(id) return get("Object", id, "name") or "an object" end

-- points for a {npcs, objects, items} list (quest starters and finishers)
local function people(list, label)
  local pts, names = {}, {}
  if type(list) ~= "table" then return pts, names end
  for _, id in ipairs(list[1] or {}) do
    names[#names + 1] = npcName(id)
    for _, p in ipairs(Nav.Points("npc", id, label)) do pts[#pts + 1] = p end
  end
  for _, id in ipairs(list[2] or {}) do
    names[#names + 1] = objectName(id)
    for _, p in ipairs(Nav.Points("object", id, label)) do pts[#pts + 1] = p end
  end
  return pts, names
end

-- where an item for a quest objective comes from
local function itemPoints(item, label)
  local pts = {}
  for i, id in ipairs(get("Item", item, "npcDrops") or {}) do
    for _, p in ipairs(Nav.Points("npc", id, label)) do pts[#pts + 1] = p end
    if i >= 8 then break end
  end
  for i, id in ipairs(get("Item", item, "objectDrops") or {}) do
    for _, p in ipairs(Nav.Points("object", id, label)) do pts[#pts + 1] = p end
    if i >= 8 then break end
  end
  return pts
end

local function zoneOf(points)
  local p = points and points[1]
  if not p then return nil end
  if p.dungeon then return Nav.DungeonName(p.dungeon) end
  return Nav.MapName(p)
end

-- progress lines from the quest log, matched to an objective by name
local function progress(q, name)
  local Q = C_QuestLog or {}
  if not (Q.GetQuestObjectives and name) then return nil end
  local list = Q.GetQuestObjectives(q)
  for _, o in ipairs(list or {}) do
    if o.text and o.text:find(name, 1, true) then return o end
  end
end

local function questSteps(q, steps, item, final)
  local name = get("Quest", q, "name") or ("Quest " .. q)
  local level, req = get("Quest", q, "questLevel"), get("Quest", q, "requiredLevel")
  local title = name .. (level and level > 0 and (" (" .. level .. ")") or "")
  if Guide.Completed(q) then
    steps[#steps + 1] = { text = "Done: " .. title, done = true }
    return
  end
  if not Guide.InLog(q) then
    local starts = get("Quest", q, "startedBy")
    local pts, names = people(starts, name)
    local by = #names > 0 and (" from " .. names[1]) or ""
    if type(starts) == "table" and starts[3] and starts[3][1] and #names == 0 then
      local it = starts[3][1]
      by = " by using " .. (get("Item", it, "name") or GL.ItemName(it))
      pts = itemPoints(it, name)
    end
    local myLevel = UnitLevel and UnitLevel("player") or 60
    local zone = zoneOf(pts)
    steps[#steps + 1] = { text = "Pick up " .. title .. by, sub = (zone and ("in " .. zone) or nil),
      warn = req and req > myLevel and ("Needs level " .. req) or nil, points = pts, quest = q }
    return
  end
  if not Guide.ReadyToTurnIn(q) then
    local obj = get("Quest", q, "objectives") or {}
    local added = 0
    local function add(verb, label, pts, count)
      local o = progress(q, label)
      added = added + 1
      steps[#steps + 1] = { text = verb .. " " .. label .. (o and o.numRequired and o.numRequired > 0 and (" (%d/%d)"):format(o.numFulfilled or 0, o.numRequired) or ""),
        sub = zoneOf(pts) and ("in " .. zoneOf(pts)) or nil, done = o and o.finished or false, points = pts, quest = q }
    end
    for _, c in ipairs(obj[1] or {}) do add("Kill", npcName(c[1]), Nav.Points("npc", c[1], npcName(c[1]))) end
    for _, o in ipairs(obj[2] or {}) do add("Use", objectName(o[1]), Nav.Points("object", o[1], objectName(o[1]))) end
    for _, it in ipairs(obj[3] or {}) do
      local label = get("Item", it[1], "name") or (GL.ItemInfo(it[1])) or (type(it[2]) == "string" and it[2]) or GL.ItemName(it[1])
      add("Collect", label, itemPoints(it[1], label))
    end
    for _, k in ipairs(obj[5] or {}) do
      local pts, label = {}, k[3] or (type(k[1]) == "table" and k[1][1] and npcName(k[1][1])) or "the objective"
      for _, id in ipairs(type(k[1]) == "table" and k[1] or {}) do
        for _, p in ipairs(Nav.Points("npc", id, label)) do pts[#pts + 1] = p end
      end
      add("Complete:", label, pts)
    end
    if added == 0 then
      local text = get("Quest", q, "objectivesText")
      steps[#steps + 1] = { text = "Do " .. title, sub = type(text) == "table" and text[1] or nil, quest = q }
    end
    return
  end
  local pts, names = people(get("Quest", q, "finishedBy"), name)
  local zone = zoneOf(pts)
  steps[#steps + 1] = { text = "Turn in " .. title .. (#names > 0 and (" to " .. names[1]) or ""),
    sub = (final and ("and choose " .. item.name .. ". ") or "") .. (zone and ("In " .. zone) or ""), points = pts, quest = q }
end

-- the steps for one quest (pick up / objectives / turn in), for other features (class quests)
function Guide.QuestSteps(q, steps) steps = steps or {}; questSteps(q, steps, nil, false); return steps end

local function inDungeon(name)
  local inside = IsInInstance and IsInInstance()
  return inside and GetRealZoneText and GetRealZoneText() == name
end

-- steps for one source; also returns the index of the step to do now
function Guide:Steps(item, s)
  local steps = {}
  if not s then return steps end
  if s.kind == "Quest" and s.quest and GL.GearSources:Available() then
    local chain = Guide.Chain(s.quest)
    local current
    for i, q in ipairs(chain) do
      if current then
        local name = get("Quest", q, "name") or ("Quest " .. q)
        steps[#steps + 1] = { text = "Then: " .. name, later = true }
      else
        local before = #steps
        questSteps(q, steps, item, i == #chain)
        for j = before + 1, #steps do if not steps[j].done then current = true end end
      end
    end
    if #chain > 1 then steps.chain = #chain end
    if not current then steps[#steps + 1] = { text = "Reward collected: " .. item.name, done = true } end
  elseif s.kind == "Quest" then
    local p = GL.ItemDB and GL.ItemDB.Point(s)
    if s.first then
      steps[#steps + 1] = { text = "Start the chain: " .. s.first .. (s.giver and (" from " .. s.giver) or ""), sub = p and ("in " .. (Nav.MapName(p) or "?")) or nil, points = p and { p } or nil }
      steps[#steps + 1] = { text = ("Follow it to %s (quest %d)"):format(s.who or "?", s.chain or 2), sub = s.zone and ("in " .. s.zone) or nil }
    else
      steps[#steps + 1] = { text = "Do the quest " .. (s.who or "") .. (s.giver and (" from " .. s.giver) or ""),
        sub = p and ("in " .. (Nav.MapName(p) or "?")) or s.zone and s.zone ~= "" and ("in " .. s.zone) or nil, points = p and { p } or nil }
    end
  elseif s.kind == "Drop" and s.world then
    local lv = GL.GearSources.items and GL.GearSources.items[item.id] and GL.GearSources.items[item.id].hint
    steps[#steps + 1] = { text = "Rare world drop" .. (lv and (" from creatures around level " .. lv) or ""),
      sub = "Any creature of that level can drop it. The auction house is usually quicker." }
  elseif s.kind == "Drop" and s.npc and GL.GearSources:Available() then
    local name = npcName(s.npc)
    local pts = Nav.Points("npc", s.npc, name)
    local n = GL.GearSources.Npc(s.npc)
    local lv = n and n.min and (n.max and n.max ~= n.min and (" (level %d-%d)"):format(n.min, n.max) or (" (level %d)"):format(n.min)) or ""
    local elite = n and n.rank and n.rank > 0 and (n.rank == 1 and ", elite" or n.rank == 2 and ", rare elite" or n.rank == 3 and ", boss" or n.rank == 4 and ", rare" or "") or ""
    local dungeon = pts[1] and pts[1].dungeon and Nav.DungeonName(pts[1].dungeon)
    if dungeon then
      local here = inDungeon(dungeon)
      steps[#steps + 1] = { text = "Go to " .. dungeon, sub = pts[1] and ("Entrance in " .. (Nav.MapName(pts[1]) or "?")) or nil,
        done = here, points = pts }
      steps[#steps + 1] = { text = "Defeat " .. name .. lv .. elite .. " inside", sub = "It may take a few runs: drops are random." }
    else
      steps[#steps + 1] = { text = "Defeat " .. name .. lv .. elite, sub = zoneOf(pts) and ("in " .. zoneOf(pts)) or s.zone and ("in " .. s.zone) or nil,
        points = pts }
    end
  elseif s.kind == "Drop" then
    local p = GL.ItemDB and GL.ItemDB.Point(s)
    if s.dungeon and p then
      steps[#steps + 1] = { text = "Go to " .. s.dungeon, sub = "Entrance in " .. (Nav.MapName(p) or "?"), done = inDungeon(s.dungeon), points = { p } }
      steps[#steps + 1] = { text = "Defeat " .. (s.who or "the boss") .. " inside", sub = s.chance and ("It drops about %d%% of the time."):format(math.max(1, math.floor(s.chance + 0.5))) or "It may take a few runs: drops are random." }
    else
      steps[#steps + 1] = { text = "Loot it from " .. (s.who or "creatures"), sub = s.zone and s.zone ~= "" and ("in " .. s.zone) or nil, points = p and { p } or nil }
    end
  elseif s.kind == "Reputation" then
    steps[#steps + 1] = { text = ("Become %s with %s"):format(s.stand, s.who), sub = "Then buy it from their quartermaster." }
  elseif s.kind == "PvP" then
    steps[#steps + 1] = { text = s.rank and "Reach the PvP rank it needs" or "Earn it in battlegrounds", sub = "Then get it from a PvP vendor." }
  elseif s.kind == "Vendor" then
    local pts = s.npc and Nav.Points("npc", s.npc, s.who) or {}
    if #pts == 0 and GL.ItemDB then pts = { GL.ItemDB.Point(s) } end
    steps[#steps + 1] = { text = "Buy from " .. (s.who or "a vendor") .. (s.price and s.price > 0 and (" for " .. GL.Money(s.price, true)) or ""),
      sub = zoneOf(pts) and ("in " .. zoneOf(pts)) or (s.zone and s.zone ~= "" and ("in " .. s.zone)) or nil, points = pts }
  elseif s.kind == "Auction" then
    steps[#steps + 1] = { text = "Buy it at the auction house" .. (s.price and (" (from " .. GL.Money(s.price, true) .. " at the last scan)") or ""),
      sub = "Open the auction house and use Find in AH." }
  elseif s.kind == "Crafted" and not s.recipe then
    steps[#steps + 1] = { text = ("Have it crafted: %s%s"):format(s.prof or "?", (s.skill or 0) > 0 and (" " .. s.skill) or ""), sub = "Ask a crafter in trade chat, or look on the auction house." }
  elseif s.kind == "Crafted" and s.recipe then
    local r = s.recipe
    local cost = GL.Profit:Cost(r)
    steps[#steps + 1] = { text = "Get the materials" .. (cost and (" (about " .. GL.Money(cost, true) .. ")") or ""),
      sub = "Add to shopping list puts them on your list." , craft = r }
    steps[#steps + 1] = { text = ("Craft it with %s%s"):format(r.prof, r.skill > 0 and (" (skill " .. r.skill .. ")") or ""),
      sub = "Or ask a crafter in trade chat." }
  end
  local now
  for i, st in ipairs(steps) do if not st.done and not st.later then now = i; break end end
  if now then steps[now].current = true end
  return steps, now
end

-- a short line for the list: what to do now
function Guide:Now(item, s)
  local steps, now = self:Steps(item, s)
  local st = now and steps[now]
  return st and st.text or "Done", st, steps
end
