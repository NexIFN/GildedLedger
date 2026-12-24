-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Where gear comes from: quest rewards, drops and vendors for every wearable item, read from Questie's
-- database when Questie is installed. Nothing is copied from it; it is read in the game, a little per frame.
local _, GL = ...
local Src = { items = nil, state = "idle" }
GL.GearSources = Src

-- QuestieDB (installed with Questie) shares its database as LibQuestieDB; newer versions hand it out through
-- GetLibQuestieDB(contract, who) instead. Try both, once each.
local cached
local function usable(L)
  return type(L) == "table" and type(L.Item) == "table" and type(L.Item.GetAllIds) == "function" and type(L.Item.Get) == "function"
end
local function lib()
  if cached then return cached end
  local L = rawget(_G, "LibQuestieDB")
  if usable(L) then cached = L; Src.via = "LibQuestieDB"; return L end
  local ask = rawget(_G, "GetLibQuestieDB")
  if type(ask) == "function" then
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local contract = tonumber(meta and meta("Questie", "X-QuestieDB-Contract") or "") or 6
    local ok, got = pcall(ask, contract, "GildedLedger")
    if ok and usable(got) then cached = got; Src.via = "GetLibQuestieDB(" .. contract .. ")"; return got end
  end
  return nil
end
function Src:Available() return lib() ~= nil end
Src.Lib = lib
function Src.Forget() cached = nil; if GL.Nav then GL.Nav.Forget() end end -- look for the database again

-- why there is no database, in words
function Src:Problem()
  if self:Available() then return self.problem end
  local loaded = C_AddOns and C_AddOns.IsAddOnLoaded or IsAddOnLoaded
  local questie = loaded and loaded("Questie")
  local db = loaded and loaded("QuestieDB")
  if not questie and not db then return "Questie is not installed or not enabled." end
  if not db then return "Questie is on but its QuestieDB addon is not. Enable QuestieDB in your addon list." end
  return "QuestieDB is on but did not share its database. Update Questie and QuestieDB."
end

-- what to say when an item has no source: with Questie's database read, it isn't a quest reward, vendor item or
-- named drop there (most often a world drop, from any mob near its level); without it, why it can't be read
function Src:NoneText()
  if self:Available() then
    return "no quest, vendor or named drop for it in Questie's database - most likely a world drop (any mob around its level can drop it; try the auction house)"
  end
  return "no source known - " .. (self:Problem() or "Questie's database can't be read")
end

local function get(kind, id, key)
  local L = lib()
  if not (L and L[kind] and L[kind].Get) then return nil end
  local ok, v = pcall(L[kind].Get, id, key)
  if ok then return v end
end
Src.Get = get
local function hasKey(kind, key)
  local meta = lib().Meta and lib().Meta[kind .. "Meta"]
  local keys = meta and meta[kind:lower() .. "Keys"]
  if not keys then return true end -- unknown layout: just try
  return keys[key] ~= nil
end

local areaNames = {}
local function area(id)
  if not id or id <= 0 then return nil end
  if areaNames[id] == nil then
    local name = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(id)
    areaNames[id] = name or false
  end
  return areaNames[id] or nil
end

local function myFaction()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end

-- NPC facts, cached
local npcs = {}
local function npc(id)
  local n = npcs[id]
  if n == nil then
    local name = get("Npc", id, "name")
    if name then
      local zoneId = get("Npc", id, "zoneID")
      n = { id = id, name = name, zone = area(zoneId), zoneId = zoneId, min = get("Npc", id, "minLevel"), max = get("Npc", id, "maxLevel"),
            faction = get("Npc", id, "friendlyToFaction"), title = get("Npc", id, "subName"), rank = get("Npc", id, "rank") }
    else n = false end
    npcs[id] = n
  end
  return n or nil
end

local quests = {}
local function quest(id)
  local q = quests[id]
  if q == nil then
    local name = get("Quest", id, "name")
    if name then
      local zoneOrSort = get("Quest", id, "zoneOrSort")
      q = { id = id, name = name, level = get("Quest", id, "questLevel"), req = get("Quest", id, "requiredLevel"),
            zone = type(zoneOrSort) == "number" and zoneOrSort > 0 and area(zoneOrSort) or nil,
            zoneId = type(zoneOrSort) == "number" and zoneOrSort > 0 and zoneOrSort or nil,
            races = get("Quest", id, "requiredRaces"), classes = get("Quest", id, "requiredClasses") }
    else q = false end
    quests[id] = q
  end
  return q or nil
end

-- Can this character take the quest? Questie's race and class masks: bit (id - 1) for each race / class id, 0 or none = all.
local function hasBit(mask, id)
  if type(mask) ~= "number" or mask <= 0 or not id then return true end
  local b = 2 ^ (id - 1)
  return math.floor(mask / b) % 2 == 1
end
function Src.CanTake(q)
  if not q then return false end
  local raceId = UnitRace and select(3, UnitRace("player"))
  local classId = UnitClass and select(3, UnitClass("player"))
  return hasBit(q.races, raceId) and hasBit(q.classes, classId)
end
Src.HasBit = hasBit

local function levels(n)
  if not (n and n.min) then return "" end
  return n.max and n.max ~= n.min and (" (level %d-%d)"):format(n.min, n.max) or (" (level %d)"):format(n.min)
end

-- Everything for one item: { level hint, sources }
function Src:ForItem(id)
  local out, hint = {}, nil
  local fac = myFaction()
  local function note(l) if l and l > 0 and (not hint or l < hint) then hint = l end end
  if hasKey("Item", "questRewards") then
    for _, qid in ipairs(get("Item", id, "questRewards") or {}) do
      local q = quest(qid)
      -- a quest the other faction, another race or another class gets is no way to get it for you
      if q and Src.CanTake(q) then
        out[#out + 1] = { kind = "Quest", who = q.name .. (q.level and q.level > 0 and (" (level %d)"):format(q.level) or ""), zone = q.zone,
                          zoneId = q.zoneId, quest = qid, level = q.level, req = q.req, db = true }
        note(q.req or q.level)
      end
      if #out >= 3 then break end
    end
  end
  local drops = get("Item", id, "npcDrops") or {}
  if #drops > 6 then
    out[#out + 1] = { kind = "Drop", who = "creatures all over (world drop)", world = true, db = true, npcs = drops }
    -- its level: the middle level of the creatures that drop it
    local lv = {}
    for i = 1, math.min(#drops, 15) do local n = npc(drops[i]); if n and n.min then lv[#lv + 1] = n.min end end
    table.sort(lv)
    if #lv > 0 then note(lv[math.ceil(#lv / 2)]) end
  else
    for _, nid in ipairs(drops) do
      local n = npc(nid)
      -- a creature friendly to your side can't be killed for its loot
      local friendly = n and n.faction and fac and tostring(n.faction):find(fac, 1, true)
      if n and not friendly then
        out[#out + 1] = { kind = "Drop", who = n.name .. levels(n), zone = n.zone, zoneId = n.zoneId, npc = nid, npcName = n.name, rank = n.rank, db = true }
        note(n.min)
      end
    end
  end
  for _, nid in ipairs(get("Item", id, "vendors") or {}) do
    local n = npc(nid)
    if n and (not n.faction or not fac or tostring(n.faction):find(fac)) then
      -- a vendor's own level says nothing about what it sells, so it gives no level hint
      out[#out + 1] = { kind = "Vendor", who = n.name .. (n.title and (" <" .. n.title .. ">") or ""), zone = n.zone, zoneId = n.zoneId, npc = nid, npcName = n.name, db = true }
    end
  end
  local req = hasKey("Item", "requiredLevel") and get("Item", id, "requiredLevel")
  if type(req) == "number" and req > 0 then hint = req end
  return hint, out
end

-- Read every wearable item once per session, a few milliseconds per frame.
function Src:Build()
  if not self:Available() then return end
  -- a failed read is tried again, at most once a minute
  if self.state == "failed" and GetTime() - (self.failedAt or 0) > 60 then self.state = "idle" end
  if self.state ~= "idle" then return end
  self.state = "building"
  GL.Run("gearsources", function()
    local ok, ids = pcall(lib().Item.GetAllIds, true)
    if not ok or type(ids) ~= "table" then
      self.state, self.failedAt = "failed", GetTime()
      self.problem = "Questie's item list could not be read: " .. tostring(ids)
      if GL.LogError then GL.LogError("gear sources: " .. tostring(ids)) end
      return
    end
    local items, count = {}, 0
    local kinds = { total = 0, wearable = 0, Quest = 0, Dungeon = 0, Drop = 0, Vendor = 0 }
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    for id in pairs(ids) do
      GL.Yield()
      kinds.total = kinds.total + 1
      local _, _, _, loc = instant(id)
      if loc and GL.Gear.Wearable[loc] then
        kinds.wearable = kinds.wearable + 1
        local hint, sources = self:ForItem(id)
        if #sources > 0 then
          items[id] = { hint = hint, sources = sources, name = get("Item", id, "name"), ilvl = get("Item", id, "itemLevel"),
                        req = get("Item", id, "requiredLevel") }
          count = count + 1
        end
        local seen = {}
        for _, s in ipairs(sources) do
          local k = (s.kind == "Drop" and s.zoneId and GL.Nav.IsDungeon(s.zoneId)) and "Dungeon" or s.kind
          if not seen[k] then seen[k] = true; kinds[k] = (kinds[k] or 0) + 1 end
        end
      end
    end
    self.items, self.count, self.kinds, self.state, self.problem = items, count, kinds, "ready", nil
    GL.Gear.dirty = true
    GL:Fire("GEAR_SOURCES_READY")
  end)
end

-- The items worth considering for a level: from about 15 levels below up to the level itself
-- (plus a few levels ahead, for the Quest tab's "coming up" gear).
function Src:Near(level, ahead)
  if not self.items then self:Build(); return {} end
  local out = {}
  local top = level + (ahead or 0)
  for id, it in pairs(self.items) do
    GL.Yield()
    if not it.hint or (it.hint <= top and it.hint >= level - 15) then out[id] = it end
  end
  return out
end

Src.Npc, Src.Quest, Src.Area = npc, quest, area

-- Read Questie's gear in the background a little after login, so the Best in slot page has it ready when opened.
-- (Out of combat only; it uses the normal small background budget, or the bigger one once you open the page.)
local function prebuild()
  if InCombatLockdown and InCombatLockdown() then C_Timer.After(10, prebuild); return end
  if Src:Available() and Src.state == "idle" and not Src.items then Src:Build() end
end
GL:On("READY", function() C_Timer.After(20, prebuild) end)
GL.Focus("gearsources", function() local UI = GL.UI; return UI and UI.frame and UI.frame:IsShown() and UI.current == "gear" end)

