-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Talent planner: plan any class's 51 points, see the level each point comes at, keep a point order, import a build
-- link (talentsforever.com, wowforevertalents.com), export your own, and learn the planned points in the game.
-- The trees: WoW Forever keeps its talents in the newer trait system, which can show any class's trees in a "view"
-- loadout. Each talent the game shows is matched (by spell ID, then name) to the reference layout in TalentData.lua
-- (OneForAll / talentsforever.com), which gives the exact tree, row, column and prerequisite, so build links line up.
-- Without the game's trees (not loaded yet, or a client that hides them) the reference alone draws every class; the
-- game's own node positions are the fallback when a patch renamed too much to match.
local _, GL = ...
local T = { layouts = {} }
GL.Talents = T

T.CLASSES = { { 1, "WARRIOR", "Warrior" }, { 2, "PALADIN", "Paladin" }, { 3, "HUNTER", "Hunter" }, { 4, "ROGUE", "Rogue" },
  { 5, "PRIEST", "Priest" }, { 7, "SHAMAN", "Shaman" }, { 8, "MAGE", "Mage" }, { 9, "WARLOCK", "Warlock" }, { 11, "DRUID", "Druid" } }
T.MAX_POINTS, T.FIRST_LEVEL, T.PER_ROW = 51, 10, 5

function T.ClassInfo(id) for _, c in ipairs(T.CLASSES) do if c[1] == id then return c end end end
function T.ClassByToken(tok)
  tok = tok and tok:upper()
  for _, c in ipairs(T.CLASSES) do if c[2] == tok then return c end end
end
function T.MyClass()
  local id = UnitClass and select(3, UnitClass("player"))
  return id
end

function T.Ready()
  return C_ClassTalents and C_ClassTalents.InitializeViewLoadout and C_ClassTalents.ViewLoadout and C_Traits and C_Traits.GetConfigInfo
    and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo and Constants and Constants.TraitConsts and Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID
    and true or false
end

local function spellName(id)
  if not id then return nil end
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
  return GetSpellInfo and (GetSpellInfo(id)) or nil
end
local function spellIcon(id)
  if not id then return nil end
  if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
  return GetSpellTexture and GetSpellTexture(id) or nil
end
-- name, icon, spell and entry of a node
local function details(configID, info)
  local entryID = info.activeEntry and (type(info.activeEntry) == "table" and info.activeEntry.entryID or info.activeEntry)
    or (info.entryIDs and info.entryIDs[1])
  if not entryID then return nil end
  local ei = C_Traits.GetEntryInfo and C_Traits.GetEntryInfo(configID, entryID)
  local di = ei and ei.definitionID and C_Traits.GetDefinitionInfo and C_Traits.GetDefinitionInfo(ei.definitionID)
  local sid = di and (di.spellID or di.overriddenSpellID)
  return (di and di.overrideName) or spellName(sid) or ("Talent " .. entryID), (di and di.overrideIcon) or spellIcon(sid), sid, entryID
end

-- ------------------------------------------------------------------ reading a class's trees
-- the nodes -> three trees, each with a 4-column grid: { classID, trees = { { name, nodes = { node... } } }, byId }
function T.Layout(nodes, names)
  -- the trees: the game's own sub-trees when it names three, else the three groups the columns fall into
  local groups = {}
  local bySub, subs = {}, {}
  for _, n in ipairs(nodes) do
    if n.sub then
      if not bySub[n.sub] then bySub[n.sub] = {}; subs[#subs + 1] = n.sub end
      table.insert(bySub[n.sub], n)
    end
  end
  if #subs >= 3 then
    table.sort(subs, function(a, b) return #bySub[a] > #bySub[b] end)
    for i = 1, 3 do groups[i] = { sub = subs[i], nodes = bySub[subs[i]] } end
  else
    local xs, seen = {}, {}
    for _, n in ipairs(nodes) do if not seen[n.x] then seen[n.x] = true; xs[#xs + 1] = n.x end end
    table.sort(xs)
    -- the two widest gaps between columns split the trees
    local gaps = {}
    for i = 2, #xs do gaps[#gaps + 1] = { at = i, size = xs[i] - xs[i - 1] } end
    table.sort(gaps, function(a, b) return a.size > b.size end)
    local cuts = {}
    for i = 1, math.min(2, #gaps) do cuts[#cuts + 1] = xs[gaps[i].at] end
    table.sort(cuts)
    for i = 1, 3 do groups[i] = { nodes = {} } end
    for _, n in ipairs(nodes) do
      local t = 1
      for i, c in ipairs(cuts) do if n.x >= c then t = i + 1 end end
      table.insert(groups[t].nodes, n)
    end
  end
  local function avgX(g) local s = 0; for _, n in ipairs(g.nodes) do s = s + n.x end; return #g.nodes > 0 and s / #g.nodes or 0 end
  table.sort(groups, function(a, b) return avgX(a) < avgX(b) end)
  local out = { trees = {}, byId = {} }
  for ti, g in ipairs(groups) do
    local minX, minY, step = math.huge, math.huge, nil
    for _, n in ipairs(g.nodes) do minX, minY = math.min(minX, n.x), math.min(minY, n.y) end
    -- one grid cell: the smallest distance between two talents in a row or a column
    for _, a in ipairs(g.nodes) do
      for _, b in ipairs(g.nodes) do
        local d = (a.y == b.y and math.abs(a.x - b.x)) or (a.x == b.x and math.abs(a.y - b.y)) or 0
        if d > 0 and (not step or d < step) then step = d end
      end
    end
    step = step or 600
    local tree = { name = (g.sub and names and names[g.sub]) or (names and names[ti]) or ("Tree " .. ti), nodes = {}, rows = 1 }
    for _, n in ipairs(g.nodes) do
      n.tree = ti
      n.col = math.max(1, math.min(4, math.floor((n.x - minX) / step + 0.5) + 1))
      n.row = math.max(1, math.floor((n.y - minY) / step + 0.5) + 1)
      tree.rows = math.max(tree.rows, n.row)
      tree.nodes[#tree.nodes + 1] = n
      out.byId[n.id] = n
    end
    table.sort(tree.nodes, function(a, b) if a.row ~= b.row then return a.row < b.row end return a.col < b.col end)
    out.trees[ti] = tree
  end
  -- the arrows: a node needs every node whose edge points at it, at full rank
  for _, n in ipairs(nodes) do
    for _, target in ipairs(n.edges or {}) do
      local t = out.byId[target]
      if t then t.needs = t.needs or {}; table.insert(t.needs, n.id) end
    end
  end
  return out
end

-- ------------------------------------------------------------------ the reference layout (TalentData.lua)
local function lname(s) s = type(s) == "string" and s:lower() or ""; return (GL.TALENT_NAME_ALIASES or {})[s] or s end
-- spell ID of a talent by its reference name
local function spellOf(classID, name)
  for sid, n in pairs((GL.TALENT_SPELL_IDS or {})[classID] or {}) do if lname(n) == lname(name) then return sid end end
end
T.spellOf = spellOf
-- classID [, the game's nodes] -> a layout from the reference, the game's node IDs where they match. nil when there
-- is no reference for the class, or the game's talents mostly don't match it (a patch renamed them).
function T.FromData(classID, nodes)
  local data = GL.TALENT_DATA and GL.TALENT_DATA[classID]
  if not data then return nil end
  local byName = {}
  for _, e in ipairs(data.talents) do byName[lname(e[5])] = e end
  local ids = (GL.TALENT_SPELL_IDS or {})[classID] or {}
  local match, hits = {}, 0
  for _, n in ipairs(nodes or {}) do
    local e = (n.spell and ids[n.spell] and byName[lname(ids[n.spell])]) or byName[lname(n.name)]
    if e and not match[e] then match[e] = n; hits = hits + 1 end
  end
  if nodes and #nodes > 0 and hits < #nodes * 0.6 then return nil end
  local out = { trees = {}, byId = {}, classID = classID, fromData = true, matched = hits, offline = hits == 0 }
  for ti, name in ipairs(data.trees) do out.trees[ti] = { name = name, nodes = {}, rows = 1 } end
  local byKey = {}
  for _, e in ipairs(data.talents) do
    local n = match[e]
    local key = ("%d_%d_%d"):format(e[1], e[2], e[3])
    local sid = (n and n.spell) or spellOf(classID, e[5])
    local node = { id = n and n.id or ("d" .. classID .. "_" .. key), key = key, name = (n and n.name) or e[5], max = e[4],
      icon = (n and n.icon) or spellIcon(sid), spell = sid, entry = n and n.entry, tree = e[1], row = e[2], col = e[3],
      ref = e[5], client = n ~= nil }
    local tree = out.trees[e[1]]
    tree.nodes[#tree.nodes + 1] = node
    tree.rows = math.max(tree.rows, e[2])
    out.byId[node.id] = node
    byKey[e[1] .. ":" .. lname(e[5])] = node
  end
  for _, e in ipairs(data.talents) do
    if e[6] then
      local node, pre = byKey[e[1] .. ":" .. lname(e[5])], byKey[e[1] .. ":" .. lname(e[6])]
      if node and pre then node.needs = { pre.id } end
    end
  end
  for _, tree in ipairs(out.trees) do
    table.sort(tree.nodes, function(a, b) if a.row ~= b.row then return a.row < b.row end return a.col < b.col end)
  end
  return out
end
-- a plan made on the reference alone keeps working once the game's node IDs are known
local function migrate(classID, lay)
  local p = GL.db.talentPlans and GL.db.talentPlans[classID]
  if not p then return end
  local byKey = {}
  for _, tree in ipairs(lay.trees) do for _, n in ipairs(tree.nodes) do if n.key then byKey["d" .. classID .. "_" .. n.key] = n.id end end end
  local ranks = {}
  for id, r in pairs(p.ranks) do ranks[byKey[id] or id] = r end
  p.ranks = ranks
  for i, id in ipairs(p.order) do p.order[i] = byKey[id] or id end
end
local function keep(classID, lay)
  if lay then migrate(classID, lay); T.layouts[classID] = lay end
  return lay
end

-- read one class from the game (a view loadout) and keep it
function T.Load(classID)
  local have = T.layouts[classID]
  if have and not have.offline then return have end
  local function fallback() return have or T.Saved(classID) or keep(classID, T.FromData(classID)) end
  if not T.Ready() then return fallback() end
  local specID = GetSpecializationInfoForClassID and select(1, GetSpecializationInfoForClassID(classID, 1))
  if not specID then return fallback() end
  local ok = pcall(C_ClassTalents.InitializeViewLoadout, specID, 60)
  if ok then ok = pcall(C_ClassTalents.ViewLoadout, {}) end
  if not ok then return fallback() end
  local configID = Constants.TraitConsts.VIEW_TRAIT_CONFIG_ID
  local ci = C_Traits.GetConfigInfo(configID)
  local nodes, names = {}, {}
  for _, treeID in ipairs(ci and ci.treeIDs or {}) do
    for _, id in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
      local info = C_Traits.GetNodeInfo(configID, id)
      if info and info.isVisible ~= false and info.posX and info.posY and (info.maxRanks or 0) > 0 then
        local name, icon, spell, entry = details(configID, info)
        if name then
          local edges = {}
          for _, e in ipairs(info.visibleEdges or {}) do if e.targetNode then edges[#edges + 1] = e.targetNode end end
          nodes[#nodes + 1] = { id = id, x = info.posX, y = info.posY, max = info.maxRanks, name = name, icon = icon, spell = spell,
            entry = entry, sub = info.subTreeID, edges = edges }
          if info.subTreeID and not names[info.subTreeID] and C_Traits.GetSubTreeInfo then
            local okS, st = pcall(C_Traits.GetSubTreeInfo, configID, info.subTreeID)
            if okS and st and st.name then names[info.subTreeID] = st.name end
          end
        end
      end
    end
  end
  if #nodes == 0 then return fallback() end
  -- your own class's tree names from the classic talent tabs, when the trees have none
  if classID == T.MyClass() and GetTalentTabInfo and not next(names) then
    for i = 1, 3 do
      local okT, a, b = pcall(GetTalentTabInfo, i)
      local name = okT and ((type(a) == "string" and a) or (type(b) == "string" and b))
      if name then names[i] = name end
    end
  end
  local lay = T.FromData(classID, nodes)
  if not lay then lay = T.Layout(nodes, names); lay.classID = classID end
  keep(classID, lay)
  -- kept, so the planner shows the trees next time even before the game is ready
  GL.db.talentTrees = GL.db.talentTrees or {}
  GL.db.talentTrees[classID] = { nodes = nodes, names = names }
  return lay
end
function T.Saved(classID)
  local s = GL.db.talentTrees and GL.db.talentTrees[classID]
  if not s then return nil end
  local copy = {}
  for i, n in ipairs(s.nodes) do
    local c = {}
    for k, v in pairs(n) do c[k] = v end
    copy[i] = c
  end
  local lay = T.FromData(classID, copy)
  if not lay then lay = T.Layout(copy, s.names); lay.classID = classID end
  return keep(classID, lay)
end

-- ------------------------------------------------------------------ plans
function T.Plan(classID)
  GL.db.talentPlans = GL.db.talentPlans or {}
  local p = GL.db.talentPlans[classID]
  if not p then p = { ranks = {}, order = {} }; GL.db.talentPlans[classID] = p end
  return p
end
function T.Spent(plan, tree, lay, belowRow)
  local n = 0
  for id, r in pairs(plan.ranks) do
    local node = lay and lay.byId[id]
    if (not tree or (node and node.tree == tree)) and (not belowRow or (node and node.row < belowRow)) then n = n + r end
  end
  return n
end
-- can a point go here? second value: why not
function T.CanAdd(lay, plan, node)
  local r = plan.ranks[node.id] or 0
  if r >= node.max then return false, "Full" end
  if T.Spent(plan) >= T.MAX_POINTS then return false, ("All %d points are spent"):format(T.MAX_POINTS) end
  local need = (node.row - 1) * T.PER_ROW
  if T.Spent(plan, node.tree, lay, node.row) < need then
    return false, ("Needs %d points in %s"):format(need, lay.trees[node.tree].name)
  end
  for _, id in ipairs(node.needs or {}) do
    local pre = lay.byId[id]
    if pre and (plan.ranks[id] or 0) < pre.max then return false, ("Needs %d/%d in %s"):format(pre.max, pre.max, pre.name) end
  end
  return true
end
function T.CanRemove(lay, plan, node)
  local r = plan.ranks[node.id] or 0
  if r <= 0 then return false end
  -- nothing that needs it may have points
  for id, rr in pairs(plan.ranks) do
    local other = lay.byId[id]
    if rr > 0 and other and other.needs then
      for _, pre in ipairs(other.needs) do if pre == node.id then return false, ("%s needs it"):format(other.name) end end
    end
  end
  -- every deeper row with points must still have enough above it
  plan.ranks[node.id] = r - 1
  local ok = true
  for _, other in ipairs(lay.trees[node.tree].nodes) do
    if (plan.ranks[other.id] or 0) > 0 and other.row > node.row
      and T.Spent(plan, node.tree, lay, other.row) < (other.row - 1) * T.PER_ROW then ok = false; break end
  end
  plan.ranks[node.id] = r
  return ok, not ok and "Talents further down need these points" or nil
end
function T.Add(lay, plan, node)
  if not T.CanAdd(lay, plan, node) then return false end
  plan.ranks[node.id] = (plan.ranks[node.id] or 0) + 1
  plan.order[#plan.order + 1] = node.id
  return true
end
function T.Remove(lay, plan, node)
  if not T.CanRemove(lay, plan, node) then return false end
  plan.ranks[node.id] = plan.ranks[node.id] - 1
  if plan.ranks[node.id] == 0 then plan.ranks[node.id] = nil end
  for i = #plan.order, 1, -1 do if plan.order[i] == node.id then table.remove(plan.order, i); break end end
  return true
end
function T.Clear(plan) wipe(plan.ranks); wipe(plan.order) end
-- the order the points go in, one entry per point: { node, rank, level }; points without an order come last, top first
function T.Order(lay, plan)
  local out, seen = {}, {}
  for _, id in ipairs(plan.order) do
    local n = (seen[id] or 0) + 1
    if lay.byId[id] and n <= (plan.ranks[id] or 0) then seen[id] = n; out[#out + 1] = { node = lay.byId[id], rank = n } end
  end
  for _, tree in ipairs(lay.trees) do
    for _, node in ipairs(tree.nodes) do
      for n = (seen[node.id] or 0) + 1, plan.ranks[node.id] or 0 do out[#out + 1] = { node = node, rank = n } end
    end
  end
  for i, o in ipairs(out) do o.level = T.FIRST_LEVEL + i - 1 end
  return out
end

-- ------------------------------------------------------------------ build codes
-- one digit per talent (its rank), tree by tree in row then column order, trailing zeros dropped, trees joined by "-".
-- That is what talentsforever.com and wowforevertalents.com use; our own string is GL1:CLASS:<t1>-<t2>-<t3>.
function T.Encode(lay, plan)
  local parts = {}
  for i, tree in ipairs(lay.trees) do
    local d = {}
    for k, node in ipairs(tree.nodes) do d[k] = tostring(plan.ranks[node.id] or 0) end
    parts[i] = (table.concat(d):gsub("0+$", ""))
  end
  local c = T.ClassInfo(lay.classID)
  return ("GL1:%s:%s"):format(c and c[2] or "?", table.concat(parts, "-"))
end
-- text -> classID, { tree digit strings } or nil, why
function T.Parse(text)
  text = type(text) == "string" and text:gsub("%s", "") or ""
  local token, codes
  local own = text:match("^GL1:(%a+):([%d%-]*)$")
  if own then token, codes = text:match("^GL1:(%a+):([%d%-]*)$")
  elseif text:match("^OFA1:") then
    local parts = {}
    for p in (text:sub(6) .. ":"):gmatch("([^:]*):") do parts[#parts + 1] = p end
    token, codes = parts[1], parts[#parts]
  elseif text:lower():find("wowforevertalents", 1, true) then
    token = text:match("wowforevertalents%.com/(%a+)")
    codes = text:match("[?&]t=([%w%-]+)")
    codes = codes and codes:gsub("^%a+", "")
  elseif text:lower():find("talentsforever", 1, true) then
    token, codes = text:match("talentsforever%.com/(%a+)/%d+/([%w%-]+)")
  else
    return nil, "Paste a build link from talentsforever.com or wowforevertalents.com, or a Gilded Ledger build string."
  end
  local c = T.ClassByToken(token)
  if not c then return nil, "That build is for a class I don't know." end
  if not codes then return nil, "No talents in that build." end
  local parts = {}
  for p in (codes .. "-"):gmatch("([^%-]*)%-") do parts[#parts + 1] = p end
  return c[1], { parts[1] or "", parts[2] or "", parts[3] or "" }
end
-- put a parsed build into a plan, point by point (so the order goes top to bottom)
function T.Apply(lay, plan, trees)
  local want = {}
  for i = 1, 3 do
    local tree, digits = lay.trees[i], trees[i] or ""
    if not digits:match("^%d*$") or #digits > #tree.nodes then return false, "That build doesn't fit today's talent trees." end
    for k = 1, #digits do
      local r = tonumber(digits:sub(k, k))
      if r > tree.nodes[k].max then return false, "That build doesn't fit today's talent trees." end
      if r > 0 then want[tree.nodes[k].id] = r end
    end
  end
  T.Clear(plan)
  -- add points row by row; repeat while anything still fits
  local progress = true
  while progress do
    progress = false
    for _, tree in ipairs(lay.trees) do
      for _, node in ipairs(tree.nodes) do
        while (plan.ranks[node.id] or 0) < (want[node.id] or 0) and T.Add(lay, plan, node) do progress = true end
      end
    end
  end
  for id, r in pairs(want) do
    if (plan.ranks[id] or 0) < r then return true, "Part of the build breaks the talent rules and was left out." end
  end
  return true
end

-- ------------------------------------------------------------------ your own talents
-- read what you have now into the plan (your class only)
function T.ReadMine(lay, plan)
  if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID) then return false end
  local ok, configID = pcall(C_ClassTalents.GetActiveConfigID)
  if not (ok and configID) or lay.offline then return false end
  T.Clear(plan)
  local got = 0
  for _, tree in ipairs(lay.trees) do
    for _, node in ipairs(tree.nodes) do
      local info = type(node.id) == "number" and C_Traits.GetNodeInfo(configID, node.id)
      local r = info and (info.currentRank or info.ranksPurchased) or 0
      for _ = 1, r do plan.ranks[node.id] = (plan.ranks[node.id] or 0) + 1; plan.order[#plan.order + 1] = node.id; got = got + 1 end
    end
  end
  return true, got
end
-- learn the planned points you can afford now, in plan order (your class, out of combat)
function T.Learn(lay, plan)
  if InCombatLockdown and InCombatLockdown() then return false, "Not in combat." end
  if lay.classID ~= T.MyClass() then return false, "That plan is for another class." end
  if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.PurchaseRank and C_Traits.CommitConfig) then
    return false, "This client doesn't let addons learn talents; use the plan as a guide."
  end
  local ok, configID = pcall(C_ClassTalents.GetActiveConfigID)
  if not (ok and configID) or lay.offline then return false, "Your talents aren't loaded yet. Open your talents once, then try again." end
  local have, learned = {}, 0
  for _, o in ipairs(T.Order(lay, plan)) do
    local id = o.node.id
    if type(id) ~= "number" then break end -- a talent the game didn't show us: stop here, in order
    if have[id] == nil then
      local info = C_Traits.GetNodeInfo(configID, id)
      have[id] = info and (info.currentRank or info.ranksPurchased) or 0
    end
    if o.rank > have[id] then
      local okP, done = pcall(C_Traits.PurchaseRank, configID, id)
      if not okP or done == false then break end
      have[id], learned = have[id] + 1, learned + 1
    end
  end
  if learned == 0 then return false, "Nothing to learn: no free points, or you already have the planned ones." end
  local okC, res = pcall(C_Traits.CommitConfig, configID)
  if not okC or res == false then return false, "The game didn't accept the talents." end
  return true, learned
end

-- how many planned points you could learn now: planned at or below your level and not learned yet (your class)
function T.Pending()
  local classID = T.MyClass()
  local lay = classID and T.layouts[classID]
  local p = GL.db.talentPlans and GL.db.talentPlans[classID]
  if not (lay and p and not lay.offline and C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits) then return 0 end
  local ok, configID = pcall(C_ClassTalents.GetActiveConfigID)
  if not (ok and configID) then return 0 end
  local level = UnitLevel and UnitLevel("player") or 1
  local have, n = {}, 0
  for _, o in ipairs(T.Order(lay, p)) do
    if o.level > level then break end
    local id = o.node.id
    if type(id) == "number" then
      if have[id] == nil then
        local info = C_Traits.GetNodeInfo(configID, id)
        have[id] = info and (info.currentRank or info.ranksPurchased) or 0
      end
      if o.rank > have[id] then n = n + 1 end
    end
  end
  return n
end
