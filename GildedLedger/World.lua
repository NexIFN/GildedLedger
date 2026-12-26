-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The world from Questie's database, read once in the background: the level range of every zone (from its quests),
-- every dungeon's quests, bosses and their best drops, and the raid attunement chains. Plus guild members' positions
-- for the world map, shared between Gilded Ledger users in your guild.
local _, GL = ...
local Q = GL.QoL
local Nav = GL.Nav
local Src = GL.GearSources
local WD = {}
GL.World = WD
GL.Register("CHAT_MSG_ADDON", "GUILD_ROSTER_UPDATE")
GL.defaults.qZoneLevels = true
GL.defaults.qMapPins = true
GL.defaults.qGuildMap = true

local function lib() return Src and Src.Lib and Src.Lib() end
local function side()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end
local function done(q) return q and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted and C_QuestLog.IsQuestFlaggedCompleted(q) or false end
WD.Done = done

-- raids (everything else Questie lists as an instance is a dungeon)
WD.RAIDS = { ["Onyxia's Lair"] = true, ["Hyjal Summit"] = true, ["The Barrow Deeps"] = true }
-- the final quest of each attunement (searched by name: the chain before it comes from Questie's quest order)
WD.ATTUNE_NAMES = { "Attunement to the Core", "Drakefire Amulet", "Blood of the Black Dragon Champion", "Blackhand's Command" }

-- ------------------------------------------------------------------ the index
function WD.Build(cb)
  if WD.index then if cb then cb(WD.index) end; return end
  WD.waiting = WD.waiting or {}
  if cb then WD.waiting[#WD.waiting + 1] = cb end
  if WD.building then return end
  local L = lib()
  local function finish(ix)
    WD.index, WD.building = ix, nil
    local w = WD.waiting or {}; WD.waiting = nil
    for _, f in ipairs(w) do f(ix) end
  end
  if not (L and L.Quest and L.Quest.GetAllIds) then
    WD.noDB = true
    local ix = { zones = {}, dungeons = {}, attune = {} }
    WD.MergeInfo(ix)
    finish(ix); return
  end
  WD.building = true
  local get = Src.Get
  GL.Run("world", function()
    local ix = { zones = {}, dungeons = {}, attune = {} }
    for _, d in ipairs(Nav.Dungeons()) do
      ix.dungeons[d.area] = { area = d.area, name = d.name, quests = {}, bosses = {}, trash = {}, levels = {} }
    end
    local wanted = {}
    for _, n in ipairs(WD.ATTUNE_NAMES) do wanted[n] = true end
    local killFor = {}
    -- quests: levels per zone, quests per dungeon, attunement ends
    local ok, ids = pcall(L.Quest.GetAllIds, true)
    for id in pairs(ok and type(ids) == "table" and ids or {}) do
      GL.Yield()
      local zone = get("Quest", id, "zoneOrSort")
      local level = get("Quest", id, "questLevel")
      if type(zone) == "number" and zone > 0 and type(level) == "number" and level > 0 then
        local z = ix.zones[zone] or {}
        z[#z + 1] = level
        ix.zones[zone] = z
        local dg = ix.dungeons[zone] or ix.dungeons[Nav.DungeonArea(zone) or 0]
        if dg then dg.quests[#dg.quests + 1] = { id = id, name = get("Quest", id, "name"), level = level }; dg.levels[#dg.levels + 1] = level end
      end
      local name = get("Quest", id, "name")
      if type(name) == "string" and (wanted[name] or name:find("^Attunement")) then ix.attune[#ix.attune + 1] = id end
      -- the creatures a quest asks you to kill
      local obj = get("Quest", id, "objectives")
      local kills = type(obj) == "table" and obj[1]
      for _, k in ipairs(type(kills) == "table" and kills or {}) do
        local nid = type(k) == "table" and k[1] or k
        if type(nid) == "number" then
          killFor[nid] = killFor[nid] or {}
          table.insert(killFor[nid], { id = id, name = name, level = level })
        end
      end
    end
    -- zone ranges: the middle 80% of its quest levels
    local ranges = {}
    for zone, list in pairs(ix.zones) do
      GL.Yield()
      if #list >= 3 then
        table.sort(list)
        ranges[zone] = { list[math.max(1, math.floor(#list * 0.1 + 0.5))], list[math.max(1, math.ceil(#list * 0.9))] }
      end
    end
    ix.ranges = ranges
    ix.zones = nil
    -- Bosses and trash. Most dungeon bosses are plain elites in the game's data, so "boss" rank alone misses them.
    -- Every creature that lives in a dungeon (its zone, or where it spawns) is read, with the loot few creatures drop.
    -- A boss: boss rank, or loot that drops from it alone (two pieces, or one and it's a rare, spawns once, or a quest wants it dead).
    -- The rest are the dungeon's trash.
    local inDungeon = {}
    if L.Npc and L.Npc.GetAllIds then
      local okN, npcs = pcall(L.Npc.GetAllIds, true)
      for id in pairs(okN and type(npcs) == "table" and npcs or {}) do
        GL.Yield()
        local area = Nav.DungeonArea(get("Npc", id, "zoneID"))
        local sp = get("Npc", id, "spawns")
        if not area then
          for a in pairs(type(sp) == "table" and sp or {}) do area = Nav.DungeonArea(a); if area then break end end
        end
        if area and ix.dungeons[area] then
          local count = 0
          for _, list in pairs(type(sp) == "table" and sp or {}) do count = count + (type(list) == "table" and #list or 0) end
          inDungeon[id] = { area = area, rank = get("Npc", id, "rank") or 0, loot = {}, own = 0, spawns = count }
        end
      end
    end
    if next(inDungeon) and L.Item and L.Item.GetAllIds then
      local okI, items = pcall(L.Item.GetAllIds, true)
      for id in pairs(okI and type(items) == "table" and items or {}) do
        GL.Yield()
        local drops = get("Item", id, "npcDrops")
        if type(drops) == "table" and #drops >= 1 and #drops <= 4 and get("Item", id, "class") ~= 12 then -- (not quest items)
          for _, nid in ipairs(drops) do
            local n = inDungeon[nid]
            if n then
              n.loot[#n.loot + 1] = id
              if #drops == 1 then n.own = n.own + 1 end
            end
          end
        end
      end
    end
    for nid, n in pairs(inDungeon) do
      GL.Yield()
      local quests = killFor[nid]
      local rare = n.rank == 2 or n.rank == 4
      local isBoss = n.rank == 3 or n.own >= 2 or (n.own >= 1 and (quests or rare or n.spawns <= 1)) -- (a lone spawn is a named mob)
      local e = { id = nid, name = get("Npc", nid, "name") or "?", rank = n.rank, title = get("Npc", nid, "subName"),
        min = get("Npc", nid, "minLevel"), level = get("Npc", nid, "maxLevel") or get("Npc", nid, "minLevel"),
        health = get("Npc", nid, "maxLevelHealth") or get("Npc", nid, "minLevelHealth"), drops = n.loot, quests = quests,
        spawns = n.spawns, rare = rare }
      local dg = ix.dungeons[n.area]
      if isBoss then dg.bosses[#dg.bosses + 1] = e else dg.trash[#dg.trash + 1] = e end
    end
    for _, dg in pairs(ix.dungeons) do
      GL.Yield()
      table.sort(dg.trash, function(a, b)
        if (#a.drops > 0) ~= (#b.drops > 0) then return #a.drops > 0 end
        if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
        return a.name < b.name
      end)
    end
    for _, dg in pairs(ix.dungeons) do dg.raid = WD.RAIDS[dg.name] or false end
    for _, dg in pairs(ix.dungeons) do
      GL.Yield()
      table.sort(dg.levels)
      dg.min, dg.max = dg.levels[1], dg.levels[#dg.levels]
      table.sort(dg.bosses, function(a, b) if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end return a.name < b.name end)
      table.sort(dg.quests, function(a, b) return a.level < b.level end)
      if not dg.min then
        for _, b in ipairs(dg.bosses) do if b.level then dg.min = math.min(dg.min or b.level, b.level); dg.max = math.max(dg.max or 0, b.level) end end
      end
    end
    WD.MergeInfo(ix)
    finish(ix)
  end)
end

-- ------------------------------------------------------------------ the reference list (DungeonInfo.lua)
local function norm(s) s = (s or ""):lower():gsub("^the ", ""); return (s:gsub("[^%w]", "")) end
-- a dungeon's reference entry by name (also "The ..." and instances in parts, like Scarlet Monastery's wings)
function WD.Info(name)
  local I = GL.DUNGEON_INFO
  if not (I and name) then return nil end
  if I[name] then return I[name], name end
  local n = norm(name)
  if n == "" then return nil end
  for k, v in pairs(I) do if norm(k) == n then return v, k end end
  local best, bk
  for k, v in pairs(I) do
    if norm(k):sub(1, #n) == n and (not best or (v.minLevel or 99) < (best.minLevel or 99)) then best, bk = v, k end
  end
  return best, bk
end
-- 2.53.0: the built-in content (Data\DungeonContent.lua, Data\DungeonDropChance.lua): bosses in order with their loot,
-- and the quests, for every dungeon and raid - where Questie has nothing (or isn't installed), and to fill what it misses
-- (WoW Forever's new dungeons and raids). Questie's own bosses and quests stay as they are.
local function sideOK(s)
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return s == "B" or not f or (s == "A" and f == "Alliance") or (s == "H" and f == "Horde")
end
local function classOK(mask)
  if not mask or mask == 0 then return true end
  local id = UnitClass and select(3, UnitClass("player"))
  if not id then return true end
  local b = 2 ^ (id - 1)
  return mask % (b * 2) >= b
end
function WD.BuiltIn(ix)
  local CONTENT, CHANCE, EXTRA = GL.DUNGEON_CONTENT or {}, GL.DUNGEON_DROP_CHANCE or {}, GL.DUNGEON_EXTRA_LOOT or {}
  for _, dg in pairs(ix.dungeons) do
    local key = dg.info and select(2, WD.Info(dg.name)) or dg.name
    local c = CONTENT[key] or CONTENT[dg.name]
    if c then
      local loot = {}
      for boss, items in pairs(CHANCE[key] or {}) do
        loot[boss] = loot[boss] or {}
        for id in pairs(items) do table.insert(loot[boss], id) end
      end
      for boss, items in pairs(EXTRA[key] or {}) do
        loot[boss] = loot[boss] or {}
        for _, id in ipairs(items) do table.insert(loot[boss], id) end
      end
      -- bosses: Questie's where it has them; the rest from the list, in order
      local have = {}
      for _, b in ipairs(dg.bosses) do have[b.name] = b end
      local ordered = {}
      for _, b in ipairs(c.bosses) do
        local name, npc, min, max = b[1], b[2], b[3], b[4]
        local e = have[name]
        if e then
          -- add the loot Questie doesn't list (the new dungeons' bosses often have none there)
          local seen = {}
          for _, id in ipairs(e.drops) do seen[id] = true end
          for _, id in ipairs(loot[name] or {}) do if not seen[id] then table.insert(e.drops, id) end end
          have[name] = nil
        else
          e = { id = npc > 0 and npc or ("b:" .. name), name = name, rank = 3, min = min > 0 and min or nil, level = max > 0 and max or nil,
            drops = loot[name] or {}, builtIn = true }
        end
        ordered[#ordered + 1] = e
      end
      for _, b in ipairs(dg.bosses) do if have[b.name] then ordered[#ordered + 1] = b end end -- (Questie's extra ones)
      dg.bosses = ordered
      if loot.Trash and #dg.trash == 0 then
        dg.trash = { { id = "t:" .. key, name = "Trash and other creatures", drops = loot.Trash, builtIn = true } }
      end
      -- quests: Questie's, plus the ones it doesn't have, for your side and class
      local known = {}
      for _, q in ipairs(dg.quests) do known[q.id] = true; if q.name then known[q.name] = true end end
      for _, q in ipairs(c.quests) do
        local id, name, level, min, qside, giver, classes = q[1], q[2], q[3], q[4], q[5], q[6], q[7]
        if sideOK(qside) and classOK(classes) and not known[id ~= 0 and id or name] and not known[name] then
          dg.quests[#dg.quests + 1] = { id = id, name = name, level = level, min = min > 0 and min or nil, giver = giver ~= "" and giver or nil, builtIn = true }
          known[name] = true
        end
      end
      table.sort(dg.quests, function(a, b) if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end return (a.name or "") < (b.name or "") end)
      if not dg.min and dg.info and dg.info.minLevel then dg.min = dg.info.minLevel end
    end
  end
end

-- adds the reference to Questie's dungeons, and every dungeon and raid Questie doesn't have yet
function WD.MergeInfo(ix)
  local I = GL.DUNGEON_INFO or {}
  local used = {}
  -- (pauses: matching every dungeon against the reference list was the last 11 ms of building the index)
  local list = {}
  for _, dg in pairs(ix.dungeons) do list[#list + 1] = dg end
  for _, dg in ipairs(list) do
    GL.Yield()
    local info, key = WD.Info(dg.name)
    if WD.PARTS[dg.area] then info = nil end -- (listed by its wings: SplitParts)
    if info then
      used[key] = true
      for k, v in pairs(I) do if info.instanceID and v.instanceID == info.instanceID then used[k] = true end end
      dg.info, dg.rec = info, info.minLevel
      if info.raid then dg.raid = true end
      if not dg.min and info.minLevel then dg.min, dg.max, dg.open = info.minLevel, info.minLevel + (info.raid and 0 or 5), true end
    end
  end
  for name, info in pairs(I) do
    GL.Yield()
    if not used[name] then
      local area = "x:" .. (info.key or name)
      ix.dungeons[area] = { area = area, name = name, quests = {}, bosses = {}, trash = {}, levels = {}, info = info, rec = info.minLevel,
        raid = info.raid or false, min = info.minLevel, max = info.minLevel and (info.minLevel + (info.raid and 0 or 5)), open = true }
    end
  end
  WD.BuiltIn(ix)
  WD.SplitParts(ix)
end
-- Questie has Scarlet Monastery, Blackrock Spire, Dire Maul and Stratholme as one place each; the list has their wings.
-- What Questie knows goes to the wing it belongs to (by name, or by where the creature lives; what isn't known goes to the
-- first wing, a quest to all of them), and the whole isn't listed on top.
local PARTS = {
  [796] = { "Scarlet Monastery: Graveyard", "Scarlet Monastery: Library", "Scarlet Monastery: Armory", "Scarlet Monastery: Cathedral" },
  [1583] = { "Lower Blackrock Spire", "Upper Blackrock Spire" },
  [2557] = { "Dire Maul: East", "Dire Maul: West", "Dire Maul: North" },
  [2017] = { "Stratholme: Living", "Stratholme: Undead" },
}
WD.PARTS = PARTS
function WD.SplitParts(ix)
  local named = {}
  for _, d in pairs(ix.dungeons) do named[d.name] = d end
  for area, names in pairs(PARTS) do
    local whole, parts, byKey = ix.dungeons[area], {}, {}
    for _, n in ipairs(names) do
      if named[n] then parts[#parts + 1] = named[n]; if named[n].info then byKey[named[n].info.key] = named[n] end end
    end
    if whole and #parts == #names then
      GL.Yield()
      local boss = {}
      for _, h in ipairs(parts) do for i, b in ipairs(h.bosses) do boss[b.name] = { h, i } end end
      local wings = GL.DUNGEON_WINGS and parts[1].info and GL.DUNGEON_WINGS[parts[1].info.instanceID] or {}
      for _, b in ipairs(whole.bosses) do
        local at = boss[b.name]
        if at then
          local old, seen = at[1].bosses[at[2]], {}
          for _, id in ipairs(b.drops) do seen[id] = true end
          for _, id in ipairs(old.drops) do if not seen[id] then b.drops[#b.drops + 1] = id end end
          at[1].bosses[at[2]] = b
        else local h = byKey[wings[b.id] or ""] or parts[1]; h.bosses[#h.bosses + 1] = b end
      end
      local own = {}
      for _, t in ipairs(whole.trash) do
        local h = byKey[wings[t.id] or ""] or parts[1]
        if not own[h] then own[h] = true; h.trash = {} end
        h.trash[#h.trash + 1] = t
      end
      for _, h in ipairs(parts) do
        local quest = {}
        for _, q in ipairs(h.quests) do quest[q.id] = true; if q.name then quest[q.name] = true end end
        for _, q in ipairs(whole.quests) do if not quest[q.id] and not quest[q.name or ""] then h.quests[#h.quests + 1] = q end end
      end
      ix.dungeons[area] = nil
      ix.moved = ix.moved or {}
      ix.moved[area] = {}
      for _, h in ipairs(parts) do h.whole = area; table.insert(ix.moved[area], h.area) end
    end
  end
end
-- where a dungeon went when it's listed by its wings: the wing with that boss, else the first
function WD.Area(area, boss)
  local to = WD.index and WD.index.moved and WD.index.moved[area]
  if not to then return area end
  for _, a in ipairs(boss and to or {}) do
    for _, b in ipairs(WD.index.dungeons[a].bosses) do if b.id == boss or b.name == boss then return a end end
  end
  return to[1]
end
-- where a dungeon's entrance is, as arrow points: Questie's, else the reference's
function WD.EntrancePoints(dg)
  local pts = {}
  if not dg then return pts end
  if type(dg.area) == "number" then
    for _, e in ipairs(Nav.Entrance(dg.area) or {}) do pts[#pts + 1] = { area = e[1], x = e[2] / 100, y = e[3] / 100 } end
  end
  local info = dg.info
  if #pts == 0 and info and info.mapX and info.mapY then
    local map = Nav.MapByName(info.mapZone)
    if map then pts[1] = { map = map, x = info.mapX / 100, y = info.mapY / 100, zone = info.mapZone, unverified = info.coordsUnverified } end
    for _, m in ipairs(info.more or {}) do -- (another way in)
      map = Nav.MapByName(m[1])
      if map then pts[#pts + 1] = { map = map, x = m[2] / 100, y = m[3] / 100, zone = m[1] } end
    end
  end
  if #pts == 0 and dg.whole then -- (a wing: the instance's own door)
    for _, e in ipairs(Nav.Entrance(dg.whole) or {}) do pts[#pts + 1] = { area = e[1], x = e[2] / 100, y = e[3] / 100 } end
  end
  return pts
end

-- a zone's level range from its quests, by area or by map
function WD.ZoneRange(area)
  local r = WD.index and WD.index.ranges and WD.index.ranges[area]
  if r then return r[1], r[2] end
end
local mapArea
function WD.RangeForMap(mapID)
  if not (WD.index and WD.index.ranges) then return nil end
  if not mapArea then
    mapArea = {}
    for area in pairs(WD.index.ranges) do
      local m = Nav.MapFor(area)
      if m and not mapArea[m] then mapArea[m] = area end
    end
  end
  local area = mapArea[mapID]
  if area then return WD.ZoneRange(area) end
end

-- ------------------------------------------------------------------ attunements
-- a chain from its last quest back to the first, through the quests each one needs before it
function WD.Chain(last)
  local get = Src.Get
  local chain, seen = {}, {}
  local function walk(id)
    if seen[id] or #chain > 40 then return end
    seen[id] = true
    for _, key in ipairs({ "preQuestSingle", "preQuestGroup" }) do
      local pre = get("Quest", id, key)
      for _, p in ipairs(type(pre) == "table" and pre or {}) do walk(p) end
    end
    chain[#chain + 1] = { id = id, name = get("Quest", id, "name") or ("Quest " .. id), level = get("Quest", id, "questLevel") }
  end
  walk(last)
  return chain
end
-- every attunement for your side: { name, chain, done, next }
function WD.Attunements()
  local out = {}
  local get = Src.Get
  for _, last in ipairs(WD.index and WD.index.attune or {}) do
    local starter = get("Quest", last, "startedBy")
    local npc = type(starter) == "table" and type(starter[1]) == "table" and starter[1][1]
    local friend = npc and get("Npc", npc, "friendlyToFaction")
    if not friend or not side() or tostring(friend):find(side(), 1, true) then
      local chain = WD.Chain(last)
      local n, nextStep = 0, nil
      for _, step in ipairs(chain) do
        if done(step.id) then n = n + 1 elseif not nextStep then nextStep = step end
      end
      out[#out + 1] = { name = chain[#chain].name, last = last, chain = chain, done = n, next = nextStep }
    end
  end
  -- the hand-checked chains (keys, Onyxia, special quests) replace a Questie chain that ends the same way
  local ok, extra = pcall(WD.DataChains)
  if ok and extra then
    local byLast = {}
    for _, a in ipairs(extra) do if a.last then byLast[a.last] = true end end
    for i = #out, 1, -1 do if byLast[out[i].last] then table.remove(out, i) end end
    for _, a in ipairs(extra) do out[#out + 1] = a end
  end
  table.sort(out, function(a, b) return a.name < b.name end)
  return out
end
-- the attunements and special quest chains OneForAll lists (Data\RaidAttunements.lua, Data\SpecialQuests.lua): each
-- step with where to go; they replace a chain read from Questie that ends in the same quest
function WD.DataChains()
  local side = UnitFactionGroup and UnitFactionGroup("player")
  local letter = side == "Horde" and "H" or "A"
  local _, class = UnitClass("player")
  local out = {}
  for raid, keys in pairs(GL.DUNGEON_KEYS or {}) do
    for _, k in ipairs(keys) do
      local chain = {}
      for _, st in ipairs(k.steps or {}) do
        if not st.faction or st.faction == side then
          chain[#chain + 1] = { id = st.quest, name = st.name, level = st.level, req = st.requires, pickup = st.pickup,
            turnin = st.turnin, objective = st.objective,
            point = st.map and { map = st.map.mapID, x = st.map.x / 100, y = st.map.y / 100 } or nil }
        end
      end
      if #chain > 0 then
        local last
        for _, st in ipairs(chain) do last = st.id or last end
        -- one key for several parts (Dire Maul, Scarlet Monastery, Stratholme): listed once
        local same
        for _, o in ipairs(out) do if k.item and o.item == k.item then same = o end end
        if same then same.name = same.name:gsub("%)$", ", " .. raid:gsub("^.-:%s*", "") .. ")")
        else out[#out + 1] = { name = k.name .. " (" .. raid .. ")", chain = chain, last = last, raid = raid, summary = k.summary,
          item = k.item, required = k.required } end
      end
    end
  end
  local SQ = GL.SPECIAL_QUESTS
  for _, c in ipairs(SQ and SQ.chains or {}) do
    if (not c.side or c.side == letter) and (not c.cls or c.cls == class) then
      local chain = {}
      for q in tostring(c.q):gmatch("%d+") do
        q = tonumber(q)
        local name, req, giver, map, x, y = tostring(SQ.quests[q] or ""):match("^([^|]*)|([^|]*)|([^|]*)|?([^|]*)|?([^|]*)|?([^|]*)")
        local lv = tonumber(tostring((SQ.info or {})[q] or ""):match("^(%d+)"))
        chain[#chain + 1] = { id = q, name = name ~= "" and name or ("Quest " .. q), level = lv, req = tonumber(req), pickup = giver,
          point = tonumber(map) and { map = tonumber(map), x = tonumber(x) / 100, y = tonumber(y) / 100 } or nil }
      end
      local reward = type(c.n) == "number" and GL.ItemName(c.n) or tostring(c.n)
      out[#out + 1] = { name = "Special: " .. reward, chain = chain, last = chain[#chain] and chain[#chain].id, special = true, lv = c.lv }
    end
  end
  for _, a in ipairs(out) do
    a.done = 0
    -- a key you carry (bags or keyring): every step of it is done
    local have = a.item and GL.Owned(a.item) > 0
    a.have = have
    for _, st in ipairs(a.chain) do if have or done(st.id) then a.done = a.done + 1 elseif not a.next then a.next = st end end
  end
  return out
end

-- where to pick up a quest: the creatures (or objects) that start it
function WD.Giver(quest)
  local get = Src.Get
  local by = get("Quest", quest, "startedBy")
  local pts, who = {}, nil
  if type(by) == "table" then
    for _, nid in ipairs(type(by[1]) == "table" and by[1] or {}) do
      who = who or get("Npc", nid, "name")
      for _, p in ipairs(Nav.Points("npc", nid, who)) do pts[#pts + 1] = p end
    end
    for _, oid in ipairs(type(by[2]) == "table" and by[2] or {}) do
      who = who or get("Object", oid, "name")
      for _, p in ipairs(Nav.Points("object", oid, who)) do pts[#pts + 1] = p end
    end
  end
  return who, pts
end

-- ------------------------------------------------------------------ raid and dungeon lockouts
function WD.Saved()
  local out = {}
  if not (GetNumSavedInstances and GetSavedInstanceInfo) then return out end
  for i = 1, GetNumSavedInstances() or 0 do
    local name, _, reset, _, locked = GetSavedInstanceInfo(i)
    if name and locked then out[name] = reset end
  end
  return out
end

-- ------------------------------------------------------------------ guild members on the map
-- Gilded Ledger users in your guild share where they are; one switch for both ways (off: you neither send nor see).
local PREFIX = "GildedLedger"
WD.members = {}
local last = { t = -1000 }
local token = ("%06x"):format(math.random(0, 0xffffff))
local function on() return Q.Get("qGuildMap") and IsInGuild and IsInGuild() and true or false end
local function send(msg)
  if C_ChatInfo and C_ChatInfo.SendAddonMessage then pcall(C_ChatInfo.SendAddonMessage, PREFIX, msg, "GUILD") end
end
function WD.SendPosition(force)
  if not on() then return end
  local inInst = IsInInstance and IsInInstance()
  local map = not inInst and C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  local pos = map and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(map, "player")
  local x, y
  if pos then if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end end
  x, y = Q.Plain(x), Q.Plain(y)
  local t = GetTime()
  if not (map and x and y and (x ~= 0 or y ~= 0)) then
    if not last.gone then send("G\t" .. token); last.gone = true end
    return
  end
  local moved = map ~= last.map or math.abs(x - (last.x or 0)) > 0.002 or math.abs(y - (last.y or 0)) > 0.002
  if force or moved or t - last.t >= 60 then
    local _, class = UnitClass("player")
    send(("P\t%d\t%.4f\t%.4f\t%s\t%d\t%s"):format(map, x, y, class or "", UnitLevel("player") or 0, token))
    last.map, last.x, last.y, last.t, last.gone = map, x, y, t, false
  end
end
-- ------------------------------------------------------------------ attunements of the guild (after OneForAll's Attune.lua)
-- Guild members with Gilded Ledger tell each other how far along each attunement they are:
--   A <tab> lastQuest:steps,lastQuest:steps...   my progress (at login, after a quest of a chain, and as an answer)
--   R                                           asks the guild for theirs (when the Attunements page opens, at most every 5 min)
WD.guildAtt = {}
GL.defaults.qGuildAttune = true
local function attOn() return Q.Get("qGuildAttune") ~= false and IsInGuild and IsInGuild() and true or false end
function WD.SendAttune()
  if not (attOn() and WD.index) then return end
  local parts = {}
  for _, a in ipairs(WD.Attunements()) do if a.last then parts[#parts + 1] = a.last .. ":" .. a.done end end
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
  send("A\t" .. table.concat(parts, ","))
end
local asked = -1e9
function WD.AskAttune()
  if not attOn() or GetTime() - asked < 300 then return end
  asked = GetTime()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
  send("R")
end
-- the guild on one attunement: { { name, done, of } ... } (attuned first)
function WD.GuildOn(a)
  local out = {}
  for who, st in pairs(WD.guildAtt) do
    local n = st[a.last]
    if n and n > 0 then out[#out + 1] = { name = who, done = n, of = #a.chain } end
  end
  table.sort(out, function(x, y) if x.done ~= y.done then return x.done > y.done end return x.name < y.name end)
  return out
end
GL.Register("QUEST_TURNED_IN")
GL:On("QUEST_TURNED_IN", function(q)
  if not WD.index then return end
  for _, a in ipairs(WD.Attunements()) do
    for _, st in ipairs(a.chain) do if st.id == q then C_Timer.After(2, WD.SendAttune); return end end
  end
end)
GL:On("READY", function() C_Timer.After(25, function() if attOn() then WD.Build(function() WD.SendAttune() end) end end) end)

function WD.Receive(prefix, msg, channel, sender)
  if prefix ~= PREFIX or channel ~= "GUILD" then return end
  local raw = Q.Plain(msg)
  if type(raw) == "string" and (raw:sub(1, 2) == "A\t" or raw == "R") then
    local who = (Q.Plain(sender) or ""):match("^([^%-]+)")
    local me = UnitName and UnitName("player")
    if not who or who == me or Q.Get("qGuildAttune") == false then return end
    if raw == "R" then C_Timer.After(math.random() * 4, WD.SendAttune); return end
    local st = { t = time() }
    for last, n in raw:sub(3):gmatch("(%d+):(%d+)") do st[tonumber(last)] = tonumber(n) end
    WD.guildAtt[who] = st
    GL:Fire("GUILD_ATTUNE_CHANGED")
    return
  end
  if not Q.Get("qGuildMap") then return end
  msg, sender = Q.Plain(msg), Q.Plain(sender)
  if type(msg) ~= "string" or type(sender) ~= "string" then return end
  local parts = {}
  for p in (msg .. "\t"):gmatch("([^\t]*)\t") do parts[#parts + 1] = p end
  local kind, a, b, c, d, e, tok = parts[1], parts[2], parts[3], parts[4], parts[5], parts[6], parts[7]
  local who = sender:match("^([^%-]+)") or sender
  if kind == "G" then if a ~= token then WD.members[who] = nil end
  elseif kind == "P" and tok ~= token then
    if UnitInParty and UnitInParty(who) then return end -- the game shows your group itself
    WD.members[who] = { map = tonumber(a), x = tonumber(b), y = tonumber(c), class = d, level = tonumber(e), t = GetTime() }
  elseif kind == "Q" and a ~= token then WD.SendPosition(true)
  end
  GL:Fire("GUILD_MAP_CHANGED")
end
GL:On("CHAT_MSG_ADDON", WD.Receive)
function WD.OnMap(mapID)
  local out, t = {}, GetTime()
  for who, m in pairs(WD.members) do
    if t - m.t > 180 then WD.members[who] = nil
    elseif m.map == mapID then out[#out + 1] = { name = who, x = m.x, y = m.y, class = m.class, level = m.level } end
  end
  return out
end
local ticker
function WD.ApplyGuild()
  if ticker then ticker:Cancel(); ticker = nil end
  if Q.Get("qGuildMap") then
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
    if C_Timer.NewTicker then ticker = C_Timer.NewTicker(5, function() WD.SendPosition(false) end) end
    if on() then send("Q\t" .. token) end
  else
    if not last.gone then send("G\t" .. token); last.gone = true end
    wipe(WD.members)
  end
end
Q.OnChange("qGuildMap", WD.ApplyGuild)
GL:On("READY", function() C_Timer.After(8, WD.ApplyGuild) end)

-- ------------------------------------------------------------------ boss kills (Data\DungeonEncounters.lua)
-- the game's ENCOUNTER_END names the fight; its bosses are remembered per character with the time
GL.Register("ENCOUNTER_END")
function WD.Kills()
  GL.db.kills = GL.db.kills or {}
  local k = GL.CharKey()
  GL.db.kills[k] = GL.db.kills[k] or {}
  return GL.db.kills[k]
end
function WD.OnEncounter(id, name, _, _, success)
  if success ~= 1 and success ~= true then return end
  local e = GL.DUNGEON_ENCOUNTERS and GL.DUNGEON_ENCOUNTERS[id]
  local kills = WD.Kills()
  local now = time()
  if e then
    kills[e[2]] = now
    for _, other in ipairs(e.also or {}) do kills[other] = now end
  elseif name then kills[name] = now end
  GL:Fire("BOSS_KILLED", e and e[2] or name)
end
GL:On("ENCOUNTER_END", WD.OnEncounter)
-- when you last killed a boss (seconds ago), nil if never
function WD.KilledAgo(boss)
  local t = boss and WD.Kills()[boss]
  return t and (time() - t) or nil
end
function WD.Ago(s)
  if s < 3600 then return ("%d min ago"):format(math.max(1, math.floor(s / 60))) end
  if s < 86400 then return ("%d h ago"):format(math.floor(s / 3600)) end
  return ("%d days ago"):format(math.floor(s / 86400))
end
-- the keys a dungeon needs or has (Data\DungeonKeys.lua): by its name or its map parts
function WD.Keys(name)
  local K = GL.DUNGEON_KEYS or {}
  local out, seen = {}, {}
  local names = { name }
  for _, k in ipairs(GL.DMap and GL.DMap.Keys(name) or {}) do names[#names + 1] = k end
  for _, n in ipairs(names) do
    for _, k in ipairs(K[n] or {}) do if not seen[k.name] then seen[k.name] = true; out[#out + 1] = k end end
  end
  return out
end
-- the drop chance of an item from a boss, in percent (Data\DungeonDropChance.lua)
function WD.DropChance(dname, boss, item)
  if not GL.GetDropChance then return nil end
  local names = { dname }
  for _, k in ipairs(GL.DMap and GL.DMap.Keys(dname) or {}) do names[#names + 1] = k end
  for _, n in ipairs(names) do
    local c, kills = GL.GetDropChance(n, boss, item)
    if c then return c, kills end
  end
end
