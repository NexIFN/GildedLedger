-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gear > Enchants: the best enchant for every slot you wear, for your spec.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local C, text, icon, list = kit.C, kit.text, kit.icon, kit.list
local EN = GL.Enchants
local W = 908

function UI.BuildEnchants(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Enchants")
  page.sum = text(page, 11, C.muted); page.sum:SetPoint("TOPLEFT", 110, -8); page.sum:SetWidth(W - 110)
  page.rows = list(page, W, 38, 12, function(r)
    r.slot = text(r, 12, C.gold); r.slot:SetPoint("LEFT", 10, 0); r.slot:SetWidth(76)
    r.icon = icon(r, 26); r.icon:SetPoint("LEFT", 90, 0)
    UI.ItemHover(r, r.icon, function() return r.worn, r.wornLink end) -- (the row itself lists what fits)
    r.item = text(r, 12); r.item:SetPoint("TOPLEFT", 124, -5); r.item:SetWidth(240)
    r.cur = text(r, 10, C.muted); r.cur:SetPoint("BOTTOMLEFT", 124, 5); r.cur:SetWidth(240)
    r.best = text(r, 12); r.best:SetPoint("TOPLEFT", 376, -5); r.best:SetWidth(300)
    r.how = text(r, 10, C.muted); r.how:SetPoint("BOTTOMLEFT", 376, 5); r.how:SetWidth(380)
    r.gain = text(r, 12, C.text, "RIGHT"); r.gain:SetPoint("RIGHT", -12, 0); r.gain:SetWidth(130)
  end, function(r, d)
    r.slot:SetText(d.slot[1])
    r.worn, r.wornLink = d.item, d.link
    if d.item then
      GL.Load(d.item)
      r.icon:SetTexture(GL.ItemIcon(d.item))
      local name, _, q = GL.ItemInfo(d.item)
      local c = q and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
      r.item:SetText((c and c.hex or "|cffffffff") .. (name or GL.ItemName(d.item)) .. "|r")
    else
      r.icon:SetTexture("Interface\\PaperDoll\\UI-Backpack-EmptySlot"); r.item:SetText("|cff808080nothing worn|r")
    end
    r.cur:SetText(d.current and ("On it: |cffe6e6e6%s|r"):format(d.current.text) or "|cfffab84dno enchant|r")
    local best = d.options[1]
    if best then
      r.best:SetText(("%s  |cff9fd68f%s|r"):format(best.opt.n, best.special and "(effect)" or best.text))
      local role = GL.Upgrades.Role()
      local pick = GL.Bis and role and GL.Bis.EnchantPick(d.slot[1], role[1])
      r.how:SetText((EN.HowTo(best.opt)) .. (pick and pick.e ~= best.opt.e and ("   |cffe6c98cguide: " .. pick.n .. "|r") or ""))
      local g = best.score - (d.current and d.current.score or 0)
      local isCur = d.current and best.opt.e == d.current.id
      r.gain:SetText(isCur and "|cff73e68cyou have the best|r" or best.special and "" or g > 0 and ("|cff73e68c+%.1f value|r"):format(g) or "|cff808080no better|r")
    else
      r.best:SetText("|cff808080nothing fits|r"); r.how:SetText(""); r.gain:SetText("")
    end
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(d.slot[1] .. ": what fits", 1, 0.82, 0)
      local n = 0
      for _, o in ipairs(d.options) do
        n = n + 1
        if n > 10 then GameTooltip:AddLine(("... and %d more"):format(#d.options - 10), 0.6, 0.6, 0.6); break end
        GameTooltip:AddDoubleLine(o.opt.n, o.special and o.text or ("%s  (%.1f)"):format(o.text, o.score), 1, 1, 1, 0.62, 0.84, 0.56)
        GameTooltip:AddLine("   " .. (EN.HowTo(o.opt)), 0.6, 0.6, 0.6)
      end
      local role = GL.Upgrades.Role()
      local pick = GL.Bis and role and GL.Bis.EnchantPick(d.slot[1], role[1])
      if pick then GameTooltip:AddLine(" "); GameTooltip:AddDoubleLine("The BiS guide's pick", pick.n, 0.9, 0.79, 0.55, 1, 1, 1) end
      GameTooltip:AddLine("Value: your spec's stat weights (Geared Forever). Effects such as Crusader aren't scored.", 0.6, 0.6, 0.6, true)
      GameTooltip:Show()
    end
  end)
  page.rows:SetPoint("TOPLEFT", 0, -34)
end

function UI:RefreshEnchants(keep)
  local page = self.pages and self.pages.enchants
  if not page or not page:IsShown() then return end
  local role = GL.Upgrades.Role()
  local plan = EN.Plan(role)
  local open, mine = 0, 0
  for _, r in ipairs(plan) do
    if r.item and not r.current then open = open + 1 end
    if r.options[1] and select(2, EN.HowTo(r.options[1].opt)) then mine = mine + 1 end
  end
  page.sum:SetText(("Ranked for |cffe6c98c%s|r (pick it on Best in slot).  %d slot%s without an enchant, %d best one%s you can make yourself.")
    :format(role and role[1] or "?", open, open == 1 and "" or "s", mine, mine == 1 and "" or "s"))
  page.rows:Set(plan, keep)
end

UI.AddPage("enchants", "Enchants", "gear", UI.BuildEnchants, function(keep) UI:RefreshEnchants(keep) end)
GL:Register("PLAYER_EQUIPMENT_CHANGED")
GL:On("PLAYER_EQUIPMENT_CHANGED", function() if UI.current == "enchants" then UI:RefreshEnchants(true) end end)
