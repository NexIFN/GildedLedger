-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Sending a shopping list to the auction house addon you use.
-- Auctionator: a real shopping list ("Gilded Ledger ..."), one exact search per item with the amount to buy.
-- TSM: it has no way for other addons to make a list, so you get one search to copy into TSM's Browse tab
-- ("Linen Cloth/exact/x40;Wool Cloth/exact/x20").
-- Both search by name, so items the game hasn't sent us yet are asked for and the list waits a moment for them.
local _, GL = ...
local X = {}
GL.Export = X
local CALLER = "Gilded Ledger"

local function atr()
  local a = rawget(_G, "Auctionator")
  a = type(a) == "table" and a.API and a.API.v1
  return type(a) == "table" and type(a.CreateShoppingList) == "function" and type(a.ConvertToSearchString) == "function" and a or nil
end
local function tsm()
  local t = rawget(_G, "TSM_API")
  return type(t) == "table" and t or nil
end

-- where a list would go: "auctionator", "tsm" or nil
function X.Target()
  if atr() then return "auctionator" end
  if tsm() then return "tsm" end
end
function X.Label()
  local t = X.Target()
  return t == "auctionator" and "To Auctionator" or t == "tsm" and "TSM search" or nil
end

-- items: { { id = itemID, n = count }, ... }
local function names(items)
  local out, missing = {}, 0
  for _, it in ipairs(items) do
    local name = GL.ItemInfo(it.id) or (GL.Items[it.id] and GL.Items[it.id].n)
    if name and name ~= "" then out[#out + 1] = { name = name, n = math.floor(it.n + 0.5) }
    else missing = missing + 1; GL.Load(it.id) end
  end
  return out, missing
end

-- a window with text selected, for Ctrl+C
function X.Copy(title, body)
  local f = X.frame
  if not f then
    f = CreateFrame("Frame", "GildedLedgerCopy", UIParent, "BackdropTemplate")
    f:SetSize(560, 150); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
    if f.SetBackdrop then
      f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
      f:SetBackdropColor(0.06, 0.05, 0.04, 0.97); f:SetBackdropBorderColor(0.8, 0.65, 0.3, 1)
    end
    f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); f.title:SetPoint("TOPLEFT", 14, -12); f.title:SetWidth(500)
    f.title:SetJustifyH("LEFT")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton"); close:SetPoint("TOPRIGHT", -2, -2)
    local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 14, -40); scroll:SetPoint("BOTTOMRIGHT", -32, 14)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true); edit:SetAutoFocus(true); edit:SetWidth(500)
    if ChatFontNormal then edit:SetFontObject(ChatFontNormal) end
    edit:SetScript("OnEscapePressed", function() f:Hide() end)
    scroll:SetScrollChild(edit)
    f.edit = edit
    tinsert(UISpecialFrames, "GildedLedgerCopy")
    X.frame = f
  end
  f.title:SetText(title)
  f.edit:SetText(body)
  f.edit:HighlightText()
  f:Show()
end

function X.TSMSearch(list)
  local terms = {}
  for _, it in ipairs(list) do terms[#terms + 1] = it.name .. "/exact" .. (it.n > 0 and ("/x" .. it.n) or "") end
  return table.concat(terms, ";")
end

-- send the list; tries again a few times while item names are still loading
function X.Send(items, listName, tries)
  tries = tries or 0
  local target = X.Target()
  if not target then GL:Print("Install Auctionator or TSM to send shopping lists to the auction house."); return false end
  if #items == 0 then GL:Print("Nothing to buy at the auction house."); return false end
  local list, missing = names(items)
  if missing > 0 and tries < 4 then
    C_Timer.After(0.5, function() X.Send(items, listName, tries + 1) end)
    return nil
  end
  local skipped = missing > 0 and (" %d item(s) the game hasn't named yet were left out."):format(missing) or ""
  if target == "auctionator" then
    local a, terms = atr(), {}
    for _, it in ipairs(list) do
      local ok, s = pcall(a.ConvertToSearchString, CALLER, { searchString = it.name, isExact = true, quantity = it.n })
      if ok and s then terms[#terms + 1] = s end
    end
    local ok = #terms > 0 and pcall(a.CreateShoppingList, CALLER, listName, terms)
    GL:Print(ok and ("Auctionator shopping list \"%s\" made with %d items.%s"):format(listName, #terms, skipped)
      or "Auctionator didn't take the list.")
    return ok and true or false
  end
  X.Copy(("Paste into TSM's Browse search (Ctrl+C to copy).%s"):format(skipped), X.TSMSearch(list))
  return true
end
