-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Settings: one window for everything that can be adjusted.
local _, GL = ...
local UI, Art = GL.UI, GL.Art
local kit = UI.kit
local C, box, text, button, input, check = kit.C, kit.box, kit.text, kit.button, kit.input, kit.check

local function build()
  local main = UI.frame
  local shade = CreateFrame("Frame", nil, main)
  shade:SetPoint("TOPLEFT", 1, -55); shade:SetPoint("BOTTOMRIGHT", -1, 1)
  shade:SetFrameLevel(main:GetFrameLevel() + 40); shade:EnableMouse(true); shade:EnableMouseWheel(true)
  shade:SetScript("OnMouseWheel", function() end)
  local dim = shade:CreateTexture(nil, "BACKGROUND"); dim:SetAllPoints(); dim:SetColorTexture(0, 0, 0, 0.7)
  local p = box(shade, 640, 640, "window"); p:SetPoint("CENTER")
  local title = text(p, 20, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); title:SetPoint("TOPLEFT", 24, -16); title:SetText("Settings")
  local done = button(p, "Done", 70, 26, function() shade:Hide() end); done:SetPoint("TOPRIGHT", -20, -16)
  local function heading(label, y)
    local h = text(p, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); h:SetPoint("TOPLEFT", 24, y); h:SetText(label)
  end
  p.checks = {}
  local function tick(label, key, y, after, x, w)
    local c = check(p, label, key, function() if after then after() end; GL:Fire("DATA_CHANGED") end)
    c:SetWidth(w or 420); c:SetPoint("TOPLEFT", x or 28, y); p.checks[#p.checks + 1] = c
  end
  local function number(label, y, get, set, width)
    local l = text(p, 11, C.muted); l:SetPoint("TOPLEFT", 28, y); l:SetText(label)
    local e = input(p, width or 70, "", function(v) local n = tonumber(v); if n then set(n); GL.Flips:Dirty(); GL.Disenchant.dirty = true end end, true)
    e:SetPoint("TOPLEFT", 330, y + 6); e.get = get
    p.numbers = p.numbers or {}
    p.numbers[#p.numbers + 1] = e
  end
  heading("Auction house", -54)
  tick("Alert me about big deals after a scan", "alerts", -78)
  number("Alert when a deal makes at least (gold)", -106, function() return math.floor((GL.settings.alertProfit or 10000) / 10000) end,
    function(n) GL.settings.alertProfit = n * 10000 end)
  number("Hide deals making less than (silver)", -134, function() return math.floor(GL.settings.minProfit / 100) end,
    function(n) GL.settings.minProfit = n * 100 end)
  number("Items checked in detail by a page-by-page scan", -162, function() return GL.settings.maxDeep end,
    function(n) GL.settings.maxDeep = math.max(20, math.min(n, 2000)) end)
  -- (2.43.0: the old 5% / 15% cut switch is gone: 5% at your faction's house, and Blackwater's 15% by itself at the
  -- goblin auctioneers in Gadgetzan, Booty Bay and Everlook.) In its place: where the Sell page prices a post.
  local SELLP = { wall = { "Under the wall", "cheapest", "1c under the big stack, not stragglers" },
                  cheapest = { "Under cheapest", "wall", "1c under the cheapest, always" } }
  p.SELLP = SELLP
  local sl = text(p, 11, C.muted); sl:SetPoint("TOPLEFT", 28, -190); sl:SetText("Sell page prices")
  p.sellPrice = button(p, "", 110, 24, function()
    GL.settings.sellPrice = SELLP[GL.settings.sellPrice or "wall"][2]; UI:RefreshSettings()
  end)
  p.sellPrice:SetPoint("TOPLEFT", 330, -184)
  p.sellNote = text(p, 10, C.muted); p.sellNote:SetPoint("TOPLEFT", 450, -190); p.sellNote:SetWidth(200)
  -- where auction prices come from
  local PRICES = { auto = { "Auto", "tsm", "My scan if under 30 min old, else an addon" },
                   tsm = { "Addons", "scan", "TSM or Auctionator when they have one" },
                   scan = { "My scans", "auto", "Only my own scans" } }
  local pl = text(p, 11, C.muted); pl:SetPoint("TOPLEFT", 28, -216); pl:SetText("Auction prices from")
  p.prices = button(p, "", 90, 24, function()
    GL.settings.prices = PRICES[GL.settings.prices or "auto"][2]
    GL.TSM:Forget(); GL.Flips:Dirty(); GL.Disenchant.dirty = true; UI:RefreshSettings(); GL:Fire("DATA_CHANGED")
  end)
  p.prices:SetPoint("TOPLEFT", 330, -210)
  p.pricesNote = text(p, 10, C.muted); p.pricesNote:SetPoint("TOPLEFT", 430, -216); p.pricesNote:SetWidth(200)
  p.PRICES = PRICES
  -- how much time per frame the addon's background work may take
  local PERF = { smooth = { "Smooth", "balanced", "Least lag; scans and lists take longer" },
                 balanced = { "Balanced", "fast", "A little work every frame" },
                 fast = { "Fast", "smooth", "Quickest results; can cost frames" } }
  local wl = text(p, 11, C.muted); wl:SetPoint("TOPLEFT", 28, -242); wl:SetText("Background work")
  p.perf = button(p, "", 90, 24, function()
    GL.settings.perf = PERF[GL.settings.perf or "balanced"][2]
    UI:RefreshSettings()
  end)
  p.perf:SetPoint("TOPLEFT", 330, -236)
  p.perfNote = text(p, 10, C.muted); p.perfNote:SetPoint("TOPLEFT", 430, -242); p.perfNote:SetWidth(200)
  p.PERF = PERF
  number("Window size (percent, 60 to 140)", -270, function() return math.floor((GL.settings.scale or 1) * 100 + 0.5) end,
    function(n) if n >= 60 and n <= 140 then UI.SetScale(n) end end)

  heading("Look and feel", -300)
  tick("Show Gilded Ledger prices in item tooltips", "tooltips", -324)
  tick("Window sounds", "sound", -346)
  tick("Theme effects (snow, embers, bubbles, hearts, leaves)", "effects", -368, function() Art.Apply() end)
  p.minimap = button(p, "", 170, 24, function() UI:ToggleMinimap(); UI:RefreshSettings() end)
  p.minimap:SetPoint("TOPLEFT", 28, -394)
  local themes = button(p, "Themes...", 100, 24, function() shade:Hide(); UI:ToggleThemes() end)
  themes:SetPoint("TOPLEFT", 206, -394)
  local xp = button(p, "Experience bar...", 140, 24, function() shade:Hide(); UI:ToggleXP() end)
  xp:SetPoint("TOPLEFT", 314, -394)
  local boxes = button(p, "Lockboxes", 90, 24, function() GL.Actions.Pick:Toggle() end)
  boxes:SetPoint("TOPLEFT", 462, -394)
  local de = button(p, "Disenchant bags", 120, 24, function() GL.Actions.Disenchant:Toggle() end)
  de:SetPoint("TOPLEFT", 28, -422)

  -- what happens when a lockbox or something to disenchant lands in your bags
  local A = GL.Actions
  p.pickMode = button(p, "", 220, 24, function() A.CycleMode("pick"); UI:RefreshSettings() end)
  p.pickMode:SetPoint("TOPLEFT", 158, -422)
  p.deMode = button(p, "", 230, 24, function() A.CycleMode("de"); UI:RefreshSettings() end)
  p.deMode:SetPoint("TOPLEFT", 384, -422)
  for _, b in ipairs({ p.pickMode, p.deMode }) do
    b:HookScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine("When new work lands in your bags", 1, 0.82, 0.3)
      GameTooltip:AddLine("Small button: a button with the count shows up - click it when you're ready. Open the window: the window opens by itself. Nothing: open it yourself.", 1, 1, 1, true)
      GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
  end
  heading("Travel and gear hunts", -452)
  local function huntsChanged() if GL.Arrow then GL.Arrow:Refresh() end end
  tick("Show the arrow to the gear I'm hunting", "arrow", -474, huntsChanged)
  tick("Put a pin on the world map for each step", "mapPin", -496, function() if not GL.settings.mapPin then GL.Nav.Unpin() end; huntsChanged() end)
  tick("Use TomTom's arrow instead of mine (when TomTom is installed)", "tomtom", -518, function() GL.Nav.Unpin(); huntsChanged() end)
  tick("Flight timer: time left while flying, and flight times on the flight map", "flightTimer", -540)
  heading("Crafting and gathering", -568)
  tick("Buy materials for bad luck (9 runs in 10)", "levelSafe", -592, function() if UI.RefreshLevel then UI:RefreshLevel() end end, 28, 296)
  tick("Countdown while crafting several", "craftTimer", -592, nil, 330, 290)
  tick("Skill a herb or ore node needs, on its tooltip", "nodeTips", -614, nil, 28, 420)
  -- help sits by the title, where there's room
  local diag = button(p, "Run diagnostics", 130, 26, function() GL.Diag:Run() end); diag:SetPoint("TOPRIGHT", -100, -16)
  local helpers = button(p, "Helpers...", 100, 26, function() UI:ToggleHelpers() end); helpers:SetPoint("TOPRIGHT", -240, -16)
  diag:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine("A report to copy if something goes wrong.", 1, 1, 1, true); GameTooltip:Show()
  end)
  diag:HookScript("OnLeave", function() GameTooltip:Hide() end)
  p.shade = shade
  UI.settingsPanel = p
  return p
end

function UI:RefreshSettings()
  local p = self.settingsPanel
  if not p then return end
  for _, c in ipairs(p.checks) do c:Refresh() end
  for _, e in ipairs(p.numbers) do e:SetText(tostring(e.get())) end
  local sp = p.SELLP[GL.settings.sellPrice or "wall"] or p.SELLP.wall
  p.sellPrice.label:SetText(sp[1]); p.sellNote:SetText(sp[3])
  local pf = p.PERF[GL.settings.perf or "balanced"]
  p.perf.label:SetText(pf[1]); p.perfNote:SetText(pf[3])
  local pr = p.PRICES[GL.settings.prices or "auto"]
  p.prices.label:SetText(pr[1])
  p.pricesNote:SetText(GL.OutsideAvailable() and pr[3] or "No TSM or Auctionator: my scans only")
  p.minimap.label:SetText(GL.settings.minimapHide and "Show minimap button" or "Hide minimap button")
  local A = GL.Actions
  p.pickMode.label:SetText("New lockbox: " .. A.MODES[A.Mode("pick")][1])
  p.deMode.label:SetText("To disenchant: " .. A.MODES[A.Mode("de")][1])
end

function UI:ToggleSettings()
  local p = self.settingsPanel or build()
  if p.shade:IsShown() and p.opened then p.shade:Hide() return end
  p.opened = true
  if GL.Buy.panel then GL.Buy:Close() end
  if self.themePanel then self.themePanel.shade:Hide() end
  p.shade:Show()
  self:RefreshSettings()
end
