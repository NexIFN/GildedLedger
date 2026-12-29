-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gear > Hunter pets: families (what they eat, their abilities, where to tame them) and abilities (the ranks, which you
-- know, and which beasts teach them).
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local C, box, text, icon, button, list = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.list
local PT = GL.Pets
local W = 908
local LW = 250
local pstate = { mode = "families" }

local function goRow(r)
  r.go = button(r, "Go", 46, 22, function() if r.d and r.d.point then
    local p = r.d.point; p.label = r.d.name
    GL.Collect.GoTo(r.d.name, { p }, r.d.name)
  end end)
  r.go:SetPoint("RIGHT", -8, 0); r.go.label:SetWidth(42)
end

function UI.BuildPets(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Hunter pets")
  page.modes = {}
  local x = 150
  for _, m in ipairs({ { "families", "Families" }, { "abilities", "Abilities" } }) do
    local b = button(page, m[2], 92, 24, function() pstate.mode = m[1]; UI:RefreshPets() end)
    b:SetPoint("TOPLEFT", x, -2); x = x + 98; b.key = m[1]; page.modes[#page.modes + 1] = b
  end
  page.trainer = button(page, "Nearest pet trainer", 160, 24, function() PT.GoTrainer() end)
  page.trainer:SetPoint("TOPRIGHT", 0, -2)
  page.sum = text(page, 11, C.muted); page.sum:SetPoint("TOPLEFT", 360, -8); page.sum:SetWidth(380)

  page.left = list(page, LW, 30, 15, function(r)
    r.icon = icon(r, 22); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 36, 0); r.name:SetWidth(LW - 100)
    r.info = text(r, 10, C.muted, "RIGHT"); r.info:SetPoint("RIGHT", -8, 0); r.info:SetWidth(70)
    r:SetScript("OnClick", function(self) pstate[pstate.mode] = self.d.name; UI:RefreshPets(true) end)
  end, function(r, d)
    r.d = d
    r.icon:SetTexture("Interface\\Icons\\" .. (d.icon or "INV_Misc_QuestionMark"))
    r.name:SetText(d.name); r.name:SetTextColor(unpack(d.name == pstate[pstate.mode] and C.gold or C.text))
    r.info:SetText(d.info or "")
    r.hi:SetShown(d.name == pstate[pstate.mode])
  end)
  page.left:SetPoint("TOPLEFT", 0, -34)

  local X, RW = LW + 12, W - LW - 12
  local card = box(page, RW, 96, "card"); card:SetPoint("TOPLEFT", X, -34)
  page.big = icon(card, 40); page.big:SetPoint("TOPLEFT", 12, -12)
  page.name = text(card, 18, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.name:SetPoint("TOPLEFT", 62, -10); page.name:SetWidth(RW - 80)
  page.l1 = text(card, 11, C.text); page.l1:SetPoint("TOPLEFT", 62, -36); page.l1:SetWidth(RW - 80); page.l1:SetWordWrap(true)
  page.l2 = text(card, 11, C.muted); page.l2:SetPoint("TOPLEFT", 62, -64); page.l2:SetWidth(RW - 80); page.l2:SetWordWrap(true)
  page.head = text(page, 13, C.gold); page.head:SetPoint("TOPLEFT", X, -138); page.head:SetWidth(RW)

  page.right = list(page, RW, 38, 9, function(r)
    r.name = text(r, 12); r.name:SetPoint("TOPLEFT", 10, -5); r.name:SetWidth(RW - 240)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("BOTTOMLEFT", 10, 5); r.sub:SetWidth(RW - 120)
    r.lv = text(r, 11, C.text, "RIGHT"); r.lv:SetPoint("RIGHT", -62, 0); r.lv:SetWidth(150)
    goRow(r)
  end, function(r, d)
    r.d = d
    local head = d.header ~= nil
    r.lv:SetShown(not head); r.sub:SetShown(not head)
    if head then
      r.name:SetText("|cffe6c98c" .. d.header .. "|r"); r.bg:SetAlpha(0.25); r.go:Hide(); r.tip = nil; return
    end
    r.bg:SetAlpha(1)
    r.name:SetText(d.name .. (d.rare and "  |cffb894ff(rare)|r" or "") .. (d.family and ("  |cffb39e7d" .. d.family .. "|r") or ""))
    r.sub:SetText(d.sub or d.zone or "")
    r.lv:SetText(d.level and ("level " .. d.level) or "")
    r.go:SetShown(d.point ~= nil)
    r.tip = d.why and function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(d.name, 1, 0.82, 0)
      GameTooltip:AddLine(d.why, 1, 1, 1, true)
      if d.speed then GameTooltip:AddLine(("Attack speed %.1f"):format(d.speed), 0.7, 0.7, 0.7) end
      GameTooltip:Show()
    end or nil
  end)
  page.right:SetPoint("TOPLEFT", X, -158)
end

function UI:RefreshPets(keep)
  local page = self.pages and self.pages.pets
  if not page or not page:IsShown() then return end
  for _, b in ipairs(page.modes) do b:SetActive(b.key == pstate.mode) end
  local _, class = UnitClass("player")
  local have = PT.Known()
  local ready = PT.Ready()
  page.sum:SetText(class ~= "HUNTER" and "A reference: only hunters tame pets."
    or #ready > 0 and ("|cff73e68c%d new rank%s for your pet at your level.|r"):format(#ready, #ready == 1 and "" or "s")
    or "Every rank you know is up to date for your level.")
  local rows, right = {}, {}
  if pstate.mode == "families" then
    for _, f in ipairs(GL.PET_FAMILIES or {}) do rows[#rows + 1] = { name = f.name, icon = f.icon, info = f.role } end
    pstate.families = pstate.families or (rows[1] and rows[1].name)
    local f = PT.Family(pstate.families)
    if f then
      page.big:SetTexture("Interface\\Icons\\" .. (f.icon or "INV_Misc_QuestionMark"))
      page.name:SetText(f.name .. "  |cffb39e7d" .. (f.role or "") .. "|r")
      local m = f.modifiers or {}
      page.l1:SetText(("Abilities: |cffe6e6e6%s|r.   Eats: %s."):format(table.concat(f.abilities or {}, ", "), table.concat(f.diet or {}, ", ")))
      page.l2:SetText(("Health x%s, armor x%s, damage x%s.  %s"):format(m.health or "1", m.armor or "1", m.damage or "1", f.note or ""))
      local tames = PT.Tames(f.name)
      page.head:SetText(("Where to tame a %s (%d)"):format(f.name, #tames))
      for _, t in ipairs(tames) do right[#right + 1] = t end
    end
  else
    for _, a in ipairs(GL.PET_ABILITIES or {}) do
      local n = #(a.ranks or {})
      rows[#rows + 1] = { name = a.name, icon = a.icon, info = (have[a.name] and ("%d / %d"):format(have[a.name], n)) or (n > 1 and ("%d ranks"):format(n) or "") }
    end
    pstate.abilities = pstate.abilities or (rows[1] and rows[1].name)
    local a = PT.Ability(pstate.abilities)
    if a then
      page.big:SetTexture("Interface\\Icons\\" .. (a.icon or "INV_Misc_QuestionMark"))
      page.name:SetText(a.name .. (have[a.name] and ("  |cff73e68cyou know rank %d|r"):format(have[a.name]) or ""))
      page.l1:SetText(a.effect or "")
      page.l2:SetText(a.source == "trainer" and "Taught by a pet trainer." or ("Learned from a beast: tame one that knows it and use it in a fight.  Families: "
        .. table.concat(a.families or {}, ", ")))
      page.head:SetText("Ranks")
      for _, r in ipairs(a.ranks or {}) do
        local mine = (have[a.name] or 0) >= r.rank
        right[#right + 1] = { header = ("Rank %d  -  pet level %d, %d training points%s   %s"):format(r.rank, r.level, r.tp or 0,
          mine and "  (known)" or "", r.desc or "") }
        if a.source ~= "trainer" and not mine then
          for i, t in ipairs(PT.Teachers(a.name, r.rank)) do
            if i > 6 then break end
            t.sub = t.zone; right[#right + 1] = t
          end
        end
      end
    end
  end
  page.left:Set(rows, keep)
  page.right:Set(right, keep)
end

UI.AddPage("pets", "Hunter pets", "hunt", UI.BuildPets, function(keep) UI:RefreshPets(keep) end)

-- Up next, for hunters
GL:On("READY", function()
  if not (GL.Agenda and GL.Agenda.sources) then return end
  table.insert(GL.Agenda.sources, function()
    local n = #PT.Ready()
    if n <= 0 then return nil end
    return { icon = "Interface\\Icons\\Ability_Hunter_BeastTraining", text = ("%d pet ability rank%s to learn"):format(n, n == 1 and "" or "s"),
      sub = "Your pet is ready for them. See Gear > Hunter pets.", go = function() GL.UI:Show("pets") end, prio = 50 }
  end)
end)
