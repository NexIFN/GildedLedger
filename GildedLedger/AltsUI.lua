-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Alts: every character you've logged in with, as an account table: one ruled line each, a total at the foot.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local C, box, text, icon, button, list = kit.C, kit.box, kit.text, kit.icon, kit.button, kit.list
local Chars = GL.Chars
local view = { sort = "level", desc = true }

local function ago(t)
  if not t then return "-" end
  local s = time() - t
  if s < 3600 then return ("%dm ago"):format(s / 60) end
  if s < 86400 then return ("%dh ago"):format(s / 3600) end
  return ("%dd ago"):format(s / 86400)
end

local COLS = { -- field, title, x, width, align
  { "name", "Character", 40, 230, "LEFT" }, { "gold", "Gold", 280, 110, "RIGHT" }, { "worth", "Materials", 396, 104, "RIGHT" },
  { "rest", "Rested", 506, 60, "RIGHT" }, { "bags", "Bags free", 572, 70, "RIGHT" }, { "profs", "Professions", 650, 120, "LEFT" },
  { "seen", "Last seen", 792, 64, "RIGHT" },
}

function UI.BuildAlts(page)
  local W = 908
  page.summary = text(page, 14, C.text); page.summary:SetPoint("TOPLEFT", 0, -4); page.summary:SetWidth(W)
  local head = box(page, W, 24, "card"); head:SetPoint("TOPLEFT", 0, -30)
  page.heads = {}
  for _, col in ipairs(COLS) do
    local field, title, x, w, align = unpack(col)
    local h = CreateFrame("Button", nil, head); h:SetSize(w, 22); h:SetPoint("LEFT", x, 0)
    h.fs = text(h, 11, C.muted, align); h.fs:SetAllPoints(); h.title = title
    h:SetScript("OnClick", function()
      if field == "profs" then return end
      if view.sort == field then view.desc = not view.desc else view.sort, view.desc = field, field ~= "name" end
      UI:RefreshAlts()
    end)
    page.heads[field] = h
  end
  page.list = list(page, W, 44, 10, function(r)
    r.icon = icon(r, 28); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); r.name:SetPoint("TOPLEFT", 40, -5); r.name:SetWidth(230)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("BOTTOMLEFT", 40, 6); r.sub:SetWidth(236)
    r.cells = {}
    for _, col in ipairs(COLS) do
      local field, _, x, w, align = unpack(col)
      if field ~= "name" and field ~= "profs" then
        local fs = text(r, 12, C.text, align); fs:SetPoint("LEFT", x, 0); fs:SetWidth(w); r.cells[field] = fs
      end
    end
    r.profs = {}
    for k = 1, 4 do
      local ic = r:CreateTexture(nil, "ARTWORK"); ic:SetSize(14, 14); ic:SetPoint("LEFT", 650 + (k - 1) * 34, 0)
      local v = text(r, 10, C.text); v:SetPoint("LEFT", ic, "RIGHT", 2, 0); v:SetWidth(18)
      r.profs[k] = { icon = ic, val = v }
    end
    r.forget = button(r, "x", 20, 20, function()
      if not r.key then return end
      if r.armed then Chars:Forget(r.key); r.armed = false; UI:RefreshAlts()
      else r.armed = true; r.forget.label:SetText("?"); C_Timer.After(3, function() r.armed = false; r.forget.label:SetText("x") end) end
    end)
    r.forget:SetPoint("RIGHT", -6, 0)
  end, function(r, d)
    local c = d.c
    r.key = d.key
    local color = RAID_CLASS_COLORS and c.classFile and RAID_CLASS_COLORS[c.classFile]
    local coords = CLASS_ICON_TCOORDS and c.classFile and CLASS_ICON_TCOORDS[c.classFile]
    if coords then
      r.icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles"); r.icon:SetTexCoord(unpack(coords))
    else
      r.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark"); r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    r.name:SetText((c.name or d.key) .. (d.me and "  |cffb39e7d(you)|r" or ""))
    if color then r.name:SetTextColor(color.r, color.g, color.b) else r.name:SetTextColor(unpack(C.gold)) end
    r.sub:SetText(("%d %s %s, %s"):format(c.level or 0, c.race or "", c.class or "", c.zone or "?"))
    r.cells.gold:SetText(GL.Money(c.gold or 0, true))
    r.cells.worth:SetText(d.worth and d.worth > 0 and ("~" .. GL.Money(d.worth, true)) or "|cffb39e7d-|r")
    r.cells.rest:SetText(d.rest and ((d.est and "~" or "") .. ("%d%%"):format(d.rest)) or "-")
    r.cells.rest:SetTextColor(unpack(d.rest and d.rest > 0 and { 0.45, 0.65, 1, 1 } or C.text))
    r.cells.bags:SetText(c.slots and ("%d / %d"):format(c.free or 0, c.slots) or "-")
    r.cells.seen:SetText(d.me and "|cff73e68cnow|r" or ago(c.seen))
    local profs = c.profs or {}
    for k, p in ipairs(r.profs) do
      local pr = profs[k]
      p.icon:SetShown(pr ~= nil); p.val:SetShown(pr ~= nil)
      if pr then p.icon:SetTexture(pr.icon or ("Interface\\Icons\\" .. (Chars.PROF_ICON[pr.name] or "INV_Misc_QuestionMark"))); p.val:SetText(tostring(pr.rank)) end
    end
    r.forget:SetShown(not d.me)
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(c.name or d.key, 1, 0.82, 0.3)
      for _, p in ipairs(profs) do GameTooltip:AddDoubleLine(p.name, ("%d / %d"):format(p.rank, p.max), 1, 1, 1, 1, 1, 1) end
      -- reputations and gear (Account.lua)
      local acc = GL.db.account and GL.db.account[d.key]
      if acc and acc.rep and #acc.rep > 0 then
        local reps = {}
        for _, r in ipairs(acc.rep) do if (r.st or 0) >= 5 or (r.v or 0) > 0 then reps[#reps + 1] = r end end
        table.sort(reps, function(a, b) if a.st ~= b.st then return a.st > b.st end return (a.v or 0) > (b.v or 0) end)
        if #reps > 0 then GameTooltip:AddLine(" "); GameTooltip:AddLine("Reputation", 1, 0.82, 0.3) end
        for i, r in ipairs(reps) do
          if i > 8 then GameTooltip:AddLine(("+%d more"):format(#reps - 8), 0.7, 0.7, 0.7); break end
          local st = GL.Account.STANDING[r.st] or "?"
          GameTooltip:AddDoubleLine(r.n, (r.m or 0) > 0 and r.st < 8 and ("%s  %d / %d"):format(st, r.v or 0, r.m) or st, 1, 1, 1, 0.8, 0.8, 0.8)
        end
      end
      if acc and acc.gear and next(acc.gear) then
        local n, lv = 0, 0
        for _, link in pairs(acc.gear) do
          local il = select(4, GL.ItemFull(tonumber(tostring(link):match("item:(%d+)")) or 0))
          if il then n, lv = n + 1, lv + il end
        end
        if n > 0 then GameTooltip:AddLine(" "); GameTooltip:AddDoubleLine("Average item level worn", ("%.1f"):format(lv / n), 1, 0.82, 0.3, 1, 1, 1) end
      end
      if not d.me then GameTooltip:AddLine("Click x twice to forget this character.", 0.7, 0.7, 0.7, true) end
      GameTooltip:Show()
    end
  end)
  page.list:SetPoint("TOPLEFT", 0, -58)
  -- the foot of the table
  local foot = box(page, W, 34, "card"); foot:SetPoint("TOPLEFT", 0, -502)
  local tl = text(foot, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); tl:SetPoint("LEFT", 40, 0); tl:SetText("Account total")
  page.totGold = text(foot, 13, C.text, "RIGHT"); page.totGold:SetPoint("LEFT", 280, 0); page.totGold:SetWidth(110)
  page.totWorth = text(foot, 13, C.text, "RIGHT"); page.totWorth:SetPoint("LEFT", 396, 0); page.totWorth:SetWidth(104)
  page.totAll = text(foot, 12, C.muted, "RIGHT"); page.totAll:SetPoint("RIGHT", -14, 0); page.totAll:SetWidth(300)
  page.note = text(page, 11, C.muted); page.note:SetPoint("TOPLEFT", 0, -542); page.note:SetWidth(W)
end

function UI:RefreshAlts()
  local page = self.pages and self.pages.alts
  if not page or not self.frame:IsShown() or not page:IsShown() then return end
  Chars:Update()
  local me = Chars.Key()
  local rows, gold, mats = {}, 0, 0
  for key, c in pairs(Chars:All()) do
    local worth = Chars.MaterialsWorth(key)
    local rest, est = Chars.RestedPercent(c, key == me)
    rows[#rows + 1] = { key = key, c = c, worth = worth, me = key == me, rest = rest, est = est }
    gold, mats = gold + (c.gold or 0), mats + (worth or 0)
  end
  local get = {
    name = function(d) return (d.c.name or ""):lower() end, gold = function(d) return d.c.gold or 0 end,
    worth = function(d) return d.worth or 0 end, rest = function(d) return d.rest or 0 end,
    bags = function(d) return d.c.free or 0 end, seen = function(d) return d.me and math.huge or (d.c.seen or 0) end,
    level = function(d) return d.c.level or 0 end,
  }
  local key = get[view.sort] or get.level
  table.sort(rows, function(a, b)
    local x, y = key(a), key(b)
    if x == y then return (a.c.name or "") < (b.c.name or "") end
    if view.desc then return x > y end
    return x < y
  end)
  for field, h in pairs(page.heads) do
    local on = field == view.sort
    h.fs:SetText(h.title .. (on and (view.desc and "  v" or "  ^") or ""))
    h.fs:SetTextColor(unpack(on and C.gold or C.muted))
  end
  page.list:Set(rows, true)
  page.summary:SetText(("%d character%s on your account"):format(#rows, #rows == 1 and "" or "s"))
  page.totGold:SetText(GL.Money(gold, true))
  page.totWorth:SetText("~" .. GL.Money(mats, true))
  page.totAll:SetText("together: ~" .. GL.Money(gold + mats, true))
  page.note:SetText("Materials: crafting materials in bags and bank, at today's prices. Rest for the others is estimated from when you last saw them.")
end

GL:On("CHARS_CHANGED", function() if UI.frame and UI.frame:IsShown() and UI.current == "alts" then UI:RefreshAlts() end end)
