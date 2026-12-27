-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- A glow on items in your bags worth noticing: quest items (gold) and gathering tools (green: mining pick,
-- skinning knife, fishing pole...). Works on Blizzard's bags, separate or combined.
local _, GL = ...
local BG = {}
GL.BagGlow = BG
GL.defaults.qBagGlow = true

local QUEST, TOOL = { 1, 0.82, 0.2 }, { 0.35, 1, 0.45 }

-- what kind of glow an item gets: "quest", "tool" or nil
function BG.Kind(bag, slot, id)
  if not id then return nil end
  local CC = rawget(_G, "C_Container")
  local qi = CC and CC.GetContainerItemQuestInfo and CC.GetContainerItemQuestInfo(bag, slot)
  if type(qi) == "table" and (qi.isQuestItem or qi.questID) then return "quest" end
  if GL.ItemClass and GL.ItemClass(id) == 12 then return "quest" end
  if GL.Screen and GL.Screen.IsTool and GL.Screen.IsTool(id) then return "tool" end
  return nil
end

local function glow(button, kind)
  local g = GL.Own(button).bagGlow
  if not kind then if g then g:Hide(); if g.anim then g.anim:Stop() end end return end
  if not g then
    g = button:CreateTexture(nil, "OVERLAY", nil, 7)
    g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border"); g:SetBlendMode("ADD")
    g:SetPoint("CENTER"); local w = button:GetWidth() or 37; g:SetSize(w * 1.8, w * 1.8)
    local anim = g.CreateAnimationGroup and g:CreateAnimationGroup()
    if anim then
      anim:SetLooping("BOUNCE")
      local a = anim:CreateAnimation("Alpha"); a:SetFromAlpha(1); a:SetToAlpha(0.3); a:SetDuration(0.9)
      g.anim = anim
    end
    GL.Own(button).bagGlow = g
  end
  local c = kind == "quest" and QUEST or TOOL
  g:SetVertexColor(c[1], c[2], c[3])
  g:Show()
  if g.anim and not g.anim:IsPlaying() then g.anim:Play() end
end
BG.Glow = glow

-- every bag button on screen: Blizzard's container frames (and the combined bag)
local function eachButton(fn)
  local frames = {}
  for i = 1, 13 do local f = _G["ContainerFrame" .. i]; if f then frames[#frames + 1] = f end end
  local combined = rawget(_G, "ContainerFrameCombinedBags")
  if combined then frames[#frames + 1] = combined end
  for _, f in ipairs(frames) do
    if f:IsShown() then
      if f.EnumerateValidItems then
        for _, b in f:EnumerateValidItems() do
          local bag = b.GetBagID and b:GetBagID() or (b:GetParent() and b:GetParent():GetID())
          fn(b, bag, b:GetID())
        end
      else
        local name = f:GetName()
        for j = 1, 36 do
          local b = name and _G[name .. "Item" .. j]
          if b and b:IsShown() then fn(b, f:GetID(), b:GetID()) end
        end
      end
    end
  end
end
BG.EachButton = eachButton

function BG.Refresh()
  local onOff = GL.QoL and GL.QoL.Get("qBagGlow")
  local CC = rawget(_G, "C_Container")
  eachButton(function(b, bag, slot)
    local kind
    if onOff and bag and slot and CC and CC.GetContainerItemInfo then
      local info = CC.GetContainerItemInfo(bag, slot)
      kind = info and BG.Kind(bag, slot, info.itemID)
    end
    glow(b, kind)
  end)
end

local queued
local function soon()
  if queued then return end
  queued = true
  C_Timer.After(0.1, function() queued = false; pcall(BG.Refresh) end)
end
BG.Soon = soon
GL.Register("BAG_OPEN", "QUEST_ACCEPTED", "QUEST_REMOVED")
GL:On("BAG_UPDATE_DELAYED", soon)
GL:On("BAG_OPEN", soon)
GL:On("QUEST_ACCEPTED", soon)
GL:On("QUEST_REMOVED", soon)
GL:On("READY", function()
  -- a bag opening redraws its buttons: look again then
  for i = 1, 13 do local f = _G["ContainerFrame" .. i]; if f and f.HookScript then f:HookScript("OnShow", soon) end end
  local combined = rawget(_G, "ContainerFrameCombinedBags")
  if combined and combined.HookScript then combined:HookScript("OnShow", soon) end
  if hooksecurefunc and rawget(_G, "ToggleAllBags") then hooksecurefunc("ToggleAllBags", soon) end
end)
GL:On("READY", function() if GL.QoL.OnChange then GL.QoL.OnChange("qBagGlow", soon) end end)
