-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Tooltip helpers: who drops an item (Questie), which of your characters know or could learn a recipe, a unit's
-- target, the tooltip at the mouse, and no "appearance not collected" line. Plus the gold coin on the quest reward
-- that sells for most.
local _, GL = ...
local Q = GL.QoL
local Src = GL.GearSources

-- ------------------------------------------------------------------ drops from
local dropCache = {}
local function dropsFrom(id)
  local c = dropCache[id]
  if c ~= nil then return c or nil end
  c = false
  local npcs = Src:Available() and Src.Get("Item", id, "npcDrops")
  if type(npcs) == "table" and #npcs > 0 and #npcs <= 8 then
    local names, zone = {}, nil
    for i, nid in ipairs(npcs) do
      local name = Src.Get("Npc", nid, "name")
      if name then names[#names + 1] = name end
      if i == 1 then
        local z = Src.Get("Npc", nid, "zoneID")
        zone = z and C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(z) or nil
      end
    end
    if #names > 0 then
      local shown = {}
      for i = 1, math.min(3, #names) do shown[i] = names[i] end
      c = table.concat(shown, ", ") .. (#names > 3 and (" +" .. (#names - 3)) or "") .. (zone and #names == 1 and (" (" .. zone .. ")") or "")
    end
  end
  dropCache[id] = c
  return c or nil
end
GL.DropsFrom = dropsFrom
-- dungeon loot: the boss with the best chance, with the kills that chance is from (2.97.0)
local dungeonOf
function GL.DungeonDrops(id)
  if not dungeonOf then
    dungeonOf = {}
    for d, bosses in pairs(GL.DUNGEON_DROP_CHANCE or {}) do
      for boss, items in pairs(bosses) do
        if boss ~= "Trash" and boss ~= "Shared" then
          for item, c in pairs(items) do
            local o = dungeonOf[item]
            if not o then dungeonOf[item] = { d, boss, c, 1 }
            else o[4] = o[4] + 1; if c > o[3] or c == o[3] and boss < o[2] then o[1], o[2], o[3] = d, boss, c end end
          end
        end
      end
    end
  end
  local o = dungeonOf[id]
  if not o then return nil end
  local c, kills = GL.GetDropChance(o[1], o[2], id)
  return ("%s (%s) %s%%%s%s"):format(o[2], o[1], c >= 1 and math.floor(c + 0.5) or c, kills and kills > 0 and ("  |cff8a7a62in %d kills|r"):format(kills) or "",
    o[4] > 1 and ("  |cff8a7a62+%d more|r"):format(o[4] - 1) or "")
end

-- ------------------------------------------------------------------ recipes on your account
local recipeOf
local function recipeFor(itemID)
  if not recipeOf then
    recipeOf = {}
    for _, r in ipairs(GL.Profit:All()) do if r.recipeItem then recipeOf[r.recipeItem] = r end end
  end
  return recipeOf[itemID]
end
-- who knows it, who could learn it (has the profession, high enough or not yet)
function GL.RecipeOwners(itemID)
  local r = recipeFor(itemID)
  if not r then return nil end
  local known, can, later = {}, {}, {}
  for key, c in pairs(GL.db.chars or {}) do
    local k = GL.db.known and GL.db.known[key]
    local name = c.name or "?"
    if k and k[r.spell] then known[#known + 1] = name
    else
      for _, p in ipairs(c.profs or {}) do
        if p.name == r.prof then
          if (p.rank or 0) >= (r.skill or 0) then can[#can + 1] = name else later[#later + 1] = ("%s (%d/%d)"):format(name, p.rank or 0, r.skill or 0) end
        end
      end
    end
  end
  table.sort(known); table.sort(can); table.sort(later)
  return known, can, later, r
end

GL.MarketInfo.extraLines[#GL.MarketInfo.extraLines + 1] = function(id, link, lines)
  if Q.Get("qTipDrops") then
    local d = GL.DungeonDrops(id) or dropsFrom(id)
    if d then lines[#lines + 1] = { "Drops from", d } end
  end
  if Q.Get("qTipKnown") then
    local known, can, later = GL.RecipeOwners(id)
    if known then
      if #known > 0 then lines[#lines + 1] = { "Known by", "|cff73e68c" .. table.concat(known, ", ") .. "|r" } end
      if #can > 0 then lines[#lines + 1] = { "Can learn", table.concat(can, ", ") } end
      if #later > 0 then lines[#lines + 1] = { "Learns later", "|cffb39e7d" .. table.concat(later, ", ") .. "|r" } end
    end
  end
end

-- ------------------------------------------------------------------ units: their target
local function unitTip(tt)
  if not Q.Get("qTipTarget") or not tt.GetUnit then return end
  local ok, _, unit = pcall(tt.GetUnit, tt)
  unit = ok and Q.Plain(unit)
  if type(unit) ~= "string" then return end
  local t = unit .. "target"
  local okE, exists = pcall(UnitExists, t)
  if not (okE and Q.Plain(exists)) then return end
  local name = Q.Plain((UnitName(t)))
  if type(name) ~= "string" then return end
  local color = "ffffffff"
  if UnitIsUnit and Q.Plain(UnitIsUnit(t, "player")) == true then name, color = "YOU", "ffff4040"
  elseif UnitIsPlayer and Q.Plain(UnitIsPlayer(t)) == true and UnitClass then
    local _, class = UnitClass(t)
    class = Q.Plain(class)
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    if c and c.colorStr then color = c.colorStr end
  end
  tt:AddLine(("Target: |c%s%s|r"):format(color, name), 1, 0.82, 0)
end

-- the "You haven't collected this appearance" line goes
local function noAppearance(tt)
  if not Q.Get("qHideAppearance") then return end
  local want = rawget(_G, "TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN")
  if type(want) ~= "string" then return end
  local name = tt.GetName and tt:GetName()
  for i = 2, (tt.NumLines and tt:NumLines() or 0) do
    local fs = name and _G[name .. "TextLeft" .. i]
    local t = fs and Q.Plain(fs:GetText())
    if t == want then fs:SetText(""); fs:Hide() end
  end
end

GL:On("READY", function()
  local P = rawget(_G, "TooltipDataProcessor")
  if P and P.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    P.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tt) pcall(unitTip, tt) end)
    P.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt) pcall(noAppearance, tt) end)
  elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(tt) pcall(unitTip, tt) end)
    GameTooltip:HookScript("OnTooltipSetItem", function(tt) pcall(noAppearance, tt) end)
  end
  -- the tooltip at the mouse instead of the corner
  if hooksecurefunc and rawget(_G, "GameTooltip_SetDefaultAnchor") then
    hooksecurefunc("GameTooltip_SetDefaultAnchor", function(tt, parent)
      if not Q.Get("qTipMouse") then return end
      if not Q.Get("qTipMouseCombat") and InCombatLockdown and InCombatLockdown() then return end
      tt:SetOwner(parent, "ANCHOR_CURSOR_RIGHT", 24, 4)
    end)
  end
end)

-- ------------------------------------------------------------------ quest rewards: which one sells for most
local coin
local function rewardButton(i)
  if rawget(_G, "QuestInfo_GetRewardButton") and QuestInfoFrame and QuestInfoFrame.rewardsFrame then
    local ok, b = pcall(QuestInfo_GetRewardButton, QuestInfoFrame.rewardsFrame, i)
    if ok and b then return b end
  end
  return rawget(_G, "QuestInfoRewardsFrameQuestInfoItem" .. i)
end
function Q.BestReward()
  local n = GetNumQuestChoices and GetNumQuestChoices() or 0
  if n < 2 then return nil end
  local best, bestV = nil, 0
  for i = 1, n do
    local link = GetQuestItemLink and GetQuestItemLink("choice", i)
    local id = link and tonumber(tostring(link):match("item:(%d+)"))
    local count = GetQuestItemInfo and select(3, GetQuestItemInfo("choice", i)) or 1
    local v = id and Q.SellPrice(id) * (count or 1) or 0
    if v > bestV then best, bestV = i, v end
  end
  return best, bestV
end
GL:On("QUEST_COMPLETE", function()
  if coin then coin:Hide() end
  if not Q.Get("qRewardCoin") then return end
  C_Timer.After(0.1, function()
    local i, v = Q.BestReward()
    local b = i and rewardButton(i)
    if not b then return end
    if not coin then
      coin = CreateFrame("Frame", nil, UIParent)
      coin:SetSize(18, 18); coin:SetFrameStrata("DIALOG")
      coin.icon = coin:CreateTexture(nil, "OVERLAY"); coin.icon:SetAllPoints()
      coin.icon:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
    end
    coin:ClearAllPoints(); coin:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2); coin:Show()
    coin.value = v
  end)
end)
GL:On("QUEST_FINISHED", function() if coin then coin:Hide() end end)
GL.Register("QUEST_FINISHED")
