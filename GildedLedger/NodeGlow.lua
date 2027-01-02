-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- What's in front of you, for the quest glow (QuestGlow.lua, QuestFX.lua) and the lockbox beacon of a lockpicking run.
-- Addons can't see objects in the world. The game's soft targeting (the Interact Key) picks the one you're about
-- to use and can give it a nameplate; the glow hangs on that nameplate. So it's one object at a time: the one the
-- game has picked, usually the nearest in front of you. Turning this on changes a few game settings (soft
-- targeting for interaction, and a nameplate for that target); your own values are saved and put back when it's
-- turned off. (2.104.0: the glow on herbs, ore, corpses and chests was taken out.)
local _, GL = ...
local NG = {}
GL.NodeGlow = NG

local function plain(v) if GL.QoL and GL.QoL.Plain then return GL.QoL.Plain(v) end return v end -- never fall back to a hidden value

-- a lockbox of the run you're on: { kind = "lock", name, need, skill } or nil
function NG.Classify(unit, known)
  local okN, name = pcall(UnitName, unit or "softinteract")
  name = okN and plain(name) or nil
  if (type(name) ~= "string" or name == "") and known then name = known end -- (the game hid it; its id said what it is)
  if type(name) ~= "string" or name == "" then return nil end
  local need = GL.LockGuide and GL.LockGuide.BoxInfo(name)
  return need and { kind = "lock", name = name, need = need, skill = GL.LockGuide.Skill() } or nil
end

-- the nameplate the game gave the object
local function plateFor(unit)
  local NP = rawget(_G, "C_NamePlate")
  if not NP then return nil end
  local p = NP.GetNamePlateForUnit and NP.GetNamePlateForUnit(unit)
  if p then return p end
  for _, plate in ipairs(NP.GetNamePlates and NP.GetNamePlates() or {}) do
    local token = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
    local ok, same = pcall(UnitIsUnit, token, unit)
    if token and ok and GL.QoL.Plain(same) == true then return plate end
  end
end

-- the quest glow over the thing, made again when the look or size changes
local holder, effect
function NG.Show(info, plate)
  local FX, s = GL.QuestFX, GL.settings
  local style, scale = FX.Known(s.questGlowStyle), s.questGlowSize or 1
  if not holder then
    holder = CreateFrame("Frame", "GildedLedgerQuestGlow", UIParent)
    holder:SetSize(1, 1); holder:SetFrameStrata("BACKGROUND"); holder:Hide()
    NG.holder = holder
  end
  if not effect or effect.style ~= style or effect.scale ~= scale then
    if effect then effect:Stop() end
    effect = FX.Build(holder, style, scale)
    effect:SetPoint("CENTER", holder, "CENTER")
    NG.effect = effect
  end
  holder:ClearAllPoints()
  holder:SetPoint("CENTER", plate, "CENTER", 0, effect.look.center and 0 or (info.mob and 20 or 6))
  effect:Tint(FX.Color(s.questGlowColor))
  if s.questGlowLabel ~= false then effect:SetLabel(not info.mob and info.name or "", info.progress or (info.loot and "Loot it") or "") else effect:SetLabel() end
  if NG.glowOn ~= info.name then effect:Pop(); NG.glowOn = info.name end
  holder:Show(); effect:Play()
  NG.current = info
end
function NG.Hide()
  if holder then holder:Hide() end
  if effect then effect:Stop() end
  NG.current, NG.glowOn = nil, nil
  NG.HideBeacon()
end

-- ---------------------------------------------------------------- the pillar: the box run's beacon
-- A soft light pillar rising from just above the thing, sparks drifting up it, a chevron dipping towards it and a
-- two-line name banner over it. Nothing is drawn on the ground: a nameplate floats a varying height above an object,
-- so a ring "on the ground" lands on the object itself. scale 1 is the box run's size.
NG.SPARKS = 12
NG.BEACON_COLORS = { open = { 1, 0.8, 0.32 }, hard = { 1, 0.32, 0.3 } }
function NG.Pillar(parent, scale, sparks)
  scale = scale or 1
  local b = CreateFrame("Frame", nil, parent or UIParent)
  b:SetSize(1, 1); b.scale = scale
  if not parent then b:SetFrameStrata("BACKGROUND") end
  local fx = "Interface\\AddOns\\GildedLedger\\Media\\FX\\"
  local function tx(file, layer, sub, blend, w, h)
    local t = b:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(fx .. file .. ".png"); if t.SetBlendMode then t:SetBlendMode(blend or "ADD") end; t:SetSize(w * scale, h * scale)
    return t
  end
  b.flare = tx("flare", "BACKGROUND", 2, "ADD", 70, 70)
  -- the beam: a wide soft body and a bright core (it starts above the thing, so the thing stays in plain sight)
  b.beam = tx("beam", "ARTWORK", 1, "ADD", 60, 300); b.beam:SetPoint("BOTTOM", b, "CENTER", 0, 20 * scale)
  b.core = tx("beamcore", "ARTWORK", 2, "ADD", 22, 280); b.core:SetPoint("BOTTOM", b, "CENTER", 0, 24 * scale)
  b.sparks = {}
  local n = sparks or NG.SPARKS
  for i = 1, n do
    local sp = tx("spark", "ARTWORK", 3, "ADD", 14, 14)
    sp.phase = (i - 1) / n + (i % 3) * 0.07
    sp.speed = 0.22 + (i % 4) * 0.05
    sp.sway = 6 + (i % 5) * 3
    sp.size = 8 + (i % 4) * 4
    b.sparks[i] = sp
  end
  -- the chevron pointing down at it, with a dark edge so it reads on bright ground
  b.edge = tx("chevronedge", "OVERLAY", 1, "BLEND", 58, 58); b.edge:SetVertexColor(0, 0, 0, 0.75)
  b.arrow = tx("chevron", "OVERLAY", 2, "BLEND", 58, 58)
  b.glow = tx("chevron", "OVERLAY", 3, "ADD", 58, 58)
  -- the name banner: the name, and a line on what it means for you
  b.banner = CreateFrame("Frame", nil, b)
  b.banner:SetSize(200, 40)
  b.banner.bg = b.banner:CreateTexture(nil, "BACKGROUND"); b.banner.bg:SetAllPoints(); b.banner.bg:SetColorTexture(0.03, 0.02, 0.02, 0.62)
  b.banner.top = b.banner:CreateTexture(nil, "BORDER"); b.banner.top:SetHeight(1); b.banner.top:SetPoint("TOPLEFT"); b.banner.top:SetPoint("TOPRIGHT")
  b.banner.bot = b.banner:CreateTexture(nil, "BORDER"); b.banner.bot:SetHeight(1); b.banner.bot:SetPoint("BOTTOMLEFT"); b.banner.bot:SetPoint("BOTTOMRIGHT")
  b.label = b.banner:CreateFontString(nil, "OVERLAY", scale >= 0.9 and "GameFontNormalLarge" or "GameFontNormal"); b.label:SetPoint("TOP", 0, -4); b.label:SetShadowOffset(1, -1)
  b.sub = b.banner:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); b.sub:SetPoint("TOP", b.label, "BOTTOM", 0, -1)
  b.banner:Hide()
  b:SetScript("OnUpdate", function(self, el)
    self.t = (self.t or 0) + el
    local t, sc = self.t, self.scale
    self.fade = math.min(1, (self.fade or 0) + el * 4) -- fades in when something new is picked out
    self:SetAlpha(self.fade)
    local k = NG.BEACON_LOOKS[GL.settings.lockBeaconLook or "soft"] or 0.4
    if self.preview then k = math.max(k, 0.9) end -- (small in the chooser: shown bright so it reads)
    local pulse = 0.5 + 0.5 * math.sin(t * 2.2)
    self.beam:SetAlpha(k * (0.45 + 0.2 * pulse))
    self.core:SetAlpha(k * (0.5 + 0.25 * pulse))
    self.flare:SetAlpha(k * (0.35 + 0.25 * pulse))
    for _, sp in ipairs(self.sparks) do
      local f = (sp.phase + t * sp.speed) % 1
      sp:ClearAllPoints()
      sp:SetPoint("CENTER", self, "CENTER", math.sin(t * 1.7 + sp.phase * 12) * sp.sway * 0.6 * sc, (30 + f * 230) * sc)
      local a = (f < 0.15 and f / 0.15) or (f > 0.7 and (1 - f) / 0.3) or 1
      sp:SetAlpha(a * 0.8 * k)
      local z = sp.size * (1 - f * 0.5) * sc
      sp:SetSize(z, z)
    end
    -- the chevron hangs just above the thing and dips towards it
    local y = (2 + (0.5 + 0.5 * math.sin(t * 2.6)) * 8) * sc
    for _, a in ipairs({ self.edge, self.arrow, self.glow }) do a:ClearAllPoints(); a:SetPoint("BOTTOM", self, "CENTER", 0, y) end
    self.flare:ClearAllPoints(); self.flare:SetPoint("CENTER", self, "CENTER", 0, y + 22 * sc)
    self.glow:SetAlpha(k * (0.2 + 0.3 * pulse))
    self.banner:ClearAllPoints(); self.banner:SetPoint("BOTTOM", self, "CENTER", 0, 70 * sc)
  end)
  -- (the same calls as the other looks: the chooser and the quest mobs use them)
  function b:Tint(c, core)
    for _, t in ipairs({ self.beam, self.flare, self.glow, self.arrow }) do t:SetVertexColor(c[1], c[2], c[3]) end
    self.core:SetVertexColor(1, 0.97, 0.88)
    for _, sp in ipairs(self.sparks) do sp:SetVertexColor(math.min(1, c[1] + 0.2), math.min(1, c[2] + 0.15), math.min(1, c[3] + 0.3)) end
    self.color = c
  end
  function b:SetLabel(title, sub, c, show)
    if not show then self.banner:Hide(); return end
    c = c or self.color or { 1, 0.82, 0.3 }
    self.label:SetText(title or ""); self.label:SetTextColor(c[1], c[2], c[3])
    self.sub:SetText(sub or ""); self.sub:SetTextColor(0.85, 0.82, 0.75); self.sub:SetShown(sub ~= nil and sub ~= "")
    local w = math.max(self.label:GetStringWidth() or 120, (sub and sub ~= "" and self.sub:GetStringWidth()) or 0) + 40
    self.banner:SetSize(w, (sub and sub ~= "") and 42 or 26)
    self.banner.top:SetColorTexture(c[1], c[2], c[3], 0.8); self.banner.bot:SetColorTexture(c[1], c[2], c[3], 0.8)
    self.banner:Show()
  end
  function b:Play() self:Show() end
  function b:Stop() end
  b.style, b.parts = "pillar", {}
  return b
end

-- the line under the name: what it means for you
function NG.SubText(info)
  local hard = info.need > (info.skill or 0)
  return hard and ("Needs Lockpicking %d - you have %d"):format(info.need, info.skill or 0) or ("Lockpicking %d - Pick Lock"):format(info.need)
end
function NG.PillarColor(info) return info.need > (info.skill or 0) and NG.BEACON_COLORS.hard or NG.BEACON_COLORS.open end

local beacon
-- the pillar over the box the game picked out
function NG.Beacon(info, plate)
  local b = beacon or NG.Pillar(nil, 1)
  beacon = b
  NG.beacon = b
  b:ClearAllPoints(); b:SetPoint("CENTER", plate, "CENTER", 0, -6)
  local c = NG.PillarColor(info)
  b:Tint(c)
  b:SetLabel(info.name, NG.SubText(info), c, true)
  if NG.beaconOn ~= info.name or not b:IsShown() then b.fade = 0 end
  b:Show()
  NG.beaconOn = info.name
end
function NG.HideBeacon()
  if beacon then beacon:Hide() end
  NG.beaconOn = nil
end

local lastGUID
-- the box run's beacon: a light pillar and a bouncing arrow over the footlocker the game picks out
GL.defaults.lockBeacon = true
GL.defaults.lockBeaconLook = "soft"   -- "soft", "medium", "bright"
NG.BEACON_LOOKS = { soft = 0.4, medium = 0.65, bright = 1 }
GL.defaults.lockBeaconRange = 30
GL.defaults.glowRange = 30      -- how far the quest glow reaches
GL.defaults.hideNpcIcons = true -- the game's own interact icons, while the quest glow is on
GL.defaults.glowAround = false  -- pick things out all round you, not only in front
NG.BEACON_RANGES = { 20, 30, 45, 60 }
local function runOn()
  return GL.settings and GL.settings.lockBeacon ~= false and GL.LockGuide and GL.LockGuide.Running() ~= nil
end
NG.RunOn = runOn
local function wanted() return GL.settings and (GL.settings.questGlow or runOn()) end
NG.Wanted = wanted
-- footlocker object IDs (the name can be hidden from addons; the GUID then still says which box it is)
NG.BOX_IDS = { [179486] = "Battered Footlocker", [179488] = "Battered Footlocker", [179490] = "Battered Footlocker",
  [179487] = "Waterlogged Footlocker", [179489] = "Waterlogged Footlocker", [179491] = "Waterlogged Footlocker",
  [179492] = "Dented Footlocker", [179494] = "Dented Footlocker", [179496] = "Dented Footlocker",
  [179493] = "Mossy Footlocker", [179497] = "Mossy Footlocker", [179498] = "Scarlet Footlocker",
  [123330] = "Buccaneer's Strongbox", [123331] = "Buccaneer's Strongbox", [123332] = "Buccaneer's Strongbox", [123333] = "Buccaneer's Strongbox",
  [178244] = "Practice Lockbox", [178245] = "Practice Lockbox", [178246] = "Practice Lockbox" }
local function softState()
  local st = {}
  local okE, ex = pcall(UnitExists, "softinteract")
  if not okE then st.exists = "error" elseif issecretvalue and issecretvalue(ex) then st.exists = "hidden" else st.exists = ex and "yes" or "no" end
  local okN, n = pcall(UnitName, "softinteract")
  if okN and n ~= nil then st.name = plain(n); if not st.name then st.nameHidden = true end end
  local okG, g = pcall(UnitGUID, "softinteract")
  if okG and g ~= nil then
    st.guid = plain(g)
    if not st.guid then st.guidHidden = true
    else
      local kind, id = st.guid:match("^(%a+)%-%d+%-%d+%-%d+%-%d+%-(%d+)")
      st.kind, st.id = kind, tonumber(id)
    end
  end
  -- UnitExists answers only for creatures: for a game object (a node, a footlocker) it says "no" even while the
  -- game has it targeted. A name or a GUID means something is there.
  if st.exists ~= "yes" and (st.name or st.guid or st.nameHidden or st.guidHidden) then st.exists = "object" end
  return st
end
NG.SoftState = softState
-- the footlocker in front of you during the box run, even when the game hides its name
local function boxInfo(st)
  local LG = GL.LockGuide
  if not (LG and runOn()) then return nil end
  local name = st.name
  if (not name or name == "") and st.id then name = NG.BOX_IDS[st.id] end
  local need = name and LG.BoxInfo(name, st.id)
  if need then return { kind = "lock", name = name, need = need, skill = LG.Skill() } end
  -- nothing readable, but something is targeted and you stand at the arrow's box
  if not name and st.exists ~= "no" and (st.nameHidden or st.guidHidden or st.exists == "hidden") then
    local p = GL.Arrow and GL.Arrow.target
    local d = p and p.box and GL.Nav.Measure(p)
    if d and d < 25 then return { kind = "lock", name = p.box, need = p.skill or LG.BoxInfo(p.box) or 1, skill = LG.Skill(), guessed = true } end
  end
end
function NG.Update()
  if not wanted() then NG.plateOn = nil; NG.Hide(); return end
  local st = softState()
  NG.last = st
  -- "no" only when the game says so; a hidden answer may still be a box
  if st.exists == "no" or st.exists == "error" then NG.Plate(false); NG.Hide(); lastGUID = nil; NG.Note(st, nil, nil); return end
  local known = NG.NameOf(st)
  local info = runOn() and (NG.Classify("softinteract", known) or boxInfo(st)) or nil
  if not info and GL.QuestGlow then info = GL.QuestGlow.Classify("softinteract", known, st.kind) end
  local had = NG.plateOn
  NG.Plate(info ~= nil)
  local plate = info and plateFor("softinteract")
  NG.Note(st, info, plate)
  if not (info and plate) then NG.Hide(); NG.noPlate = had and info ~= nil and plate == nil or false; return end
  NG.noPlate = false
  local guid = st.guid
  if guid ~= lastGUID or not guid then
    if guid ~= lastGUID and GL.settings.questGlowSound and PlaySound and info.kind ~= "lock" then pcall(PlaySound, SOUNDKIT and SOUNDKIT.MAP_PING or 3175) end
    lastGUID = guid
  end
  if info.kind == "lock" then
    NG.Beacon(info, plate)
    if holder then holder:Hide() end
    if effect then effect:Stop() end
    NG.current = info
    return
  end
  NG.HideBeacon()
  NG.Show(info, plate)
end
-- what the thing is called when the game hides its name: a footlocker's id, else Questie's name for that object
function NG.NameOf(st)
  if st.name and st.name ~= "" then return st.name end
  if not st.id then return nil end
  if NG.BOX_IDS[st.id] then return NG.BOX_IDS[st.id] end
  local Src = GL.GearSources
  if st.kind == "GameObject" and Src and Src.Available and Src:Available() then
    local n = Src.Get("Object", st.id, "name")
    if type(n) == "string" and n ~= "" then return n end
  end
end

-- what the beacon saw, for the Beacon check (each change of what's targeted, newest first)
NG.log = {}
function NG.Note(st, info, plate)
  local about = ""
  if st.exists ~= "no" and GL.settings.questGlow and not GL.Inside() then
    local QG = GL.QuestGlow
    about = (" | cursor %s | game says quest: %s | marked: %s"):format(tostring(QG.Cursor("softinteract") or "-"), tostring((QG.GameSays("softinteract"))), info and "yes" or "no")
  end
  local line = ("target %s | name %s | id %s | box %s | nameplate %s"):format(st.exists or "?",
    st.name or (st.nameHidden and "hidden" or "-"), st.id and tostring(st.id) or (st.guidHidden and "hidden" or "-"),
    info and info.kind == "lock" and (info.name .. (info.guessed and " (guessed)" or "")) or "-", plate and "yes" or (info and "NONE" or "-")) .. about
  if NG.log[1] and NG.log[1].text == line then return end
  table.insert(NG.log, 1, { t = date and date("%H:%M:%S") or "", text = line })
  while #NG.log > 15 do table.remove(NG.log) end
end
local clickAPI -- (below)
function NG.BeaconReport()
  local out = { "Gilded Ledger " .. (GL.Version and GL.Version() or "") .. " - beacon check" }
  out[#out + 1] = ("box run: %s   beacon setting: %s"):format(GL.LockGuide and GL.LockGuide.Running() and "on" or "off", GL.settings.lockBeacon == false and "off" or "on")
  for _, k in ipairs({ "SoftTargetInteract", "SoftTargetNameplateInteract", "SoftTargetInteractArc", "SoftTargetInteractRange", "SoftTargetIconGameObject", "SoftTargetIconInteract",
                         "nameplateMaxVerticalDistance", "nameplateMaxVerticalDistanceAtMaxRange" }) do
    local v = C_CVar and C_CVar.GetCVar and C_CVar.GetCVar(k) or (GetCVar and GetCVar(k))
    out[#out + 1] = ("  %s = %s"):format(k, tostring(v))
  end
  local st = softState()
  local NP = rawget(_G, "C_NamePlate")
  local plates = NP and NP.GetNamePlates and #(NP.GetNamePlates() or {}) or 0
  local direct = NP and NP.GetNamePlateForUnit and NP.GetNamePlateForUnit("softinteract") ~= nil
  out[#out + 1] = ("now: target %s, name %s, guid %s, id %s"):format(st.exists, tostring(st.name or (st.nameHidden and "hidden")),
    st.guid and "readable" or (st.guidHidden and "hidden" or "none"), tostring(st.id))
  out[#out + 1] = ("nameplates %d, plate for the target: %s, beacon shown: %s"):format(plates, direct and "yes" or "no", NG.beacon and NG.beacon:IsShown() and "yes" or "no")
  local p = GL.Arrow and GL.Arrow.target
  if p then out[#out + 1] = ("arrow: %s, %s yd"):format(p.box or p.label or "?", tostring(GL.Nav.Measure(p) and math.floor(GL.Nav.Measure(p)))) end
  local get = clickAPI()
  local okC, ct = pcall(function() local v = get(); return type(v) == "table" and ((v[1] or 0) > 1000) or v end)
  local function cv(k) return tostring(C_CVar and C_CVar.GetCVar and C_CVar.GetCVar(k) or (GetCVar and GetCVar(k))) end
  out[#out + 1] = ("friendly nameplates: players %s, NPCs %s, click-through: %s"):format(cv("nameplateShowFriendlyPlayers"), cv("nameplateShowFriendlyNpcs"), okC and tostring(ct) or "?")
  out[#out + 1] = "recent:"
  for _, l in ipairs(NG.log) do out[#out + 1] = "  " .. l.t .. "  " .. l.text end
  return table.concat(out, "\n")
end

-- ---------------------------------------------------------------- the game settings it needs
NG.CVARS = { SoftTargetInteract = "3", SoftTargetNameplateInteract = "1" }
NG.VERTICAL, NG.VERTICAL_RUN = { "nameplateMaxVerticalDistance", "nameplateMaxVerticalDistanceAtMaxRange" }, 100
local function getCVar(k)
  if C_CVar and C_CVar.GetCVar then return C_CVar.GetCVar(k) end
  return GetCVar and GetCVar(k)
end
local function setCVar(k, v)
  if C_CVar and C_CVar.SetCVar then return pcall(C_CVar.SetCVar, k, v) end
  return SetCVar and pcall(SetCVar, k, v)
end
-- which of the settings this game has (an older client may lack one; then there's no glow)
function NG.Supported()
  for k in pairs(NG.CVARS) do if getCVar(k) == nil then return false, k end end
  return true
end
-- the settings wanted now: soft targeting for any glow; during a box run it also looks all round and further
function NG.WantCVars()
  local want = {}
  if not wanted() then return want end
  for k, v in pairs(NG.CVARS) do want[k] = v end
  local run = runOn()
  -- (2.109.0) the nameplate only while there's something to mark: with it always on, every innkeeper and reveler you came
  -- near got a health bar. A box run keeps it on (the game can hide what a box is until you're close).
  if not (run or NG.plateOn) then want.SoftTargetNameplateInteract = GL.settings.hideNpcIcons ~= false and "0" or nil end
  local glow = GL.settings.questGlow
  -- how far the game looks for the thing to pick out (2.47.0: every glow, not only box runs), and all round you
  -- for a box run or when asked ("Look all around me")
  if run or GL.settings.glowAround then want.SoftTargetInteractArc = "2" end
  local reach = math.max(run and (GL.settings.lockBeaconRange or 30) or 0, glow and (GL.settings.glowRange or 30) or 0)
  if reach > 0 then want.SoftTargetInteractRange = tostring(reach) end
  if run then
    -- the game's own interact icon over the box, as well (it shows even where addons get no nameplate)
    want.SoftTargetIconGameObject = "1"
    want.SoftTargetIconInteract = "1"
  elseif GL.settings.hideNpcIcons ~= false then
    -- (2.107.0) the game's own little icon over every innkeeper, vendor and quest giver in front of you: gone while the glow
    -- is on, whatever the Interact Key says (box runs and fishing could leave that on)
    want.SoftTargetIconInteract, want.SoftTargetIconFriend = "0", "0"
  end
  want.SoftTargetInteractOnlyInRange = "0" -- (2.108.0) picked out as you walk up, not only once you can reach it
  -- Forever hides nameplates of things far above or below you (new CVars, 1.60.1): a box on a ledge, a herb on a
  -- cliff or a quest crate under water lost its glow. Widen it while a glow is on, only if it's set tighter.
  for _, k in ipairs(NG.VERTICAL) do
    local cur = tonumber((GL.db.softSaved or {})[k] or getCVar(k)) -- the player's own value, not ours
    if cur and cur > 0 and cur < NG.VERTICAL_RUN then want[k] = tostring(NG.VERTICAL_RUN) end
  end
  return want
end
-- the nameplate for what's in front of you, on or off (not in a fight: the game's settings wait for its end)
function NG.Plate(on)
  on = on and true or false
  if (NG.plateOn or false) == on then return end
  if InCombatLockdown and InCombatLockdown() then NG.pending = true; return end
  NG.plateOn = on
  local k = "SoftTargetNameplateInteract"
  local v = NG.WantCVars()[k] or (GL.db.softSaved or {})[k]
  if v ~= nil and tostring(getCVar(k)) ~= v then setCVar(k, v) end
  NG.ClickThrough("glow", v == "1")
  if on then C_Timer.After(0.1, function() NG.Update() end) end -- (the game makes it a moment later)
end
function NG.Apply()
  if InCombatLockdown and InCombatLockdown() then NG.pending = true; return end
  NG.pending = false
  local saved = GL.db.softSaved or {}
  local want = NG.WantCVars()
  -- remember each setting the first time it's changed, put it back when it's no longer wanted
  for k, v in pairs(want) do
    local cur = getCVar(k)
    if cur ~= nil then
      if saved[k] == nil then saved[k] = cur end
      if cur ~= v then setCVar(k, v) end
    end
  end
  for k, v in pairs(saved) do
    if want[k] == nil then setCVar(k, v); saved[k] = nil end
  end
  GL.db.softSaved = next(saved) and saved or nil
  NG.ClickThrough("glow", want.SoftTargetNameplateInteract == "1")
  NG.Update()
end
-- 2.62.0: with SoftTargetNameplateInteract the game puts a nameplate on the object it picks out (a quest crate, a
-- herb), and with friendly nameplates on (the game's own setting) on every NPC. A nameplate takes the mouse click,
-- so the crate or NPC under it couldn't be clicked. While we need either, friendly nameplates are click-through;
-- your own setting comes back when nothing of ours needs it. (Our glows never take the mouse themselves.)
-- 2.66.0: Forever does this with hit test insets (C_NamePlateManager); the function used before isn't in its client.
clickAPI = function()
  local M, E = rawget(_G, "C_NamePlateManager"), rawget(_G, "Enum")
  if M and M.SetNamePlateHitTestInsets and M.GetNamePlateHitTestInsets then
    local kind = E and E.NamePlateType and E.NamePlateType.Friendly or 0
    return function() return { M.GetNamePlateHitTestInsets(kind) } end,
      function(v) if v == true then v = { 10000, 10000, 10000, 10000 } end
        v = type(v) == "table" and v or {}
        M.SetNamePlateHitTestInsets(kind, v[1] or 0, v[2] or 0, v[3] or 0, v[4] or 0) end
  end
  local NP = rawget(_G, "C_NamePlate")
  if NP and NP.SetNamePlateFriendlyClickThrough then
    return function() return NP.GetNamePlateFriendlyClickThrough and NP.GetNamePlateFriendlyClickThrough() and true or false end,
      function(v) NP.SetNamePlateFriendlyClickThrough(v and true or false) end
  end
end
function NG.ClickThrough(key, on)
  local get, set = clickAPI()
  if not set then return end
  if InCombatLockdown and InCombatLockdown() then NG.pending = true; return end
  local st = GL.db.plateClick
  if on then
    if not st then
      local ok, was = pcall(get)
      st = { was = ok and was or false, by = {} }
      GL.db.plateClick = st
    end
    st.by[key] = true
    pcall(set, true)
  elseif st then
    st.by[key] = nil
    if not next(st.by) then pcall(set, st.was); GL.db.plateClick = nil end
  end
end
-- Tools > "Put back: Clicking": the game's soft targeting back to the game's own defaults, forgetting
-- anything we saved. Whatever of ours is on then asks for its settings again.
NG.SOFT = { "SoftTargetInteract", "SoftTargetInteractArc", "SoftTargetInteractRange", "SoftTargetIconGameObject", "SoftTargetIconInteract", "SoftTargetIconFriend", "SoftTargetInteractOnlyInRange", "SoftTargetNameplateInteract" }
NG.SOFT_DEFAULT = { SoftTargetInteract = "1", SoftTargetInteractArc = "0", SoftTargetInteractRange = "10", SoftTargetIconGameObject = "0" }
local function softDefault(k)
  local d = C_CVar and C_CVar.GetCVarDefault and C_CVar.GetCVarDefault(k)
  if d == nil then d = NG.SOFT_DEFAULT[k] end
  return d
end
-- 2.67.0: box runs, glows and the fishing helper widen what the game picks out in front of you, and it could stay that
-- way after they were off (a crash, or one helper saving another's values as "yours"). The arc, the reach and the icon
-- on objects have no switch in the game's options, so a changed one is a leftover: once per account, all go back.
-- The Interact Key alone (SoftTargetInteract 3) is the game's own option and is left as it is.
function NG.Leftover()
  local saved = GL.db.softSaved or {}
  for _, k in ipairs({ "SoftTargetInteractArc", "SoftTargetInteractRange", "SoftTargetIconGameObject" }) do
    local v, d = saved[k] or getCVar(k), softDefault(k)
    if v ~= nil and d ~= nil and tonumber(v) ~= tonumber(d) then return k end
  end
end
function NG.CleanOnce()
  if GL.db.softCleaned or (InCombatLockdown and InCombatLockdown()) then return end
  GL.db.softCleaned = true
  if not NG.Leftover() then return end
  NG.ResetSoft(true)
  GL:Print("Put the game's click settings back to normal (left changed by a box run, glow or fishing). If you use the game's Interact Key, turn it on again under Options > Controls.")
end
-- on the way out everything goes back, so nothing of ours stays changed with the addon off; the next login asks again
function NG.PutBack()
  for k, v in pairs(GL.db.softSaved or {}) do setCVar(k, v) end
  GL.db.softSaved = nil
end
GL.Register("PLAYER_LOGOUT")
GL:On("PLAYER_LOGOUT", function() pcall(NG.PutBack) end)
function NG.ResetSoft(quiet)
  if InCombatLockdown and InCombatLockdown() then GL:Print("Not in combat: try again after the fight."); return end
  GL.db.softSaved, GL.db.fishSoftWas = nil, nil
  for _, k in ipairs(NG.SOFT) do
    local def = softDefault(k)
    if def ~= nil and getCVar(k) ~= nil then setCVar(k, def) end
  end
  NG.Apply()
  if quiet then return end
  GL:Print("Click settings are back to the game's defaults" .. (wanted() and ", plus what your glow or box run needs." or "."))
end
GL.Register("PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_ENABLED")
-- Another addon (or the game, loading your account's settings a while after login) can set these back: looked at each time
-- something new is in front of you, and set again. After a few times it's another addon holding them: then it's left alone.
NG.fought = 0
function NG.Hold()
  if not wanted() or (InCombatLockdown and InCombatLockdown()) then return end
  local off
  for k, v in pairs(NG.WantCVars()) do local cur = getCVar(k); if cur ~= nil and tostring(cur) ~= v then off = k end end
  if not off then return end
  local now = GetTime()
  if NG.fought >= 12 or now - (NG.heldAt or -9) < 2 then return end
  NG.heldAt, NG.fought, NG.foughtOver = now, NG.fought + 1, off
  NG.Apply()
end
GL:On("PLAYER_SOFT_INTERACT_CHANGED", function() NG.Hold(); NG.Update() end)
GL:On("NAME_PLATE_UNIT_ADDED", function() NG.Update() end)
GL:On("NAME_PLATE_UNIT_REMOVED", function() NG.Update() end)
GL:On("PLAYER_REGEN_ENABLED", function() if NG.pending then NG.Apply() end end)
GL:On("READY", function()
  -- (2.104.0) what the node glow kept is gone; your size, name and sound choices go along to the quest glow
  local S = GL.settings
  if S.nodeGlowLabel == false then S.questGlowLabel = false end
  if S.nodeGlowSound then S.questGlowSound = true end
  if S.nodeGlowSize then S.questGlowSize = S.nodeGlowSize > 1 and 1.35 or S.nodeGlowSize < 1 and 0.75 or 1 end
  for _, k in ipairs({ "nodeGlow", "nodeGlowStyle", "nodeGlowColor", "nodeGlowSize", "nodeGlowLabel", "nodeGlowBanner", "nodeGlowSound" }) do S[k] = nil end
  if GL.db.trip and tostring(GL.db.trip.text or ""):find("^Nearest") and GL.db.trip.gather then GL.db.trip = nil end -- (an arrow to single nodes)
  for _, k in ipairs({ "qMinimapNodes", "qNodePinMode", "nodeSweep", "nodeSweepEvery", "nodeSweepHide" }) do S[k] = nil end
  GL.db.sweepLog, GL.db.nodeSweepLog = nil, nil
  -- also when nothing of ours is on: settings left from a session that ended early go back (2.66.0)
  if GL.db.plateClick and GL.db.plateClick.by then GL.db.plateClick.by.buff = nil end
  pcall(NG.CleanOnce)
  if wanted() or GL.db.softSaved or GL.db.plateClick then NG.Apply() end
  -- a light watch as well, for clients that don't send the soft-target event
  local t = 0
  local w = CreateFrame("Frame")
  w:SetScript("OnUpdate", function(_, e)
    t = t + e
    if t < 0.25 then return end
    t = 0
    if wanted() then pcall(NG.Update) end
  end)
end)
