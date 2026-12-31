-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Tools > Macros: pick a class, pick a macro, read what it does, then Make macro or Copy (2.100.0).
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, MC = GL.UI, GL.Macros
local kit = UI.kit
local C, box, text, icon, button, list, check = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.list, kit.check
local W, LW = 908, 372
local st = {} -- class, macro, text (as you changed it), note

local function pick(m) st.macro, st.text, st.note = m, nil, nil end
local function rowsOf(class) return GL.MACROS[class] or {} end

function UI.BuildMacros(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Macros")
  page.sum = text(page, 11, C.muted); page.sum:SetPoint("TOPLEFT", 84, -8); page.sum:SetWidth(W - 90)
  page.sum:SetText("Ready to use, one button each. Pick one, press Make macro, then click an action bar slot to drop it there.")
  page.tabs = {}
  local w = (W - 9 * 4) / 10
  for i, class in ipairs(MC.ORDER) do
    local b = button(page, MC.LABEL[class], w, 24, function() st.class = class; pick(rowsOf(class)[1]); UI:RefreshMacros() end)
    b:SetPoint("TOPLEFT", (i - 1) * (w + 4), -30); b.class = class; page.tabs[i] = b
  end

  page.list = list(page, LW, 32, 13, function(r)
    r.icon = icon(r, 24); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 38, 0); r.name:SetWidth(LW - 150)
    r.state = text(r, 10, C.muted, "RIGHT"); r.state:SetPoint("RIGHT", -10, 0); r.state:SetWidth(100)
    r:SetScript("OnClick", function(self) if self.m then pick(self.m); UI:RefreshMacros(true) end end)
  end, function(r, d)
    r.m = d.m
    r.icon:SetTexture(d.icon); r.name:SetText(d.m[2])
    local on = d.m == st.macro
    r.name:SetTextColor(unpack(on and C.gold or d.missing and C.muted or C.text)); r.hi:SetShown(on)
    r.state:SetText(d.made and "|cff73e68cyou have it|r" or d.missing or "")
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(d.m[2], 1, 0.82, 0); GameTooltip:AddLine(d.m[3], 1, 1, 1, true); GameTooltip:Show()
    end
  end)
  page.list:SetPoint("TOPLEFT", 0, -64)

  local X, RW = LW + 14, W - LW - 14
  local card = box(page, RW, 116, "card"); card:SetPoint("TOPLEFT", X, -64)
  page.big = icon(card, 40); page.big:SetPoint("TOPLEFT", 12, -12)
  page.name = text(card, 17, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.name:SetPoint("TOPLEFT", 64, -12); page.name:SetWidth(RW - 78)
  page.does = text(card, 12, C.text); page.does:SetPoint("TOPLEFT", 64, -36); page.does:SetWidth(RW - 78); page.does:SetWordWrap(true)
  page.needs = text(card, 10, C.muted); page.needs:SetPoint("BOTTOMLEFT", 12, 8); page.needs:SetWidth(RW - 24)

  local th = text(page, 12, C.gold); th:SetPoint("TOPLEFT", X, -190); th:SetText("The macro")
  page.count = text(page, 10, C.muted, "RIGHT"); page.count:SetPoint("TOPRIGHT", 0, -192); page.count:SetWidth(240)
  local field = box(page, RW, 150, "field"); field:SetPoint("TOPLEFT", X, -208)
  local e = CreateFrame("EditBox", nil, field)
  e:SetPoint("TOPLEFT", 10, -8); e:SetPoint("BOTTOMRIGHT", -10, 8)
  e:SetMultiLine(true); e:SetAutoFocus(false); e:SetFont(STANDARD_TEXT_FONT, 12, ""); e:SetTextColor(unpack(C.text))
  e:SetScript("OnEscapePressed", e.ClearFocus)
  e:SetScript("OnTextChanged", function(self, user)
    if not user or not st.macro then return end
    st.text = self:GetText(); st.note = nil
    if st.text == st.macro[4] then st.text = nil end
    UI:RefreshMacros(true, true)
  end)
  field:EnableMouse(true); field:SetScript("OnMouseDown", function() e:SetFocus() end)
  page.edit = e

  page.make = button(page, "Make macro", 150, 30, function()
    if not st.macro then return end
    local ok, say = MC.Make(st.macro, st.text)
    st.note = (ok and "|cff73e68c" or "|cfffab84d") .. say .. "|r"
    UI:RefreshMacros(true)
  end)
  page.make:SetPoint("TOPLEFT", X, -368)
  page.copy = button(page, "Copy", 90, 30, function()
    e:SetFocus(); e:HighlightText()
    st.note = "|cffffd36aIt's all selected: press Ctrl+C.|r"
    UI:RefreshMacros(true, true)
  end)
  page.copy:SetPoint("LEFT", page.make, "RIGHT", 8, 0)
  page.reset = button(page, "Undo my changes", 130, 30, function() st.text, st.note = nil, nil; UI:RefreshMacros(true) end)
  page.reset:SetPoint("LEFT", page.copy, "RIGHT", 8, 0)
  page.own = check(page, "Only for this character", "macroOwn", function() st.note = nil; UI:RefreshMacros(true) end); page.own:SetPoint("TOPLEFT", X, -408)
  page.note = text(page, 12, C.text); page.note:SetPoint("TOPLEFT", X, -432); page.note:SetWidth(RW); page.note:SetWordWrap(true)
end

-- keepText: you're typing in it
function UI:RefreshMacros(keep, keepText)
  local page = self.pages and self.pages.macros
  if not page or not page:IsShown() then return end
  local mine = MC.Class()
  if not st.class then st.class = GL.MACROS[mine or ""] and mine or "ALL" end
  if not st.macro then pick(rowsOf(st.class)[1]) end
  for _, b in ipairs(page.tabs) do
    b:SetActive(b.class == st.class)
    b.label:SetText(b.class == mine and b.class ~= st.class and ("|cffffd36a%s|r"):format(MC.LABEL[b.class]) or MC.LABEL[b.class])
  end
  local rows, have = {}, MC.Mine()
  for _, m in ipairs(rowsOf(st.class)) do
    local miss = MC.Missing(st.class, m[4])
    local first = miss and miss[1]
    local lv = first and MC.Info(st.class)[first]
    rows[#rows + 1] = { m = m, icon = MC.Icon(st.class, m), made = MC.Find(m[1], m[4], have) and true or false,
      missing = first and (lv and ("from level %d"):format(lv.level) or "needs a talent") or nil }
  end
  page.list:Set(rows, keep)
  local m = st.macro
  if not m then return end
  local body = st.text or m[4]
  page.big:SetTexture(MC.Icon(st.class, m)); page.name:SetText(m[2]); page.does:SetText(m[3])
  local needs = MC.Needs(st.class, m[4])
  local miss = MC.Missing(st.class, m[4])
  page.needs:SetText(miss and #miss > 0 and ("|cfffab84dYou don't have yet: %s.|r It works once you do."):format(table.concat(miss, ", "))
    or needs ~= "" and "Uses " .. needs or "Works for every class.")
  if not keepText then page.edit:SetText(body); if page.edit.SetCursorPosition then page.edit:SetCursorPosition(0) end end
  page.count:SetText(("%s%d of %d letters|r"):format(#body > MC.MAX and "|cfff26b6b" or "|cffb39e7d", #body, MC.MAX))
  page.reset:SetShown(st.text ~= nil)
  page.own:Refresh()
  local _, own = 0, 0
  if GetNumMacros then _, own = GetNumMacros() end
  page.own.label:SetText(("Only for this character (%d of 30 used). Off: for all your characters."):format(own or 0)); page.own:SetWidth(W - LW - 14)
  page.note:SetText(st.note or "Change the text if you like: Make macro uses what's in the box. Macros you already have are never changed.")
end
UI.AddPage("macros", "Macros", "tools", UI.BuildMacros, function(keep) st.note = nil; MC.Forget(); UI:RefreshMacros(keep) end)
GL.Register("UPDATE_MACROS", "LEARNED_SPELL_IN_SKILL_LINE", "SPELLS_CHANGED")
local queued
local function soon()
  if queued or not (UI.frame and UI.frame:IsShown() and UI.current == "macros") then return end
  queued = true
  C_Timer.After(0.2, function() queued = nil; local p = UI.pages.macros; UI:RefreshMacros(true, p and p.edit.HasFocus and p.edit:HasFocus()) end)
end
GL:On("UPDATE_MACROS", soon)
GL:On("SPELLS_CHANGED", soon)
