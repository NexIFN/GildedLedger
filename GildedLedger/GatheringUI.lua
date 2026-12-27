-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Professions > Gathering (/gl gather): every gathering helper on one page, each with an On / Off switch, and what
-- they're doing right now - the node the glow is on, the arrow, and this session's points,
-- gathered goods and gold an hour for each gathering profession.
local _, GL = ...
local UI = GL.UI
local kit = UI.kit
local C, box, text, icon, button = kit.C, kit.box, kit.text, kit.icon, kit.button
local G, Art = GL.Gather, GL.Art
local W = 908

-- the switches: { setting, title, what it does, icon, default when unset }
local SWITCHES = {
  { "nodeGlow", "Glow on the node ahead", "The herb, vein, corpse or chest in front of you glows, with its skill.", "Spell_Holy_HolyBolt", false },
  { "qBagGlow", "Glow in my bags", "Quest items gold, gathering tools green.", "INV_Misc_Bag_08", true },
  { "nodeTips", "Skill on node tooltips", "What a herb or vein needs, and your chance of a point.", "INV_Misc_Herb_10", true },
  { "arrow", "The arrow", "Points to the nearest node, trainer or hunt step you pick.", "Ability_Hunter_Pathfinding", true },
  { "fishBar", "Fishing bar", "Cast and lure buttons when you hold a pole.", "Trade_Fishing", true },
}
local GATHER = { "Mining", "Herbalism", "Skinning", "Fishing" }

local function isOn(sw)
  local v = GL.settings[sw[1]]
  if v == nil then return sw[5] end
  return v ~= false
end
function UI.GatheringSet(key, on)
  GL.settings[key] = on and true or false
  if key == "nodeGlow" then GL.NodeGlow.Apply(); GL:Fire("NODE_GLOW")
  elseif key == "arrow" then if GL.Arrow then GL.Arrow:Refresh() end
  else
    local fn = GL.QoL.watch and GL.QoL.watch[key]
    if fn then pcall(fn, GL.settings[key]) end
  end
  if key == "qBagGlow" and GL.BagGlow then GL.BagGlow.Soon() end
  UI:RefreshGathering()
end


function UI.BuildGathering(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Gathering")
  page.sub = text(page, 11, C.muted); page.sub:SetPoint("TOPLEFT", 120, -8); page.sub:SetWidth(600)
  page.sub:SetText("Every gathering helper in one place: switch them on and off, and see what they're doing.")

  -- left: the switches
  local LW = 430
  local sw = box(page, LW, 412, "card"); sw:SetPoint("TOPLEFT", 0, -32)
  local h = UI.caps(sw, "On and off", 16); h:SetPoint("TOPLEFT", 16, -12)
  page.switches = {}
  for i, s in ipairs(SWITCHES) do
    local r = CreateFrame("Frame", nil, sw); r:SetSize(LW - 24, 44); r:SetPoint("TOPLEFT", 12, -38 - (i - 1) * 47)
    local bg = Art.image(r, "row", "BACKGROUND"); bg:SetAllPoints(); Art.tint(bg, i % 2 == 0 and C.rowAlt or C.row)
    r.icon = icon(r, 30); r.icon:SetPoint("LEFT", 8, 0); r.icon:SetTexture("Interface\\Icons\\" .. s[4])
    r.name = text(r, 13); r.name:SetPoint("TOPLEFT", 48, -4); r.name:SetWidth(LW - 170); r.name:SetText(s[2])
    r.desc = text(r, 10, C.muted); r.desc:SetPoint("TOPLEFT", 48, -21); r.desc:SetWidth(LW - 170); r.desc:SetWordWrap(true); r.desc:SetText(s[3])
    r.toggle = button(r, "On", 70, 26, function() UI.GatheringSet(s[1], not isOn(s)) end)
    r.toggle:SetPoint("RIGHT", -8, 0); r.toggle.label:SetWidth(66)
    if s[1] == "nodeGlow" then
      r.looks = button(r, "Looks", 64, 26, function() GL.NodeGlowUI.Show() end); r.looks.label:SetWidth(60)
      r.looks:SetPoint("RIGHT", r.toggle, "LEFT", -6, 0)
      r.name:SetWidth(LW - 230); r.desc:SetWidth(LW - 230)
    end
    r.sw = s
    page.switches[i] = r
  end
  page.allOn = button(sw, "All on", 90, 24, function() for _, s in ipairs(SWITCHES) do UI.GatheringSet(s[1], true) end end)
  page.allOn:SetPoint("BOTTOMLEFT", 14, 12)
  page.allOff = button(sw, "All off", 90, 24, function() for _, s in ipairs(SWITCHES) do UI.GatheringSet(s[1], false) end end)
  page.allOff:SetPoint("LEFT", page.allOn, "RIGHT", 8, 0)

  -- right: tracking
  local RW = W - LW - 12
  local tr = box(page, RW, 412, "card"); tr:SetPoint("TOPLEFT", LW + 12, -32)
  local t1 = UI.caps(tr, "Right now", 16); t1:SetPoint("TOPLEFT", 16, -12)
  page.around = text(tr, 12, C.text); page.around:SetPoint("TOPLEFT", 16, -40); page.around:SetWidth(RW - 32); page.around:SetWordWrap(true)
  page.glowing = text(tr, 12, C.text); page.glowing:SetPoint("TOPLEFT", 16, -78); page.glowing:SetWidth(RW - 32)
  page.arrowNow = text(tr, 12, C.text); page.arrowNow:SetPoint("TOPLEFT", 16, -100); page.arrowNow:SetWidth(RW - 32)
  local bx = 16
  page.go = {}
  for _, g in ipairs({ { "Nearest ore", "Mining" }, { "Nearest herb", "Herbalism" }, { "Nearest node" }, { "Stop arrow", "stop" } }) do
    local b = button(tr, g[1], g[2] == "stop" and 92 or 110, 24, function()
      if g[2] == "stop" then if GL.db.trip then GL.Trainers:Stop() end
      else GL.NodeArrow.GoNearest(g[2]) end
      UI:RefreshGathering()
    end)
    b:SetPoint("TOPLEFT", bx, -144); bx = bx + (g[2] == "stop" and 98 or 116)
    page.go[#page.go + 1] = b
  end

  local t2 = UI.caps(tr, "This session", 16); t2:SetPoint("TOPLEFT", 16, -180)
  local heads = { { "Profession", 16, 120, "LEFT" }, { "Skill", 140, 70, "RIGHT" }, { "Points", 214, 60, "RIGHT" }, { "Gathered", 280, 90, "RIGHT" }, { "Gold / hour", RW - 116, 100, "RIGHT" } }
  for _, hd in ipairs(heads) do
    local fs = text(tr, 11, C.muted, hd[4]); fs:SetPoint("TOPLEFT", hd[2], -204); fs:SetWidth(hd[3]); fs:SetText(hd[1])
  end
  page.rows = {}
  for i, prof in ipairs(GATHER) do
    local y = -222 - (i - 1) * 25
    local r = {}
    r.icon = icon(tr, 18); r.icon:SetPoint("TOPLEFT", 16, y + 2); r.icon:SetTexture("Interface\\Icons\\" .. (G.ICON[prof] or "Trade_Fishing"))
    r.name = text(tr, 12); r.name:SetPoint("TOPLEFT", 40, y); r.name:SetWidth(100); r.name:SetText(prof)
    r.skill = text(tr, 12, C.text, "RIGHT"); r.skill:SetPoint("TOPLEFT", 140, y); r.skill:SetWidth(70)
    r.points = text(tr, 12, C.green, "RIGHT"); r.points:SetPoint("TOPLEFT", 214, y); r.points:SetWidth(60)
    r.worth = text(tr, 12, C.text, "RIGHT"); r.worth:SetPoint("TOPLEFT", 280, y); r.worth:SetWidth(90)
    r.gold = text(tr, 12, C.gold, "RIGHT"); r.gold:SetPoint("TOPLEFT", RW - 116, y); r.gold:SetWidth(100)
    r.prof = prof
    page.rows[i] = r
  end
  page.items = text(tr, 11, C.muted); page.items:SetPoint("TOPLEFT", 16, -326); page.items:SetWidth(RW - 32); page.items:SetWordWrap(true)
  page.note = text(tr, 10, C.muted); page.note:SetPoint("BOTTOMLEFT", 16, 18); page.note:SetWidth(RW - 32)
  page.note:SetWordWrap(true)
  page.note:SetText("A session starts again after half an hour without a skill-up. Worth: the auction price, or what a vendor pays.")

  -- kept current while open
  local t = 0
  page:SetScript("OnUpdate", function(_, e)
    t = t + e
    if t < 1 then return end
    t = 0
    UI:RefreshGathering()
  end)
end

function UI:RefreshGathering()
  local page = self.pages and self.pages.gathering
  if not page or not page:IsShown() then return end
  for _, r in ipairs(page.switches) do
    local on = isOn(r.sw)
    r.toggle.label:SetText(on and "On" or "Off")
    r.toggle:SetActive(on)
    r.icon:SetDesaturated(not on)
    r.name:SetTextColor(unpack(on and C.text or C.muted))
  end
  local mine = GL.NodeArrow.MyGathering()
  page.around:SetText(next(mine) and "The buttons below point the arrow at the nearest known spot, skill-ups first."
    or "|cffb39e7dNo Mining or Herbalism on this character.|r")
  local cur = GL.NodeGlow.current
  page.glowing:SetText(not GL.settings.nodeGlow and "Glow: |cff8a7a62off|r"
    or cur and ("Glowing on: |cffe6c98c%s|r%s"):format(cur.name, cur.need and ("  (needs %d)"):format(cur.need) or "")
    or "Glowing on: |cff8a7a62nothing in front of you|r")
  local trip = GL.db.trip
  page.arrowNow:SetText(trip and ("Arrow: |cffe6c98c%s|r"):format(trip.name or trip.text or "on") or "Arrow: |cff8a7a62not pointing anywhere|r")
  -- only the buttons that apply, side by side
  local want = { mine.Mining ~= nil, mine.Herbalism ~= nil, next(mine) ~= nil, trip ~= nil }
  local x = 16
  for i, b in ipairs(page.go) do
    b:SetShown(want[i])
    if want[i] then b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -144); x = x + b:GetWidth() + 6 end
  end

  -- this session
  local items = {}
  for _, r in ipairs(page.rows) do
    local skill, cap = G.Skill(r.prof)
    local s = skill and G.Session(r.prof)
    local shown = skill ~= nil
    for _, w in ipairs({ r.icon, r.icon.ring, r.name, r.skill, r.points, r.worth, r.gold }) do if w then w:SetShown(shown) end end
    if shown then
      r.skill:SetText(("%d / %d"):format(skill, cap or 300))
      r.points:SetText(s and s.gained > 0 and ("+" .. s.gained .. (s.perHour and ("  (" .. s.perHour .. "/h)") or "")) or "-")
      r.worth:SetText(s and s.worth > 0 and GL.Money(s.worth, true) or "-")
      r.gold:SetText(s and s.goldHour and GL.Money(s.goldHour, true) or "-")
      local raw = G.session[r.prof]
      for id, c in pairs(raw and raw.items or {}) do items[#items + 1] = { id = id, n = c } end
    end
  end
  table.sort(items, function(a, b) return a.n > b.n end)
  local bits = {}
  for i = 1, math.min(#items, 6) do bits[#bits + 1] = ("%d %s"):format(items[i].n, GL.ItemName(items[i].id)) end
  page.items:SetText(#bits > 0 and ("Gathered: " .. table.concat(bits, ", ")) or "Nothing gathered this session yet.")
end

UI.AddPage("gathering", "Gathering", "gear", UI.BuildGathering, function() UI:RefreshGathering() end)
GL:On("NODE_GLOW", function() UI:RefreshGathering() end)
GL:On("TRIP_CHANGED", function() UI:RefreshGathering() end)
