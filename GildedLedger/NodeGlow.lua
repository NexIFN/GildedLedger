-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- A glow in the world on the herb, ore vein, skinnable corpse, chest or fishing pool in front of you.
-- Addons can't see objects in the world. The game's soft targeting (the Interact Key) picks the one you're about
-- to use and can give it a nameplate; the glow hangs on that nameplate. So it's one object at a time: the one the
-- game has picked, usually the nearest in front of you. Turning this on changes two game settings (soft
-- targeting for interaction, and a nameplate for that target); your own values are saved and put back when it's
-- turned off (/gl glow off).
-- Six looks to choose from (Helpers > Minimap and bags > Choose the look), each shown live in the chooser.
local _, GL = ...
local NG = {}
GL.NodeGlow = NG
local MEDIA = "Interface\\AddOns\\GildedLedger\\Media\\FX\\Nodes\\"
GL.defaults.nodeGlow = false
GL.defaults.nodeGlowStyle = "pillar"
GL.defaults.nodeGlowBanner = true
GL.defaults.nodeGlowColor = "skill"
GL.defaults.nodeGlowSize = 1
GL.defaults.nodeGlowLabel = true
GL.defaults.nodeGlowSound = false

-- ---------------------------------------------------------------- the looks
NG.STYLES = {
  { key = "pillar", name = "Beacon pillar", text = "A light pillar and chevron, its name and your skill above." },
  { key = "seal", name = "Arcane seal", text = "A turning seal over a ring on the ground, sparks rising." },
  { key = "aurora", name = "Aurora", text = "A fan of light over a ground ring, shimmering." },
  { key = "lantern", name = "Crystal lantern", text = "A floating crystal over the node, bobbing." },
  { key = "wisps", name = "Wisps", text = "Two wisps circling the node in a column of light." },
  { key = "starfall", name = "Starfall", text = "Sparks drifting down onto a ring of light." },
  { key = "sparkle", name = "Sparkle", text = "A turning glint with twinkling stars. Smaller." },
  { key = "pulse", name = "Pulse rings", text = "Rings rippling out from the node. Smaller." },
  { key = "halo", name = "Soft halo", text = "A quiet breathing glow. The least in the way." },
}
-- looks from before 2.27.3 and their nearest new one
NG.RENAMED = { beacon = "aurora", rune = "seal", arrow = "lantern" }
NG.COLORS = {
  { key = "skill", name = "By skill-up chance", text = "Orange, yellow, green, grey - like the game's colours." },
  { key = "type", name = "By kind", text = "Ore gold, herbs green, skinning tan, chests purple, fish blue." },
  { key = "gold", name = "Always gold" },
}
NG.SIZES = { { 0.75, "Small" }, { 1, "Medium" }, { 1.4, "Large" } }
local TYPE_COLOR = { Mining = { 1, 0.78, 0.25 }, Herbalism = { 0.35, 1, 0.4 }, Skinning = { 0.95, 0.7, 0.45 },
  chest = { 0.8, 0.5, 1 }, fish = { 0.35, 0.75, 1 }, lock = { 0.8, 0.5, 1 } }

local function tex(f, file, layer, size, blend)
  local t = f:CreateTexture(nil, layer or "ARTWORK")
  t:SetTexture(MEDIA .. file .. ".png"); t:SetSize(size, size); t:SetPoint("CENTER")
  if blend ~= false and t.SetBlendMode then t:SetBlendMode("ADD") end
  return t
end
-- an animation group, or nil where the game (or a test) has none
local function anim(region, looping)
  local g = region.CreateAnimationGroup and region:CreateAnimationGroup()
  if g then g:SetLooping(looping or "REPEAT") end
  return g
end
local function add(g, kind, fn) if g then local a = g:CreateAnimation(kind); if a then fn(a) end end end

-- one effect on a frame (centred on the node): returns the frame; :Tint(colour), :Play(), :Stop()
function NG.Build(parent, style, size, preview)
  style = NG.RENAMED[style] or style
  if style == "pillar" then
    -- (in the chooser's small cards it's drawn smaller, so it fits)
    local p = NG.Pillar(parent, preview and size / 200 or size / NG.BASE * 0.85, preview and 6 or (size < NG.BASE and 8 or nil))
    p.fade, p.preview = 1, preview
    return p
  end
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  local parts, groups = {}, {}
  local function tint(t) parts[#parts + 1] = t; return t end
  local function play(g) if g then groups[#groups + 1] = g end; return g end
  local s = size
  local function at(t, x, y, point) t:ClearAllPoints(); t:SetPoint(point or "CENTER", f, "CENTER", x or 0, y or 0); return t end
  -- shared pieces of the bigger looks
  local function ground(scale)
    local g = tint(tex(f, "ground", "BACKGROUND", s))
    g:SetSize(s * 1.35 * (scale or 1), s * 0.34 * (scale or 1)); at(g, 0, -s * 0.34)
    local a = play(anim(g, "BOUNCE"))
    add(a, "Alpha", function(x) x:SetFromAlpha(1); x:SetToAlpha(0.55); x:SetDuration(1.3) end)
    return g
  end
  local function aura(alpha)
    local c = tint(tex(f, "aura", "BORDER", s))
    c:SetSize(s * 1.1, s * 1.9); at(c, 0, -s * 0.42, "BOTTOM")
    if c.SetAlpha then c:SetAlpha(alpha or 0.8) end
    local a = play(anim(c, "BOUNCE"))
    add(a, "Alpha", function(x) x:SetFromAlpha(alpha or 0.8); x:SetToAlpha((alpha or 0.8) * 0.5); x:SetDuration(1.7) end)
    return c
  end
  local function motes(n, up, spread, from)
    for i = 1, n do
      local m = tint(tex(f, "mote", "OVERLAY", s * 0.16))
      local x = ((i - 0.5) / n - 0.5) * s * (spread or 0.8)
      at(m, x, from or (up and -s * 0.25 or s * 0.55))
      local a = play(anim(m))
      local dur = 1.6 + (i % 3) * 0.35
      add(a, "Translation", function(t) t:SetOffset(((i % 2) * 2 - 1) * s * 0.06, (up and 1 or -1) * s * 0.75); t:SetDuration(dur); t:SetStartDelay(i * 0.37) end)
      add(a, "Alpha", function(t) t:SetFromAlpha(1); t:SetToAlpha(0); t:SetDuration(dur); t:SetStartDelay(i * 0.37) end)
    end
  end

  if style == "seal" then
    ground(); aura(0.95)
    tint(tex(f, "glow", "ARTWORK", s * 1.25))
    local seal = tint(tex(f, "seal", "ARTWORK", s * 1.05))
    local r = play(anim(seal)); add(r, "Rotation", function(a) a:SetDegrees(-360); a:SetDuration(14) end)
    local inner = tint(tex(f, "ring", "OVERLAY", s * 0.55))
    local i2 = play(anim(inner, "BOUNCE")); add(i2, "Alpha", function(a) a:SetFromAlpha(1); a:SetToAlpha(0.3); a:SetDuration(1.2) end)
    motes(4, true, 0.7)
  elseif style == "aurora" then
    ground(); aura(0.85)
    local rays = tint(tex(f, "rays", "ARTWORK", s * 1.6))
    at(rays, 0, -s * 0.36, "BOTTOM")
    local a = play(anim(rays, "BOUNCE")); add(a, "Alpha", function(x) x:SetFromAlpha(1); x:SetToAlpha(0.45); x:SetDuration(1.4) end)
    local sway = play(anim(rays, "BOUNCE")); add(sway, "Rotation", function(x) x:SetDegrees(6); x:SetDuration(2.2) end)
    tint(tex(f, "glow", "OVERLAY", s * 0.95))
    motes(3, true, 0.9)
  elseif style == "lantern" then
    ground(0.8); aura(0.7)
    tint(tex(f, "glow", "ARTWORK", s * 0.8))
    local holder = CreateFrame("Frame", nil, f); holder:SetSize(s, s); holder:SetPoint("CENTER", f, "CENTER", 0, s * 0.5)
    local halo = tint(tex(holder, "glow", "ARTWORK", s * 0.8))
    local gem = tint(tex(holder, "crystal", "OVERLAY", s * 0.3)); gem:SetSize(s * 0.3, s * 0.6)
    local bob = play(anim(holder, "BOUNCE")); add(bob, "Translation", function(a) a:SetOffset(0, s * 0.12); a:SetDuration(1.1) end)
    local spin = play(anim(halo, "BOUNCE")); add(spin, "Scale", function(a) a:SetScale(1.2, 1.2); a:SetDuration(1.1) end)
    motes(2, false, 0.3, s * 0.35)
  elseif style == "wisps" then
    ground(); aura(0.9)
    tint(tex(f, "glow", "ARTWORK", s * 1.05))
    for i = 1, 2 do
      local w = tint(tex(f, "wisp", "OVERLAY", s * (i == 1 and 1.15 or 0.85)))
      local r = play(anim(w)); add(r, "Rotation", function(a) a:SetDegrees(i == 1 and -360 or 360); a:SetDuration(i == 1 and 3.2 or 4.4) end)
    end
    motes(3, true, 0.6)
  elseif style == "starfall" then
    ground(1.1); aura(0.8)
    tint(tex(f, "glow", "ARTWORK", s * 1.0))
    motes(7, false, 1.0)
  elseif style == "sparkle" then
    tint(tex(f, "glow", "BACKGROUND", s * 1.1))
    local star = tint(tex(f, "star", "ARTWORK", s * 1.3))
    local g = play(anim(star)); add(g, "Rotation", function(a) a:SetDegrees(-360); a:SetDuration(6) end)
    for i, off in ipairs({ { -0.32, 0.22, 0.28 }, { 0.30, 0.30, 0.22 }, { 0.18, -0.30, 0.25 } }) do
      local tw = tint(tex(f, "star", "OVERLAY", s * off[3]))
      at(tw, s * off[1], s * off[2])
      local t = play(anim(tw, "BOUNCE"))
      add(t, "Alpha", function(a) a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(0.6 + i * 0.25); a:SetStartDelay(i * 0.2) end)
    end
  elseif style == "pulse" then
    tint(tex(f, "glow", "BACKGROUND", s * 0.8))
    for i = 1, 2 do
      local r = tint(tex(f, "ring", "ARTWORK", s * 0.35))
      local g = play(anim(r))
      add(g, "Scale", function(a) a:SetScale(3, 3); a:SetDuration(1.6); a:SetStartDelay((i - 1) * 0.8) end)
      add(g, "Alpha", function(a) a:SetFromAlpha(1); a:SetToAlpha(0); a:SetDuration(1.6); a:SetStartDelay((i - 1) * 0.8) end)
    end
  else -- halo
    local h = tint(tex(f, "glow", "ARTWORK", s * 1.4))
    local g = play(anim(h, "BOUNCE"))
    add(g, "Alpha", function(a) a:SetFromAlpha(0.95); a:SetToAlpha(0.35); a:SetDuration(1.6) end)
    add(g, "Scale", function(a) a:SetScale(1.15, 1.15); a:SetDuration(1.6) end)
  end
  function f:Tint(c) for _, t in ipairs(parts) do if t.SetVertexColor then t:SetVertexColor(c[1], c[2], c[3]) end end end
  function f:Play() for _, g in ipairs(groups) do if not g:IsPlaying() then g:Play() end end end
  function f:Stop() for _, g in ipairs(groups) do g:Stop() end end
  f.style, f.parts = style, parts
  return f
end

-- the name over it, on a banner: "Iron Deposit - Mining 125"
function NG.Banner(parent)
  local b = CreateFrame("Frame", nil, parent)
  b:SetSize(180, 22)
  local function piece(file, point)
    local t = b:CreateTexture(nil, "BACKGROUND")
    t:SetTexture(MEDIA .. file .. ".png"); t:SetSize(22, 22); t:SetPoint(point)
    return t
  end
  b.l = piece("banner_l", "LEFT"); b.r = piece("banner_r", "RIGHT")
  b.m = b:CreateTexture(nil, "BACKGROUND"); b.m:SetTexture(MEDIA .. "banner_m.png")
  b.m:SetPoint("TOPLEFT", b.l, "TOPRIGHT"); b.m:SetPoint("BOTTOMRIGHT", b.r, "BOTTOMLEFT")
  b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); b.text:SetPoint("CENTER", 0, 0)
  function b:Set(txt, c, banner)
    self.text:SetText(txt)
    self.text:SetTextColor(banner and 0.95 or c[1], banner and 0.95 or c[2], banner and 0.9 or c[3])
    for _, t in ipairs({ self.l, self.m, self.r }) do t:SetShown(banner and true or false); if t.SetVertexColor then t:SetVertexColor(c[1], c[2], c[3]) end end
    local w = self.text.GetStringWidth and self.text:GetStringWidth()
    self:SetWidth(math.max(90, (type(w) == "number" and w or 120) + 54))
  end
  return b
end

-- ---------------------------------------------------------------- what's in front of you
local SKILL_COLOR = function(colour) local c = GL.Gather.COLOURS[colour] or GL.Gather.COLOURS.grey; return c end
local function plain(v) if GL.QoL and GL.QoL.Plain then return GL.QoL.Plain(v) end return v end -- never fall back to a hidden value

-- the kind of object: { kind = "Mining"/"Herbalism"/"Skinning"/"chest"/"fish", name, need, colour } or nil
function NG.Classify(unit, known)
  unit = unit or "softinteract"
  local okN, name = pcall(UnitName, unit)
  name = okN and plain(name) or nil
  if (type(name) ~= "string" or name == "") and known then name = known end -- (the game hid it; its id said what it is)
  if type(name) ~= "string" or name == "" then return nil end
  local G = GL.Gather
  local prof = G.ProfOf(name)
  if prof then
    local need = G.Need(name) or 1
    local skill = G.Skill(prof)
    return { kind = prof, name = name, need = need, colour = skill and G.Colour(need, skill) or "red", skill = skill }
  end
  local okD, dead = pcall(UnitIsDead, unit)
  if okD and plain(dead) then
    -- a corpse you can skin: the game's tooltip says so
    local lines = C_TooltipInfo and C_TooltipInfo.GetUnit and C_TooltipInfo.GetUnit(unit)
    local word = UNIT_SKINNABLE_LEATHER or "Skinnable"
    for _, l in ipairs(lines and lines.lines or {}) do
      local t = plain(l.leftText)
      if type(t) == "string" and t:find(word, 1, true) then
        local okL, level = pcall(UnitLevel, unit)
        local need = G.SkinNeed(okL and plain(level) or 1) or 1
        local skill = G.Skill("Skinning")
        return { kind = "Skinning", name = name, need = need, colour = skill and G.Colour(need, skill) or "red", skill = skill }
      end
    end
    return nil
  end
  local lockNeed = GL.LockGuide and GL.LockGuide.BoxInfo(name)
  if lockNeed then
    local skill = GL.LockGuide.Skill()
    return { kind = "lock", name = name, need = lockNeed, colour = lockNeed > skill and "red" or G.Colour(lockNeed, skill), skill = skill }
  end
  local low = name:lower()
  if low:find("chest") or low:find("strongbox") or low:find("footlocker") or low:find("coffer") or low:find("lockbox") then
    return { kind = "chest", name = name, colour = "yellow" }
  end
  if low:find("school") or low:find("pool") or low:find("floating") or low:find("bobber") or low:find("wreckage") then
    return { kind = "fish", name = name, colour = "yellow" }
  end
  return nil
end

function NG.ColorFor(info)
  if info.kind == "quest" then return GL.QuestGlow and GL.QuestGlow.COLOR or { 1, 0.82, 0.3 } end
  local mode = GL.settings.nodeGlowColor or "skill"
  if mode == "gold" then return { 1, 0.82, 0.3 } end
  if mode == "type" then return TYPE_COLOR[info.kind] or { 1, 0.82, 0.3 } end
  if info.kind == "chest" or info.kind == "fish" then return TYPE_COLOR[info.kind] end
  return SKILL_COLOR(info.colour)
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
    if token and ok and same then return plate end
  end
end

-- the glow over the world, made again when the look or size changes
local holder, effect, banner
NG.BASE = 80 -- the effect's size at "Medium", in pixels
function NG.LabelText(info)
  if info.need and (info.kind == "Mining" or info.kind == "Herbalism" or info.kind == "Skinning") then
    return ("%s - %s %d"):format(info.name, info.kind, info.need)
  end
  if info.kind == "lock" then
    return ("%s - Lockpicking %d%s"):format(info.name, info.need, info.need > (info.skill or 0) and " (too hard)" or "")
  end
  if info.kind == "quest" then
    if info.progress then return ("%s - %s"):format(info.name, info.progress) end
    return info.quest and info.quest ~= "" and ("%s - %s"):format(info.name, info.quest) or info.name
  end
  return info.name
end
local function ensure()
  local style, scale = GL.settings.nodeGlowStyle or "pillar", GL.settings.nodeGlowSize or 1
  style = NG.RENAMED[style] or style
  if not holder then
    holder = CreateFrame("Frame", "GildedLedgerNodeGlow", UIParent)
    holder:SetSize(1, 1); holder:SetFrameStrata("BACKGROUND"); holder:Hide()
    NG.holder = holder
    banner = NG.Banner(holder)
    NG.banner = banner
  end
  if not effect or effect.style ~= style or effect.scale ~= scale then
    if effect then effect:Stop(); effect:Hide() end
    effect = NG.Build(holder, style, NG.BASE * scale)
    effect.scale = scale
    effect:SetPoint("CENTER", holder, "CENTER")
    -- the name sits under the node, below the ring on the ground
    banner:ClearAllPoints(); banner:SetPoint("TOP", holder, "CENTER", 0, -NG.BASE * scale * 0.55)
  end
  return holder
end

function NG.Show(info, plate)
  local h = ensure()
  h:ClearAllPoints()
  -- the object's nameplate sits over it; the glow goes on the node, a little below
  h:SetPoint("CENTER", plate, "CENTER", 0, -NG.BASE * (GL.settings.nodeGlowSize or 1) * 0.3)
  local c = NG.ColorFor(info)
  effect:Tint(c); effect:Show(); effect:Play()
  if GL.settings.nodeGlowLabel ~= false then
    banner:Set(NG.LabelText(info), c, GL.settings.nodeGlowBanner ~= false); banner:Show()
  else banner:Hide() end
  h:Show()
  NG.current = info
end
function NG.Hide()
  if holder then holder:Hide() end
  if effect then effect:Stop() end
  NG.current = nil
  NG.HideBeacon()
end

-- ---------------------------------------------------------------- the pillar (2.47.0: every glow, not only box runs)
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
  if info.kind == "lock" then
    local hard = info.need > (info.skill or 0)
    return hard and ("Needs Lockpicking %d - you have %d"):format(info.need, info.skill or 0) or ("Lockpicking %d - Pick Lock"):format(info.need)
  end
  if info.kind == "Mining" or info.kind == "Herbalism" or info.kind == "Skinning" then
    local say = { orange = "a skill-up every time", yellow = "a skill-up likely", green = "a skill-up now and then", grey = "no skill-up", red = "too hard for you yet" }
    if not info.skill then return ("%s %d - not learned"):format(info.kind, info.need or 1) end
    return ("%s %d - you have %d: %s"):format(info.kind, info.need or 1, info.skill, say[info.colour] or "")
  end
  if info.kind == "fish" then
    local FB = GL.Fishing
    local rank, _, mod, v, t
    if FB then rank, _, mod = FB.Skill() end -- ("x and f()" would keep only the first value)
    if rank then v, t = FB.Verdict(rank + (mod or 0), FB.LureOn() and FB.lureBonus or 0) end
    if v == "sure" then return "Fishing pool - nothing gets away here" end
    if v == "some" then return ("Fishing pool - some get away below %d"):format(t.sure) end
    if v == "none" then return ("Fishing pool - needs Fishing %d"):format(t.cast) end
    return "Fishing pool"
  end
  if info.kind == "chest" then return "Treasure - open it" end
  if info.kind == "quest" then
    local what = info.mob and (info.kill == false and "Loot it" or "Quest mob") or info.loot and "Has your quest item" or nil
    local parts = {}
    if info.progress then parts[#parts + 1] = info.progress end
    if info.quest and info.quest ~= "" then parts[#parts + 1] = info.quest end
    if what then parts[#parts + 1] = what end
    return table.concat(parts, " - ")
  end
end
function NG.PillarColor(info)
  if info.kind == "lock" then return info.need > (info.skill or 0) and NG.BEACON_COLORS.hard or NG.BEACON_COLORS.open end
  return NG.ColorFor(info)
end

local beacon
-- the pillar over the thing the game picked out: the box run's beacon, and every glow when the look is "Beacon pillar"
function NG.Beacon(info, plate)
  local scale = info.kind == "lock" and NG.RunOn() and 1 or 0.85 * (GL.settings.nodeGlowSize or 1)
  if beacon and beacon.scale ~= scale then beacon:Hide(); beacon = nil end
  local b = beacon or NG.Pillar(nil, scale)
  beacon = b
  NG.beacon = b
  b:ClearAllPoints(); b:SetPoint("CENTER", plate, "CENTER", 0, -6)
  local c = NG.PillarColor(info)
  b:Tint(c)
  local labels = info.kind == "lock" or GL.settings.nodeGlowLabel ~= false
  b:SetLabel(info.name, NG.SubText(info), c, labels)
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
GL.defaults.glowRange = 30      -- how far the node and quest glows reach
GL.defaults.glowAround = false  -- pick things out all round you, not only in front
NG.BEACON_RANGES = { 20, 30, 45, 60 }
local function runOn()
  return GL.settings and GL.settings.lockBeacon ~= false and GL.LockGuide and GL.LockGuide.Running() ~= nil
end
NG.RunOn = runOn
local function wanted() return GL.settings and (GL.settings.nodeGlow or GL.settings.questGlow or runOn()) end
NG.Wanted = wanted
-- footlocker object IDs (the name can be hidden from addons; the GUID then still says which box it is)
NG.BOX_IDS = { [179486] = "Battered Footlocker", [179488] = "Battered Footlocker", [179490] = "Battered Footlocker",
  [179487] = "Waterlogged Footlocker", [179489] = "Waterlogged Footlocker", [179491] = "Waterlogged Footlocker",
  [179492] = "Dented Footlocker", [179494] = "Dented Footlocker", [179496] = "Dented Footlocker",
  [179493] = "Mossy Footlocker", [179497] = "Mossy Footlocker", [179498] = "Scarlet Footlocker",
  [123330] = "Buccaneer's Strongbox", [123331] = "Buccaneer's Strongbox", [123332] = "Buccaneer's Strongbox", [123333] = "Buccaneer's Strongbox" }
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
  local need = name and LG.BoxInfo(name)
  if need then return { kind = "lock", name = name, need = need, skill = LG.Skill() } end
  -- nothing readable, but something is targeted and you stand at the arrow's box
  if not name and st.exists ~= "no" and (st.nameHidden or st.guidHidden or st.exists == "hidden") then
    local p = GL.Arrow and GL.Arrow.target
    local d = p and p.box and GL.Nav.Measure(p)
    if d and d < 25 then return { kind = "lock", name = p.box, need = p.skill or LG.BoxInfo(p.box) or 1, skill = LG.Skill(), guessed = true } end
  end
end
function NG.Update()
  if not wanted() then NG.Hide(); return end
  local st = softState()
  NG.last = st
  -- "no" only when the game says so; a hidden answer may still be a box
  if st.exists == "no" or st.exists == "error" then NG.Hide(); lastGUID = nil; NG.Note(st, nil, nil); return end
  local known = NG.NameOf(st)
  local info = (GL.settings.nodeGlow or runOn()) and NG.Classify("softinteract", known)
  if (not info or info.kind ~= "lock") then local b = boxInfo(st); if b then info = b end end
  if info and not GL.settings.nodeGlow and info.kind ~= "lock" then info = nil end
  if not info and GL.QuestGlow then info = GL.QuestGlow.Classify("softinteract", known, st.kind) end
  local plate = info and plateFor("softinteract")
  NG.Note(st, info, plate)
  if not (info and plate) then NG.Hide(); NG.noPlate = info ~= nil and plate == nil; return end
  NG.noPlate = false
  -- it's up: the minimap shows it as seen
  if (info.kind == "Mining" or info.kind == "Herbalism") and GL.GatherPins then pcall(GL.GatherPins.SightedHere, info.name, 20, "glow") end
  local guid = st.guid
  if guid ~= lastGUID or not guid then
    if guid ~= lastGUID and GL.settings.nodeGlowSound and PlaySound and info.kind ~= "lock" then pcall(PlaySound, SOUNDKIT and SOUNDKIT.MAP_PING or 3175) end
    lastGUID = guid
  end
  local style = GL.settings.nodeGlowStyle or "pillar"
  style = NG.RENAMED[style] or style
  if (info.kind == "lock" and runOn()) or style == "pillar" then
    -- the pillar marks it: the other looks' effect and label step aside so they don't pile up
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
  local line = ("target %s | name %s | id %s | box %s | nameplate %s"):format(st.exists or "?",
    st.name or (st.nameHidden and "hidden" or "-"), st.id and tostring(st.id) or (st.guidHidden and "hidden" or "-"),
    info and info.kind == "lock" and (info.name .. (info.guessed and " (guessed)" or "")) or "-", plate and "yes" or (info and "NONE" or "-"))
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
  local glow = GL.settings.nodeGlow or GL.settings.questGlow
  -- how far the game looks for the thing to pick out (2.47.0: every glow, not only box runs), and all round you
  -- for a box run or when asked ("Look all around me")
  if run or GL.settings.glowAround then want.SoftTargetInteractArc = "2" end
  local reach = math.max(run and (GL.settings.lockBeaconRange or 30) or 0, glow and (GL.settings.glowRange or 30) or 0)
  if reach > 0 then want.SoftTargetInteractRange = tostring(reach) end
  if run then
    -- the game's own interact icon over the box, as well (it shows even where addons get no nameplate)
    want.SoftTargetIconGameObject = "1"
    want.SoftTargetIconInteract = "1"
  end
  -- Forever hides nameplates of things far above or below you (new CVars, 1.60.1): a box on a ledge, a herb on a
  -- cliff or a quest crate under water lost its glow. Widen it while a glow is on, only if it's set tighter.
  for _, k in ipairs(NG.VERTICAL) do
    local cur = tonumber((GL.db.softSaved or {})[k] or getCVar(k)) -- the player's own value, not ours
    if cur and cur > 0 and cur < NG.VERTICAL_RUN then want[k] = tostring(NG.VERTICAL_RUN) end
  end
  return want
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
  NG.ClickThrough("glow", want.SoftTargetNameplateInteract ~= nil)
  NG.Update()
end
-- 2.62.0: with SoftTargetNameplateInteract the game puts a nameplate on the object it picks out (a quest crate, a
-- herb), and with friendly nameplates on (the buff helper's button) on every NPC. A nameplate takes the mouse click,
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
NG.SOFT = { "SoftTargetInteract", "SoftTargetInteractArc", "SoftTargetInteractRange", "SoftTargetIconGameObject", "SoftTargetIconInteract", "SoftTargetNameplateInteract" }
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
function NG.Toggle(on)
  if on == nil then on = not GL.settings.nodeGlow end
  GL.settings.nodeGlow = on and true or false
  NG.Apply()
  if on then
    local ok, missing = NG.Supported()
    GL:Print(ok and "Node glow on. The game's Interact Key picks the node in front of you; it glows. Turning it off (Professions > Gathering, or Home > Tools) puts your settings back."
      or ("Your game has no %s setting, so the node can't get a nameplate to glow on."):format(missing))
  elseif GL.settings.questGlow then GL:Print("Node glow off (the quest glow is still on).")
  else GL:Print("Node glow off; your game settings are back as they were.") end
  GL:Fire("NODE_GLOW")
end

GL.Register("PLAYER_SOFT_INTERACT_CHANGED", "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_ENABLED")
GL:On("PLAYER_SOFT_INTERACT_CHANGED", function() NG.Update() end)
GL:On("NAME_PLATE_UNIT_ADDED", function() NG.Update() end)
GL:On("NAME_PLATE_UNIT_REMOVED", function() NG.Update() end)
GL:On("PLAYER_REGEN_ENABLED", function() if NG.pending then NG.Apply() end end)
GL:On("READY", function()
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
GL:On("READY", function() if GL.QoL.OnChange then GL.QoL.OnChange("nodeGlow", function() NG.Apply(); GL:Fire("NODE_GLOW") end) end end)
