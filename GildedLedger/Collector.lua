-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Minimap button collector: the minimap buttons of other addons move into one bar that opens from a small floating
-- button you can put anywhere. Switching it off puts every button back where it was. Blizzard's own minimap parts and
-- map pins are left alone. Right-click the button for Gilded Ledger.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local Q = GL.QoL
local MC = { held = {} }
GL.Collector = MC

local SKIP_WORDS = { "Pin", "Questie", "HandyNotes", "GatherMate", "TomTom", "Arrow", "Ping", "Blip", "Node", "Icon%d+$" }
local SKIP_START = { "MiniMap", "Minimap", "GameTimeFrame", "TimeManager", "QueueStatus", "GarrisonLandingPage",
  "ExpansionLandingPage", "LFGMinimap", "BattlefieldMinimap", "AddonCompartment", "GildedLedger" }
local PER_ROW, SLOT = 8, 34

local probe = CreateFrame("Frame")
local realSetPoint, realClear, realParent = probe.SetPoint, probe.ClearAllPoints, probe.SetParent
local function noop() end

function MC.Candidate(f)
  if type(f) ~= "table" or MC.held[f] or f == MC.button or f == MC.bar then return false end
  if f.IsForbidden and f:IsForbidden() then return false end
  local name = f.GetName and f:GetName()
  if type(name) ~= "string" or name == "" then return false end
  if GL.db.collectorKeep and GL.db.collectorKeep[name] then return false end
  if name:find("^LibDBIcon10_") then return name ~= "LibDBIcon10_GildedLedger" end
  -- a "Minimap..." name is Blizzard's only when the game itself made it
  local addonNamed = (name:find("^Minimap") or name:find("^MiniMap")) and issecurevariable and not issecurevariable(name)
  for _, p in ipairs(SKIP_START) do
    if name:sub(1, #p) == p and not (addonNamed and (p == "Minimap" or p == "MiniMap")) then return false end
  end
  for _, w in ipairs(SKIP_WORDS) do if name:find(w) then return false end end
  local clickable = (f.IsObjectType and f:IsObjectType("Button")) or (f.HasScript and f:HasScript("OnMouseUp") and f:GetScript("OnMouseUp"))
  if not clickable then return false end
  local w, h = f:GetWidth() or 0, f:GetHeight() or 0
  return w >= 18 and w <= 48 and h >= 18 and h <= 48 and math.abs(w - h) <= 10
end

local function take(f)
  local s = { parent = f:GetParent(), scale = f:GetScale(), points = {}, alpha = f.GetAlpha and f:GetAlpha() or 1 }
  for i = 1, (f:GetNumPoints() or 0) do s.points[i] = { f:GetPoint(i) } end
  local fixed = f.HasFixedFrameStrata or f.IsFrameStrataFixed -- (WoW Forever's name for it first)
  if fixed and f.SetFixedFrameStrata then s.fixed = fixed(f); f:SetFixedFrameStrata(false) end
  MC.held[f] = s
  -- its own addon mustn't pull it back to the minimap while it sits in the bar
  f.SetPoint, f.ClearAllPoints, f.SetParent = noop, noop, noop
  realParent(f, MC.bar)
  f:SetFrameStrata("MEDIUM"); f:SetFrameLevel(MC.bar:GetFrameLevel() + 5)
  f:SetAlpha(1)
  local size = math.max(f:GetWidth() or 31, f:GetHeight() or 31)
  f:SetScale(size > 0 and math.min(1, 31 / size) or 1)
end
local function giveBack(f)
  local s = MC.held[f]
  if not s then return end
  MC.held[f] = nil
  f.SetPoint, f.ClearAllPoints, f.SetParent = nil, nil, nil
  f:SetParent(s.parent or Minimap)
  f:SetScale(s.scale or 1); f:SetAlpha(s.alpha or 1)
  if s.fixed then f:SetFixedFrameStrata(true) end
  f:ClearAllPoints()
  for _, p in ipairs(s.points) do pcall(f.SetPoint, f, unpack(p)) end
end

function MC.Layout()
  local bar = MC.bar
  if not bar then return end
  local list = {}
  for f in pairs(MC.held) do if f:IsShown() then list[#list + 1] = f end end
  table.sort(list, function(a, b) return (a:GetName() or "") < (b:GetName() or "") end)
  local n = #list
  local cols, rows = math.max(1, math.min(PER_ROW, n)), math.max(1, math.ceil(n / PER_ROW))
  bar:SetSize(cols * SLOT + 12, rows * SLOT + 8)
  bar.empty:SetShown(n == 0)
  if n == 0 then bar:SetSize(230, 40) end
  realClear(bar)
  local x = MC.button:GetCenter()
  local left = x and UIParent:GetWidth() and x > UIParent:GetWidth() / 2
  if left then realSetPoint(bar, "TOPRIGHT", MC.button, "TOPLEFT", -4, 0) else realSetPoint(bar, "TOPLEFT", MC.button, "TOPRIGHT", 4, 0) end
  for i, f in ipairs(list) do
    local col, row = (i - 1) % PER_ROW, math.floor((i - 1) / PER_ROW)
    local sc = f:GetScale() or 1
    realClear(f)
    realSetPoint(f, "CENTER", bar, "TOPLEFT", (6 + col * SLOT + SLOT / 2) / sc, -(4 + row * SLOT + SLOT / 2) / sc)
  end
  MC.count = n
end

-- children of a frame; a minimap with thousands of map pins could be too many to unpack
local function children(parent)
  local ok, list = pcall(function() return { parent:GetChildren() } end)
  return ok and list or {}
end
function MC.Scan()
  if not (Q.Get("qCollector") and MC.bar) then return end
  local found = false
  for _, parent in ipairs({ rawget(_G, "Minimap"), rawget(_G, "MinimapBackdrop"), rawget(_G, "MinimapCluster") }) do
    if type(parent) == "table" and parent.GetChildren then
      for _, f in ipairs(children(parent)) do if MC.Candidate(f) then take(f); found = true end end
    end
  end
  local ldb = LibStub and LibStub("LibDBIcon-1.0", true)
  if ldb and type(ldb.objects) == "table" then
    for _, f in pairs(ldb.objects) do if MC.Candidate(f) then take(f); found = true end end
  end
  if found then MC.Layout() end
end

local function build()
  if MC.button then return end
  local b = CreateFrame("Button", "GildedLedgerCollector", UIParent)
  b:SetSize(30, 30); b:SetFrameStrata("MEDIUM"); b:SetMovable(true); b:SetClampedToScreen(true)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp"); b:RegisterForDrag("LeftButton")
  local ring = b:CreateTexture(nil, "OVERLAY"); ring:SetSize(52, 52); ring:SetPoint("TOPLEFT")
  ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  local icon = b:CreateTexture(nil, "ARTWORK"); icon:SetSize(18, 18); icon:SetPoint("CENTER", -1, 1)
  icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_10")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local bar = CreateFrame("Frame", "GildedLedgerCollectorBar", UIParent, "BackdropTemplate")
  bar:SetFrameStrata("MEDIUM"); bar:SetFrameLevel(2); bar:SetClampedToScreen(true); bar:EnableMouse(true); bar:Hide()
  if bar.SetBackdrop then
    bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    bar:SetBackdropColor(0.06, 0.05, 0.04, 0.92); bar:SetBackdropBorderColor(0.8, 0.65, 0.3, 1)
  end
  bar.empty = bar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); bar.empty:SetPoint("CENTER")
  bar.empty:SetText("No minimap buttons of other addons found.")
  MC.button, MC.bar = b, bar
  b:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then GL.UI:Toggle(); return end
    if bar:IsShown() then bar:Hide() else MC.Scan(); MC.Layout(); bar:Show() end
  end)
  b:SetScript("OnDragStart", function(self) bar:Hide(); self:StartMoving() end)
  b:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    GL.db.collectorPos = { p, rp, x, y }
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Minimap buttons", 1, 0.82, 0)
    GameTooltip:AddLine("Left-click: show or hide them", 1, 1, 1)
    GameTooltip:AddLine("Right-click: Gilded Ledger", 1, 1, 1)
    GameTooltip:AddLine("Drag to move", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  local pos = GL.db.collectorPos
  if pos then b:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else b:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -240, -40) end
end

function MC.Apply()
  if Q.Get("qCollector") then
    build()
    MC.button:Show()
    MC.Scan()
  else
    if MC.bar then MC.bar:Hide() end
    if MC.button then MC.button:Hide() end
    local all = {}
    for f in pairs(MC.held) do all[#all + 1] = f end
    for _, f in ipairs(all) do giveBack(f) end
  end
end
Q.OnChange("qCollector", MC.Apply)
GL:On("READY", function()
  C_Timer.After(1, MC.Apply)
  C_Timer.After(6, MC.Scan)
  C_Timer.After(15, MC.Scan) -- other addons make their buttons at different times
end)
local pending
GL:On("ADDON_LOADED_ANY", function()
  if not Q.Get("qCollector") or pending then return end
  pending = true
  C_Timer.After(2, function() pending = false; MC.Scan() end)
end)
