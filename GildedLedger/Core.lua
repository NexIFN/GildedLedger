-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
local ADDON, GL = ...
_G.GildedLedger = GL

GL.defaults = { cut = 5, minProfit = 100, maxDeep = 200, useOwned = true, craftParts = true, levelMode = "cheapest", flightTimer = true, levelSellBack = true, levelTips = true, levelSafe = true, craftTimer = true, nodeTips = true, smelt = false, minimapAngle = 220, minimapHide = false, sound = true, tooltips = true, alerts = true, alertProfit = 10000, theme = "gilded", seasonal = true, effects = true, knownOnly = false, profitableOnly = false, canCraft = false, skillUps = false, useAlts = true, perf = "balanced", prices = "auto", sellTo = "ah", arrow = true, mapPin = true, tomtom = false, arrowScale = 1, gearNoDungeon = false, gearDungeonOnly = false, gearBuyable = false, gearZone = false }
GL.listeners = {}
-- 2.95.0: what the addon keeps about one of the game's own frames is kept here, never written on the frame: a field of ours on a
-- protected frame can make the game refuse a click on it. Gone with the frame.
local notes = setmetatable({}, { __mode = "k" })
function GL.Own(frame)
  local t = notes[frame]
  if not t then t = {}; notes[frame] = t end
  return t
end

function GL:On(msg, fn) self.listeners[msg] = self.listeners[msg] or {}; table.insert(self.listeners[msg], fn) end
-- Every listener runs fenced: one that fails (the Forever client hands out "secret" values in combat that can't be
-- compared or cut) is noted for /gl diagnose and shown once, instead of stopping the others or erroring on every event.
local shown = {}
-- what each event and background job costs, for /gl cpu: milliseconds and calls since login (or /gl cpu reset)
GL.cpu = { events = {}, jobs = {}, slow = {}, since = 0 }
local function charge(book, name, ms)
  local e = book[name]
  if not e then e = { ms = 0, n = 0, worst = 0 }; book[name] = e end
  e.ms, e.n = e.ms + ms, e.n + 1
  if ms > e.worst then e.worst = ms end
end
GL.CpuCharge = charge
-- something that runs by itself every so often, timed for /gl cpu (2.84.0): GL.Timed("name", fn)
function GL.Timed(name, fn)
  return function(...)
    local clock = debugprofilestop
    if not clock then return fn(...) end
    local t0 = clock()
    fn(...)
    charge(GL.cpu.events, name, clock() - t0)
  end
end
-- what this frame already cost outside the background jobs: they get that much less of it (2.96.1)
local spentAt, spent = nil, 0
function GL.Spent(ms)
  local now = GetTime and GetTime() or 0
  if spentAt ~= now then spentAt, spent = now, 0 end
  if ms then spent = spent + ms end
  return spent
end
function GL:Fire(msg, ...)
  local list = self.listeners[msg]
  if not list then return end
  local clock = debugprofilestop
  local t0 = clock and clock()
  local outer = not GL.firing
  GL.firing = true
  self:FireAll(list, msg, ...)
  if outer then
    GL.firing = nil
    if t0 and not coroutine.running() then GL.Spent(clock() - t0) end
  end
  if t0 then charge(GL.cpu.events, msg, clock() - t0) end
end
function GL:FireAll(list, msg, ...)
  for _, fn in ipairs(list) do
    if GL.strictErrors then fn(...)
    else
      local ok, err = pcall(fn, ...)
      if not ok then
        if GL.LogError then GL.LogError(msg .. ": " .. tostring(err)) end
        if not shown[err] then
          shown[err] = true
          local handler = geterrorhandler and geterrorhandler()
          if handler then handler(err) end
        end
      end
    end
  end
end
function GL:Print(text) print("|cffffd36aGilded Ledger:|r " .. text) end

function GL:InitDB()
  GildedLedgerDB = GildedLedgerDB or {}
  local db = GildedLedgerDB
  db.settings = db.settings or {}
  db.settings.look = nil -- (the classic ledger look went in 2.79.0)
  for k, v in pairs(self.defaults) do if db.settings[k] == nil then db.settings[k] = v end end
  db.markets = db.markets or {}
  db.vendor = db.vendor or {}
  -- 2.20: the gear roles became Geared Forever's talent specs, so an old role number means something else now
  if not db.gearSpecs then db.gearRole, db.gearSpecs = nil, true end
  self.db, self.settings = db, db.settings
end

-- Horde and Alliance have separate auction houses, so prices are stored per faction.
-- Blackwater: the neutral auction houses (goblin auctioneers in Gadgetzan, Booty Bay and Everlook) are a market of
-- their own that both factions share, with a 15% cut instead of 5%. While you stand at one, scans, prices and the
-- cut are Blackwater's; everywhere else they're your faction's. (Before 2.43.0 a scan there mixed into your faction's.)
-- Told apart in any client language (2.44.0): the auctioneer you're talking to by its NPC id, else the zone's map id
-- while the auction house is open (each of these zones has only the goblin auction house), else the town's name -
-- English, or any name learned while one of the first two said Blackwater. The NPC and map ids are the Classic-era
-- ones (Wowhead, Warcraft Wiki); the approach follows Broke Goblin's notes - no code of it is used.
GL.BLACKWATER_TOWNS = { ["Gadgetzan"] = true, ["Booty Bay"] = true, ["Everlook"] = true }
GL.BLACKWATER_NPCS = { [9858] = "Booty Bay", [15677] = "Booty Bay", [15681] = "Booty Bay", [8661] = "Gadgetzan", [9857] = "Everlook" }
GL.BLACKWATER_MAPS = { [1434] = "Booty Bay", [1446] = "Gadgetzan", [1452] = "Everlook" }
GL.BLACKWATER_CUT = 15
function GL.NpcIdOf(guid)
  if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then return nil end
  local kind, id = guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)%-")
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(id)
end
local function zoneName(f)
  local ok, z = pcall(f or function() end)
  if ok and type(z) == "string" and z ~= "" and not (issecretvalue and issecretvalue(z)) then return z end
end
function GL.AtBlackwaterTown()
  local learned = GL.db and GL.db.blackwaterZones or {}
  -- 1. the auctioneer in front of you
  local npc = UnitGUID and GL.NpcIdOf(UnitGUID("npc"))
  local town = npc and GL.BLACKWATER_NPCS[npc]
  -- 2. the zone, while the auction house is open
  if not town and GL.ahOpen and C_Map and C_Map.GetBestMapForUnit then
    local ok, map = pcall(C_Map.GetBestMapForUnit, "player")
    town = ok and map and GL.BLACKWATER_MAPS[map] or nil
  end
  if town then
    -- learn this client's name for the place, so it's known by name too
    local sub = zoneName(GetSubZoneText)
    if sub and not GL.BLACKWATER_TOWNS[sub] and GL.db then
      GL.db.blackwaterZones = GL.db.blackwaterZones or {}
      GL.db.blackwaterZones[sub] = true
    end
    return town
  end
  -- 3. the town's name
  for _, f in ipairs({ GetSubZoneText, GetMinimapZoneText, GetZoneText, GetRealZoneText }) do
    local z = zoneName(f)
    if z and (GL.BLACKWATER_TOWNS[z] or learned[z]) then return z end
  end
end
function GL.Cut() return GL.blackwater and GL.BLACKWATER_CUT or (GL.settings.cut or 5) end

-- The ruleset you play on: each one (Normal, PvP, Roleplay, Roleplay PvP, Hardcore) has auction houses of its own, so
-- an alt on another ruleset sees other prices. The game says which (C_GameRules); nil until it does (before login,
-- or a client without it). Saved per character so it holds after a /reload before the rules arrive. (2.44.0; the
-- rule names follow Broke Goblin's notes.)
GL.RULESETS = { normal = "Normal", pvp = "PvP", rp = "Roleplay", rppvp = "Roleplay PvP", hardcore = "Hardcore" }
function GL.RulesetFromGame()
  local G, E = C_GameRules, Enum and Enum.GameRule
  if G and G.IsHardcoreActive then
    local ok, hc = pcall(G.IsHardcoreActive)
    if ok and hc == true then return "hardcore" end
  end
  if not (G and G.IsGameRuleActive and E) then return nil end
  local function on(name)
    if E[name] == nil then return nil end
    local ok, v = pcall(G.IsGameRuleActive, E[name])
    if not ok or (issecretvalue and issecretvalue(v)) then return nil end
    return v and true or false
  end
  local hc, rp, pvp = on("HardcoreRuleset"), on("RPRuleset"), on("PvPRuleset")
  if hc then return "hardcore" end
  if hc == nil or rp == nil or pvp == nil then return nil end
  if rp and pvp then return "rppvp" end
  return rp and "rp" or pvp and "pvp" or "normal"
end
-- cached: GL:Market() is asked in tight loops. Read again at login and when the game says the rules changed.
function GL.Ruleset()
  if GL.ruleset then return GL.ruleset end
  local saved = GL.db and GL.db.rulesets and GL.db.rulesets[GL.CharKey()]
  return type(saved) == "table" and saved.r or nil
end
function GL.ReadRuleset()
  local r = GL.RulesetFromGame()
  if r then
    GL.ruleset = r
    if GL.db then
      GL.db.rulesets = GL.db.rulesets or {}
      local mine = GL.MyEntry(GL.db.rulesets, function() return {} end)
      mine.r = r
    end
  end
  return r
end

-- Your market: your faction's house (or Blackwater's) on your ruleset. Prices saved before 2.44.0 were by faction only;
-- the first character to log in with a known ruleset takes them over for its ruleset (GL.MoveMarkets).
function GL.MarketKey()
  local side = GL.blackwater and "Blackwater" or (UnitFactionGroup and UnitFactionGroup("player")) or "Neutral"
  local r = GL.Ruleset()
  return r and (r .. ":" .. side) or side, side, r
end
-- Prices saved by faction only (before 2.44.0) go to the first ruleset the game names for that faction.
function GL.MoveMarkets()
  local r = GL.Ruleset()
  if not (r and GL.db and GL.db.markets) then return end
  GL.db.marketsMoved = GL.db.marketsMoved or {}
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  for _, side in ipairs({ faction, "Blackwater" }) do
    local old, new = side and GL.db.markets[side], side and (r .. ":" .. side)
    if old and not GL.db.marketsMoved[side] then
      if not GL.db.markets[new] then GL.db.markets[new] = old end
      GL.db.markets[side], GL.db.marketsMoved[side] = nil, r
    end
  end
  GL.idIndex = nil
end
GL:On("PLAYER_ENTERING_WORLD", function() GL.ReadRuleset(); GL.MoveMarkets() end)
GL:On("GAME_RULES_CHANGED", function() GL.ReadRuleset(); GL.idIndex = nil; GL.MoveMarkets() end)
function GL:Market()
  local key = GL.MarketKey()
  local m = self.db.markets[key]
  if not m then m = { items = {}, history = {}, scanned = 0, scans = 0 }; self.db.markets[key] = m end
  return m
end

function GL.Money(c, short)
  if not c then return "|cff777777?|r" end
  local sign = c < 0 and "-" or ""
  c = math.floor(math.abs(c) + 0.5)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local out = {}
  if g > 0 then out[#out + 1] = "|cffffd700" .. g .. "g|r" end
  if s > 0 and not (short and g >= 100) then out[#out + 1] = "|cffc7c7cf" .. s .. "s|r" end
  if (k > 0 and not (short and g > 0)) or #out == 0 then out[#out + 1] = "|cffeda55f" .. k .. "c|r" end
  return sign .. table.concat(out, " ")
end

function GL.Key(itemKey)
  if (itemKey.itemLevel or 0) == 0 and (itemKey.itemSuffix or 0) == 0 and (itemKey.battlePetSpeciesID or 0) == 0 then
    return tostring(itemKey.itemID)
  end
  return table.concat({ itemKey.itemID, itemKey.itemLevel or 0, itemKey.itemSuffix or 0, itemKey.battlePetSpeciesID or 0 }, ":")
end

-- Long jobs share one small time budget per frame, so the game never stalls however many are running.
-- Settings > Background work: Smooth (2 ms a frame), Balanced (4 ms), Fast (10 ms). In combat, or when
-- the frame rate drops below 30, the budget shrinks further.
GL.jobs = {}
local sliceStart, sliceCount, sliceLimit = 0, 0, 4
local BUDGET = { smooth = 2, balanced = 4, fast = 10 }
-- (2.98.3) inside a dungeon, raid or battleground, with our window closed: background work keeps to 1 ms a frame between
-- fights and waits altogether during them, and no item data is asked for. Asked about once a second at most.
local insideAt, inside = -9, false
function GL.Inside()
  local now = GetTime and GetTime() or 0
  if now - insideAt >= 1 or now < insideAt then
    insideAt = now
    local ok, yes, kind = pcall(IsInInstance or function() end)
    inside = ok and yes and (kind == "party" or kind == "raid" or kind == "pvp") or false
  end
  return inside
end
function GL.Quiet()
  local w = GL.UI and GL.UI.frame
  return GL.Inside() and not (w and w:IsShown())
end
local function paused() return InCombatLockdown and InCombatLockdown() and GL.Quiet() end
function GL.Budget()
  local ms = BUDGET[GL.settings and GL.settings.perf or "balanced"] or 4
  if GL.Quiet() then ms = math.min(ms, 1) end
  if InCombatLockdown and InCombatLockdown() then ms = math.min(ms, 1) end
  local fps = GetFramerate and GetFramerate()
  if fps and fps > 0 and fps < 30 then ms = ms / 2 end
  return ms
end

-- Where a job paused, as "File.lua:123 < File.lua:45": kept for the slice that just ended, so /gl cpu can say
-- between which two places a long one ran. Only worked out when the job really pauses (once a frame at most).
local currentJob
local function here()
  local stack = (debugstack and debugstack(3, 4, 0)) or (debug and debug.traceback and debug.traceback("", 3)) or ""
  local spots = {}
  for file, line in tostring(stack):gmatch("([%w_%.<>]+)[\"%]]*:(%d+):") do
    if file ~= "Core.lua" or #spots == 0 then spots[#spots + 1] = file .. ":" .. line end
    if #spots >= 3 then break end
  end
  return #spots > 0 and table.concat(spots, " < ") or "?"
end
function GL.Yield()
  if not coroutine.running() then return end
  if debugprofilestop then
    if debugprofilestop() - sliceStart < sliceLimit then return end
  else
    sliceCount = sliceCount + 1
    if sliceCount < 100 then return end
  end
  local job = currentJob
  if job then job.from, job.to = job.to, here() end
  coroutine.yield()
end

-- A table's keys (or values) as a list, pausing every 500 in a background job: listing 30,000 auction items in
-- one go took ~10 ms. If the table changed while paused so badly that it can't go on, it starts over without pausing.
function GL.ListOf(t, values)
  local list, k, n = {}, nil, 0
  local running = coroutine.running()
  while true do
    local ok, key, v = pcall(next, t, k)
    if not ok then
      list = {}
      for kk, vv in pairs(t) do list[#list + 1] = values and vv or kk end
      return list
    end
    if key == nil then return list end
    n = n + 1
    list[n] = values and v or key
    k = key
    if running and n % 500 == 0 then GL.Yield() end
  end
end

-- table.sort, but in a background job it pauses between passes instead of holding the frame:
-- sorting 15,000 auction items in one go took tens of milliseconds. A merge sort, so equal items keep their order.
function GL.Sort(t, less)
  local n = #t
  if n < 600 or not coroutine.running() then table.sort(t, less); return t end
  less = less or function(a, b) return a < b end
  -- sorted runs of 64 first, then merged in passes
  local RUN = 64
  for lo = 1, n, RUN do
    local hi = math.min(lo + RUN - 1, n)
    for i = lo + 1, hi do -- insertion sort inside the run
      local v, j = t[i], i - 1
      while j >= lo and less(v, t[j]) do t[j + 1] = t[j]; j = j - 1 end
      t[j + 1] = v
    end
    GL.Yield()
  end
  local src, dst, width = t, {}, RUN
  while width < n do
    for lo = 1, n, 2 * width do
      local mid, hi = math.min(lo + width, n + 1), math.min(lo + 2 * width, n + 1)
      local i, j, k = lo, mid, lo
      while i < mid and j < hi do
        if less(src[j], src[i]) then dst[k] = src[j]; j = j + 1 else dst[k] = src[i]; i = i + 1 end
        k = k + 1
      end
      while i < mid do dst[k] = src[i]; i = i + 1; k = k + 1 end
      while j < hi do dst[k] = src[j]; j = j + 1; k = k + 1 end
      GL.Yield()
    end
    src, dst, width = dst, src, width * 2
  end
  if src ~= t then for i = 1, n do t[i] = src[i] end end
  return t
end

-- A job the player is waiting on (the page they are looking at) gets a bigger share: Smooth 8 ms a frame,
-- Balanced 8, Fast 16, and its turn comes first. Never in combat. GL.Focus(name, fn): fn() says whether
-- someone is waiting right now.
GL.focus = {}
local FOCUS = { smooth = 6, balanced = 8, fast = 16 }
function GL.Focus(name, fn) GL.focus[name] = fn end
local function focused(name)
  local fn = GL.focus[name]
  if not fn or (InCombatLockdown and InCombatLockdown()) then return false end
  local ok, yes = pcall(fn)
  return ok and yes == true
end
GL.Focused = focused
-- The bigger share for a page you are watching, but never more than about a third of a frame: at 85 fps a frame is
-- 12 ms, and taking all 12 of them made the game stutter while the list filled.
function GL.FocusBudget()
  local ms = FOCUS[GL.settings and GL.settings.perf or "balanced"] or 8
  local fps = GetFramerate and GetFramerate()
  if type(fps) == "number" and fps > 0 then ms = math.min(ms, math.max(GL.Budget(), 333 / fps)) end
  return ms
end

local active, driving = {}, false
local function resume(job, limit)
  sliceStart, sliceCount, sliceLimit = debugprofilestop and debugprofilestop() or 0, 0, limit
  local outer = currentJob
  currentJob = job
  local ok, err = coroutine.resume(job.co)
  currentJob = outer
  if debugprofilestop then
    local ms = debugprofilestop() - sliceStart
    charge(GL.cpu.jobs, job.name, ms)
    -- a slice well over its share: remember where it ran, for /gl cpu
    if ms > 8 and ms > 1.5 * (limit or 0) then
      GL.cpu.slow = GL.cpu.slow or {}
      local slow = GL.cpu.slow
      local dead = not ok or coroutine.status(job.co) == "dead"
      if not slow[job.name] or ms > slow[job.name].ms then
        slow[job.name] = { ms = ms, from = job.from or "the start", to = dead and "the end" or job.to or "?" }
      end
    end
  end
  if not ok or coroutine.status(job.co) == "dead" then
    job.done = true
    if GL.jobs[job.name] == job.token then GL.jobs[job.name] = nil end
    if not ok then
      if GL.LogError then GL.LogError(job.name .. ": " .. tostring(err)) end
      (geterrorhandler and geterrorhandler() or print)(err)
    end
  end
end

-- once per frame: give the running jobs turns until this frame's budget is used up
local turn = 0
local function drive()
  if paused() then C_Timer.After(0.5, drive) return end -- (a fight in a dungeon: it goes on afterwards)
  local budget = GL.Budget()
  local start = debugprofilestop and debugprofilestop() or 0
  for i = #active, 1, -1 do
    local job = active[i]
    if job.done or GL.jobs[job.name] ~= job.token then table.remove(active, i) end
  end
  -- the jobs someone is waiting on go first, with the bigger budget (a little is left for the rest)
  local any
  for _, job in ipairs(active) do
    if not job.done and GL.jobs[job.name] == job.token and focused(job.name) then
      if not any then any = true; budget = math.max(budget, GL.FocusBudget() - GL.Spent(), 1.6) end
      local used = debugprofilestop and (debugprofilestop() - start) or 0
      local left = budget - used - 1
      if left > 0.5 then resume(job, left) end
    end
  end
  budget = math.max(0.5, budget - GL.Spent())
  local n = #active
  for k = 1, n do
    turn = turn % n + 1 -- take turns, so no job starves another
    local job = active[turn]
    local used = debugprofilestop and (debugprofilestop() - start) or 0
    local left = budget - used
    if left <= 0.2 and k > 1 then break end
    if not job.done and GL.jobs[job.name] == job.token then resume(job, math.max(left / math.max(n - k + 1, 1), 0.5)) end
  end
  for i = #active, 1, -1 do if active[i].done then table.remove(active, i) end end
  if #active > 0 then C_Timer.After(0, drive) else driving = false end
end

-- Starting a job again under the same name replaces the one still running.
local firstAt, firstMs
function GL.Run(name, fn, canWait)
  local token = {}
  local job = { name = name, token = token, co = coroutine.create(fn) }
  GL.jobs[name] = token
  -- the first slice runs now, unless another job started this one: then it waits for its turn this frame,
  -- so a scan finishing (which starts the deal lists, the disenchant list...) doesn't stack slices on one frame
  -- (canWait: nor when other jobs already used up this frame - the end of a scan starts three at once)
  local now = GetTime and GetTime() or 0
  if firstAt ~= now then firstAt, firstMs = now, 0 end
  if not coroutine.running() and not paused() and not (canWait and firstMs >= GL.Budget()) then
    local t0 = debugprofilestop and debugprofilestop()
    resume(job, focused(name) and GL.FocusBudget() or GL.Budget())
    if t0 then firstMs = firstMs + debugprofilestop() - t0 end
    if job.done then return end
  end
  active[#active + 1] = job
  if not driving then driving = true; C_Timer.After(0, drive) end
end

-- Ask the server for each item only once, a few at a time.
GL.requested, GL.waiting, GL.loadQueue, GL.loadFirst = {}, {}, {}, {}
local pumping
-- every request makes the game (and every addon listening) do work, so they go out gently:
-- Smooth 40 a second, Balanced 80, Fast 400; none in combat
local RATE = { smooth = 10, balanced = 20, fast = 100 }
local function pump()
  if InCombatLockdown and InCombatLockdown() then C_Timer.After(1, pump); return end
  if GL.Quiet() then C_Timer.After(3, pump); return end
  for _ = 1, RATE[GL.settings and GL.settings.perf or "balanced"] or 20 do
    local id = table.remove(GL.loadFirst) or table.remove(GL.loadQueue)
    if not id then pumping = false; return end
    C_Item.RequestLoadItemDataByID(id)
  end
  C_Timer.After(0.25, pump)
end
-- GL.Load(id, now): now = something on screen is waiting for it. Those are asked for at once (not behind a
-- scan's thousands in the queue), and asked again if no answer came within a few seconds or the last one failed;
-- background ones are asked once. GL.requested[id] holds when it was last asked.
local urgentBudget, urgentAt, RETRY = 0, 0, 4
function GL.Load(id, now, first)
  if type(id) ~= "number" or not (C_Item and C_Item.RequestLoadItemDataByID) then return end
  local asked = GL.requested[id]
  local t = GetTime and GetTime() or 0
  if asked then
    if not now then return end
    if GL.waiting[id] and type(asked) == "number" and t - asked < RETRY then return end -- asked moments ago
    if not GL.waiting[id] and not GL.failed[id] then return end -- it came: nothing to ask for
  end
  GL.requested[id], GL.failed[id] = t, nil
  if not GL.waiting[id] then GL.waiting[id] = true; GL.waitingCount = (GL.waitingCount or 0) + 1 end
  if now and not (InCombatLockdown and InCombatLockdown()) then
    if t - urgentAt >= 1 then urgentAt, urgentBudget = t, 60 end -- at most 60 a second this way
    if urgentBudget > 0 then
      urgentBudget = urgentBudget - 1
      C_Item.RequestLoadItemDataByID(id)
      return
    end
  end
  local q = first and GL.loadFirst or GL.loadQueue -- (first: could be a deal, goes before the rest)
  q[#q + 1] = id -- the newest is sent first
  if not pumping then pumping = true; C_Timer.After(0.1, pump) end
end
GL.failed = {}

function GL.ItemKey(e)
  if e.resolvedKey then return e.resolvedKey end
  return { itemID = e.itemID, itemLevel = e.itemLevel or 0, itemSuffix = e.itemSuffix or 0, battlePetSpeciesID = e.battlePetSpeciesID or 0 }
end

-- Forever runs the modern client: item functions live under C_Item.
function GL.ItemInfo(id)
  if id == nil then return end -- (the game answers nil with an error)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not fn then return end
  local name, link, quality, _, _, _, _, _, _, icon, sell = fn(id)
  -- outside a background job it is for something on screen: ask now (and again, if the first try got lost)
  if not name and type(id) == "number" then GL.Load(id, not coroutine.running()) end
  return name, link, quality, icon, sell
end

-- What a vendor pays: the game's own price when it has the item loaded, else the one it gave before (kept between
-- sessions until the game is patched). Second value false: only a guess from the original game's list, or nothing.
-- The tooltip's "Sell Price" line is what the merchant really pays; the item data disagrees with it for some items, and
-- prices a few that no merchant takes (Blinding Powder: no line at all). A number, 0 for no line, nil when it can't tell.
local lineSeen
GL.tipSell = {}
function GL.TipSell(id)
  local T = C_TooltipInfo
  if not (T and T.GetItemByID) then return nil end
  local ok, data = pcall(T.GetItemByID, id)
  if not ok or type(data) ~= "table" or type(data.lines) ~= "table" or #data.lines < 2 then return nil end
  local kind = Enum and Enum.TooltipDataLineType and Enum.TooltipDataLineType.SellPrice or 11
  for _, l in ipairs(data.lines) do
    local t, p = GL.QoL.Plain(l.type), GL.QoL.Plain(l.price)
    if t == kind and type(p) == "number" then lineSeen = true; return p end
  end
  return lineSeen and 0 or nil -- (believed only once this client has shown such a line)
end
function GL.SellOf(id)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local known = GL.db.sell
  if not known then
    known = {}; GL.db.sell = known
  end
  if fn then
    local name, _, _, _, _, _, _, _, _, _, sell = fn(id)
    if name then
      sell = type(sell) == "number" and sell or 0
      if type(id) ~= "number" then return sell, true end
      -- (the tooltip is read once for each item and visit: building one costs more than asking for the item)
      local tip = GL.tipSell[id]
      if tip == nil then tip = sell > 0 and GL.TipSell(id) or false; GL.tipSell[id] = tip end
      sell = tip or sell
      if known[id] ~= sell then known[id] = sell end
      return sell, true
    end
  end
  if known[id] then return known[id], true end
  return GL.SELL_HINT and GL.SELL_HINT[id], false
end
GL:On("READY", function()
  local build = "tip" .. tostring(GetBuildInfo and select(2, GetBuildInfo())) -- (kept from before 2.98.0: item data, not the tooltip)
  if GL.db.sellBuild ~= build then GL.db.sell, GL.db.sellBuild = {}, build end
end)

-- everything GetItemInfo gives: name, link, quality, item level, required level, type, subtype, stack, equip slot,
-- icon, sell price, class ID, subclass ID
function GL.ItemFull(id)
  local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not fn then return end
  return fn(id)
end
function GL.SellPrice(id)
  local p, sure = GL.SellOf(id)
  return sure and p or 0
end
-- class ID, subclass ID and equip slot, known even before the item has loaded
function GL.ItemClass(id)
  local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if fn then
    local _, _, _, loc, _, classID, subID = fn(id)
    if classID then return classID, subID, loc end
  end
  local f = { GL.ItemFull(id) }
  return f[12], f[13], f[9]
end
-- The name, from wherever it is known while the game is still loading the item: the client's name lookup,
-- the addon's own lists, Questie's database. "Item 12345" only if nobody knows it at all.
function GL.ItemName(id)
  local name = GL.ItemInfo(id)
  if name then return name end
  if type(id) ~= "number" then return id and tostring(id) or "?" end
  local byId = C_Item and C_Item.GetItemNameByID
  if byId then local ok, n = pcall(byId, id); if ok and type(n) == "string" and n ~= "" then return n end end
  if GL.Items[id] and GL.Items[id].n then return GL.Items[id].n end
  local Src = GL.GearSources
  if Src and Src.Get and Src.Available and Src:Available() then
    local n = Src.Get("Item", id, "name")
    if type(n) == "string" and n ~= "" then return n end
  end
  return "Item " .. id
end
function GL.ItemIcon(id)
  if not id then return "Interface\\Icons\\INV_Misc_QuestionMark" end -- (an enchant makes no item, and the game refuses the question)
  return (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or "Interface\\Icons\\INV_Misc_QuestionMark"
end
-- Who you're playing. On WoW Forever characters share first names ("Smorgi Rogue", "Smorgi Hunt") and
-- UnitName gives only the first, so "Name-Realm" made them one character: the key is the character's GUID.
-- What older versions saved under "Name-Realm" moves over the first time each store is used.
function GL.OldCharKey() return ((UnitName and UnitName("player")) or "?") .. "-" .. ((GetRealmName and GetRealmName()) or "?") end
function GL.CharKey()
  local guid = UnitGUID and UnitGUID("player")
  if type(guid) == "string" and guid ~= "" then return guid end
  return GL.OldCharKey()
end
-- the name to show: first name and, on WoW Forever, the surname the game gives as the second value
function GL.CharName()
  local first, second
  -- from 1.60.2 UnitFullName can hand back hidden (secret) values like UnitName; those can't be shown or compared
  local function plain(v) if type(v) == "string" and not (issecretvalue and issecretvalue(v)) and v ~= "" then return v end end
  if UnitFullName then
    local ok, a, b = pcall(UnitFullName, "player")
    if ok then first, second = plain(a), plain(b) end
  end
  first = first or plain(UnitName and UnitName("player")) or GL.lastName or "?"
  if first ~= "?" then GL.lastName = first end
  local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName() or ""):gsub("%s", "")
  if type(second) == "string" and second ~= "" and second ~= realm then return first .. " " .. second end
  return first
end
-- Other players: chat, guild messages and loot rolls say "First Surname" (links "First-Surname"), while your own
-- UnitName is the first name alone. One spelling for all of them; on a client with realms the realm goes off as before.
local function realmless()
  -- (the realm's name is there at some logins and missing at others: the game's own word on surnames comes first)
  if RegionalUniqueNamesEnabled then local ok, on = pcall(RegionalUniqueNamesEnabled); if ok and on then return true end end
  local r = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName())
  return r == nil or r == ""
end
function GL.FullName(name)
  if type(name) ~= "string" then return name end
  local first, rest = name:match("^([^%-]+)%-(.+)$")
  if not first then return name end
  if realmless() and not first:find(" ", 1, true) then return first .. " " .. rest end
  return first
end
function GL.IsMe(name)
  if type(name) ~= "string" then return false end
  name = GL.FullName(name)
  local me = GL.CharName()
  if name == me then return true end
  local mine, his = me:match("^(%S+)"), name:match("^(%S+)")
  -- (one of the two without its surname: the first name has to do)
  return mine == his and not (me:find(" ", 1, true) and name:find(" ", 1, true))
end
-- a per-character store: the entry for this character, moved from its old "Name-Realm" key if it had one
function GL.MyEntry(store, fresh)
  local key, old = GL.CharKey(), GL.OldCharKey()
  if store[key] == nil and key ~= old and store[old] ~= nil then store[key], store[old] = store[old], nil end
  if store[key] == nil and fresh then store[key] = fresh() end
  return store[key], key
end

function GL.Owned(id)
  local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
  return (fn and fn(id, true)) or 0
end

function GL:VendorPrice(id)
  if self.db.vendor[id] then return self.db.vendor[id], false end
  local tsm = GL.TSM and GL.TSM:Get("vendorBuy", id)
  if tsm then return tsm, false end -- TSM knows what vendors charge
  if GL.VENDOR_PRICES and GL.VENDOR_PRICES[id] then return GL.VENDOR_PRICES[id], false end -- the client's own price
  local item = self.Items[id]
  if item and item.v then return item.v, true end -- built-in estimate until you visit a vendor
end

-- One merchant slot, on whichever merchant API this client has.
function GL.MerchantInfo(i)
  if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
    local info = C_MerchantFrame.GetItemInfo(i)
    if info then return info end
  end
  if GetMerchantItemInfo then
    local name, _, price, stack, available, _, _, extended = GetMerchantItemInfo(i)
    if name then return { price = price, stackCount = stack, numAvailable = available, hasExtendedCost = extended } end
  end
end

-- The cheapest auction entry for an item ID, whatever item level or variant the auction house filed it under.
function GL.Lowest(id)
  local items = GL:Market().items
  local e = items[tostring(id)]
  if e then return e end
  local idx = GL.idIndex
  -- (2.84.0) on screen with a big list: the one from before answers, and the new one is made in the background. Hovering an
  -- item after a scan or a purchase stopped the game for 20 to 40 ms while 25,000 prices were sorted through
  if idx and idx.n > 2000 and (idx.items ~= items or idx.stale) and not coroutine.running() then
    if not GL.jobs.priceindex and (GetTime() - idx.built > 30 or GL.Scanner.state == "idle") then GL.Run("priceindex", function() GL.Lowest(0) end, true) end
    return idx.map[id]
  end
  -- rebuilt after new prices, but at most every 30 seconds while a scan keeps adding them
  if not idx or idx.items ~= items or (idx.stale and (GetTime() - idx.built > 30 or GL.Scanner.state == "idle")) then
    idx = { items = items, map = {}, kinds = {}, built = GetTime() }
    -- listed first, so a background job can pause between them (15,000 items took ~15 ms at once)
    local list = GL.ListOf(items, true)
    idx.n = #list
    for n, v in ipairs(list) do
      if n % 200 == 0 then GL.Yield() end
      local best = idx.map[v.itemID]
      if v.min and (not best or v.min < best.min) then idx.map[v.itemID] = v end
      if v.itemSuffix then
        local k = idx.kinds[v.itemID]
        if k then k[#k + 1] = v else idx.kinds[v.itemID] = { v } end
      end
    end
    GL.idIndex = idx
  end
  return idx.map[id]
end
-- its listings by random ending ("of the Bear"): every entry that has one
function GL.Kinds(id) GL.Lowest(id); return GL.idIndex and GL.idIndex.kinds and GL.idIndex.kinds[id] or {} end
GL:On("READY", function() C_Timer.After(12, function() GL.Run("priceindex", function()
  -- (the lists item tooltips look things up in, made a little at a time instead of all at once at the first tooltip)
  if not GL.idIndex then GL.Lowest(0) end
  if GL.MarketInfo and GL.settings.tooltips ~= false then GL.MarketInfo:UsedIn(0) end
end, true) end) end)
GL:On("DATA_CHANGED", function(what)
  if GL.idIndex then GL.idIndex.stale = true end
  if what ~= "one" then GL.keyIndex = nil end -- (one item's price: its key is the same as before)
end)

-- The market key an entry is stored under (gear variants have keys GL.Key can't rebuild).
function GL.KeyOf(e)
  if not e then return end
  local items = GL:Market().items
  local k = GL.Key(e)
  if items[k] == e then return k end
  local idx = GL.keyIndex
  if not idx or idx.items ~= items then
    idx = { items = items, map = {} }
    for key, v in pairs(items) do idx.map[v] = key end
    GL.keyIndex = idx
  end
  return idx.map[e]
end

-- Learn real vendor prices (including your discounts) whenever a merchant is open.
function GL:ReadMerchant()
  if not (GetMerchantNumItems and GetMerchantItemID) then return end
  self.db.vendorLimited = self.db.vendorLimited or {}
  local limited = self.db.vendorLimited
  for i = 1, GetMerchantNumItems() do
    local id = GetMerchantItemID(i)
    local info = GL.MerchantInfo(i)
    if id and info and info.price and info.price > 0 and not info.hasExtendedCost then
      if (info.numAvailable or -1) == -1 then
        self.db.vendor[id] = info.price / math.max(info.stackCount or 1, 1)
        limited[id] = "u" -- someone sells it without a limit: that wins
      elseif limited[id] ~= "u" then
        limited[id] = true -- only seen in a small stock (two or three Kingsblood at a time)
      end
    end
  end
end

-- can a plan send you to a vendor for lots of this? Not when every vendor you've seen has only a few in stock.
function GL:VendorStocked(id)
  local l = self.db.vendorLimited
  if l and l[id] == "u" then return true end
  if GL.VENDOR_LIMITED and GL.VENDOR_LIMITED[id] then return false end -- every vendor has only a few (Data\ProfessionFees.lua)
  return not (l and l[id] == true)
end

local events = CreateFrame("Frame")
GL.events = events
events:RegisterEvent("ADDON_LOADED")
-- A tooltip of our own for our own windows. Filling the game's from here leaves our mark on it, and the game can then refuse
-- the next click on an item in your bags, a quest item for example ("blocked from an action", reported to other addons).
GL.Tip = CreateFrame("GameTooltip", "GildedLedgerTooltip", UIParent, "GameTooltipTemplate")
-- An item this game hasn't seen yet arrives a moment later. The game's own tooltip then fills itself in; one made from its
-- template is told so (shouldRefreshData) but has nobody who does it, and stayed empty until the next hover (2.98.0). What's
-- under the mouse draws it again, with our own lines.
function GL.RedrawTip(tip)
  tip.shouldRefreshData = nil
  local owner = tip.GetOwner and tip:GetOwner()
  local enter = owner and owner.GetScript and owner:GetScript("OnEnter")
  if not enter or tip.redrawing then return false end
  tip.redrawing = true
  pcall(enter, owner)
  tip.redrawing = nil
  return true
end
if GL.Tip.HookScript then
  local wait = 0
  GL.Tip:HookScript("OnUpdate", function(self, dt)
    wait = wait - dt
    if self.shouldRefreshData and wait <= 0 then wait = 0.2; GL.RedrawTip(self) end
  end)
end
-- The mailbox: this client no longer says that it closed (MAIL_CLOSED never comes), only that some window did. 17: the mailbox.
function GL.MailWindow(open)
  if GL.mailShown == open then return end
  GL.mailShown = open
  GL:Fire(open and "MAIL_SHOW" or "MAIL_CLOSED")
end
-- other files ask for the game events they need
function GL.Register(...) for i = 1, select("#", ...) do pcall(events.RegisterEvent, events, (select(i, ...))) end end
-- (2.98.3) what everyone around does comes by the hundred each second in a big fight, and nothing here needs it: other
-- players' and mobs' casts, their buffs while you fight, and in a dungeon your group's quest progress
local OTHERS = { UNIT_SPELLCAST_SUCCEEDED = true, UNIT_SPELLCAST_SENT = true, UNIT_SPELLCAST_START = true, UNIT_SPELLCAST_INTERRUPTED = true,
  UNIT_SPELLCAST_FAILED = true, UNIT_SPELLCAST_CHANNEL_START = true, UNIT_SPELLCAST_CHANNEL_STOP = true }
local function skip(event, unit)
  if unit == "player" then return false end
  if OTHERS[event] then return true end
  if event == "UNIT_AURA" then return InCombatLockdown and InCombatLockdown() or false end
  return event == "UNIT_QUEST_LOG_CHANGED" and GL.Inside()
end
events:SetScript("OnEvent", function(_, event, ...)
  if (OTHERS[event] or event == "UNIT_AURA" or event == "UNIT_QUEST_LOG_CHANGED") and skip(event, (...)) then return end
  if event == "ADDON_LOADED" then
    if ... ~= ADDON then if GL.db then GL:Fire("ADDON_LOADED_ANY", ...) end return end
    GL:InitDB()
    GL.cpu.since = GetTime()
    for _, e in ipairs({
      "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED", "MERCHANT_SHOW",
      "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", "AUCTION_HOUSE_BROWSE_RESULTS_ADDED", "AUCTION_HOUSE_BROWSE_FAILURE",
      "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED",
      "AUCTION_HOUSE_THROTTLED_SYSTEM_READY", "GAME_RULES_CHANGED", "AUCTION_HOUSE_THROTTLED_MESSAGE_DROPPED", "AUCTION_HOUSE_THROTTLED_MESSAGE_SENT", "AUCTION_HOUSE_THROTTLED_MESSAGE_QUEUED", "GET_ITEM_INFO_RECEIVED",
      "COMMODITY_PRICE_UPDATED", "COMMODITY_PRICE_UNAVAILABLE", "COMMODITY_PURCHASE_SUCCEEDED", "COMMODITY_PURCHASE_FAILED",
      "AUCTION_HOUSE_PURCHASE_COMPLETED", "AUCTION_HOUSE_SHOW_ERROR", "ITEM_KEY_ITEM_INFO_RECEIVED",
      "ITEM_DATA_LOAD_RESULT", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN", "BAG_UPDATE_DELAYED", "MAIL_INBOX_UPDATE", "MAIL_SHOW", "MAIL_CLOSED", "MAIL_FAILED", "PLAYER_INTERACTION_MANAGER_FRAME_SHOW", "PLAYER_INTERACTION_MANAGER_FRAME_HIDE", "PLAYER_ENTERING_WORLD", "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_REGEN_ENABLED", "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "OWNED_AUCTIONS_UPDATED", "AUCTION_HOUSE_AUCTION_CREATED", "AUCTION_CANCELED", "PLAYER_LOGOUT", "MERCHANT_CLOSED", "QUEST_DETAIL", "QUEST_COMPLETE", "LOOT_OPENED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "TRADE_SKILL_SHOW", "TRADE_SKILL_LIST_UPDATE", "TRADE_SKILL_DATA_SOURCE_CHANGED",
      "PLAYER_MONEY", "PLAYER_CONTROL_LOST", "PLAYER_CONTROL_GAINED", "UNIT_SPELLCAST_SENT", "UI_ERROR_MESSAGE", "TRAINER_SHOW", "TRAINER_UPDATE", "COMMODITY_SEARCH_RESULTS_ADDED", "ITEM_SEARCH_RESULTS_ADDED", "SKILL_LINES_CHANGED", "PLAYER_UPDATE_RESTING", "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_INTERRUPTED",
      "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "QUEST_REMOVED", "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "UNIT_QUEST_LOG_CHANGED",
    }) do pcall(events.RegisterEvent, events, e) end
    GL:Fire("READY")
  elseif event == "MERCHANT_SHOW" then
    GL:ReadMerchant()
    GL:Fire(event, ...)
  elseif event == "MAIL_SHOW" or event == "MAIL_CLOSED" then
    GL.MailWindow(event == "MAIL_SHOW")
  elseif event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW" or event == "PLAYER_INTERACTION_MANAGER_FRAME_HIDE" then
    if ... == (Enum and Enum.PlayerInteractionType and Enum.PlayerInteractionType.MailInfo or 17) then GL.MailWindow(event == "PLAYER_INTERACTION_MANAGER_FRAME_SHOW") end
    GL:Fire(event, ...)
  elseif event == "PLAYER_LOGOUT" then
    GL.MailWindow(false) -- (a /reload with the mailbox open)
    GL:Fire(event)
  elseif event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
    -- the game fires these for every item anyone looks at; only react to ours
    local id, ok = ...
    if id and GL.waiting[id] then
      GL.waiting[id] = nil
      GL.waitingCount = math.max((GL.waitingCount or 1) - 1, 0)
      -- a failed load (the server didn't have it yet) may be asked for again when it's on screen
      if ok == false then GL.failed[id] = true else GL:Fire("ITEM_LOADED", id) end
    end
  else
    GL:Fire(event, ...)
  end
end)

-- /gl cpu: where Gilded Ledger's time went, so a stutter can be traced to one thing
-- The report as plain text, in a window where Ctrl+C copies it (to paste into a message or a bug report).
function GL.CpuText()
  local out = {}
  local function add(s) out[#out + 1] = s end
  local function top(book, n)
    local rows = {}
    for name, e in pairs(book) do rows[#rows + 1] = { name = name, e = e } end
    table.sort(rows, function(a, b) return a.e.ms > b.e.ms end)
    for i = 1, math.min(n, #rows) do
      local e = rows[i].e
      add(("  %7.0f ms  %6d x  worst %6.1f ms  %s"):format(e.ms, e.n, e.worst, rows[i].name))
    end
    if #rows == 0 then add("  nothing yet") end
  end
  local mins = (GetTime() - (GL.cpu.since or 0)) / 60
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local version = meta and meta("GildedLedger", "Version") or "?"
  local version_, build, _, iface
  if GetBuildInfo then version_, build, _, iface = GetBuildInfo() end -- ("x and f()" would keep only the first value)
  local m = GL.db and GL:Market()
  local n = 0
  for _ in pairs(m and m.items or {}) do n = n + 1 end
  add(("Gilded Ledger %s - time used over the last %d min (Reset on Tools starts again)"):format(version, math.floor(mins + 0.5)))
  add(("Game %s.%s (%s) | background work: %s | frame rate now: %d | scanner: %s | market: %d items | waiting on %d item loads"):format(
    tostring(version_ or "?"), tostring(build or "?"), tostring(iface or "?"), GL.settings and GL.settings.perf or "balanced",
    math.floor((GetFramerate and GetFramerate() or 0) + 0.5), GL.Scanner and GL.Scanner.state or "?", n, GL.waitingCount or 0))
  add("")
  add("Events (most time first)"); top(GL.cpu.events, 12)
  add("")
  add("Background jobs"); top(GL.cpu.jobs, 10)
  -- the longest slice of each job and where it ran (from the pause before it to the pause that ended it)
  local slow = {}
  for name, s in pairs(GL.cpu.slow or {}) do slow[#slow + 1] = { name = name, s = s } end
  table.sort(slow, function(a, b) return a.s.ms > b.s.ms end)
  if #slow > 0 then
    add("")
    add("Longest pauses (job: from -> to)")
    for i = 1, math.min(#slow, 8) do
      local s = slow[i].s
      add(("  %5.1f ms  %s: %s -> %s"):format(s.ms, slow[i].name, s.from, s.to))
    end
  end
  if GL.Buffer and GL.Buffer.Report then
    local ok, lines = pcall(GL.Buffer.Report)
    if ok and #lines > 0 then add(""); for _, l in ipairs(lines) do add(l) end end
  end
  return table.concat(out, "\n")
end
function GL.CpuReport()
  local text = GL.CpuText()
  if GL.Diag and GL.Diag.Show then
    GL.Diag:Show(text, "Gilded Ledger CPU use")
    GL:Print("CPU report open - press Ctrl+C to copy it. Reset on Tools starts counting again.")
  else
    for line in (text .. "\n"):gmatch("(.-)\n") do print(line) end
  end
end

SLASH_GILDEDLEDGER1, SLASH_GILDEDLEDGER2 = "/gl", "/gilded"
SlashCmdList.GILDEDLEDGER = function(msg)
  msg = (msg or ""):lower()
  if msg == "scan" then GL.Scanner:Start()
  elseif msg == "stop" then GL.Scanner:Stop("Stopped.")
  elseif msg == "minimap" then GL.UI:ToggleMinimap()
  elseif msg == "sound" then
    GL.settings.sound = not GL.settings.sound
    GL:Print(GL.settings.sound and "Window sounds on." or "Window sounds off.")
  elseif msg == "diagnose" or msg == "diag" or msg == "debug" then GL.Diag:Run()
  elseif msg == "mouse" then GL.Diag:Mouse()
  elseif msg == "click" or msg == "clicks" then GL.Diag.Clicks.Toggle()
  elseif msg == "box" or msg:match("^boxes") then GL.Diag.Boxes.Slash(msg)
  elseif msg == "sell" then GL.UI:Show("sell")
  elseif msg == "xp" or msg == "xpbar" then GL.UI:ToggleXP()
  elseif msg == "pl" or msg == "lockpick" or msg == "pick" or msg == "boxes" then GL.Actions.Pick:Toggle()
  elseif msg == "de" or msg == "debags" or msg == "de bags" then GL.Actions.Disenchant:Toggle()
  elseif msg == "buff" or msg == "buffs" then GL.Buffer.ToggleIcon()
  elseif msg == "wish" or msg == "wishlist" or msg:match("^wish ") then GL.Wish.Slash(msg:match("^wish%s+(.*)$"))
  elseif msg == "bislist" or msg == "bis list" or msg == "bis lists" or msg == "preraid" then GL.UI:Show("bislists")
  elseif msg == "rolls" or msg == "roll" or msg:match("^rolls? ") then GL.LootRoll.Slash(msg:match("^rolls?%s+(.*)$"))
  elseif msg == "buff report" or msg == "buffs report" then GL.Buffer.ShowReport()
  elseif msg == "buff list" or msg == "buffs list" then GL.Buffer:Toggle()
  elseif msg == "gather" or msg == "gathering" then GL.UI:Show("gathering")
  elseif msg == "glow" then GL.NodeGlowUI.Toggle()
  elseif msg == "gold" or msg == "goldguide" or msg == "guide" then GL.GoldGuideUI.Open()
  elseif msg:match("^layout") then GL.Layout.Slash(msg:match("^layout%s*(.*)$"))
  elseif msg == "lockpicking" or msg == "lp" then GL.UI:Show("lockpicking")
  elseif msg == "boxrun" or msg == "box run" then if GL.LockGuide.Running() then GL.LockGuide.StopRun() else GL.LockGuide.GoTo() end
  elseif msg:match("^sweep") then GL:Print("The minimap node check was taken out in 2.85.0.")
  elseif msg == "glow on" then GL.NodeGlow.Toggle(true)
  elseif msg == "glow off" then GL.NodeGlow.Toggle(false)
  elseif msg == "questglow" or msg == "qglow" then GL.QuestGlow.Toggle()
  elseif msg == "questglow on" or msg == "qglow on" then GL.QuestGlow.Toggle(true)
  elseif msg == "questglow off" or msg == "qglow off" then GL.QuestGlow.Toggle(false)
  elseif msg == "ore" or msg == "mine" then GL.NodeArrow.GoNearest("Mining")
  elseif msg == "herb" or msg == "herbs" then GL.NodeArrow.GoNearest("Herbalism")
  elseif msg == "node" or msg == "nodes" or msg == "nearest" then GL.NodeArrow.GoNearest()
  elseif msg == "dekeep" then GL.Tools.ClearKeep()
  elseif msg == "ledger" then GL.UI:Show("ledger")
  elseif msg == "watch" then GL.UI:Show("watch")
  elseif msg == "farm" or msg == "farming" then GL.Farm.Show()
  elseif msg == "repair" or msg == "vendor" or msg == "inn" or msg == "bank" then GL.Near.Go(msg)
  elseif msg == "route" or msg == "quest route" then GL.QuestRoute.Toggle()
  elseif msg == "news" or msg == "whatsnew" then GL.NewsWindow.Show()
  elseif msg:match("^price%s") then
    local q = msg:match("^price%s+(.+)$") or ""
    local id = tonumber(q:match("item:(%d+)")) or tonumber(q)
    if id then GL.UI.PriceWindow(id)
    else GL.Run("pricefind", function() local f = GL.Watch.Find(q, 1)[1]; if f then GL.UI.PriceWindow(f[1]) else GL:Print("Nothing called \"" .. q .. "\" has been seen on the auction house.") end end) end
  elseif msg == "tools" then GL.UI:Show("tools")
  elseif msg:match("^askbutton") then
    local arg = msg:match("^askbutton%s*(.*)$") or ""
    local AS = GL.Assistant
    if arg == "reset" then AS.ResetButton(); AS.SetButton(true); GL:Print("Assistant button back in its first spot.")
    elseif arg:match("^size") then
      local n = tonumber(arg:match("(%d+)"))
      if n then GL.settings.askButtonSize = math.max(24, math.min(72, n)); AS.SetButton(true) end
      GL:Print("Assistant button size: " .. (GL.settings.askButtonSize or 40) .. " (24 to 72).")
    elseif arg == "off" then AS.SetButton(false); GL:Print("Assistant button hidden.")
    elseif arg == "still" or arg == "animate" then
      GL.settings.askButtonAnim = arg == "animate"; AS.AnimateButton(GL.settings.askButtonAnim)
      GL:Print("Assistant button " .. (GL.settings.askButtonAnim and "animated." or "still."))
    else AS.SetButton(arg == "on" or not GL.settings.askButton)
      GL:Print("Assistant button " .. (GL.settings.askButton and "shown" or "hidden") .. ". Also: /gl askbutton reset, /gl askbutton size 48.") end
  elseif msg == "ask" or msg == "ai" or msg:match("^ask ") then GL.Assistant.Open((msg:match("^ask%s+(.+)$")))
  elseif msg == "settings" or msg == "options" then GL.UI:Show(); GL.UI:ToggleSettings()
  elseif msg == "check" then GL.Tools.Show(GL.Tools.CheckItemsText(), "Gilded Ledger item check")
  elseif msg == "level" then GL.UI:Show("level")
  elseif msg == "replan" then GL.Planner:Replan(); GL:Print("Your leveling plans start over from today's prices."); GL.UI:Show("level")
  elseif msg == "profit" then GL.UI:Show("profit")
  elseif msg == "list" then GL.UI:Show("list")
  elseif msg == "gear" or msg == "bis" then GL.UI:Show("gear")
  elseif msg == "hunts" or msg == "hunt" then GL.UI:ShowHunts()
  elseif msg == "talents" or msg == "talent" then GL.UI:Show("talents")
  elseif msg == "zones" then GL.UI:Show("zones")
  elseif msg == "books" or msg == "library" then GL.UI:Show("library")
  elseif msg == "reals" then GL.UI:Show("reals")
  elseif msg == "trade" then GL.UI:Show("trade")
  elseif msg == "cd" or msg == "cooldowns" then GL.UI:Show("cooldowns")
  elseif msg == "fish" or msg == "fishing" then GL.UI:Show("fishing")
  elseif msg:match("^fish%s") then GL.Fishing.Slash(msg:match("^fish%s+(.*)$"))
  elseif msg == "lfg" or msg == "groups" or msg == "group" then GL.UI:Show("groups")
  elseif msg == "camp" or msg == "camping" then GL.UI:Show("camping")
  elseif msg == "boats" or msg == "boat" or msg == "zeppelin" then GL.UI:Show("boats"); GL.Transport.Print()
  elseif msg == "levelgear" or msg == "gear by level" then GL.UI:Show("levelgear")
  elseif msg == "macros" or msg == "macro" then GL.UI:Show("macros")
  elseif msg == "training" or msg == "train" then GL.UI:Show("training")
  elseif msg == "enchants" or msg == "enchant" then GL.UI:Show("enchants")
  elseif msg == "pets" or msg == "pet" then GL.UI:Show("pets")
  elseif msg == "armory" or msg == "sets" then GL.UI:Show("armory")
  elseif msg == "leftovers" then GL.Tools.Show(GL.Tools.LeftoversText(), "Gilded Ledger leftover quest items")
  elseif msg == "windows reset" then GL.Screen.ResetWindows()
  elseif msg:match("^track") then GL.Tracker.Slash(msg:match("^track%s*(.*)$"))
  elseif msg == "dungeons" or msg == "dungeon" then GL.UI:Show("dungeons")
  elseif msg == "prep" or msg == "ready" then GL.Prep.Slash()
  elseif msg == "attune" or msg == "attunements" then GL.UI:Show("attune")
  elseif msg == "favor" or msg == "favour" then GL.UI:Show("favor")
  elseif msg == "helpers" or msg == "qol" then GL.UI:Show(); GL.UI:ToggleHelpers()
  elseif msg == "fp" or msg == "flightpath" then GL.Travel.GoNearest()
  elseif msg == "junk" then GL.Tools.Show(GL.Tools.JunkText(), "Gilded Ledger junk list")
  elseif msg == "junk clear" then GL.Tools.ClearJunk()
  elseif msg == "buffs" then GL.Screen.CheckBuffs()
  elseif msg == "cpu reset" then
    GL.cpu.events, GL.cpu.jobs, GL.cpu.slow, GL.cpu.since = {}, {}, {}, GetTime()
    GL:Print("CPU counts reset.")
  elseif msg:match("^scale") then
    local n = GL.UI.SetScale(msg:match("^scale%s+(%S+)") or "100")
    GL:Print(("Window size: %d%%."):format(math.floor((n or 1) * 100 + 0.5)))
  elseif msg:match("^find%s") or msg:match("^search%s") then
    local q = msg:match("^%a+%s+(.+)$")
    GL.UI:Show(GL.UI.current or "home")
    if GL.UI.search then GL.UI.search:SetText(q); GL.UI.search.hint:Hide(); GL.Search.Show(q); GL.UI.search:SetFocus() end
  elseif msg == "cpu" then GL.CpuReport()
  elseif msg == "unskip" then
    GL.db.levelSkip = {}
    GL:Print("Every recipe is back in the leveling plans.")
    if GL.UI.RefreshLevel then GL.UI:RefreshLevel() end
  elseif msg == "leveltips" or msg == "tips" then
    GL.settings.levelTips = GL.settings.levelTips == false
    GL:Print(GL.settings.levelTips and "Leveling tips in chat on." or "Leveling tips in chat off.")
  elseif msg:match("^trainer") then
    local want = msg:match("^trainers?%s+(.+)$")
    GL.UI:FindTrainer(want)
  elseif msg == "arrow" then
    GL.settings.arrow = GL.settings.arrow == false
    GL.Arrow:Refresh()
    GL:Print(GL.settings.arrow and "Arrow shown." or "Arrow hidden.")
  elseif msg == "disenchant" or msg == "dis" then GL.UI:Show("dis")
  elseif msg:match("^theme") then
    local want = msg:match("^theme%s+(.+)$")
    want = want and want:gsub("[%s']", "")
    for _, t in ipairs(GL.Art.THEMES) do
      local nm = t.name:lower():gsub("[%s']", "")
      local cl = t.class and t.class:lower() or ""
      if want and (t.id == want or t.id:gsub("_", "") == want or (not t.class and nm == want) or (t.class and (cl .. nm == want or nm .. cl == want))) then
        GL.settings.theme = t.id
        if GL.Art.Season() and GL.Art.Season().id ~= t.id then GL.settings.seasonal = false end
        GL.Art.Apply(); GL:Print("Theme: " .. t.name); return
      end
    end
    GL.UI:Show(); GL.UI:ToggleThemes()
  else GL.UI:Toggle() end
end
