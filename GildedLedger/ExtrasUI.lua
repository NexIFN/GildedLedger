-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The Trade board, Cooldowns and Camping pages (Fishing is in FishingUI.lua).
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local C, text, icon, button, list, check = kit.C, kit.text, kit.icon, kit.button, kit.list, kit.check
local TB, CD = GL.TradeBoard, GL.Cooldowns
local W = 908

-- ------------------------------------------------------------------ Trade board
local tstate = { kind = nil, mine = false }
function UI.BuildTrade(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Trade board")
  local x = 140
  page.kinds = {}
  for _, k in ipairs({ { nil, "All" }, { "WTS", "Selling" }, { "WTB", "Buying" } }) do
    local b = button(page, k[2], 80, 24, function() tstate.kind = k[1]; UI:RefreshTrade() end)
    b:SetPoint("TOPLEFT", x, -2); x = x + 86
    b.kind = k[1]
    page.kinds[#page.kinds + 1] = b
  end
  page.mine = button(page, "Only what I can craft", 160, 24, function() tstate.mine = not tstate.mine; UI:RefreshTrade() end)
  page.mine:SetPoint("TOPLEFT", x + 10, -2)
  page.on = check(page, "Keep it", "tradeBoard", function() end); page.on:SetWidth(90); page.on:SetPoint("TOPRIGHT", -150, -6)
  page.alerts = check(page, "Customer alerts", "tradeAlerts", function() end); page.alerts:SetWidth(140); page.alerts:SetPoint("TOPRIGHT", 0, -6)
  page.list = list(page, W, 30, 15, function(r)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.when = text(r, 10, C.muted); r.when:SetPoint("LEFT", 6, 0); r.when:SetWidth(60)
    r.kind = text(r, 11, C.gold); r.kind:SetPoint("LEFT", 66, 0); r.kind:SetWidth(36)
    r.who = text(r, 11); r.who:SetPoint("LEFT", 104, 0); r.who:SetWidth(100)
    r.msg = text(r, 11); r.msg:SetPoint("LEFT", 206, 0); r.msg:SetWidth(470)
    r.price = text(r, 11, C.muted, "RIGHT"); r.price:SetPoint("RIGHT", -10, 0); r.price:SetWidth(200)
    r:SetScript("OnClick", function(self, mouse)
      local p = self.d
      if mouse == "RightButton" then TB.Hide(p.who); return end
      if IsShiftKeyDown() and p.items[1] then GL.InsertLink(select(2, GL.ItemInfo(p.items[1]))); return end
      GL.Whisper(p.who)
    end)
  end, function(r, p)
    r.d = p
    r.when:SetText(TB.Ago(p.t)); r.kind:SetText(p.kind); r.who:SetText(p.who .. (p.n > 1 and (" |cffb39e7dx" .. p.n .. "|r") or ""))
    r.msg:SetText(p.text)
    local id = p.items[1]
    local bits = {}
    if id then
      local ah = GL.AuctionPrice(id)
      if ah then bits[#bits + 1] = "AH " .. GL.Money(ah, true) end
      local maker = TB.CanCraft(id)
      if maker then bits[#bits + 1] = "|cff73e68c" .. maker .. " can make it|r" end
    end
    r.price:SetText(table.concat(bits, "  "))
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      if p.items[1] then GameTooltip:SetItemByID(p.items[1]); GameTooltip:AddLine(" ") end
      GameTooltip:AddLine(p.who, 1, 0.82, 0); GameTooltip:AddLine(p.text, 1, 1, 1, true)
      GameTooltip:AddLine("Click: whisper.  Shift-click: link the item.  Right-click: hide this player for an hour.", 0.7, 0.7, 0.7, true)
      GameTooltip:Show()
    end
  end)
  page.list:SetPoint("TOPLEFT", 0, -34)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOP", 0, -200); page.empty:SetWidth(600); page.empty:SetWordWrap(true)
  page.empty:SetText("Trade chat posts that sell or buy something show up here. Join the Trade channel in a city.")
end
function UI:RefreshTrade()
  local page = self.pages and self.pages.trade
  if not page or not page:IsShown() then return end
  for _, b in ipairs(page.kinds) do b:SetActive(b.kind == tstate.kind) end
  page.mine:SetActive(tstate.mine); page.on:Refresh(); page.alerts:Refresh()
  local rows = TB.List({ kind = tstate.kind, mine = tstate.mine })
  page.list:Set(rows, true)
  page.empty:SetShown(#rows == 0)
end
GL:On("TRADE_BOARD_CHANGED", function() if UI.current == "trade" then UI:RefreshTrade() end end)

-- ------------------------------------------------------------------ Cooldowns
function UI.BuildCooldowns(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Profession cooldowns")
  page.note = text(page, 11, C.muted); page.note:SetPoint("TOPLEFT", 230, -8); page.note:SetWidth(460)
  page.note:SetText("Noted when a character makes one, or its profession window shows it.")
  page.alerts = check(page, "Tell me when one is ready", "cdAlerts", function() end); page.alerts:SetWidth(200); page.alerts:SetPoint("TOPRIGHT", 0, -6)
  page.list = list(page, W, 30, 15, function(r)
    r.who = text(r, 12); r.who:SetPoint("LEFT", 10, 0); r.who:SetWidth(200)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 220, 0); r.name:SetWidth(420)
    r.left = text(r, 12, C.text, "RIGHT"); r.left:SetPoint("RIGHT", -12, 0); r.left:SetWidth(140)
  end, function(r, d)
    r.who:SetText(d.who); r.name:SetText(d.name .. (d.also and d.also > 0 and "  |cffb39e7d(shared with " .. d.also .. " more)|r" or "")); r.left:SetText(CD.Left(d.left))
  end)
  page.list:SetPoint("TOPLEFT", 0, -34)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOP", 0, -200); page.empty:SetWidth(600); page.empty:SetWordWrap(true)
  page.empty:SetText("No cooldowns yet. Use a transmute or Mooncloth, then open that profession window once.")
end
function UI:RefreshCooldowns()
  local page = self.pages and self.pages.cooldowns
  if not page or not page:IsShown() then return end
  page.alerts:Refresh()
  local rows = CD.Rows()
  page.list:Set(rows, true)
  page.empty:SetShown(#rows == 0)
end

-- ------------------------------------------------------------------ Camping
-- WoW Forever's camp objects: what each profession can build for a campsite, the skill it needs, what it does and what
-- it takes. The ones your skill already reaches are bright. (ForeverData.lua, from OneForAll; beta values.)
local camp = { mine = false }
function UI.BuildCamping(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Camping")
  page.sub = text(page, 11, C.muted); page.sub:SetPoint("TOPLEFT", 110, -8); page.sub:SetWidth(560)
  page.sub:SetText("What each profession can build for your campsite. Values are from WoW Forever's beta and may change.")
  page.mine = button(page, "", 150, 24, function() camp.mine = not camp.mine; UI:RefreshCamping() end)
  page.mine:SetPoint("TOPRIGHT", 0, -2)
  page.list = list(page, W, 44, 12, function(r)
    r.head = text(r, 13, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); r.head:SetPoint("LEFT", 6, -2); r.head:SetWidth(400)
    r.icon = icon(r, 26); r.icon:SetPoint("LEFT", 8, 0)
    r.name = text(r, 12); r.name:SetPoint("TOPLEFT", 42, -6); r.name:SetWidth(200)
    r.skill = text(r, 11, C.muted); r.skill:SetPoint("BOTTOMLEFT", 42, 6); r.skill:SetWidth(200)
    r.effect = text(r, 11, C.text); r.effect:SetPoint("TOPLEFT", 250, -5); r.effect:SetWidth(W - 260); r.effect:SetWordWrap(true)
    r.reag = text(r, 10, C.muted); r.reag:SetPoint("BOTTOMLEFT", 250, 5); r.reag:SetWidth(W - 260)
  end, function(r, d)
    local isHead = d.header ~= nil
    r.head:SetShown(isHead)
    for _, w in ipairs({ r.icon, r.icon.ring, r.name, r.skill, r.effect, r.reag }) do w:SetShown(not isHead) end
    if isHead then r.head:SetText(d.header); r.bg:SetAlpha(0.25); r.hi:Hide(); return end
    r.bg:SetAlpha(1)
    local it = d.item
    r.icon:SetTexture((it.id and GL.ItemIcon(it.id)) or it.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    r.icon:SetDesaturated(not d.can)
    r.name:SetText(it.name); r.name:SetTextColor(unpack(d.can and C.text or C.muted))
    r.skill:SetText(d.rank and ("%s %d  |cff%s(you: %d)|r"):format(d.prof, it.skill or 0, d.can and "73e68c" or "fab84d", d.rank)
      or ("%s %d"):format(d.prof, it.skill or 0))
    r.effect:SetText(it.effect or ""); r.reag:SetText(it.reagents and ("Takes: " .. it.reagents) or "")
    r.tip = it.id and function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetItemByID(it.id); GameTooltip:Show() end or nil
  end)
  page.list:SetPoint("TOPLEFT", 0, -34)
end
function UI:RefreshCamping()
  local page = self.pages and self.pages.camping
  if not page or not page:IsShown() then return end
  page.mine.label:SetText(camp.mine and "Show every profession" or "Only my professions")
  local ranks = {}
  for _, p in ipairs(GL.Chars and GL.Chars.Professions() or {}) do ranks[p.name] = p.rank end
  local rows = {}
  for _, g in ipairs(GL.CAMPING_PROFESSIONS or {}) do
    if not camp.mine or ranks[g.profession] then
      rows[#rows + 1] = { header = g.profession }
      for _, it in ipairs(g.items or {}) do
        local rank = ranks[g.profession]
        rows[#rows + 1] = { item = it, prof = g.profession, rank = rank, can = rank ~= nil and rank >= (it.skill or 0) }
      end
    end
  end
  page.list:Set(rows, true)
end

UI.AddPage("trade", "Trade board", "flips", UI.BuildTrade, function() UI:RefreshTrade() end)
UI.AddPage("cooldowns", "Cooldowns", "ledger", UI.BuildCooldowns, function() UI:RefreshCooldowns() end)
UI.AddPage("camping", "Camping", "gear", UI.BuildCamping, function() UI:RefreshCamping() end)
