-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- A card under the profession window for the recipe you pick: its skill-up colour, what it costs to make and sells
-- for, the materials you're short on (and what your bank and alts hold), who on your account knows it, and Track.
local _, GL = ...
local PC = {}
GL.ProfCard = PC
GL.defaults.profCard = true

local COLOR = { [0] = { "orange", 1, 0.5, 0.25 }, [1] = { "yellow", 1, 1, 0 }, [2] = { "green", 0.25, 0.75, 0.25 }, [3] = { "grey", 0.5, 0.5, 0.5 } }
local DIFF = { optimal = 0, medium = 1, easy = 2, trivial = 3 }

local function recipeOf(spell)
  for _, r in ipairs(GL.Profit:All()) do if r.spell == spell then return r end end
end
PC.RecipeOf = recipeOf

-- everything the card shows, for one recipe
function PC.Info(spell)
  local r = recipeOf(spell)
  if not r then return nil end
  local info = { r = r, name = r.name, mats = {} }
  local d = GL.Profit:Difficulty(spell)
  local T = rawget(_G, "C_TradeSkillUI")
  if d == nil and T and T.GetRecipeInfo then local ri = T.GetRecipeInfo(spell); d = ri and ri.relativeDifficulty end
  info.color = COLOR[type(d) == "number" and d or DIFF[d] or -1]
  local cost = GL.Profit:Cost(r, GL.Profit:Known())
  info.cost = cost
  local price = r.item and GL.AuctionPrice(r.item)
  info.sale = price and price * (r.yield or 1) * (1 - GL.Cut() / 100) or nil
  info.profit = info.cost and info.sale and (info.sale - info.cost) or nil
  for _, m in ipairs(r.mats or {}) do
    local bags = (C_Item and C_Item.GetItemCount and C_Item.GetItemCount(m[1], false)) or (GetItemCount and GetItemCount(m[1], false)) or 0
    local all = GL.Owned(m[1])
    local alts = GL.Lists and select(1, GL.Lists:Alts(m[1])) or 0
    info.mats[#info.mats + 1] = { id = m[1], need = m[2], bags = bags, bank = math.max(0, all - bags), alts = alts or 0 }
  end
  local known = {}
  for key, list in pairs(GL.db.known or {}) do
    if list[spell] then local c = GL.db.chars and GL.db.chars[key]; known[#known + 1] = c and c.name or tostring(key):match("^[^-]+") end
  end
  table.sort(known)
  info.known = known
  return info
end

local card
local function build(anchor)
  card = CreateFrame("Frame", "GildedLedgerProfCard", anchor, "BackdropTemplate")
  PC.frame = card
  card:SetSize(340, 150); card:SetFrameStrata("HIGH")
  if card.SetBackdrop then
    card:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    card:SetBackdropColor(0.06, 0.05, 0.04, 0.94); card:SetBackdropBorderColor(0.8, 0.65, 0.3, 0.9)
  end
  card.title = card:CreateFontString(nil, "OVERLAY", "GameFontNormal"); card.title:SetPoint("TOPLEFT", 10, -8); card.title:SetWidth(230); card.title:SetJustifyH("LEFT")
  card.color = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); card.color:SetPoint("TOPRIGHT", -10, -9)
  card.money = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); card.money:SetPoint("TOPLEFT", 10, -26); card.money:SetWidth(320); card.money:SetJustifyH("LEFT")
  card.mats = card:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); card.mats:SetPoint("TOPLEFT", 10, -44); card.mats:SetWidth(320)
  card.mats:SetJustifyH("LEFT"); card.mats:SetJustifyV("TOP")
  card.known = card:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); card.known:SetPoint("BOTTOMLEFT", 10, 10); card.known:SetWidth(230); card.known:SetJustifyH("LEFT")
  card.track = CreateFrame("Button", nil, card, "UIPanelButtonTemplate"); card.track:SetSize(70, 20); card.track:SetPoint("BOTTOMRIGHT", -8, 8)
  card.track:SetText("Track")
  card.track:SetScript("OnClick", function() if card.recipe then GL.Tracker.AddRecipe(card.recipe, (IsShiftKeyDown and IsShiftKeyDown()) and 10 or 1) end end)
end
function PC.Show(spell, anchor)
  if GL.settings.profCard == false then if card then card:Hide() end return end
  local info = spell and PC.Info(spell)
  anchor = anchor or rawget(_G, "ProfessionsFrame") or rawget(_G, "TradeSkillFrame")
  if not (info and anchor) then if card then card:Hide() end return end
  if not card then build(anchor) end
  if card:GetParent() ~= anchor then card:SetParent(anchor) end
  card:ClearAllPoints(); card:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  card.recipe = info.r
  card.title:SetText(info.name)
  local c = info.color
  card.color:SetText(c and c[1] or ""); if c then card.color:SetTextColor(c[2], c[3], c[4]) end
  local money = {}
  money[#money + 1] = "Cost " .. (info.cost and GL.Money(info.cost, true) or "?")
  money[#money + 1] = "sells " .. (info.sale and GL.Money(info.sale, true) or "?")
  if info.profit then money[#money + 1] = (info.profit >= 0 and "|cff73e68cprofit " or "|cffff6060loss ") .. GL.Money(math.abs(info.profit), true) .. "|r" end
  card.money:SetText(table.concat(money, "   "))
  local lines = {}
  for _, m in ipairs(info.mats) do
    local short = m.need - m.bags
    local extra = {}
    if m.bank > 0 then extra[#extra + 1] = m.bank .. " in bank" end
    if m.alts > 0 then extra[#extra + 1] = m.alts .. " on alts" end
    lines[#lines + 1] = ("%s%d / %d %s|r%s"):format(short > 0 and "|cffff8060" or "|cffffffff", math.min(m.bags, m.need), m.need, GL.ItemName(m.id),
      #extra > 0 and ("  |cffb39e7d(" .. table.concat(extra, ", ") .. ")|r") or "")
  end
  card.mats:SetText(table.concat(lines, "\n"))
  card.known:SetText(#info.known > 0 and ("Known by: " .. table.concat(info.known, ", ")) or "None of your characters knows it yet.")
  card:SetHeight(math.max(96, 70 + #lines * 13))
  card:Show()
  PC.last = info
end
function PC.Hide() if card then card:Hide() end end

-- which recipe the window has selected
local function hookWindows()
  local P = rawget(_G, "ProfessionsFrame")
  local form = P and P.CraftingPage and P.CraftingPage.SchematicForm
  if form and form.Init and not PC.hookedNew then
    PC.hookedNew = true
    hooksecurefunc(form, "Init", function(_, recipeInfo) pcall(PC.Show, recipeInfo and recipeInfo.recipeID, P) end)
    P:HookScript("OnHide", PC.Hide)
  end
  if rawget(_G, "TradeSkillFrame_SetSelection") and not PC.hookedOld then
    PC.hookedOld = true
    hooksecurefunc("TradeSkillFrame_SetSelection", function(index)
      local link = GetTradeSkillRecipeLink and GetTradeSkillRecipeLink(index)
      local spell = link and tonumber(tostring(link):match("enchant:(%d+)"))
      pcall(PC.Show, spell, rawget(_G, "TradeSkillFrame"))
    end)
    if TradeSkillFrame then TradeSkillFrame:HookScript("OnHide", PC.Hide) end
  end
end
GL:On("ADDON_LOADED_ANY", function(name)
  if name == "Blizzard_Professions" or name == "Blizzard_TradeSkillUI" then pcall(hookWindows) end
end)
GL:On("READY", function() pcall(hookWindows) end)
GL:On("TRADE_SKILL_SHOW", function() pcall(hookWindows) end)
