-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- World > Mounts: your riding and what the next step costs, then every mount by kind - owned ones ticked, the ones you
-- can get now in green - with where to get it. Click a row to see the mount (2.50.0) and where to get it.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, MT = GL.UI, GL.Mounts
local kit = UI.kit
local C, text, button = kit.C, kit.text, kit.button
local view = { cat = "racial", all = false }
local LW = 590 -- the list; the picture panel takes the rest
MT.view = view

function UI.BuildMounts(page)
  page.head = UI.WorldHead(page, "Ability_Mount_RidingHorse", "Mounts")
  page.lines = {}
  for i = 1, 2 do -- (the count is in the heading)
    page.lines[i] = text(page, i == 1 and 13 or 11, i == 1 and C.text or C.muted); page.lines[i]:SetPoint("TOPLEFT", 2, -68 - (i - 1) * 19)
    page.lines[i]:SetWidth(620)
  end
  page.trainer = button(page, "Arrow to my riding trainer", 210, 26, function() MT.GoTrainer() end)
  page.trainer:SetPoint("TOPRIGHT", page, "TOPLEFT", 908 - 156, -62)
  page.side = button(page, "", 150, 26, function() view.all = not view.all; UI:RefreshMounts() end)
  page.side:SetPoint("TOPRIGHT", page, "TOPLEFT", 908, -62)
  page.tabs = {}
  local x = 0
  for _, c in ipairs(GL.MOUNT_CATS) do
    local w = math.max(76, #c[2] * 7 + 44)
    local b = button(page, c[2], w, 24, function() view.cat = c[1]; UI:RefreshMounts() end)
    b:SetPoint("TOPLEFT", x, -114); x = x + w + 4
    page.tabs[c[1]] = b
  end
  page.list = kit.list(page, LW, 34, 11, function(r)
    r.tick = text(r, 14, C.green); r.tick:SetPoint("TOPLEFT", 6, -6); r.tick:SetWidth(18)
    r.sel = kit.tex(r, C.gold, "OVERLAY"); r.sel:SetPoint("TOPLEFT"); r.sel:SetPoint("BOTTOMLEFT"); r.sel:SetWidth(3)
    r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(26, 26); r.icon:SetPoint("LEFT", 24, 0)
    if r.icon.SetTexCoord then r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    r.name = text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 56, -4); r.name:SetWidth(300)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("TOPLEFT", 56, -19); r.sub:SetWidth(330)
    r.cost = text(r, 12, C.gold, "RIGHT"); r.cost:SetPoint("TOPRIGHT", -10, -4); r.cost:SetWidth(180)
    r.state = text(r, 10, C.muted, "RIGHT"); r.state:SetPoint("TOPRIGHT", -10, -19); r.state:SetWidth(180)
    r:SetScript("OnClick", function(self) if self.s then view.sel = self.s.m; UI:RefreshMounts() end end)
    r:HookScript("OnEnter", function(self)
      local s = self.s
      if not s then return end
      local m = s.m
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(m.n, 1, 0.82, 0.3)
      local where = MT.Where(m)
      if where then GameTooltip:AddLine(where, 1, 1, 1, true) end
      if m.need then GameTooltip:AddLine("Needs: " .. m.need, 0.9, 0.85, 0.7, true) end
      if m.cat == "racial" and m.race and m.race ~= MT.Race() then GameTooltip:AddLine(GL.MOUNT_OTHER_RACE, 1, 0.7, 0.3, true) end
      if m.note then GameTooltip:AddLine(m.note, 0.7, 0.7, 0.7, true) end
      GameTooltip:AddLine("Click: see it.", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    r:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end, function(r, s)
    local m = s.m
    r.s = s
    r.tick:SetText(s.owned and "+" or s.ready and ">" or "")
    r.tick:SetTextColor(unpack(s.owned and C.green or C.gold))
    r.name:SetText(m.n)
    local look = MT.Look(m)
    r.icon:SetTexture(look and look.icon or "Interface\\Icons\\Ability_Mount_RidingHorse")
    if r.icon.SetDesaturated then r.icon:SetDesaturated(not s.owned and not s.ready) end
    r.sel:SetShown(view.sel == m)
    r.name:SetTextColor(unpack(s.owned and C.muted or s.ready and C.green or (m.cat == "later" and C.muted) or C.text))
    local sub = MT.Where(m) or ""
    if m.need then sub = (sub ~= "" and (sub .. "  -  ") or "") .. m.need end
    if sub == "" then sub = m.note or "" end
    r.sub:SetText(sub)
    r.cost:SetText(MT.CostText(m, s))
    r.state:SetText(s.owned and "|cff73e68cyou have it|r" or s.ready and "|cff73e68cyou can get it now|r"
      or s.why and ("|cfffab84d" .. s.why .. "|r") or (s.points and "click for the arrow" or ""))
  end)
  page.list:SetPoint("TOPLEFT", 0, -146)
  page.empty = text(page, 13, C.muted, "CENTER"); page.empty:SetPoint("TOPLEFT", 0, -240); page.empty:SetWidth(LW)
  UI.BuildMountView(page)
end

-- the picture: the mount's model, turning slowly (drag to turn it yourself), its name, the game's description,
-- where to get it and the arrow
function UI.BuildMountView(page)
  local X, W = LW + 12, 908 - LW - 12
  local v = kit.box(page, W, 404, "panel"); v:SetPoint("TOPLEFT", X, -146)
  page.view = v
  local stage = kit.box(v, W - 16, 210, "field"); stage:SetPoint("TOP", 0, -8)
  local model = CreateFrame("PlayerModel", nil, stage); model:SetPoint("TOPLEFT", 4, -4); model:SetPoint("BOTTOMRIGHT", -4, 4)
  page.model = model
  page.noPic = stage:CreateTexture(nil, "ARTWORK"); page.noPic:SetSize(64, 64); page.noPic:SetPoint("CENTER", 0, 10)
  page.noPicText = text(stage, 11, C.muted, "CENTER"); page.noPicText:SetPoint("TOP", page.noPic, "BOTTOM", 0, -8); page.noPicText:SetWidth(W - 60)
  if page.noPicText.SetWordWrap then page.noPicText:SetWordWrap(true) end
  -- turning: slowly by itself, or with the mouse
  local facing, drag = 0.6, nil
  model:EnableMouse(true)
  model:SetScript("OnMouseDown", function() drag = GetCursorPosition and select(1, GetCursorPosition()) end)
  model:SetScript("OnMouseUp", function() drag = nil end)
  model:SetScript("OnUpdate", function(self, el)
    if drag and GetCursorPosition then
      local x = GetCursorPosition()
      facing = facing + (x - drag) * 0.012; drag = x
    else
      facing = facing + (el or 0) * 0.45
    end
    if self.SetRotation then self:SetRotation(facing) end
  end)
  page.vName = text(v, 15, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.vName:SetPoint("TOPLEFT", 12, -226); page.vName:SetWidth(W - 24)
  page.vState = text(v, 11, C.muted); page.vState:SetPoint("TOPLEFT", 12, -248); page.vState:SetWidth(W - 24)
  page.vText = text(v, 11, C.text); page.vText:SetPoint("TOPLEFT", 12, -268); page.vText:SetWidth(W - 24)
  if page.vText.SetWordWrap then page.vText:SetWordWrap(true) end
  page.vGo = button(v, "Show me the way", 150, 24, function() if view.sel then MT.GoTo(view.sel) end end)
  page.vGo:SetPoint("BOTTOMLEFT", 12, 10)
  page.vHint = text(v, 10, C.muted, "RIGHT"); page.vHint:SetPoint("BOTTOMRIGHT", -12, 16); page.vHint:SetWidth(W - 180)
  page.vHint:SetText("drag the picture to turn it")
end

function UI:ShowMount(page, m)
  local look = MT.Look(m)
  local model = page.model
  local pic = look and look.display and look.display ~= 0
  if pic and model.SetDisplayInfo then
    model:Show()
    if model.ClearModel then model:ClearModel() end
    pcall(model.SetDisplayInfo, model, look.display)
    if model.SetCamDistanceScale then model:SetCamDistanceScale(1.1) end
    if model.SetPortraitZoom then model:SetPortraitZoom(0) end
  else
    model:Hide()
  end
  page.noPic:SetShown(not pic); page.noPicText:SetShown(not pic)
  page.noPic:SetTexture(look and look.icon or "Interface\\Icons\\Ability_Mount_RidingHorse")
  page.noPicText:SetText(not m and "" or MT.Looks() and next(MT.Looks()) and "The game's mount journal has no picture for this one."
    or "No picture: this game version doesn't share its mount journal with addons.")
  page.vHint:SetShown(pic and true or false)
  if not m then
    page.vName:SetText(""); page.vState:SetText(""); page.vText:SetText(""); page.vGo:Hide()
    return
  end
  local s = MT.State(m)
  page.vName:SetText(m.n)
  page.vState:SetText(s.owned and "|cff73e68cYou have it|r" or s.ready and "|cff73e68cYou can get it now|r"
    or s.why and ("|cfffab84d" .. s.why .. "|r") or "")
  local lines = {}
  local where = MT.Where(m)
  if where then lines[#lines + 1] = where end
  if m.need then lines[#lines + 1] = "Needs: " .. m.need end
  local cost = MT.CostText(m, s)
  if cost and cost ~= "" then lines[#lines + 1] = "Cost: " .. cost end
  if m.note then lines[#lines + 1] = "|cffb3b3b3" .. m.note .. "|r" end
  if look and type(look.text) == "string" and look.text ~= "" then lines[#lines + 1] = "|cffb3b3b3\"" .. look.text .. "\"|r" end
  page.vText:SetText(table.concat(lines, "\n"))
  page.vGo:SetShown(MT.Points(m) ~= nil)
end

function UI:RefreshMounts()
  local page = self.pages and self.pages.mounts
  if not page or not page.list then return end
  MT.cache = nil
  local lines = MT.Summary()
  for i, fs in ipairs(page.lines) do fs:SetText(lines[i] or "") end
  page.side.label:SetText(view.all and "Showing both factions" or "Showing my faction")
  local got, all, now = 0, 0, 0
  for _, c in ipairs(GL.MOUNT_CATS) do
    local have, n = 0, 0
    for _, s in ipairs(MT.List(c[1], view.all)) do n = n + 1; if s.owned then have = have + 1 elseif s.ready then now = now + 1 end end
    local b = page.tabs[c[1]]
    b:SetActive(c[1] == view.cat); b.label:SetText(("%s %d/%d"):format(c[2], have, n))
    if c[1] ~= "later" then got, all = got + have, all + n end
  end
  page.head:Set(now > 0 and ("You can get %d more right now. Mounts are account-wide; there's no flying."):format(now) or "Mounts are account-wide; there's no flying.",
    ("%d of %d mounts"):format(got, all), all > 0 and got / all or 0)
  local list = MT.List(view.cat, view.all)
  -- keep the picked mount while it's on this list, otherwise show the first
  local found = false
  for _, s in ipairs(list) do if s.m == view.sel then found = true end end
  if not found then view.sel = list[1] and list[1].m end
  page.list:Set(list, true)
  self:ShowMount(page, view.sel)
  page.empty:SetText(#list == 0 and "Nothing here for your character." or "")
end

UI.AddPage("mounts", "Mounts", "world", UI.BuildMounts, function() UI:RefreshMounts() end)
