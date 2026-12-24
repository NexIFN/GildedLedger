-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gathering: Mining, Herbalism and Skinning. What each node needs, where they are, and where to farm right now.
--   * What a node needs: the game's well-known requirements as a starting point, replaced by what your own game
--     says ("Requires Mining 125" on a node you can't gather yet, or in its tooltip).
--   * Where: every node you gather is remembered (zone and spot), and Questie's database adds every spawn it
--     knows, read in the game.
--   * The chance of a point: certain while a node is orange (under 25 points past its need), then falling to
--     nothing at 100 past it (grey).
-- Also a session tracker for every profession: points gained and points an hour, and for gathering what you
-- picked up and what it's worth.
local _, GL = ...
local G = {}
GL.Gather = G
local Nav = GL.Nav

G.PROFS = { Mining = true, Herbalism = true, Skinning = true }
-- professions shown from the leveling guide alone (no nodes): Fishing, and a rogue's Lockpicking
G.GUIDE_ONLY = { Fishing = true, Lockpicking = true }
G.ICON = { Mining = "Trade_Mining", Herbalism = "Trade_Herbalism", Skinning = "INV_Misc_Pelt_Wolf_01" }
G.ORANGE, G.GREY = 25, 100

-- the game's long-standing requirements (Blizzard's numbers); your own game's word replaces any of them
local NEED = {
  Mining = { ["Copper Vein"] = 1, ["Tin Vein"] = 65, ["Incendicite Mineral Vein"] = 65, ["Silver Vein"] = 75,
    ["Lesser Bloodstone Deposit"] = 75, ["Iron Deposit"] = 125, ["Indurium Mineral Vein"] = 150, ["Gold Vein"] = 155,
    ["Mithril Deposit"] = 175, ["Truesilver Deposit"] = 230, ["Dark Iron Deposit"] = 230, ["Small Thorium Vein"] = 245,
    ["Rich Thorium Vein"] = 275 },
  Herbalism = { Peacebloom = 1, Silverleaf = 1, Earthroot = 15, Mageroyal = 50, Briarthorn = 70, Stranglekelp = 85,
    Bruiseweed = 100, ["Wild Steelbloom"] = 115, ["Grave Moss"] = 120, Kingsblood = 125, Liferoot = 150, Fadeleaf = 160,
    Goldthorn = 170, ["Khadgar's Whisker"] = 185, Wintersbite = 195, Firebloom = 205, ["Purple Lotus"] = 210,
    ["Arthas' Tears"] = 220, Sungrass = 230, Blindweed = 235, ["Ghost Mushroom"] = 245, Gromsblood = 250,
    ["Golden Sansam"] = 260, Dreamfoil = 270, ["Mountain Silversage"] = 280, Plaguebloom = 285, Icecap = 290,
    ["Black Lotus"] = 300 },
}
G.NEED = NEED
-- "Ooze Covered Mithril Deposit" and the like need what the plain node needs
local function baseName(name) return (name or ""):gsub("^Ooze Covered ", ""):gsub("^Hakkari ", "") end

local function db()
  GL.db.gather = GL.db.gather or { nodes = {}, need = {}, skins = {}, skinNeed = {} }
  return GL.db.gather
end

-- which profession a node belongs to, by its name
function G.ProfOf(name)
  local b = baseName(name)
  if NEED.Mining[b] or b:find(" Vein$") or b:find(" Deposit$") then return "Mining" end
  if NEED.Herbalism[b] then return "Herbalism" end
  local own = db().need[name]
  return own and own.p or nil
end

-- what a node needs: yours first, then the game's usual number; nil when neither is known
function G.Need(name)
  local own = db().need[name] or db().need[baseName(name)]
  if own then return own.r, true end
  local b = baseName(name)
  return NEED.Mining[b] or NEED.Herbalism[b], false
end

-- skinning: a creature's level decides (the game's rule: up to level 20, (level - 10) x 10; above, level x 5)
function G.SkinNeed(level)
  local own = db().skinNeed[level]
  if own then return own, true end
  if level <= 10 then return 1, false end
  if level <= 20 then return (level - 10) * 10, false end
  return level * 5, false
end

function G.Colour(need, skill)
  if not (need and skill) then return nil end
  local d = skill - need
  if d < 0 then return "red" elseif d < G.ORANGE then return "orange" elseif d < 50 then return "yellow"
  elseif d < G.GREY then return "green" end
  return "grey"
end
G.COLOURS = { red = { 0.9, 0.25, 0.2 }, orange = { 1, 0.5, 0.15 }, yellow = { 1, 0.9, 0.2 }, green = { 0.3, 0.85, 0.3 }, grey = { 0.55, 0.55, 0.55 } }

function G.Chance(need, skill)
  if not (need and skill) or skill < need then return 0 end
  local d = skill - need
  if d < G.ORANGE then return 1 end
  if d >= G.GREY then return 0 end
  return (G.GREY - d) / (G.GREY - G.ORANGE)
end

-- ---------------------------------------------------------------- learning from the game
local PROF_WORDS = { Mining = "Mining", Herbalism = "Herbalism", Skinning = "Skinning" }
-- "Requires Mining 125" / "Requires Herbalism (150)": the profession and the number
local function readRequirement(text)
  if type(text) ~= "string" then return end
  for prof, word in pairs(PROF_WORDS) do
    local n = text:match(word .. "%D-(%d+)")
    if n then return prof, tonumber(n) end
  end
end
G.ReadRequirement = readRequirement

local function learnNeed(name, prof, need)
  if not (name and prof and need) or name == "" then return end
  local d = db()
  local old = d.need[name]
  if old and old.r == need then return end
  d.need[name] = { p = prof, r = need }
  GL:Fire("GATHER_CHANGED")
end

-- the tooltip of a node in the world: its name on top, "Requires ..." under it
local function scanTooltip(tip)
  if not tip or (tip.GetUnit and tip:GetUnit()) then return end
  local first = _G[tip:GetName() .. "TextLeft1"]
  local name = first and first:GetText()
  if not name then return end
  for i = 2, math.min(tip:NumLines() or 0, 5) do
    local line = _G[tip:GetName() .. "TextLeft" .. i]
    local prof, need = readRequirement(line and line:GetText())
    if prof and prof ~= "Skinning" then learnNeed(name, prof, need); G.lastName = name; return end
  end
end
GL:On("READY", function()
  if GameTooltip and GameTooltip.HookScript then GameTooltip:HookScript("OnShow", scanTooltip) end
end)

-- the spell you started: Mining, Herb Gathering or Skinning, and on what
local GATHER_SPELL = { Mining = "Mining", ["Herb Gathering"] = "Herbalism", Herbalism = "Herbalism", Skinning = "Skinning" }
local pending
GL:On("UNIT_SPELLCAST_SENT", function(unit, target, _, spellID)
  if unit ~= "player" then return end
  local name = spellID and ((C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(spellID)) or (GetSpellInfo and GetSpellInfo(spellID)))
  local prof = name and GATHER_SPELL[name]
  if not prof then pending = nil; return end
  pending = { prof = prof, target = target, t = GetTime(), level = prof == "Skinning" and UnitLevel and UnitLevel("target") or nil }
end)
-- the game refused: "Requires Mining 125" names what the node (or creature) needs
GL:On("UI_ERROR_MESSAGE", function(_, message)
  local prof, need = readRequirement(message)
  if not prof then return end
  if prof == "Skinning" then
    local level = UnitLevel and UnitLevel("target")
    if level and level > 0 then db().skinNeed[level] = need; GL:Fire("GATHER_CHANGED") end
    return
  end
  local name = (pending and pending.prof == prof and GetTime() - pending.t < 5 and pending.target) or G.lastName
  learnNeed(name, prof, need)
end)

-- you gathered it: remember the spot (spots within a few yards are one), and what it gave
local function remember(prof, name, level)
  local map, x, y = Nav.Player()
  if not map then return end
  local d = db()
  if prof == "Skinning" then
    if not level or level < 1 then return end
    d.skins[map] = d.skins[map] or {}
    d.skins[map][level] = (d.skins[map][level] or 0) + 1
  else
    if not name or name == "" then return end
    d.nodes[map] = d.nodes[map] or {}
    local list = d.nodes[map]
    for _, n in ipairs(list) do
      if n.n == name and math.abs(n.x - x) < 0.006 and math.abs(n.y - y) < 0.006 then
        n.c = (n.c or 1) + 1; n.t = time()
        if GL.GatherPins then pcall(GL.GatherPins.Gathered, name) end
        return
      end
    end
    list[#list + 1] = { n = name, p = prof, x = x, y = y, c = 1, t = time() }
    if GL.GatherPins then pcall(GL.GatherPins.Gathered, name) end
    -- you could gather it, so it needs no more than your skill (a node we knew nothing about gets a ceiling)
    local skill = G.Skill(prof)
    if skill and not G.Need(name) then db().need[name] = { p = prof, r = skill, ceiling = true } end
  end
  GL:Fire("GATHER_CHANGED")
end

GL:On("LOOT_OPENED", function()
  if not pending or GetTime() - pending.t > 15 then return end
  local p = pending
  pending = nil
  remember(p.prof, p.target, p.level)
  -- what this session picked up
  local s = G.session[p.prof]
  if s and GetNumLootItems and GetLootSlotLink then
    for i = 1, GetNumLootItems() do
      local link = GetLootSlotLink(i)
      local id = link and tonumber(link:match("item:(%d+)"))
      local _, _, qty = GetLootSlotInfo(i)
      if id then s.items[id] = (s.items[id] or 0) + math.max(qty or 1, 1) end
    end
  end
end)

-- ---------------------------------------------------------------- your skill and the session
function G.Skill(prof)
  if GetProfessions and GetProfessionInfo then
    for _, i in ipairs({ GetProfessions() }) do
      local name, _, rank, max = GetProfessionInfo(i)
      if name == prof then return rank, max end
    end
  end
  -- a skill that isn't a profession (Lockpicking): the skill list
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() or 0 do
      local name, _, _, rank, _, _, max = GetSkillLineInfo(i)
      if name == prof then return rank, max end
    end
  end
end

-- the leveling guide as a ladder (Fishing, Lockpicking): each step with its range and where, coloured for you
function G.GuideLadder(prof, skill)
  local guide = GL.GATHER_GUIDE and GL.GATHER_GUIDE[prof]
  local rows = {}
  if not guide then return rows end
  skill = skill or 1
  local side = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A"
  for _, st in ipairs(guide.steps or {}) do
    local zones = {}
    for _, z in ipairs(st[side] or {}) do zones[#zones + 1] = z end
    for _, z in ipairs(st.B or {}) do zones[#zones + 1] = z end
    local what = {}
    for i, id in ipairs(st.items or {}) do if i <= 2 then what[#what + 1] = GL.ItemName(id) end end
    for i, m in ipairs(st.mobs or st.objs or {}) do if i <= 2 then what[#what + 1] = m end end
    local now = skill >= st[1] and skill < st[2]
    local done = skill >= st[2]
    rows[#rows + 1] = { name = ("%d - %d  %s"):format(st[1], st[2], zones[1] or ""), need = st[1], own = true, spots = 0, mine = 0,
      prof = prof, colour = now and "orange" or done and "grey" or "red", chance = now and 1 or 0,
      sub = table.concat(what, ", ") .. (#zones > 1 and ("  |cffb39e7d+%d more zones|r"):format(#zones - 1) or ""),
      text = now and "|cffff8026now|r" or done and "|cff8c8c8cdone|r" or ("|cffe64040at %d|r"):format(st[1]), now = now }
  end
  return rows
end

-- points gained since you started (a break of half an hour starts again)
G.session = {}
local function skillsNow()
  local out = {}
  if not (GetProfessions and GetProfessionInfo) then return out end
  for _, i in ipairs({ GetProfessions() }) do
    local name, _, rank = GetProfessionInfo(i)
    if name then out[name] = rank end
  end
  return out
end
function G.Track()
  local now = GetTime()
  for prof, rank in pairs(skillsNow()) do
    local s = G.session[prof]
    if not s or now - s.last > 1800 then
      s = { start = rank, rank = rank, began = now, last = now, items = {} }
      G.session[prof] = s
    elseif rank ~= s.rank then
      s.rank, s.last = rank, now
      if s.gained == nil or rank > s.start then s.gained = rank - s.start end
    end
  end
end
-- { gained, perHour, minutes, worth } for a profession this session
function G.Session(prof)
  local s = G.session[prof]
  if not s then return nil end
  local gained = (s.rank or s.start) - s.start
  local mins = math.max((s.last - s.began) / 60, 0)
  local worth = 0
  for id, n in pairs(s.items or {}) do
    local price = GL.AuctionPrice and GL.AuctionPrice(id)
    if not price and GL.Profit then price = GL.Profit:VendorPays(id) end
    worth = worth + (price or 0) * n
  end
  local elapsed = math.max((GetTime() - s.began) / 3600, 1 / 60)
  return { gained = gained, perHour = gained > 0 and mins >= 3 and math.floor(gained / ((s.last - s.began) / 3600) + 0.5) or nil,
           minutes = math.floor((GetTime() - s.began) / 60), worth = worth, goldHour = worth > 0 and math.floor(worth / elapsed) or nil }
end
for _, e in ipairs({ "SKILL_LINES_CHANGED", "PLAYER_ENTERING_WORLD", "TRADE_SKILL_LIST_UPDATE" }) do GL:On(e, function() G.Track() end) end

-- ---------------------------------------------------------------- what's out there
-- every node of a profession we know of: { [name] = { need, own (the game told you), maps = { [map] = spots }, points } }
local questieNodes -- read once a session: Questie's objects whose names are nodes
local function fromQuestie()
  if questieNodes ~= nil then return questieNodes or nil end
  questieNodes = false
  local L = GL.GearSources and GL.GearSources.Lib and GL.GearSources.Lib()
  if not (L and L.Object and L.Object.GetAllIds and L.Object.Get) then return nil end
  local ok, ids = pcall(L.Object.GetAllIds, true)
  if not ok or type(ids) ~= "table" then return nil end
  local out = {}
  for id in pairs(ids) do
    local okN, name = pcall(L.Object.Get, id, "name")
    local prof = okN and type(name) == "string" and G.ProfOf(name)
    if prof then
      local okS, spawns = pcall(L.Object.Get, id, "spawns")
      if okS and type(spawns) == "table" then
        local e = out[name] or { prof = prof, spawns = {} }
        for area, list in pairs(spawns) do
          if type(list) == "table" then
            local into = e.spawns[area] or {}
            for _, c in ipairs(list) do
              if type(c) == "table" and c[1] and c[1] >= 0 then into[#into + 1] = { c[1] / 100, c[2] / 100 } end
            end
            e.spawns[area] = into
          end
        end
        out[name] = e
      end
    end
  end
  questieNodes = out
  return out
end
function G.Forget() questieNodes = nil end

function G.Nodes(prof)
  local out = {}
  local function entry(name)
    local e = out[name]
    if not e then
      local need, own = G.Need(name)
      e = { name = name, need = need, own = own, maps = {}, points = {}, mine = 0 }
      out[name] = e
    end
    return e
  end
  -- yours
  for map, list in pairs(db().nodes) do
    for _, n in ipairs(list) do
      if n.p == prof then
        local e = entry(n.n)
        e.maps[map] = (e.maps[map] or 0) + 1
        e.mine = e.mine + 1
        e.points[#e.points + 1] = { map = map, x = n.x, y = n.y, label = n.n, mine = true }
      end
    end
  end
  -- Questie's
  for name, q in pairs(fromQuestie() or {}) do
    if q.prof == prof then
      local e = entry(name)
      for area, list in pairs(q.spawns) do
        local map = Nav.MapFor(area)
        if map then
          e.maps[map] = (e.maps[map] or 0) + #list
          for i, c in ipairs(list) do
            e.points[#e.points + 1] = { map = map, x = c[1], y = c[2], label = name }
            if i >= 60 then break end -- plenty to find the nearest
          end
        end
      end
    end
  end
  -- the ones we know the need of but have seen nowhere (so the ladder still shows them)
  for name in pairs(NEED[prof] or {}) do entry(name) end
  return out
end

-- the ladder: each node by what it needs, with its colour and chance at your skill
function G.Ladder(prof, skill)
  local rows = {}
  for _, e in pairs(G.Nodes(prof)) do
    if e.need then
      local spots = 0
      for _, n in pairs(e.maps) do spots = spots + n end
      rows[#rows + 1] = { name = e.name, need = e.need, own = e.own, spots = spots, mine = e.mine,
                          colour = G.Colour(e.need, skill), chance = G.Chance(e.need, skill), maps = e.maps, points = e.points }
    end
  end
  table.sort(rows, function(a, b) if a.need ~= b.need then return a.need < b.need end return a.name < b.name end)
  return rows
end

local function mapName(map)
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  return info and info.name or ("Map " .. map)
end
local function isZone(map)
  local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
  local zone = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
  return not (info and info.mapType and info.mapType < zone)
end

-- the zones where gathering gives you points now, best first: { map, name, score, nodes = { {name, chance, spots} } }
function G.WhereToFarm(prof, skill, max)
  local zones = {}
  if prof == "Skinning" then
    for map, levels in pairs(db().skins) do
      for level, count in pairs(levels) do
        local p = G.Chance(G.SkinNeed(level), skill)
        if p > 0 then
          local z = zones[map] or { map = map, score = 0, nodes = {} }
          z.score = z.score + count * p
          z.nodes[#z.nodes + 1] = { name = ("Level %d creatures"):format(level), chance = p, spots = count }
          zones[map] = z
        end
      end
    end
  else
    for _, e in pairs(G.Nodes(prof)) do
      local p = e.need and G.Chance(e.need, skill) or 0
      if p > 0 then
        for map, spots in pairs(e.maps) do
          if isZone(map) then
            local z = zones[map] or { map = map, score = 0, nodes = {} }
            z.score = z.score + spots * p
            z.nodes[#z.nodes + 1] = { name = e.name, chance = p, spots = spots, colour = G.Colour(e.need, skill) }
            zones[map] = z
          end
        end
      end
    end
  end
  local list = {}
  for _, z in pairs(zones) do
    table.sort(z.nodes, function(a, b) if a.chance ~= b.chance then return a.chance > b.chance end return a.spots > b.spots end)
    z.name = mapName(z.map)
    list[#list + 1] = z
  end
  table.sort(list, function(a, b) if a.score ~= b.score then return a.score > b.score end return a.map < b.map end)
  for i = #list, (max or 8) + 1, -1 do list[i] = nil end
  return list
end

-- every spot of a node that gives you points now (in one zone, or anywhere): for the arrow
function G.UsefulPoints(prof, skill, map)
  local out = {}
  for _, e in pairs(G.Nodes(prof)) do
    if e.need and G.Chance(e.need, skill) > 0 then
      for _, p in ipairs(e.points) do
        if not map or p.map == map then out[#out + 1] = p end
      end
    end
  end
  return out
end

-- the arrow: to the nearest spot of a node that still gives you points (it re-picks the nearest as you move)
function G.Go(prof, map)
  local skill = G.Skill(prof) or 1
  local points = G.UsefulPoints(prof, skill, map)
  if #points == 0 then
    GL:Print(("No %s spots known that still give you points%s. Gather a few and they're remembered."):format(prof, map and " in that zone" or ""))
    return
  end
  GL.db.trip = { name = map and mapName(map) or prof, title = prof, points = points,
                 text = ("Nearest %s node that gives skill-ups"):format(prof:lower()), gather = prof }
  GL.settings.arrow = true
  GL:Fire("TRIP_CHANGED")
end

-- the next tier up: the lowest need above your skill
function G.NextNeed(prof, skill)
  local best
  for _, e in pairs(G.Nodes(prof)) do
    if e.need and e.need > skill and (not best or e.need < best.need) then best = e end
  end
  return best
end

-- A herb or ore node's tooltip in the world gets the skill it needs and yours, coloured like the profession
-- window: "Mining 125   your skill: 110". The game gives such a tooltip only its text, so the node is known by name.
-- (Minimap tooltips are "secret" text on the Forever client; those are left alone.)
function G.NodeLine(name)
  local prof = name and G.ProfOf(name)
  local need = prof and G.Need(name)
  if not need then return nil end
  local mine = G.Skill(prof)
  return prof, need, mine, mine and G.Colour(need, mine) or nil
end
local function nodeTip(tt)
  if GL.settings.nodeTips == false or tt.glNode then return end
  if (tt.GetUnit and tt:GetUnit()) or (tt.GetItem and tt:GetItem()) then return end
  local fs = _G[(tt:GetName() or "GameTooltip") .. "TextLeft1"]
  local raw = fs and fs.GetText and fs:GetText()
  if type(raw) ~= "string" or (issecretvalue and issecretvalue(raw)) then return end
  local name = raw:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
  local prof, need, mine, colour = G.NodeLine(name)
  if not prof then return end
  tt.glNode = true
  local c = G.COLOURS[colour or "grey"]
  if mine then tt:AddDoubleLine(prof .. " " .. need, "your skill: " .. mine, c[1], c[2], c[3], 1, 1, 1)
  else tt:AddLine(prof .. " " .. need, 0.62, 0.62, 0.62) end
  tt:Show()
end
G.NodeTip = nodeTip
GL:On("READY", function()
  if not (GameTooltip and GameTooltip.HookScript) then return end
  GameTooltip:HookScript("OnShow", function(tt) pcall(nodeTip, tt) end)
  GameTooltip:HookScript("OnTooltipCleared", function(tt) tt.glNode = nil end)
  GameTooltip:HookScript("OnHide", function(tt) tt.glNode = nil end)
end)

-- ------------------------------------------------------------------ the leveling guide (Data\GatheringGuide.lua)
-- the guide's step for your skill: { from, to, zones (your side), items, mobs, note, smelt = { bar, how many } }
function G.GuideStep(prof, skill)
  local guide = GL.GATHER_GUIDE and GL.GATHER_GUIDE[prof]
  if not guide then return nil end
  skill = skill or 1
  local side = UnitFactionGroup and UnitFactionGroup("player") == "Horde" and "H" or "A"
  for _, st in ipairs(guide.steps or {}) do
    if skill >= st[1] and skill < st[2] or (st[2] >= 300 and skill >= st[1]) then
      local zones = {}
      for _, z in ipairs(st[side] or {}) do zones[#zones + 1] = z end
      for _, z in ipairs(st.B or {}) do zones[#zones + 1] = z end
      local out = { from = st[1], to = st[2], zones = zones, items = st.items or {}, mobs = st.mobs, lv = st.lv, objs = st.objs,
        note = st.note, rule = guide.rule, cook = st.cook, lure = st.lure }
      for _, sm in ipairs(guide.smelt or {}) do
        if skill >= sm[1] and skill < sm[2] then out.smelt = { bar = sm[3], n = sm[4] } end
      end
      if not out.smelt and guide.smeltNote and skill >= 138 and skill < 155 then out.smeltNote = guide.smeltNote end
      return out
    end
  end
end
-- one line for the guide step
function G.GuideLine(prof, skill)
  local st = G.GuideStep(prof, skill)
  if not st then return nil end
  local names = {}
  for i, id in ipairs(st.items) do if i <= 4 then names[#names + 1] = GL.ItemName(id) end end
  local bits = { ("|cffe6c98cGuide %d-%d:|r %s"):format(st.from, st.to, table.concat(st.zones, ", ")) }
  if st.mobs then bits[#bits + 1] = ("Skin: %s%s."):format(table.concat(st.mobs, ", "), st.lv and (" (level " .. st.lv .. ")") or "")
  elseif #names > 0 then bits[#bits + 1] = ("For: %s."):format(table.concat(names, ", ")) end
  if st.smelt then bits[#bits + 1] = ("Smelt about %d %s for points too."):format(st.smelt.n, GL.ItemName(st.smelt.bar) or "bars")
  elseif st.smeltNote then bits[#bits + 1] = st.smeltNote end
  if st.note then bits[#bits + 1] = st.note end
  return table.concat(bits, "  "), st
end

