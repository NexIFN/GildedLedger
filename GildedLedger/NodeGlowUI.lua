-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The chooser for the node glow (/gl glow): each look plays live on a sample ore vein, so you see what you pick.
-- Colour, size, the name label and a sound below; the switch at the top turns it on and off.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local NG = GL.NodeGlow
local NGU = {}
GL.NodeGlowUI = NGU

local SAMPLE = 2770 -- Copper Ore, the sample node's icon
local SAMPLE_INFO = { kind = "Mining", name = "Copper Vein", need = 1, colour = "orange" }

local function refresh()
  local w = NGU.win
  if not w then return end
  local s = GL.settings
  for _, card in ipairs(w.cards) do
    local cur = s.nodeGlowStyle or "pillar"
    local on = card.key == (NG.RENAMED[cur] or cur)
    card.sel:SetShown(on)
    card.name:SetTextColor(unpack(on and GL.UI.kit.C.gold or GL.UI.kit.C.text))
    card.fx:Tint(NG.ColorFor(SAMPLE_INFO))
  end
  for _, b in ipairs(w.colors) do b:SetActive(b.key == (s.nodeGlowColor or "skill")) end
  for _, b in ipairs(w.sizes) do b:SetActive(b.key == (s.nodeGlowSize or 1)) end
  for _, b in ipairs(w.ranges) do b:SetActive(b.key == (s.glowRange or 30)) end
  for _, b in ipairs(w.looks) do b:SetActive(b.key == (s.lockBeaconLook or "soft")) end
  w.around:Refresh()
  w.enable:Refresh(); w.label:Refresh(); w.sound:Refresh(); w.banner:Refresh(); w.quest:Refresh(); w.questMobs:Refresh()
  w.questSample:Set(NG.LabelText({ kind = "quest", name = "Food Crate", progress = "3/8" }), GL.QuestGlow.COLOR, s.nodeGlowBanner ~= false)
  w.questSample:SetShown(s.nodeGlowLabel ~= false and s.questGlow and true or false)
  w.sample:Set(NG.LabelText({ kind = "Mining", name = "Iron Deposit", need = 125 }), NG.ColorFor(SAMPLE_INFO), s.nodeGlowBanner ~= false)
  w.sample:SetShown(s.nodeGlowLabel ~= false)
  local ok, missing = NG.Supported()
  w.status:SetText(not ok and ("|cfffab84dYour game has no %s setting, so this can't show in the world.|r"):format(missing)
    or s.nodeGlow and (NG.noPlate and "|cfffab84dThe node in front of you got no nameplate; look at it from closer.|r"
      or "|cff73e68cOn.|r Walk up to a herb, vein, skinnable corpse or chest: the one the game picks glows." .. (s.questGlow and " Quest things glow gold." or ""))
    or s.questGlow and "|cff73e68cQuest glow on.|r Quest objects in front of you, corpses with your quest items and quest mobs glow gold. Nodes don't (tick the box at the top for them)."
    or "Off. Turning it on changes two game settings (soft targeting for interaction, a nameplate for it); yours come back when it's off.")
end
NGU.Refresh = refresh

local function build()
  local kit = GL.UI.kit
  local C, box, text, button, icon = kit.C, kit.box, kit.text, kit.button, kit.icon
  local w = box(UIParent, 850, 700, "window")
  w:SetPoint("CENTER"); w:SetFrameStrata("DIALOG"); w:SetClampedToScreen(true)
  w:EnableMouse(true); w:SetMovable(true); w:RegisterForDrag("LeftButton")
  w:SetScript("OnDragStart", w.StartMoving); w:SetScript("OnDragStop", w.StopMovingOrSizing)
  local title = text(w, 20, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); title:SetPoint("TOPLEFT", 20, -16); title:SetText("Node and quest glow")
  local sub = text(w, 11, C.muted); sub:SetPoint("TOPLEFT", 240, -22); sub:SetWidth(440)
  sub:SetText("Pick a look. Each one plays live on a sample ore vein.")
  local close = button(w, "Done", 70, 26, function() w:Hide() end); close:SetPoint("TOPRIGHT", -16, -14)
  w.enable = kit.check(w, "Glow on the node in front of me", "nodeGlow", function() NG.Apply(); GL:Fire("NODE_GLOW"); refresh() end)
  w.enable:SetWidth(260); w.enable:SetPoint("TOPLEFT", 20, -50)

  -- the looks: a card each, playing live
  w.cards = {}
  local CW, CH = 154, 186
  for i, st in ipairs(NG.STYLES) do
    local col, row = (i - 1) % 5, math.floor((i - 1) / 5)
    local card = CreateFrame("Button", nil, w)
    card:SetSize(CW, CH); card:SetPoint("TOPLEFT", 20 + col * (CW + 8), -80 - row * (CH + 8))
    local bg = box(card, CW, CH, "card"); bg:SetAllPoints(); if bg.EnableMouse then bg:EnableMouse(false) end
    -- the night-dark stage with the sample node
    local stage = card:CreateTexture(nil, "BORDER"); stage:SetColorTexture(0.03, 0.04, 0.06, 0.9)
    stage:SetPoint("TOPLEFT", 8, -8); stage:SetPoint("BOTTOMRIGHT", -8, 54)
    local node = icon(card, 26); node:SetPoint("CENTER", card, "TOP", 0, -84); node:SetTexture(GL.ItemIcon(SAMPLE))
    card.fx = NG.Build(card, st.key, 60, true)
    card.fx:SetPoint("CENTER", node, "CENTER", 0, 0)
    card.fx:SetFrameLevel(card:GetFrameLevel() + 3)
    card.name = text(card, 13, C.text, "CENTER"); card.name:SetPoint("BOTTOM", 0, 32); card.name:SetWidth(CW - 16); card.name:SetText(st.name)
    card.text = text(card, 10, C.muted, "CENTER"); card.text:SetPoint("BOTTOM", 0, 6); card.text:SetWidth(CW - 12); card.text:SetText(st.text)
    card.text:SetWordWrap(true); if card.text.SetHeight then card.text:SetHeight(26) end
    card.sel = card:CreateTexture(nil, "OVERLAY"); card.sel:SetPoint("TOPLEFT", -3, 3); card.sel:SetPoint("BOTTOMRIGHT", 3, -3)
    card.sel:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); if card.sel.SetBlendMode then card.sel:SetBlendMode("ADD") end
    card.sel:SetVertexColor(1, 0.82, 0.3); card.sel:Hide()
    card.key = st.key
    card:SetScript("OnClick", function()
      GL.settings.nodeGlowStyle = st.key
      GL:Print(("Node glow: %s."):format(st.name))
      refresh(); NG.Update()
    end)
    w.cards[i] = card
  end

  -- colour and size
  local y = -80 - 2 * (CH + 8) - 8
  local cl = text(w, 12, C.gold); cl:SetPoint("TOPLEFT", 22, y - 4); cl:SetText("Colour")
  w.colors = {}
  local x = 90
  for _, c in ipairs(NG.COLORS) do
    local b = button(w, c.name, 150, 24, function() GL.settings.nodeGlowColor = c.key; refresh(); NG.Update() end)
    b:SetPoint("TOPLEFT", x, y); b.key = c.key; x = x + 156
    if c.text then
      b:HookScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:AddLine(c.text, 1, 1, 1, true); GameTooltip:Show() end)
      b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
    w.colors[#w.colors + 1] = b
  end
  y = y - 32
  local sl = text(w, 12, C.gold); sl:SetPoint("TOPLEFT", 22, y - 4); sl:SetText("Size")
  w.sizes = {}
  x = 90
  for _, sz in ipairs(NG.SIZES) do
    local b = button(w, sz[2], 100, 24, function() GL.settings.nodeGlowSize = sz[1]; refresh(); NG.Update() end)
    b:SetPoint("TOPLEFT", x, y); b.key = sz[1]; x = x + 106
    w.sizes[#w.sizes + 1] = b
  end
  y = y - 32
  local ll = text(w, 12, C.gold); ll:SetPoint("TOPLEFT", 22, y - 4); ll:SetText("Name")
  w.label = kit.check(w, "Name and skill under it", "nodeGlowLabel", function() NG.Update(); refresh() end)
  w.label:SetWidth(190); w.label:SetPoint("TOPLEFT", 90, y - 2)
  w.banner = kit.check(w, "On a banner", "nodeGlowBanner", function() NG.Update(); refresh() end)
  w.banner:SetWidth(120); w.banner:SetPoint("TOPLEFT", 290, y - 2)
  -- what the name looks like
  w.sample = NG.Banner(w); w.sample:SetPoint("TOPLEFT", 440, y + 2)
  y = y - 28
  w.sound = kit.check(w, "A soft sound for each new one", "nodeGlowSound", function() end)
  w.sound:SetWidth(240); w.sound:SetPoint("TOPLEFT", 90, y - 2)
  -- (2.47.0) how far the game looks for the thing to light up, all round you or only in front, and how bright
  w.around = kit.check(w, "Look all around me, not only in front", "glowAround", function() NG.Apply(); refresh() end)
  w.around:SetWidth(280); w.around:SetPoint("TOPLEFT", 440, y - 2)
  y = y - 30
  local rl = text(w, 12, C.gold); rl:SetPoint("TOPLEFT", 22, y - 4); rl:SetText("Reach")
  w.ranges = {}
  x = 90
  for _, r in ipairs(NG.BEACON_RANGES) do
    local b = button(w, r .. " yd", 70, 24, function() GL.settings.glowRange = r; NG.Apply(); refresh() end)
    b:SetPoint("TOPLEFT", x, y); b.key = r; x = x + 76
    w.ranges[#w.ranges + 1] = b
  end
  local bl = text(w, 12, C.gold); bl:SetPoint("TOPLEFT", 440, y - 4); bl:SetText("Brightness")
  w.looks = {}
  x = 530
  for _, lk in ipairs({ { "soft", "Soft" }, { "medium", "Medium" }, { "bright", "Bright" } }) do
    local b = button(w, lk[2], 90, 24, function() GL.settings.lockBeaconLook = lk[1]; refresh() end)
    b:SetPoint("TOPLEFT", x, y); b.key = lk[1]; x = x + 96
    w.looks[#w.looks + 1] = b
  end
  y = y - 30
  local ql = text(w, 12, C.gold); ql:SetPoint("TOPLEFT", 22, y - 4); ql:SetText("Quests")
  w.quest = kit.check(w, "Quest objects and loot", "questGlow", function() GL.QuestGlow.Refresh(); GL:Fire("NODE_GLOW"); refresh() end)
  w.quest:SetWidth(190); w.quest:SetPoint("TOPLEFT", 90, y - 2)
  w.questMobs = kit.check(w, "Quest mobs too", "questGlowMobs", function() GL.QuestGlow.UpdateAllMobs(); refresh() end)
  w.questMobs:SetWidth(150); w.questMobs:SetPoint("TOPLEFT", 290, y - 2)
  w.questSample = NG.Banner(w); w.questSample:SetPoint("TOPLEFT", 440, y + 2)
  w.status = text(w, 11, C.muted); w.status:SetPoint("BOTTOMLEFT", 22, 16); w.status:SetWidth(800); w.status:SetWordWrap(true)
  w:SetScript("OnShow", function() for _, c in ipairs(w.cards) do c.fx:Play() end; refresh() end)
  w:SetScript("OnHide", function() for _, c in ipairs(w.cards) do c.fx:Stop() end end)
  if UISpecialFrames then table.insert(UISpecialFrames, "GildedLedgerNodeGlowChooser") end
  _G.GildedLedgerNodeGlowChooser = w
  w:Hide()
  return w
end

function NGU.Show()
  NGU.win = NGU.win or build()
  NGU.win:Show()
  for _, c in ipairs(NGU.win.cards) do c.fx:Play() end
  refresh()
end
function NGU.Toggle() if NGU.win and NGU.win:IsShown() then NGU.win:Hide() else NGU.Show() end end
GL:On("NODE_GLOW", refresh)
