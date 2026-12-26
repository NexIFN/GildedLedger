-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The minimap sweep: which known ore and herb spots near you have a node up right now.
-- Since November 2026 the game only answers "is a tracked dot here?" for the point under the real mouse cursor,
-- and no longer says what the dot is. So, now and then, while your mouse rests on the open world, the minimap is
-- slid under the cursor for a few frames - one known spawn spot under the cursor per frame - and put straight back.
-- A dot at a spot means the node there is up (Find Minerals: an ore spot, Find Herbs: a herb spot); no dot means
-- it's gone. The minimap is see-through while it's away, with a stand-in where it was. Off unless you turn it on.
-- (The idea of borrowing the minimap comes from NodeRadar; no code of it is used.)
-- Since 2.41.0: Minimap:UpdateMouseoverAtPoint, which made the game look again at once, did nothing from 7 November
-- and is gone in 1.60.2. The sweep now relies on the game noticing on its own. If a run of looks finds nothing at all,
-- it says so and pauses itself rather than wiping good spots as "empty"; Check now tries again.
local _, GL = ...
local P, Nav = GL.GatherPins, GL.Nav
local S = { log = {}, MAX_PROBES = 10, MOVE_LIMIT = 12, SILENT_AFTER = 40, probes = 0, hits = 0 }
GL.NodeSweep = S
GL.defaults.nodeSweep = false
GL.defaults.nodeSweepEvery = 8   -- seconds between sweeps
GL.defaults.nodeSweepHide = true -- minimap see-through while it's away

local function log(fmt, ...)
  local line = ("%s  " .. fmt):format(date and date("%H:%M:%S") or "", ...)
  S.log[#S.log + 1] = line
  if #S.log > 80 then table.remove(S.log, 1) end
end
S.Log = log

-- which tracking is on: "Mining" (Find Minerals), "Herbalism" (Find Herbs) or nil
local MINING_TEX = { ["136025"] = true, spell_nature_earthquake = true }
local HERB_TEX = { ["133939"] = true, inv_misc_flower_02 = true }
local function texKind(tex)
  if not tex then return end
  local t = tostring(tex):lower():gsub("^.*\\", "")
  if MINING_TEX[t] then return "Mining" end
  if HERB_TEX[t] then return "Herbalism" end
end
function S.Tracking()
  if GetTrackingTexture then
    local k = texKind(GetTrackingTexture())
    if k then return k end
  end
  local CM = C_Minimap
  if CM and CM.GetNumTrackingTypes and CM.GetTrackingInfo then
    for i = 1, CM.GetNumTrackingTypes() or 0 do
      local info = CM.GetTrackingInfo(i)
      local name, tex, active
      if type(info) == "table" then name, tex, active = info.name, info.texture, info.active
      else name, tex, active = CM.GetTrackingInfo(i) end
      if active then
        local k = texKind(tex)
        if not k and type(name) == "string" then
          if name:find("Mineral") then k = "Mining" elseif name:find("Herb") then k = "Herbalism" end
        end
        if k then return k end
      end
    end
  end
end

-- the mouse is somewhere a short borrow can't get in the way of
S.BUSY = { "MerchantFrame", "MailFrame", "BankFrame", "AuctionFrame", "AuctionHouseFrame", "TradeFrame",
               "GossipFrame", "QuestFrame", "TaxiFrame", "ClassTrainerFrame", "LootFrame", "StaticPopup1" }
local function mouseOnWorld()
  if GetMouseFoci then
    local f = GetMouseFoci()
    local top = type(f) == "table" and f[1]
    return top == nil or top == WorldFrame
  end
  if GetMouseFocus then local f = GetMouseFocus(); return f == nil or f == WorldFrame end
  return true
end
-- nil when a sweep may run, else why not
function S.Blocked()
  if not GL.settings.nodeSweep then return "off" end
  if not S.CanRead() then return "the game no longer allows it" end
  if S.silent then return "paused - the game isn't answering (Check now tries again)" end
  if GL.settings.qMinimapNodes == false then return "minimap nodes off" end
  if not (Minimap and Minimap.IsVisible and Minimap:IsVisible()) then return "minimap hidden" end
  if S.busy then return "sweeping" end
  if InCombatLockdown and InCombatLockdown() then return "in combat" end
  if UnitAffectingCombat and UnitAffectingCombat("player") then return "in combat" end
  if UnitOnTaxi and UnitOnTaxi("player") then return "on a flight" end
  if IsInInstance and IsInInstance() then return "in an instance" end
  if IsResting and IsResting() then return "resting (city or inn)" end
  if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return "dead" end
  if IsMouseButtonDown and IsMouseButtonDown() then return "mouse button down" end
  if IsMouselooking and IsMouselooking() then return "turning the camera" end
  if SpellIsTargeting and SpellIsTargeting() then return "aiming a spell" end
  if UnitExists and UnitExists("mouseover") then return "mouse on a unit" end
  if GameTooltip and GameTooltip.IsShown and GameTooltip:IsShown() then return "a tooltip is up" end
  if not mouseOnWorld() then return "mouse on a window" end
  for _, n in ipairs(S.BUSY) do local f = _G[n]; if f and f.IsShown and f:IsShown() then return "a window is open" end end
  if not S.Tracking() then return "Find Minerals / Find Herbs off" end
end

-- the spots worth a look: known spots of what you track, on the minimap, not right next to you (the node glow has
-- those), the ones not looked at for longest first; spots a few yards apart are looked at once
function S.Candidates()
  local kind = S.Tracking()
  local map, px, py = Nav.Player()
  if not (kind and map) then return {} end
  if P.dirty or map ~= P.map then P:Rebuild() end
  local _, pn, pw = Nav.World(map, px, py)
  if not pn then return {} end
  S.looked = S.looked or {}
  local out = {}
  for _, s in ipairs(P.list or {}) do
    if s.prof == kind then
      local x, y, d, yards = P.SpotPixels(s, pn, pw)
      if d > 10 and d < yards * 0.9 then
        local dup
        for _, o in ipairs(out) do
          local dn, dw = o.s.n - s.n, o.s.w - s.w
          if dn * dn + dw * dw < 36 then dup = o; break end
        end
        if dup then dup.also[#dup.also + 1] = s
        else out[#out + 1] = { s = s, x = x, y = y, d = d, also = {}, at = S.looked[P.SpotKey(s)] or 0 } end
      end
    end
  end
  table.sort(out, function(a, b) if a.at ~= b.at then return a.at < b.at end return a.d < b.d end)
  for i = #out, S.MAX_PROBES + 1, -1 do out[i] = nil end
  return out
end

-- can this client tell us about a minimap dot at all?
function S.CanRead()
  if C_TooltipInfo and C_TooltipInfo.GetMinimapMouseover then return true end
  local mt = GameTooltip and getmetatable(GameTooltip)
  local idx = mt and mt.__index
  if type(idx) == "table" and idx.SetMinimapMouseover then return true end
  return GameTooltip and GameTooltip.SetMinimapMouseover ~= nil
end
-- a look that can't tell "up" from "nothing" (the game stopped answering) must not mark spots empty
local function noteLook(hit)
  S.probes = S.probes + 1
  if hit then S.hits = S.hits + 1 end
  if not S.silent and S.hits == 0 and S.probes >= S.SILENT_AFTER then
    S.silent = true
    S.Log("%d looks, not one dot: the game isn't answering - paused", S.probes)
    GL:Print("Minimap check paused: after " .. S.probes .. " looks the game showed no dots at all, which since patch 1.60.2 "
      .. "usually means it no longer answers. The node glow and box beacon still work. Check now tries again.")
    GL:Fire("NODE_SWEEP")
  end
end
S.NoteLook = noteLook
-- is a tracked dot under the cursor right now? true / false, and its name when the game still gives it
local tip
function S.Read()
  local hit, name
  local TI = C_TooltipInfo
  if TI and TI.GetMinimapMouseover then
    local ok, data = pcall(TI.GetMinimapMouseover)
    if ok and type(data) == "table" and type(data.lines) == "table" then
      hit = #data.lines > 0
      local l = data.lines[1]
      local t = l and l.leftText
      if type(t) == "string" and not (issecretvalue and issecretvalue(t)) then name = t end
    elseif ok then hit = false end
  end
  if hit == nil then
    if not tip then
      tip = CreateFrame("GameTooltip", "GildedLedgerSweepTip", UIParent, "GameTooltipTemplate")
    end
    if tip and tip.SetMinimapMouseover then
      tip:SetOwner(WorldFrame, "ANCHOR_NONE"); tip:ClearLines()
      pcall(tip.SetMinimapMouseover, tip)
      local n = tip:NumLines() or 0
      hit = n > 0
      local fs = _G.GildedLedgerSweepTipTextLeft1
      local t = fs and fs.GetText and fs:GetText()
      if type(t) == "string" and not (issecretvalue and issecretvalue(t)) and t ~= "" then name = t end
      tip:Hide()
    end
  end
  if name then -- the game's tooltip may hold several names and colour codes
    name = name:gsub("|n", "\n"):match("[^\n]+") or name
    name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("^%s+", ""):gsub("%s+$", "")
  end
  return hit, name
end

-- ---------------------------------------------------------------- borrowing the minimap
local runner, standIn
local function saveMinimap()
  local pts = {}
  for i = 1, (Minimap.GetNumPoints and Minimap:GetNumPoints()) or 0 do pts[i] = { Minimap:GetPoint(i) } end
  S.saved = { points = pts, alpha = Minimap.GetAlpha and Minimap:GetAlpha() or 1, center = { Minimap:GetCenter() } }
  -- our own pins must not answer the mouse while the minimap is under it
  for _, b in ipairs(P.pins) do b.glSweepMouse = b.IsMouseEnabled and b:IsMouseEnabled(); b:EnableMouse(false) end
end
local function showStandIn()
  if not GL.settings.nodeSweepHide then return end
  if not standIn then
    standIn = CreateFrame("Frame", nil, UIParent)
    standIn:SetFrameStrata("LOW")
    standIn.disc = standIn:CreateTexture(nil, "BACKGROUND")
    standIn.disc:SetAllPoints()
    standIn.disc:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    standIn.disc:SetVertexColor(0.09, 0.11, 0.08, 0.85)
    standIn.arrow = standIn:CreateTexture(nil, "ARTWORK")
    standIn.arrow:SetSize(24, 24); standIn.arrow:SetPoint("CENTER")
    standIn.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
  end
  local c = S.saved.center
  local scale = Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
  standIn:ClearAllPoints()
  standIn:SetSize((Minimap:GetWidth() or 140) * scale, (Minimap:GetHeight() or 140) * scale)
  if c[1] then standIn:SetPoint("CENTER", UIParent, "BOTTOMLEFT", c[1] * scale, c[2] * scale) end
  standIn:Show()
  Minimap:SetAlpha(0)
end
function S.Restore()
  local sv = S.saved
  if not sv then return end
  S.saved = nil
  Minimap:ClearAllPoints()
  for _, p in ipairs(sv.points) do Minimap:SetPoint(unpack(p)) end
  if Minimap.SetAlpha then Minimap:SetAlpha(sv.alpha or 1) end
  if standIn then standIn:Hide() end
  for _, b in ipairs(P.pins) do if b.glSweepMouse ~= false then b:EnableMouse(true) end; b.glSweepMouse = nil end
  -- the game's own minimap tooltip may have popped up while it was under the mouse
  if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner() == Minimap then GameTooltip:Hide() end
  S.busy = false
end
-- put the minimap so that a point (pixels from its centre) is under the cursor; remembers where its centre went
local function under(px, py)
  local cx, cy = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale() or 1
  local mx, my = cx / scale - px, cy / scale - py
  Minimap:ClearAllPoints()
  Minimap:SetPoint("CENTER", UIParent, "BOTTOMLEFT", mx, my)
  local upd = Minimap.UpdateMouseoverAtPoint -- a no-op since November, removed in 1.60.2; harmless where it exists
  if type(upd) == "function" then pcall(upd, Minimap, cx, cy) end
  S.at = { mx = mx, my = my, cx = cx, cy = cy }
end

-- what a look found: a dot (up), no dot (gone), or nothing to go by (the mouse moved too far)
local function settle(c, hit, name)
  local cx, cy = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale() or 1
  local moved = math.abs(cx - S.at.cx) / scale + math.abs(cy - S.at.cy) / scale
  S.looked[P.SpotKey(c.s)] = GetTime()
  if moved > S.MOVE_LIMIT then log("%s: mouse moved, skipped", c.s.name); return end
  noteLook(hit)
  local all = { c.s }
  for _, o in ipairs(c.also) do all[#all + 1] = o end
  if hit then
    -- which of the spots there: the name when the game gives one, else the nearest one to the cursor
    local pick = all[1]
    if name then for _, s in ipairs(all) do if s.name == name then pick = s end end end
    if #all > 1 and not name then
      local map, x, y = P.MinimapMouse(S.at.mx, S.at.my)
      if map then
        local _, n, w = Nav.World(map, x, y)
        local best
        for _, s in ipairs(all) do
          local d = (s.n - n) ^ 2 + (s.w - w) ^ 2
          if not best or d < best then best, pick = d, s end
        end
      end
    end
    P.Sighted(pick.name, pick.map, pick.x, pick.y, 3, "sweep")
    S.found = (S.found or 0) + 1
    log("%s (%d yd): up%s", pick.name, math.floor(c.d), name and (" - game says " .. name) or "")
  elseif S.hits > 0 then -- only trusted once the game has shown it still answers
    for _, s in ipairs(all) do P.Empty(s) end
    log("%s (%d yd): nothing there", c.s.name, math.floor(c.d))
  else
    log("%s (%d yd): no dot (not trusted yet)", c.s.name, math.floor(c.d))
  end
end

-- one frame per spot: move, then next frame read it and move on; a sweep stops the moment anything gets busy
local function step()
  local job = S.job
  if not job then runner:Hide(); return end
  local stopWhy
  if InCombatLockdown and InCombatLockdown() then stopWhy = "combat" end
  if IsMouseButtonDown and IsMouseButtonDown() then stopWhy = "mouse button" end
  if GetTime() - job.started > 1.5 then stopWhy = "took too long" end
  if S.at and job.i > 0 then -- the mouse is wanted again: give it back at once
    local x, y = GetCursorPosition()
    if math.abs(x - S.at.cx) + math.abs(y - S.at.cy) > 2 * S.MOVE_LIMIT then stopWhy = "the mouse moved" end
  end
  if not stopWhy and job.i > 0 then
    local ok, hit, name = pcall(S.Read)
    if ok then settle(job.list[job.i], hit, name) else log("read failed: %s", tostring(hit)) end
  end
  job.i = job.i + 1
  local c = not stopWhy and job.list[job.i]
  if c then under(c.x, c.y); return end
  S.Restore()
  S.job = nil
  runner:Hide()
  if stopWhy then log("sweep stopped: %s", stopWhy) end
  S.last = GetTime()
  GL:Fire("NODE_SWEEP")
end

S.Step = step
-- look now. force: even if the last sweep was moments ago
function S.Sweep(force)
  local why = S.Blocked()
  if why then return false, why end
  if not force and S.last and GetTime() - S.last < 1 then return false, "just swept" end
  local list = S.Candidates()
  if #list == 0 then S.last = GetTime(); return false, "no known spots in range" end
  if not runner then
    runner = CreateFrame("Frame", nil, UIParent)
    runner:Hide()
    runner:SetScript("OnUpdate", function() local ok, err = pcall(step); if not ok then log("error: %s", tostring(err)); S.job = nil; S.Restore(); runner:Hide() end end)
  end
  S.busy = true
  saveMinimap()
  showStandIn()
  S.job = { list = list, i = 0, started = GetTime() }
  log("sweep: %d spot%s (%s)", #list, #list == 1 and "" or "s", S.Tracking() or "?")
  runner:Show()
  return true
end

-- when: every few seconds, and soon after a spot nobody has looked at comes into range
-- 2.67.0: only while the mouse has been lying still: a sweep puts the minimap under the cursor, which got in the way
-- of pointing at NPCs and objects.
S.STILL = 3
local ticker
local restX, restY, restAt
function S.Resting()
  local x, y = GetCursorPosition()
  local now = GetTime()
  if not restAt or math.abs(x - restX) > 1 or math.abs(y - restY) > 1 then restX, restY, restAt = x, y, now end
  return now - restAt >= S.STILL
end
local function tick()
  if not GL.settings.nodeSweep or S.busy then return end
  if not S.Resting() then return end
  local now = GetTime()
  local every = math.max(2, math.min(30, tonumber(GL.settings.nodeSweepEvery) or 8))
  local due = not S.last or now - S.last >= every
  if not due and S.last and now - S.last >= 1.5 then
    for _, c in ipairs(S.Candidates()) do if c.at == 0 then due = true; break end end
  end
  if due then
    local ok, why = S.Sweep()
    if not ok and why == "no known spots in range" then S.last = now end
  end
end
GL:On("READY", function()
  -- once: off for everyone who had it on (the game mostly stopped answering it, and it took the mouse)
  if not GL.db.sweepRetired then
    GL.db.sweepRetired = true
    if GL.settings.nodeSweep then
      GL.settings.nodeSweep = false
      GL:Print("Turned the minimap node check off: it slides the minimap under your mouse, which could block clicks. Home > Tools turns it back on; it now waits until the mouse is still.")
    end
  end
  if ticker then return end
  ticker = CreateFrame("Frame", nil, UIParent)
  local t = 0
  ticker:SetScript("OnUpdate", function(_, e)
    t = t + e
    if t < 0.5 then return end
    t = 0
    local ok, err = pcall(tick)
    if not ok then log("error: %s", tostring(err)) end
  end)
end)
-- never leave the minimap away: combat or a loading screen puts it back
GL.Register("PLAYER_REGEN_DISABLED", "PLAYER_LEAVING_WORLD")
GL:On("PLAYER_REGEN_DISABLED", function() if S.saved then S.job = nil; S.Restore() end end)
GL:On("PLAYER_LEAVING_WORLD", function() if S.saved then S.job = nil; S.Restore() end end)

function S.Toggle(on)
  if on == nil then on = not GL.settings.nodeSweep end
  GL.settings.nodeSweep = on and true or false
  if on and not S.Tracking() then GL:Print("Minimap sweep on. Turn on Find Minerals or Find Herbs - it reads their dots.")
  else GL:Print(on and "Minimap sweep on: known ore and herb spots near you are checked every few seconds."
    or "Minimap sweep off.") end
  GL:Fire("NODE_SWEEP")
end

-- /gl sweep: look now and say what happened; /gl sweep log: the last reads, to copy
function S.Slash(arg)
  arg = arg or ""
  if arg == "on" then S.Toggle(true)
  elseif arg == "off" then S.Toggle(false)
  elseif arg == "log" then
    local text = #S.log > 0 and table.concat(S.log, "\n") or "Nothing yet."
    local why = S.Blocked()
    text = ("Minimap sweep: %s. Tracking: %s. Right now: %s. Looks %d, dots %d.\n\n"):format(GL.settings.nodeSweep and "on" or "off",
      S.Tracking() or "none", why or "ready", S.probes, S.hits) .. text
    if GL.Diag and GL.Diag.Show then GL.Diag:Show(text, "Gilded Ledger minimap sweep") else print(text) end
  elseif arg:match("^every") then
    local n = tonumber(arg:match("(%d+)"))
    if n then GL.settings.nodeSweepEvery = math.max(2, math.min(30, n)) end
    GL:Print(("Minimap sweep every %d seconds."):format(GL.settings.nodeSweepEvery or 8))
  else
    local was = GL.settings.nodeSweep
    if S.silent then S.silent, S.probes, S.hits = false, 0, 0; log("trying again") end
    GL.settings.nodeSweep = true
    local ok, why = S.Sweep(true)
    GL.settings.nodeSweep = was
    if ok then GL:Print("Checking the minimap... Home > Tools > Minimap check log shows what it found.")
    else GL:Print("Can't check now: " .. why .. ".") end
  end
end
