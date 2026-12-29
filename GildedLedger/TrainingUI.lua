-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gear > Training: your class trainer's spells (now and the next levels), weapon skills and demon grimoires.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local C, text, icon, button, list = kit.C, kit.text, kit.icon, kit.button, kit.list
local TN = GL.Training
local W = 908
local LW = 560

function UI.BuildTraining(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Class training")
  page.sum = text(page, 12, C.text); page.sum:SetPoint("TOPLEFT", 170, -8); page.sum:SetWidth(390)
  page.spells = list(page, LW, 30, 16, function(r)
    r.head = text(r, 13, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); r.head:SetPoint("LEFT", 8, -2); r.head:SetWidth(400)
    r.icon = icon(r, 22); r.icon:SetPoint("LEFT", 8, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 38, 0); r.name:SetWidth(300)
    r.note = text(r, 10, C.muted, "RIGHT"); r.note:SetPoint("RIGHT", -10, 0); r.note:SetWidth(200)
  end, function(r, d)
    local head = d.header ~= nil
    r.head:SetShown(head)
    for _, w in ipairs({ r.icon, r.icon.ring, r.name, r.note }) do w:SetShown(not head) end
    if head then r.head:SetText(d.header); r.bg:SetAlpha(0.25); r.hi:Hide(); r.tip = nil; return end
    r.bg:SetAlpha(1)
    r.icon:SetTexture(d.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    r.name:SetText(d.name .. (d.rank > 0 and ("  |cffb39e7d(Rank %d)|r"):format(d.rank) or ""))
    r.name:SetTextColor(unpack(d.now and C.text or C.muted))
    r.note:SetText(d.quest and ("|cfffab84dfrom a quest: %s|r"):format(d.quest) or d.talent and "|cffb39e7dtalent rank|r" or "")
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if GameTooltip.SetSpellByID then pcall(GameTooltip.SetSpellByID, GameTooltip, d.id) else GameTooltip:AddLine(d.name) end
      GameTooltip:AddLine(("Level %d"):format(d.level), 1, 0.82, 0)
      GameTooltip:Show()
    end
  end)
  page.spells:SetPoint("TOPLEFT", 0, -34)
  page.none = text(page, 12, C.muted); page.none:SetPoint("TOPLEFT", 12, -60); page.none:SetWidth(LW - 24); page.none:SetWordWrap(true)

  local RX, RW = LW + 16, W - LW - 16
  local wt = text(page, 13, C.gold); wt:SetPoint("TOPLEFT", RX, -38); wt:SetText("Weapon skills to learn"); page.wtitle = wt
  -- (2.97.0) the ones you have, with how far each is
  page.wswap = button(page, "My skills", 90, 20, function() page.showSkills = not page.showSkills; UI:RefreshTraining() end); page.wswap:SetPoint("TOPLEFT", RX + RW - 90, -34)
  page.skills = list(page, RW, 20, 9, function(r)
    r.fill = r:CreateTexture(nil, "ARTWORK"); r.fill:SetPoint("LEFT", 2, 0); r.fill:SetHeight(16)
    r.name = text(r, 11); r.name:SetPoint("LEFT", 8, 0); r.name:SetWidth(RW - 110)
    r.rank = text(r, 11, C.text, "RIGHT"); r.rank:SetPoint("RIGHT", -10, 0); r.rank:SetWidth(80)
  end, function(r, d)
    local full = d.rank >= d.max
    r.name:SetText(d.name); r.rank:SetText(("%d / %d"):format(d.rank, d.max)); r.rank:SetTextColor(unpack(full and C.green or C.text))
    r.fill:SetWidth(math.max(1, (RW - 14) * math.min(1, d.rank / math.max(1, d.max)))); r.fill:SetColorTexture(full and 0.25 or 0.55, full and 0.5 or 0.42, 0.18, 0.35)
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:AddLine(d.name, 1, 0.82, 0)
      GameTooltip:AddLine(full and "As high as your level allows." or ("%d below the most your level allows. Too low, you miss more and hit for less."):format(d.max - d.rank), 1, 1, 1, true); GameTooltip:Show()
    end
  end)
  page.skills:SetPoint("TOPLEFT", RX, -58)
  page.weapons = list(page, RW, 30, 6, function(r)
    r.icon = icon(r, 20); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 32, 4); r.name:SetWidth(RW - 100)
    r.who = text(r, 9, C.muted); r.who:SetPoint("LEFT", 32, -8); r.who:SetWidth(RW - 100)
    r.go = button(r, "Go", 50, 22, function() TN.GoNearest(r.d.trainers, "Weapon master") end); r.go:SetPoint("RIGHT", -6, 0); r.go.label:SetWidth(46)
  end, function(r, d)
    r.d = d
    r.icon:SetTexture(d.icon); r.name:SetText(d.name)
    local names = {}
    for i, t in ipairs(d.trainers) do if i <= 2 then names[i] = t.name .. " (" .. t.city .. ")" end end
    r.who:SetText(table.concat(names, ", ") .. (d.level > 1 and ("  -  from level %d"):format(d.level) or ""))
  end)
  page.weapons:SetPoint("TOPLEFT", RX, -60)
  page.noWeapons = text(page, 11, C.muted); page.noWeapons:SetPoint("TOPLEFT", RX + 10, -70); page.noWeapons:SetWidth(RW - 20)
  page.noWeapons:SetText("You know every weapon skill your class can learn.")

  page.gtitle = text(page, 13, C.gold); page.gtitle:SetPoint("TOPLEFT", RX, -248); page.gtitle:SetText("Demon grimoires")
  page.grims = list(page, RW, 30, 8, function(r)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 8, 4); r.name:SetWidth(RW - 110)
    r.sub = text(r, 9, C.muted); r.sub:SetPoint("LEFT", 8, -8); r.sub:SetWidth(RW - 110)
    r.go = button(r, "Go", 50, 22, function() TN.GoNearest(r.d.sellers, "Demon trainer") end); r.go:SetPoint("RIGHT", -6, 0); r.go.label:SetWidth(46)
  end, function(r, g)
    r.d = g
    r.name:SetText(("%s%s"):format(g.name, g.rank > 0 and (" (Rank %d)"):format(g.rank) or ""))
    r.name:SetTextColor(unpack(g.now and C.text or C.muted))
    r.sub:SetText(("%s, level %d, %s"):format(g.demon, g.lvl, GL.Money(g.cost, true)))
    r.go:SetShown(#g.sellers > 0)
    r.tip = function(self) GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetItemByID(g.item); GameTooltip:Show() end
  end)
  page.grims:SetPoint("TOPLEFT", RX, -270)

  -- class quests (warlocks switch between these and the grimoires)
  page.qtitle = text(page, 13, C.gold); page.qtitle:SetPoint("TOPLEFT", RX, -248); page.qtitle:SetText("Class quests")
  page.swap = button(page, "Grimoires", 90, 20, function() page.showGrims = not page.showGrims; UI:RefreshTraining() end)
  page.swap:SetPoint("TOPLEFT", RX + RW - 90, -244)
  page.cq = list(page, RW, 30, 8, function(r)
    r.icon = icon(r, 20); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 32, 4); r.name:SetWidth(RW - 100)
    r.sub = text(r, 9, C.muted); r.sub:SetPoint("LEFT", 32, -8); r.sub:SetWidth(RW - 100)
    r.go = button(r, "Go", 50, 22, function()
      local n = r.d.next
      if n and n.point then GL.Collect.GoTo(n.giver or n.name, { n.point }, n.name) end
    end)
    r.go:SetPoint("RIGHT", -6, 0); r.go.label:SetWidth(46)
  end, function(r, m)
    r.d = m
    r.icon:SetTexture(m.icon)
    r.name:SetText(("%s  |cffb39e7dlevel %d|r"):format(m.name, m.level))
    r.name:SetTextColor(unpack(m.now and C.text or C.muted))
    r.sub:SetText(m.done and "|cff73e68cdone|r" or m.next and ("Next: %s%s"):format(m.next.name, m.next.giver and (" - " .. m.next.giver) or "") or "|cffb39e7dafter an earlier class quest|r")
    r.go:SetShown(not m.done and m.next and m.next.point ~= nil)
  end)
  page.cq:SetPoint("TOPLEFT", RX, -270)
end

function UI:RefreshTraining()
  local page = self.pages and self.pages.training
  if not page or not page:IsShown() then return end
  local level = UnitLevel and UnitLevel("player") or 1
  local rows, now, soon = {}, {}, {}
  for _, s in ipairs(TN.Spells()) do
    if s.now then now[#now + 1] = s
    elseif not s.known and s.level <= level + 6 then soon[#soon + 1] = s end
  end
  if #now > 0 then rows[#rows + 1] = { header = "Learn now" } end
  for _, s in ipairs(now) do rows[#rows + 1] = s end
  local lastLv
  for _, s in ipairs(soon) do
    if s.level ~= lastLv then rows[#rows + 1] = { header = ("At level %d"):format(s.level) }; lastLv = s.level end
    rows[#rows + 1] = s
  end
  page.spells:Set(rows, true)
  page.none:SetShown(#rows == 0)
  page.none:SetText(GL.TRAINER_SPELLS and "Nothing new at your trainer for the next few levels." or "No trainer data.")
  page.sum:SetText(#now > 0 and ("|cff73e68c%d to learn now|r at your class trainer"):format(#now) or "Nothing to learn right now")
  local wp = TN.Weapons()
  local have = TN.Skills()
  if page.showSkills == nil and #wp == 0 and #have > 0 then page.showSkills = true end
  local skills = page.showSkills == true
  page.wtitle:SetText(skills and "Your weapon skills" or "Weapon skills to learn"); page.wswap.label:SetText(skills and "To learn" or "My skills")
  page.skills:SetShown(skills); page.skills:Set(have, true); page.weapons:SetShown(not skills)
  page.weapons:Set(wp, true); page.noWeapons:SetShown(#wp == 0 and not skills)
  local gr = TN.Grimoires()
  local warlock = select(2, UnitClass("player")) == "WARLOCK"
  local grims = warlock and page.showGrims
  page.gtitle:SetShown(grims); page.grims:SetShown(grims)
  page.grims:Set(gr, true)
  local cq = TN.ClassQuests()
  page.qtitle:SetShown(not grims); page.cq:SetShown(not grims)
  page.cq:Set(cq, true)
  page.swap:SetShown(warlock)
  page.swap.label:SetText(grims and "Class quests" or "Grimoires")
end

UI.AddPage("training", "Training", "gear", UI.BuildTraining, function() UI:RefreshTraining() end)
GL.Register("LEARNED_SPELL_IN_TAB", "LEARNED_SPELL_IN_SKILL_LINE", "SPELLS_CHANGED")
GL:On("SPELLS_CHANGED", function() if UI.current == "training" then UI:RefreshTraining() end end)
