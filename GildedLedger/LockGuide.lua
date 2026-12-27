-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Lockpicking guide (rogues): your skill and its cap, the stop to go to now (Data\LockRoute.lua), the box spots
-- on the world map, the arrow to the nearest box you can open, and how it's going - points this session, points an
-- hour, and picks since your last point (after several, it says to move on: in Forever the box colours lie).
-- With Questie, every spawn of those boxes in the stop's zone goes on the map too.
local _, GL = ...
local LG = { session = nil, extra = {} }
GL.LockGuide = LG
local Nav = GL.Nav
local R = GL.LOCK_ROUTE
GL.defaults.lockPins = "now"       -- world map: "now" (the stop for you), "all" (every stop), "off"
GL.defaults.lockTracker = true     -- the small window (rogues, below 300)
LG.DRY = 6                         -- picks in a row without a point: time to move on
local PICK_LOCK = 1804

local function plain(v) if GL.QoL and GL.QoL.Plain then return GL.QoL.Plain(v) end return v end -- never fall back to a hidden value
function LG.IsRogue() return UnitClass and select(2, UnitClass("player")) == "ROGUE" end
function LG.Side() return UnitFactionGroup and UnitFactionGroup("player") == "Alliance" and "A" or "H" end
-- Your Lockpicking. Read from the skill list (opening collapsed headers for a moment), the profession API by skill
-- line (633), or the professions list; when none of them has it, the last value the game told you in chat
-- ("Your skill in Lockpicking has increased to N") or the one you typed on the page, kept per character.
LG.SKILL_LINE = 633
local function isLockName(n) return type(n) == "string" and n:lower():find("lockpick", 1, true) ~= nil end
local reading
local function fromSkillList(log)
  if not (GetNumSkillLines and GetSkillLineInfo) then if log then log[#log + 1] = "skill list: no API" end return nil end
  local n = GetNumSkillLines() or 0
  for i = 1, n do
    local name, _, _, rank = GetSkillLineInfo(i)
    if isLockName(plain(name)) then return tonumber(plain(rank)) end
  end
  -- not listed: a header may be collapsed. Open them, read, then close them again.
  if reading or not (ExpandSkillHeader and CollapseSkillHeader) then
    if log then log[#log + 1] = ("skill list: %d lines, no Lockpicking"):format(n) end
    return nil
  end
  reading = true
  local opened, found = {}, nil
  local ok = pcall(function()
    local i = 1
    while i <= (GetNumSkillLines() or 0) and i < 200 do
      local name, header, expanded = GetSkillLineInfo(i)
      if header and not expanded then opened[#opened + 1] = plain(name); ExpandSkillHeader(i) end
      i = i + 1
    end
    for j = 1, GetNumSkillLines() or 0 do
      local name, _, _, rank = GetSkillLineInfo(j)
      if isLockName(plain(name)) then found = tonumber(plain(rank)) end
    end
    -- close the ones we opened, from the bottom up so the numbers don't shift
    local want = {}
    for _, h in ipairs(opened) do if h then want[h] = true end end
    for j = (GetNumSkillLines() or 0), 1, -1 do
      local name, header = GetSkillLineInfo(j)
      if header and want[plain(name)] then CollapseSkillHeader(j) end
    end
  end)
  reading = false
  if log then log[#log + 1] = ("skill list: %d lines, opened %d headers, %s%s"):format(n, #opened, found and ("found " .. found) or "no Lockpicking", ok and "" or " (error)") end
  return found
end
local function fromApis(log)
  local TS = C_TradeSkillUI
  if TS and TS.GetProfessionInfoBySkillLineID then
    local ok, info = pcall(TS.GetProfessionInfoBySkillLineID, LG.SKILL_LINE)
    local lvl = ok and type(info) == "table" and tonumber(plain(info.skillLevel)) or nil
    if log then log[#log + 1] = "C_TradeSkillUI by skill line: " .. tostring(lvl) end
    if lvl and lvl > 0 then return lvl end
  elseif log then log[#log + 1] = "C_TradeSkillUI by skill line: no API" end
  if GetProfessions and GetProfessionInfo then
    for _, i in ipairs({ GetProfessions() }) do
      local ok, name, _, rank = pcall(GetProfessionInfo, i)
      if ok and isLockName(plain(name)) then return tonumber(plain(rank)) end
    end
    if log then log[#log + 1] = "professions list: no Lockpicking" end
  end
  return nil
end
function LG.Saved()
  GL.db.lockSkill = GL.db.lockSkill or {}
  return (GL.MyEntry(GL.db.lockSkill, function() return {} end))
end
local cache, cacheAt
function LG.Skill()
  if cache and GetTime() - cacheAt < 2 then return cache end
  local r = GL.SkillLine(LG.SKILL_LINE) or fromSkillList() or fromApis()
  local saved = GL.db and LG.Saved()
  if r and r > 0 then
    if saved then saved.rank, saved.how = r, "game" end
  elseif saved and saved.rank then r = saved.rank
  else r = 0 end
  cache, cacheAt = r, GetTime()
  return r
end
function LG.Forget() cache = nil end
-- you typed it, or the game said it in chat
function LG.SetSkill(n, how)
  n = tonumber(n)
  if not n or n < 0 or n > 300 then return end
  local saved = LG.Saved()
  saved.rank, saved.how = math.floor(n), how or "typed"
  cache = nil
  GL:Fire("LOCK_GUIDE")
end
-- what each way of reading it gave (Professions > Lockpicking > Skill check)
function LG.SkillReport()
  local log = {}
  cache = nil
  log[#log + 1] = "game: " .. tostring((GL.SkillLine(LG.SKILL_LINE)))
  fromSkillList(log)
  fromApis(log)
  local saved = LG.Saved()
  log[#log + 1] = ("kept: %s (%s)"):format(tostring(saved.rank), tostring(saved.how))
  log[#log + 1] = ("using: %d"):format(LG.Skill())
  return "Lockpicking skill check\n" .. table.concat(log, "\n")
end
function LG.Cap() return math.min(300, ((UnitLevel and UnitLevel("player")) or 1) * 5) end

-- ---------------------------------------------------------------- the route for you
function LG.Stops(side)
  side = side or LG.Side()
  local out = {}
  for _, s in ipairs(R.stops) do if s.side == "B" or s.side == side then out[#out + 1] = s end end
  return out
end
-- How likely a lock gives a point (2.83.0): sure until 40 over its skill, most of the time until 65 over, less and less until
-- 100 over, then never. From players' numbers in Forever (175 boxes sure to 215, 225 ones yellow to 290, practice boxes grey
-- at 100). What your own picks say wins: DRY_TIER in a row without a point and the lock counts as done.
LG.DRY_TIER = 8                    -- (a lock that should give most of the time; 25 for a slow one)
local function chanceOf(over)
  if over < 0 or over >= 100 then return 0 elseif over < 40 then return 1 elseif over < 65 then return 0.75 end
  return 0.35 - 0.3 * (over - 65) / 35
end
function LG.DryLimit(tier, skill) return chanceOf(math.max(skill or LG.Skill(), 1) - tier) >= 0.75 and LG.DRY_TIER or 25 end
function LG.Chance(tier, skill)
  skill = skill or LG.Skill()
  local s = LG.session
  if s and s.dryT and (s.dryT[tier] or 0) >= LG.DryLimit(tier, skill) then return 0 end
  return chanceOf(math.max(skill, 1) - tier)
end
-- several picks without a point that should have given some
function LG.Stuck()
  local s = LG:Session()
  return (s.dry or 0) >= LG.DRY and (not s.lastTier or LG.DryLimit(s.lastTier) == LG.DRY_TIER)
end
function LG.ChanceText(tier, skill)
  local c = LG.Chance(tier, skill)
  if c >= 1 then return "a point every time" elseif c >= 0.75 then return "a point most times" elseif c > 0 then return "a point now and then" end
  return "no points any more"
end
-- points a minute at a stop: its boxes that still give some, the way between them, and how soon they're back
function LG.Rate(stop, skill)
  skill = skill or LG.Skill()
  local level = UnitLevel and UnitLevel("player") or 60
  local best = 0
  for _, least in ipairs({ 1, 0.75, 0.01 }) do
    local n, sum = 0, 0
    local back, wet = 0, false
    for _, t in ipairs(stop.tiers) do
      local c = t[1] <= math.max(skill, 1) and LG.Chance(t[1], skill) or 0
      if c >= least and #t[3] > 0 then
        n, sum = n + #t[3], sum + c * #t[3]
        back = math.max(back, stop.back and stop.back[t[1]] or 300)
        wet = wet or stop.water and t[1] >= (stop.wetFrom or 0)
      end
    end
    if n > 0 then
      local each = back <= 10 and 8 or math.max(5 + math.max(15, math.min(60, 35 * math.sqrt(12 / n))) * (stop.tight or 1), back / n)
      if wet then each = each + 6 end
      if stop.key == "storms" then each = each + 40 end -- (a whole coast)
      if stop.elite then each = each + (level < 58 and 40 or 15) end
      -- enemies over your level: slow and deadly work
      local least = stop.mobs and tonumber(stop.mobs:match("^%d+"))
      if least and level < least then each = each * (level < least - 2 and 3 or 1.6) end
      best = math.max(best, 60 * (sum / n) / each)
    end
  end
  return best
end
-- ... over the next 40 minutes, the way there included
function LG.Worth(stop, skill)
  local rate = LG.Rate(stop, skill)
  if rate <= 0 then return 0 end
  local secs = LG.Secs(stop)
  local d = not secs and LG.Distance(stop)
  local mins = secs and secs / 60 or d and d / 420 or 25 -- (no way known: far)
  return rate * math.max(2, 40 - mins)
end
-- the best stop for a skill: most points in the next while; the one you're running keeps a head start
function LG.Best(skill, side)
  skill = skill or LG.Skill()
  local best, bestScore
  local run = LG.Running()
  for _, s in ipairs(LG.Stops(side)) do
    local score = s.lo <= math.max(skill, 1) and LG.Worth(s, skill) or 0
    if run and run.stop == s.key then score = score * 1.15 end
    if score > 0 and (not bestScore or score > bestScore) then best, bestScore = s, score end
  end
  return best
end
-- the spots of a stop: { map, x, y, skill, box, label } (only tiers you can open, unless all)
local mapIds = {}
local function mapOf(zone)
  if not mapIds[zone] then mapIds[zone] = Nav.MapByName and Nav.MapByName(zone) or nil end -- (a miss is asked again)
  return mapIds[zone] or nil
end
LG.MapOf = mapOf
-- boxes you picked where the guide knew none: kept, and part of the run from then on
function LG.Found(key) return GL.db and GL.db.lockFound and GL.db.lockFound[key] or {} end
function LG.Learn(id, name)
  local tier = GL.LOCK_TIER[id or 0]
  local trip = LG.Running()
  local stop = trip and LG.Find(trip.stop)
  if not (tier and tier > 1 and name and stop) then return false end
  local map, x, y = Nav.Player()
  if not map or map ~= mapOf(stop.zone) then return false end
  local fits
  for _, t in ipairs(stop.tiers) do if t[1] == tier then fits = true end end
  if not fits then return false end
  for _, p in ipairs(LG.Spots(stop, nil, true)) do local d = Nav.Measure(p); if d and d < 20 then return false end end
  GL.db.lockFound = GL.db.lockFound or {}
  local list = GL.db.lockFound[stop.key] or {}
  GL.db.lockFound[stop.key] = list
  if #list >= 60 then return false end
  list[#list + 1] = { x = math.floor(x * 1000 + 0.5) / 1000, y = math.floor(y * 1000 + 0.5) / 1000, skill = tier, box = name,
    label = ("%s (%d)"):format(name, tier), found = true, back = stop.back and stop.back[tier] or nil }
  return true
end
function LG.Find(key) for _, s in ipairs(R.stops) do if s.key == key then return s end end end
function LG.Spots(stop, skill, all)
  skill = skill or LG.Skill()
  local map = mapOf(stop.zone)
  local out = {}
  if not map then return out end
  for _, t in ipairs(stop.tiers) do
    if all or t[1] <= math.max(skill, 1) then
      for _, p in ipairs(t[3]) do
        out[#out + 1] = { map = map, x = p[1] / 100, y = p[2] / 100, skill = t[1], box = t[2], label = ("%s (%d)"):format(t[2], t[1]),
          wet = p[3] == 1 or nil, back = stop.back and stop.back[t[1]] or nil }
      end
    end
  end
  -- other spawns of those boxes in the zone, from Questie, and the ones you found yourself
  for _, list in ipairs({ LG.extra[stop.key] or {}, LG.Found(stop.key) }) do
    for _, p in ipairs(list) do if all or not p.skill or p.skill <= math.max(skill, 1) then p.map = p.map or map; out[#out + 1] = p end end
  end
  return out
end
-- seconds to get there the quickest way (nil: can't tell)
function LG.Secs(stop) return GL.Way and GL.Way.Secs(LG.Points(stop), 20) end
local points = {}
function LG.Points(stop)
  local extra = LG.extra[stop.key]
  local c = points[stop.key]
  if not c or c.extra ~= extra or #c.list == 0 then c = { extra = extra, list = LG.Spots(stop, 300, true) }; points[stop.key] = c end
  return c.list
end
-- the way to a stop (see TripWay.lua), nil when you're close or it's only walking
function LG.WayTo(stop)
  if not (stop and GL.Way) then return nil end
  local run = LG.Running()
  if run and run.stop == stop.key and GL.Way.now then return GL.Way.now end
  local d = LG.Distance(stop)
  if d and d < GL.Way.CLOSE then return nil end
  local t = GL.Way.To(LG.Points(stop), stop.place, 5)
  return t and t.legs and #t.legs > 1 and t or nil
end
function LG.Distance(stop)
  local pts = LG.Spots(stop, 300, true)
  if #pts == 0 then return nil end
  local _, d = Nav.Nearest(pts)
  return d
end

-- ---------------------------------------------------------------- the arrow
-- the box run: the arrow leads you box to box at your stop. A box you picked, or a spot you reached that had no box,
-- is skipped until it comes back (lockRespawn seconds); then it's in the run again.
GL.defaults.lockRespawn = "auto"   -- seconds before a picked box is counted back; "auto": what is known of each kind
GL.defaults.lockArrowAuto = true   -- start the run when you arrive in your stop's zone
LG.RESPAWNS = { "auto", 180, 300, 480, 600 }
function LG.Respawn(p) local v = GL.settings.lockRespawn; return type(v) == "number" and v or p and p.back or 300 end
LG.gone = {}                       -- spot key -> when it was picked or found empty
LG.NEAR, LG.EMPTY_AFTER = 9, 5     -- yards from a spot, and seconds there without seeing its box, before it counts as empty
local function spotKey(p) return ("%s:%d:%d"):format(tostring(p.map or 0), math.floor(p.x * 1000 + 0.5), math.floor(p.y * 1000 + 0.5)) end
LG.SpotKey = spotKey
-- seconds until a spot's box is back, or nil when it should be there
function LG.Back(p)
  local t = LG.gone[spotKey(p)]
  if not t then return nil end
  local left = LG.Respawn(p) - (GetTime() - t)
  if left <= 0 then LG.gone[spotKey(p)] = nil; return nil end
  return left
end
function LG.Running()
  local t = GL.db and GL.db.trip
  return t and t.title == "lockpicking" and t.stop and t or nil
end
local function clock(sec) return ("%d:%02d"):format(math.floor(sec / 60), math.floor(sec % 60)) end
LG.Clock = clock
local function minutes(sec) local m = math.ceil(sec / 60); return m <= 1 and "a minute" or (m .. " minutes") end
-- the run's spots now: { ready = {...}, all = {...}, soonest, wait }
function LG.RunSpots(stop, skill)
  local all = LG.Spots(stop, skill)
  if #all == 0 then all = LG.Spots(stop, skill, true) end
  -- only locks that still give points; the slow ones only while there's little else
  local good, some = {}, {}
  for _, p in ipairs(all) do
    local c = p.skill and LG.Chance(p.skill, skill) or 0.75
    if c >= 0.75 then good[#good + 1] = p end
    if c > 0 then some[#some + 1] = p end
  end
  all = #good >= 4 and good or #some > 0 and some or all
  local ready, soonest, wait = {}, nil, nil
  for _, p in ipairs(all) do
    local left = LG.Back(p)
    if not left then ready[#ready + 1] = p
    elseif not wait or left < wait then soonest, wait = p, left end
  end
  return { ready = ready, all = all, soonest = soonest, wait = wait }
end
-- (re)build the arrow's trip for the run; only tells the arrow when the set of boxes changed
function LG.Update(force)
  local trip = LG.Running()
  if not trip then return end
  local stop = LG.Find and LG.Find(trip.stop)
  if not stop then return end
  local r = LG.RunSpots(stop)
  local pts, text = r.ready
  if #r.ready > 0 then
    text = ("%d of %d boxes ready at %s"):format(#r.ready, #r.all, stop.place)
  elseif r.soonest then
    pts = { r.soonest }
    text = ("All %d picked - the next is back in about %s"):format(#r.all, minutes(r.wait))
  else
    text = "No box spots known here"
  end
  local keys = {}
  for _, p in ipairs(pts) do keys[#keys + 1] = spotKey(p) end
  local sig = table.concat(keys, ",")
  local textChanged = trip.text ~= text
  trip.text = text
  trip.sub = "Shift-click: skip box  Right-click: stop"
  if force or sig ~= trip.sig then
    trip.sig, trip.points = sig, pts
    GL:Fire("TRIP_CHANGED")
  elseif textChanged and GL.Arrow and GL.Arrow.frame and GL.Arrow.frame:IsShown() and GL.Arrow.frame.step and not (GL.Way and GL.Way.now) then
    GL.Arrow.frame.step:SetText(text .. "\n|cff8a7a62" .. trip.sub .. "|r")
  end
  -- (every second while all boxes are picked: only when the countdown it shows moves on)
  if force or textChanged or sig ~= trip.lastFired then trip.lastFired = sig; GL:Fire("LOCK_GUIDE") end
end
function LG.GoTo(stop, skill)
  stop = stop or LG.Best(skill)
  if not stop then
    if LG.Skill() <= 0 then GL:Print("Gilded Ledger can't read your Lockpicking. Type it on Professions > Lockpicking and the run starts.")
    else GL:Print("No Lockpicking stop fits your skill right now.") end
    return
  end
  if #LG.Spots(stop, skill, true) == 0 then GL:Print(("No box spots known for %s."):format(stop.place)); return end
  GL.db.trip = { name = stop.place, title = "lockpicking", stop = stop.key, points = {} }
  GL.settings.arrow = true
  LG.Update(true)
  local way = GL.Way and GL.Way.now
  local first = way and GL.Prep.StepOf(way)
  if first then
    GL:Print(("Box run at %s, %s, %s away. First: %s. Then the arrow leads you box to box."):format(stop.place, stop.zone, GL.Route.Time(way.secs), first))
  else GL:Print(("Box run at %s, %s: the arrow leads you box to box and skips the ones you've picked."):format(stop.place, stop.zone)) end
end
function LG.StopRun()
  if LG.Running() then GL.db.trip = nil; GL:Fire("TRIP_CHANGED"); GL:Fire("LOCK_GUIDE") end
end
-- mark the run's spot nearest you (within yards) as gone; true if one was
function LG.MarkNear(yards)
  local trip = LG.Running()
  local stop = trip and LG.Find(trip.stop)
  if not stop then return false end
  local best, bestD
  for _, p in ipairs(LG.Spots(stop, nil, true)) do
    local d = Nav.Measure(p)
    if d and d <= yards and (not bestD or d < bestD) then best, bestD = p, d end
  end
  if not best then return false end
  LG.gone[spotKey(best)] = GetTime()
  LG.Update()
  return true
end
-- skip the box the arrow points at
function LG.Skip()
  local p = GL.Arrow and GL.Arrow.target
  if not (LG.Running() and p) then return end
  if not p.box then GL:Print("You're still on the way there: nothing to skip yet.") return end
  LG.gone[spotKey(p)] = GetTime()
  GL:Print(("Skipped the %s - the arrow moves to the next box."):format(p.box or "box"))
  LG.Update()
end
-- the box at a spot you're standing by: is it there? (seen with soft targeting)
local function softName()
  local ok, n = pcall(UnitName, "softinteract")
  n = ok and plain(n) or nil
  return type(n) == "string" and n or nil
end
local function softOn()
  local v = C_CVar and C_CVar.GetCVar and C_CVar.GetCVar("SoftTargetInteract") or (GetCVar and GetCVar("SoftTargetInteract"))
  return v ~= nil and tostring(v) ~= "0"
end
LG.SoftOn = softOn
function LG.Watch()
  local trip = LG.Running()
  if not trip then LG.near = nil; return end
  -- boxes coming back
  local stop = LG.Find(trip.stop)
  if stop then
    local r = LG.RunSpots(stop)
    local n = 0
    for _ in pairs(r.ready) do n = n + 1 end
    if n ~= trip.readyN then trip.readyN = n; LG.Update() elseif n == 0 then LG.Update() end
  end
  -- standing at the arrow's spot with no box in sight: someone picked it
  local p = GL.Arrow and GL.Arrow.target
  if not (p and p.box and softOn()) then LG.near = nil; return end
  local d = Nav.Measure(p)
  if not d or d > LG.NEAR then LG.near = nil; return end
  local name = softName()
  if name and (name == p.box or name:lower():find("footlocker") or name:lower():find("strongbox")) then LG.near = nil; return end
  local key = spotKey(p)
  if not LG.near or LG.near.key ~= key then LG.near = { key = key, since = GetTime() }; return end
  if GetTime() - LG.near.since >= LG.EMPTY_AFTER then
    LG.gone[key] = GetTime(); LG.near = nil
    GL:Print(("No %s here - someone got it first. On to the next box."):format(p.box))
    LG.Update()
  end
end
-- arriving at your stop starts the run
function LG.AutoStart()
  if not (GL.db and GL.settings.lockArrowAuto ~= false and LG.IsRogue()) then return end
  -- another arrow (a quest, a hunt) is left alone; an old box run for another stop isn't
  local run = LG.Running()
  if GL.db.trip and not run then return end
  local skill = LG.Skill()
  if skill <= 0 or skill >= LG.Cap() then return end
  local best = LG.Best(skill)
  local here = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  if best and here and mapOf(best.zone) == here and LG.autoFor ~= best.key and not (run and run.stop == best.key) then
    LG.autoFor = best.key
    LG.GoTo(best, skill)
  end
end
-- which box this is and the skill it needs (for the glow over it): the tier of the nearest spot with that name
function LG.BoxInfo(name, id)
  if type(name) ~= "string" or not LG.IsRogue() then return nil end
  if id and GL.LOCK_TIER[id] then return GL.LOCK_TIER[id] end -- (the object number says which lock it is)
  local need, bestD
  for _, s in ipairs(R.stops) do
    for _, t in ipairs(s.tiers) do
      if t[2] == name then
        local map = mapOf(s.zone)
        for _, q in ipairs(t[3]) do
          local d = map and Nav.Measure({ map = map, x = q[1] / 100, y = q[2] / 100 })
          if d and (not bestD or d < bestD) then need, bestD = t[1], d end
        end
        if not need then need = t[1] end
      end
    end
  end
  return need
end

-- ---------------------------------------------------------------- how it's going
function LG:Session()
  local now = GetTime()
  local s = self.session
  if not s or now - s.last > 1800 then
    s = { start = LG.Skill(), skill = LG.Skill(), began = now, last = now, picks = 0, dry = 0, gained = 0 }
    self.session = s
  end
  return s
end
function LG.PerHour()
  local s = LG:Session()
  local mins = (GetTime() - s.began) / 60
  if s.gained < 2 or mins < 3 then return nil end
  return s.gained / mins * 60
end
-- a pick landed (Pick Lock on a box or door)
function LG.Picked()
  local s = LG:Session()
  s.picks, s.dry, s.last = s.picks + 1, s.dry + 1, GetTime()
  if LG.Running() then
    local last = GL.NodeGlow and GL.NodeGlow.last
    local name = last and (last.name or (last.id and GL.NodeGlow.BOX_IDS[last.id]))
    local tier = last and last.id and GL.LOCK_TIER[last.id]
    if tier then s.dryT = s.dryT or {}; s.dryT[tier] = (s.dryT[tier] or 0) + 1; s.lastTier = tier end
    if last and last.id then LG.Learn(last.id, name) end
    LG.MarkNear(name and LG.BoxInfo(name) and 25 or 8)
  end
  C_Timer.After(0.6, LG.CheckSkill)
end
function LG.CheckSkill()
  LG.Forget()
  local s = LG:Session()
  local now = LG.Skill()
  if now > s.skill then
    s.gained = s.gained + (now - s.skill)
    s.skill, s.dry, s.last = now, 0, GetTime()
    if s.lastTier and s.dryT then s.dryT[s.lastTier] = 0 end
    local best = LG.Best(now)
    local run = LG.Running()
    local at = run and LG.Find(run.stop)
    if at and best and best.key ~= at.key and LG.Worth(best, now) > LG.Worth(at, now) * 1.3 then
      -- the run goes on at the next stop, and the arrow takes you there
      GL:Print(("Lockpicking %d: time to move on."):format(now))
      LG.GoTo(best, now)
    elseif best and s.stop and best.key ~= s.stop then
      GL:Print(("Lockpicking %d: time to move on to %s, %s."):format(now, best.place, best.zone))
    end
    s.stop = best and best.key
  elseif s.lastTier and s.dryT and s.dryT[s.lastTier] >= LG.DryLimit(s.lastTier, now) and s.said ~= s.lastTier then
    -- a kind of lock that ran dry before it should have
    s.said = s.lastTier
    local run, best = LG.Running(), LG.Best(now)
    local at = run and LG.Find(run.stop)
    GL:Print(("%d picks on locks of %d without a point: they're done for you."):format(s.dryT[s.lastTier], s.lastTier))
    if at and best and best.key ~= at.key and LG.Rate(at, now) <= 0 then LG.GoTo(best, now) else LG.Update() end
  end
  GL:Fire("LOCK_GUIDE")
end
local pickName
local function isPickLock(id)
  id = plain(id)
  if id == PICK_LOCK then return true end
  if not id then return false end
  if not pickName then
    pickName = (C_Spell and C_Spell.GetSpellName and plain(C_Spell.GetSpellName(PICK_LOCK))) or "Pick Lock"
  end
  local n = C_Spell and C_Spell.GetSpellName and plain(C_Spell.GetSpellName(id))
  return n == pickName
end
GL.Register("UNIT_SPELLCAST_SUCCEEDED", "SKILL_LINES_CHANGED", "CHAT_MSG_SKILL", "PLAYER_LEVEL_UP")
GL:On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
  if unit == "player" and LG.IsRogue() and isPickLock(spellID) then LG.Picked() end
end)
GL:On("SKILL_LINES_CHANGED", function() if LG.IsRogue() and LG.session and not reading then LG.Forget(); LG.CheckSkill() end end)
GL:On("CHAT_MSG_SKILL", function(msg)
  msg = plain(msg)
  if type(msg) == "string" and msg:find("Lockpicking", 1, true) then
    local n = tonumber(msg:match("(%d+)%D*$"))
    if n and GL.db then local saved = LG.Saved(); saved.rank, saved.how = n, "chat" end
    LG.Forget(); LG.CheckSkill()
  end
end)
GL:On("PLAYER_LEVEL_UP", function() GL:Fire("LOCK_GUIDE") end)

-- ---------------------------------------------------------------- every box spawn from Questie
local BOXES = {}
for _, s in ipairs(R.stops) do for _, t in ipairs(s.tiers) do BOXES[t[2]] = true end end
function LG.ReadQuestie()
  local Src = GL.GearSources
  if LG.questieRead or not (Src and Src:Available()) then return end
  LG.questieRead = true
  GL.Run("lockboxes", function()
    local L = Src.Lib()
    local ok, ids = pcall(L.Object and L.Object.GetAllIds or error, true)
    if not ok or type(ids) ~= "table" then return end
    local found = {}
    local n = 0
    for k, v in pairs(ids) do
      n = n + 1
      if n % 300 == 0 then GL.Yield() end
      local id = type(v) == "number" and v or k
      local name = Src.Get("Object", id, "name")
      if name and BOXES[name] then found[#found + 1] = { id = id, name = name } end
    end
    wipe(LG.extra)
    for _, s in ipairs(R.stops) do
      local map = mapOf(s.zone)
      local names = {}
      for _, t in ipairs(s.tiers) do names[t[2]] = true end
      local list = {}
      for _, f in ipairs(found) do
        if names[f.name] then
          for _, p in ipairs(Nav.Points("object", f.id, f.name) or {}) do
            p.map = p.map or (p.area and not p.dungeon and Nav.MapFor(p.area))
            if map and p.map == map then
              -- skip the ones already listed (within a few map units)
              local dup
              for _, t in ipairs(s.tiers) do for _, q in ipairs(t[3]) do
                if math.abs(q[1] / 100 - p.x) < 0.006 and math.abs(q[2] / 100 - p.y) < 0.006 then dup = true end
              end end
              local tier = GL.LOCK_TIER[f.id]
              if not dup then list[#list + 1] = { map = p.map, x = p.x, y = p.y, box = f.name, label = tier and ("%s (%d)"):format(f.name, tier) or f.name, skill = tier, questie = true, back = tier and s.back and s.back[tier] or nil } end
            end
          end
        end
      end
      LG.extra[s.key] = list
    end
    GL:Fire("LOCK_GUIDE")
    if GL.MapPins then GL.MapPins.Refresh() end
  end)
end

-- ---------------------------------------------------------------- the world map
function LG.MapEntries(mapID, out)
  if not LG.IsRogue() then return end
  local mode = GL.settings.lockPins or "now"
  if mode == "off" then return end
  local skill = LG.Skill()
  local best = LG.Best(skill)
  local stops = mode == "all" and LG.Stops() or { best }
  for _, s in ipairs(stops) do
    if s and mapOf(s.zone) == mapID then
      for _, p in ipairs(LG.Spots(s, skill, true)) do
        local can = not p.skill or p.skill <= math.max(skill, 1)
        local sub = ("%s - %s%s%s"):format(s.place, p.skill and ("needs Lockpicking %d"):format(p.skill) or "tier not known",
          p.skill and (not can and " (too hard for you yet)" or ", " .. LG.ChanceText(p.skill, skill)) or "", p.wet and ", under water" or "")
        out[#out + 1] = { kind = "lock", x = p.x, y = p.y, title = p.box, sub = sub, click = "Click: arrow",
          tint = (not can) and { 0.85, 0.35, 0.35 } or p.questie and { 0.75, 0.75, 0.75 } or nil,
          size = p.questie and 14 or 18,
          onClick = function()
            GL.db.trip = { name = p.box, title = "lockpicking", points = { p }, text = ("Pick the %s"):format(p.box), sub = "Right-click: stop" }
            GL.settings.arrow = true; GL:Fire("TRIP_CHANGED")
          end }
      end
    end
  end
end
if GL.MapPins and GL.MapPins.AddProvider then GL.MapPins.AddProvider(LG.MapEntries) end
GL:On("READY", function()
  -- (2.83.0: 5 minutes for every box was the old default, not a choice)
  if not GL.db.lockAuto then GL.db.lockAuto = true; if GL.settings.lockRespawn == 300 then GL.settings.lockRespawn = "auto" end end
  if not LG.IsRogue() then return end
  LG:Session()
  C_Timer.After(10, LG.ReadQuestie)
  C_Timer.After(6, LG.AutoStart)
  LG.Ticking()
end)
-- the run starting or stopping turns the beacon's game settings on or off
local wasRunning
-- the run's watch ticks once a second, and only while a run is on
function LG.Ticking()
  local on = LG.Running() ~= nil
  if on and not LG.ticker and C_Timer and C_Timer.NewTicker then
    LG.ticker = C_Timer.NewTicker(1, function() local ok, err = pcall(LG.Watch); if not ok then GL.LogError("box run: " .. tostring(err)) end end)
  elseif not on and LG.ticker then
    LG.ticker:Cancel(); LG.ticker = nil
  end
end
GL:On("TRIP_CHANGED", function()
  LG.Ticking()
  local now = LG.Running() ~= nil
  if now ~= wasRunning then wasRunning = now; if GL.NodeGlow and GL.NodeGlow.Apply then GL.NodeGlow.Apply() end end
end)
GL.Register("ZONE_CHANGED_NEW_AREA")
GL:On("ZONE_CHANGED_NEW_AREA", function() if LG.IsRogue() then C_Timer.After(2, LG.AutoStart) end end)
