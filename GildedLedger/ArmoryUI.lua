-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Gear > Armory: item sets, reputation rewards, cheap upgrades from the auction house.
local _, GL = ...
local UI = GL.UI
local kit = UI.kit
local C, text, icon, button, list = kit.C, kit.text, kit.icon, kit.button, kit.list
local AR = GL.Armory
local W = 908
local LW = 300
local st = { mode = "sets" }

local function qcol(q) local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]; return c and c.hex or "|cffffffff" end
local function iconOf(it) local i = it[5]; return type(i) == "number" and i or ("Interface\\Icons\\" .. tostring(i or "INV_Misc_QuestionMark")) end

function UI.BuildArmory(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Armory")
  page.modes = {}
  local x = 110
  for _, m in ipairs({ { "sets", "Item sets" }, { "reps", "Reputation" }, { "cheap", "Cheap upgrades" } }) do
    local b = button(page, m[2], 118, 24, function() st.mode = m[1]; UI:RefreshArmory() end)
    b:SetPoint("TOPLEFT", x, -2); x = x + 124; b.key = m[1]; page.modes[#page.modes + 1] = b
  end
  page.sum = text(page, 11, C.muted); page.sum:SetPoint("TOPLEFT", 488, -8); page.sum:SetWidth(W - 488)

  page.left = list(page, LW, 36, 13, function(r)
    r.head = text(r, 13, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); r.head:SetPoint("LEFT", 8, -2); r.head:SetWidth(LW - 16)
    r.name = text(r, 12); r.name:SetPoint("TOPLEFT", 10, -4); r.name:SetWidth(LW - 70)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("BOTTOMLEFT", 10, 4); r.sub:SetWidth(LW - 70)
    r.n = text(r, 11, C.text, "RIGHT"); r.n:SetPoint("RIGHT", -8, 0); r.n:SetWidth(60)
    r:SetScript("OnClick", function(self) if self.d.key then st[st.mode] = self.d.key; UI:RefreshArmory(true) end end)
  end, function(r, d)
    r.d = d
    local head = d.header ~= nil
    r.head:SetShown(head); r.name:SetShown(not head); r.sub:SetShown(not head); r.n:SetShown(not head)
    if head then r.head:SetText(d.header); r.bg:SetAlpha(0.25); r.hi:Hide(); return end
    r.bg:SetAlpha(1)
    r.name:SetText(d.name); r.name:SetTextColor(unpack(d.key == st[st.mode] and C.gold or C.text))
    r.sub:SetText(d.sub or ""); r.n:SetText(d.n or "")
    r.hi:SetShown(d.key == st[st.mode])
  end)
  page.left:SetPoint("TOPLEFT", 0, -34)

  local X, RW = LW + 12, W - LW - 12
  page.head = text(page, 15, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.head:SetPoint("TOPLEFT", X, -36); page.head:SetWidth(RW - 120)
  page.info = text(page, 11, C.text); page.info:SetPoint("TOPLEFT", X, -60); page.info:SetWidth(RW); page.info:SetWordWrap(true)
  page.go = button(page, "Quartermaster", 116, 22, function()
    if page.goPts and #page.goPts > 0 then GL.Collect.GoTo(page.goName or "the quartermaster", page.goPts, page.goName) end
  end)
  page.go:SetPoint("TOPRIGHT", 0, -34)
  page.items = list(page, RW, 32, 12, function(r)
    r.icon = icon(r, 22); r.icon:SetPoint("LEFT", 6, 0)
    r.name = text(r, 12); r.name:SetPoint("TOPLEFT", 36, -3); r.name:SetWidth(RW - 200)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("BOTTOMLEFT", 36, 3); r.sub:SetWidth(RW - 200)
    r.right = text(r, 11, C.text, "RIGHT"); r.right:SetPoint("RIGHT", -10, 0); r.right:SetWidth(150)
    r:SetScript("OnClick", function(self)
      local link = self.d and select(2, GL.ItemInfo(self.d.id))
      if IsShiftKeyDown() and link and ChatEdit_InsertLink then ChatEdit_InsertLink(link)
      elseif IsControlKeyDown() and link and DressUpItemLink then DressUpItemLink(link)
      elseif self.d and self.d.ah and kit.findInAH then kit.findInAH(GL.ItemName(self.d.id)) end
    end)
  end, function(r, d)
    r.d = d
    r.icon:SetTexture(d.icon or GL.ItemIcon(d.id))
    r.name:SetText(d.name); r.sub:SetText(d.sub or ""); r.right:SetText(d.right or "")
    r.tip = function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetItemByID(d.id)
      GameTooltip:AddLine("Shift-click: link.  Ctrl-click: try it on." .. (d.ah and "  Click: search the auction house." or ""), 0.7, 0.7, 0.7, true)
      GameTooltip:Show()
    end
  end)
  page.items:SetPoint("TOPLEFT", X, -112)
  page.empty = text(page, 12, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", X, -180); page.empty:SetWidth(RW); page.empty:SetWordWrap(true)
end

function UI:RefreshArmory(keep)
  local page = self.pages and self.pages.armory
  if not page or not page:IsShown() then return end
  for _, b in ipairs(page.modes) do b:SetActive(b.key == st.mode) end
  local left, items = {}, {}
  page.go:Hide(); page.empty:Hide(); page.left:Show(); page.info:Show()
  if st.mode == "sets" then
    local sets = AR.Sets()
    local g
    for _, s in ipairs(sets) do
      if s.set.g ~= g then g = s.set.g; left[#left + 1] = { header = AR.GROUP_NAME[g] or g } end
      left[#left + 1] = { key = s.set.id, name = s.set.n, sub = (s.set.sub or "") .. (s.set.var and ("  -  " .. s.set.var) or "") .. (s.set.lv and ("  -  level " .. s.set.lv) or ""),
        n = s.have > 0 and ("|cff73e68c%d|r / %d"):format(s.have, s.of) or ("%d pieces"):format(s.of), s = s }
    end
    local pick
    for _, l in ipairs(left) do if l.key and (l.key == st.sets or not pick) then pick = l; if l.key == st.sets then break end end end
    st.sets = pick and pick.key
    page.sum:SetText(("%d sets for your class."):format(#sets))
    if pick then
      local s = pick.s.set
      page.head:SetText(s.n)
      local bonus = {}
      for _, b in ipairs(s.b or {}) do bonus[#bonus + 1] = ("|cffe6c98c(%d)|r %s"):format(b[1], b[2]) end
      page.info:SetText(((s.arm and (s.arm .. ".  ") or "") .. (s.st == 2 and "|cfffab84dWhere some pieces come from isn't known yet.|r  " or ""))
        .. table.concat(bonus, "  "))
      local w = {}
      for slot = 1, 19 do local id = GetInventoryItemID and GetInventoryItemID("player", slot); if id then w[id] = true end end
      for _, it in ipairs(s.i or {}) do
        local have = AR.Has(it[1], w)
        items[#items + 1] = { id = it[1], name = qcol(it[4]) .. it[2] .. "|r", icon = iconOf(it), sub = table.concat(it[6] or {}, "; "),
          right = (have and "|cff73e68cyou have it|r  " or "") .. (it[3] or "") }
      end
    end
  elseif st.mode == "reps" then
    local reps = AR.Reps()
    for _, r in ipairs(reps) do
      left[#left + 1] = { key = r.rep.id, name = r.rep.n, sub = r.standing and (AR.STANDING[r.standing] or (r.standing <= 3 and "Unfriendly" or "Neutral")) or "not met yet",
        n = ("%d / %d"):format(r.can, #(r.rep.i or {})), r = r }
    end
    local pick
    for _, l in ipairs(left) do if l.key == st.reps then pick = l end end
    pick = pick or left[1]
    st.reps = pick and pick.key
    page.sum:SetText("What each reputation's quartermaster sells, and what your standing allows.")
    if pick then
      local f, my = pick.r.rep, pick.r.standing
      page.head:SetText(f.n)
      local names = {}
      for _, v in ipairs(f.v or {}) do names[#names + 1] = v[2] .. (v[6] and (" (" .. v[6] .. ")") or "") end
      page.info:SetText("Quartermasters: " .. (#names > 0 and table.concat(names, ", ") or "?"))
      page.goPts, page.goName = AR.Vendors(f), f.n .. " quartermaster"
      page.go:SetShown(#page.goPts > 0)
      local sorted = {}
      for _, it in ipairs(f.i or {}) do sorted[#sorted + 1] = it end
      table.sort(sorted, function(a, b) if (a[6] or 0) ~= (b[6] or 0) then return (a[6] or 0) < (b[6] or 0) end return a[2] < b[2] end)
      for _, it in ipairs(sorted) do
        local ok = my and my >= (it[6] or 4)
        items[#items + 1] = { id = it[1], name = qcol(it[4]) .. it[2] .. "|r", icon = iconOf(it),
          sub = (it[3] and (it[3] .. "  -  ") or "") .. (it[7] or ""),
          right = (ok and "|cff73e68c%s|r" or "|cffb39e7d%s|r"):format(AR.STANDING[it[6] or 4] or "?") }
      end
    end
  else
    page.left:Hide(); page.info:Hide()
    local cheap = AR.Cheap(60)
    local role = GL.Upgrades.Role()
    page.head:SetText("Cheap upgrades on the auction house")
    page.sum:SetText(("Bind on Equip gear for your level that beats what you wear, for %s; most gain per gold first."):format(role and role[1] or "you"))
    for _, c in ipairs(cheap) do
      local name, _, q = GL.ItemInfo(c.id)
      items[#items + 1] = { id = c.id, ah = true, name = qcol(q) .. (name or GL.ItemName(c.id)) .. "|r",
        sub = ("needs level %d"):format(c.req), right = ("|cff73e68c+%d%%|r  %s"):format(c.pct, GL.Money(c.price, true)) }
    end
    page.empty:SetShown(#items == 0)
    page.empty:SetText("Nothing yet: scan the auction house, and the Bind on Equip gear for your level that beats yours shows here.")
  end
  page.left:Set(left, keep)
  page.items:Set(items, keep)
  page.items:ClearAllPoints()
  page.items:SetPoint("TOPLEFT", st.mode == "cheap" and 0 or LW + 12, st.mode == "cheap" and -60 or -112)
  page.head:ClearAllPoints(); page.head:SetPoint("TOPLEFT", st.mode == "cheap" and 0 or LW + 12, -36)
end

UI.AddPage("armory", "Armory", "gear", UI.BuildArmory, function(keep) UI:RefreshArmory(keep) end)
local armoryPending -- one redraw per burst of arriving items, whichever list is open
GL:On("ITEM_LOADED", function()
  if UI.current ~= "armory" or armoryPending then return end
  armoryPending = true
  C_Timer.After(0.5, function() armoryPending = false; if UI.current == "armory" and UI.frame and UI.frame:IsShown() then UI:RefreshArmory(true) end end)
end)
