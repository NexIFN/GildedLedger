-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The trainer finder: the nearest trainers who can teach the next rank of a profession, with a Go button that
-- sends the arrow (and a map pin) to the one you pick.
local _, GL = ...
local UI, T, Nav = GL.UI, GL.Trainers, GL.Nav
local kit = UI.kit
local C, box, text, button = kit.C, kit.box, kit.text, kit.button

local ROWS = 6
local view = { prof = nil, tier = nil }

local function yards(d)
  if not d then return "" end
  if d >= 1000 then return ("%.1f km"):format(d / 1093.6) end
  return ("%d yd"):format(d)
end

local SURE = {
  [3] = { "You've seen it teach this", C.green }, [2] = { "Title says it teaches this", C.green },
  [1] = { "Teaches this rank", C.text }, [0] = { "May not teach this rank", C.amber },
}

local function build()
  local main = UI.frame
  local shade = CreateFrame("Frame", nil, main)
  shade:SetPoint("TOPLEFT", 1, -55); shade:SetPoint("BOTTOMRIGHT", -1, 1)
  shade:SetFrameLevel(main:GetFrameLevel() + 40); shade:EnableMouse(true); shade:EnableMouseWheel(true)
  shade:SetScript("OnMouseWheel", function() end)
  local dim = shade:CreateTexture(nil, "BACKGROUND"); dim:SetAllPoints(); dim:SetColorTexture(0, 0, 0, 0.7)
  local W = 640
  local p = box(shade, W, 118 + ROWS * 50 + 56, "window"); p:SetPoint("CENTER")
  p.title = text(p, 20, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); p.title:SetPoint("TOPLEFT", 24, -16); p.title:SetWidth(W - 140)
  p.req = text(p, 12, C.text); p.req:SetPoint("TOPLEFT", 24, -46); p.req:SetWidth(W - 48)
  p.note = text(p, 11, C.muted); p.note:SetPoint("TOPLEFT", 24, -66); p.note:SetWidth(W - 48); p.note:SetWordWrap(true)
  local close = button(p, "Close", 70, 26, function() shade:Hide() end); close:SetPoint("TOPRIGHT", -20, -16)
  p.rows = {}
  for i = 1, ROWS do
    local r = box(p, W - 48, 46, "card"); r:SetPoint("TOPLEFT", 24, -100 - (i - 1) * 50)
    r.name = text(r, 13, C.gold); r.name:SetPoint("TOPLEFT", 12, -7); r.name:SetWidth(330)
    r.where = text(r, 11, C.muted); r.where:SetPoint("TOPLEFT", 12, -26); r.where:SetWidth(330)
    r.dist = text(r, 13, C.text, "RIGHT"); r.dist:SetPoint("TOPRIGHT", -90, -7); r.dist:SetWidth(160)
    r.sure = text(r, 10, C.muted, "RIGHT"); r.sure:SetPoint("TOPRIGHT", -90, -27); r.sure:SetWidth(170)
    r.go = button(r, "Go", 64, 26, function()
      if r.found then T:Go(r.found, view.prof, view.tier); shade:Hide(); UI:RefreshCurrent() end
    end)
    r.go:SetPoint("RIGHT", -10, 0); r.go.label:SetWidth(60)
    p.rows[i] = r
  end
  p.stop = button(p, "Stop the trip", 116, 26, function() T:Stop(); UI:RefreshTrainers() end)
  p.stop:SetPoint("BOTTOMLEFT", 24, 18)
  p.trip = text(p, 11, C.muted); p.trip:SetPoint("LEFT", p.stop, "RIGHT", 12, 0); p.trip:SetWidth(W - 200)
  p.shade = shade
  UI.trainerPanel = p
  return p
end

-- which profession and rank: what you asked for, else the Leveling page's, else one that's at its cap
local function pick(prof)
  local profs = GL.Chars and GL.Chars:Me() and GL.Chars:Me().profs or {}
  if prof then
    local want = prof:lower()
    for _, name in ipairs(T.PROFS) do
      if name:lower() == want or name:lower():find(want, 1, true) == 1 then prof = name; break end
    end
  end
  prof = prof or (UI.current == "level" and UI.LevelProf and UI.LevelProf())
  if not prof then
    for _, p in ipairs(profs) do if p.rank >= p.max and p.max < 300 then prof = p.name; break end end
  end
  prof = prof or (profs[1] and profs[1].name)
  local cap
  for _, p in ipairs(profs) do if p.name == prof then cap = p.max end end
  return prof, cap
end

function UI:FindTrainer(prof)
  local name, cap = pick(prof)
  if not name then GL:Print("Learn a profession first."); return end
  local tier = T.NextTier(cap)
  if not tier then GL:Print(("Your %s is already Artisan; there is no higher rank to train."):format(name)); return end
  view.prof, view.tier = name, tier
  if not (self.frame and self.frame:IsShown()) then self:Show() end
  local p = self.trainerPanel or build()
  if self.themePanel then self.themePanel.shade:Hide() end
  if self.settingsPanel then self.settingsPanel.shade:Hide() end
  p.shade:Show()
  self:RefreshTrainers()
  if T.state ~= "ready" then T:Build(function() UI:RefreshTrainers() end) end
end

function UI:RefreshTrainers()
  local p = self.trainerPanel
  if not (p and p.shade:IsShown()) then return end
  local prof, tier = view.prof, view.tier
  local rank = T.RANKS[tier]
  p.title:SetText(("Where to learn %s %s"):format(rank, prof))
  local req = T.REQ[tier]
  local lvl = UnitLevel and UnitLevel("player") or 0
  local skill
  for _, c in ipairs(GL.Chars:Me().profs or {}) do if c.name == prof then skill = c.rank end end
  local okLvl, okSkill = lvl >= req.level, (skill or 0) >= req.skill
  p.req:SetText(("Needs character level %s%d|r%s"):format(okLvl and "|cff73e68c" or "|cfff26b6b", req.level,
    req.skill > 0 and (" and %s skill %s%d|r (you have %d)"):format(prof, okSkill and "|cff73e68c" or "|cfff26b6b", req.skill, skill or 0) or ""))
  local list = T.state == "ready" and T:Find(prof, tier) or {}
  if T.state ~= "ready" then p.note:SetText("Looking through Questie's trainers...")
  elseif #list == 0 then
    p.note:SetText(T.noDB and "Without Questie, only trainers you've opened are known. Install Questie, or visit a trainer once and it's remembered."
      or ("No %s trainer found on your side."):format(prof))
  elseif tier >= 3 then
    p.note:SetText("Only some trainers teach " .. rank .. ". Ones you've visited are certain; a plain \"" .. prof .. " Trainer\" may only teach the first two ranks.")
  else
    p.note:SetText("Every " .. prof .. " trainer teaches " .. rank .. ". The nearest is first.")
  end
  for i, r in ipairs(p.rows) do
    local f = list[i]
    r:SetShown(f ~= nil); r.found = f
    if f then
      local t = f.trainer
      r.name:SetText(("%s  |cffb39e7d<%s>|r"):format(t.name, t.title or "Trainer"))
      r.where:SetText(("%s  %s"):format(Nav.MapName(f.point) or "?", Nav.Coords(f.point)))
      if f.far then
        local _, _, _, cont = Nav.Measure(f.point)
        local cname = cont and Nav.ContinentName(cont)
        r.dist:SetText(cname and ("in " .. cname) or "far away")
      else r.dist:SetText(yards(f.distance)) end
      local s = SURE[math.min(f.sure, 3)]
      r.sure:SetText(s[1]); r.sure:SetTextColor(unpack(s[2]))
    end
  end
  p:SetHeight(118 + math.max(#list, 1) * 50 + 56 - (#list > ROWS and (#list - ROWS) * 50 or 0))
  local trip = GL.db.trip
  p.stop:SetShown(trip ~= nil)
  p.trip:SetText(trip and ("Heading to " .. (trip.name or "?") .. ". The arrow points the way; right-click it to stop.") or "")
end

GL:On("TRIP_CHANGED", function() if UI.trainerPanel then UI:RefreshTrainers() end end)
