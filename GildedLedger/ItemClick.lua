-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Shift-click an item (bags, bank, what you wear, a link in chat, our own lists) and the auction house looks for it. Where it
-- goes, first that fits:
--   1. you're typing in chat: the game puts the link there, nothing else happens
--   2. a search box of ours you're in
--   3. our window is open on the Sell page (the item is picked there) or on a page with an item search (Flips, Disenchant,
--      Crafting, Price watch)
--   4. the game's auction house, on its Buy tab: its search box, and the search itself
local _, GL = ...
local UI = GL.UI
GL.defaults.shiftSearch = true

local function nameOf(link)
  local id = tonumber(tostring(link):match("item:(%d+)"))
  return tostring(link):match("%[(.-)%]") or (id and GL.ItemName(id)), id
end
local function put(e, name)
  e:SetText(name)
  if e.hint then e.hint:Hide() end
  if e.onChange then e.onChange(name) end
end

-- the game's auction house. Only its search box is written to: its other parts are left alone, or the game could refuse the
-- next click on a bag item while it's open. The search goes through our own queue, and its window shows the answer.
local told
function UI.SearchAH(name, id)
  local ah = rawget(_G, "AuctionHouseFrame")
  if not (GL.ahOpen and ah and ah:IsShown()) then return false end
  local bar = ah.SearchBar
  if not (bar and bar.SearchBox and bar:IsVisible()) then
    if not told then told = true; GL:Print("Shift-click searches on the auction house's Buy tab.") end
    return false
  end
  bar.SearchBox:SetText(name)
  if GL.Scanner.state ~= "idle" or GL.FullScan and GL.FullScan.state ~= "idle" or GL.QuickBuy and GL.QuickBuy.scan then
    GL:Print(("A scan is running. Press Enter in the search box to look for %s."):format(name)); return true
  end
  -- (an item's own listings are open: the list of results is hidden behind them, and only the game may switch back)
  local results = ah.BrowseResultsFrame
  if not (results and results:IsVisible()) then
    bar.SearchBox:SetFocus(); GL:Print(("Press Enter to look for %s."):format(name)); return true
  end
  local A, order = C_AuctionHouse, Enum and Enum.AuctionHouseSortOrder or {}
  -- gear "of the Bear" is found by its plain name, with every ending
  local plain = id and GL.ItemInfo(id) or name
  GL.AHQ:Cancel("shift")
  GL.AHQ:Send({ owner = "shift", priority = 3, timeout = 8, retries = 1,
    send = function()
      A.SendBrowseQuery({ searchString = plain, minLevel = 0, maxLevel = 0, filters = {}, itemClassFilters = {},
        sorts = { { sortOrder = order.Price or 0, reverseSort = false }, { sortOrder = order.Name or 1, reverseSort = false } } })
    end,
    done = function(event) return event == "AUCTION_HOUSE_BROWSE_RESULTS_UPDATED" or event == "AUCTION_HOUSE_BROWSE_FAILURE" end })
  return true
end

-- ours: clicked in one of our own lists (that goes straight to the auction house). True when it went somewhere.
function UI.ShiftItem(link, ours)
  if GL.settings.shiftSearch == false or type(link) ~= "string" then return false end
  local name, id = nameOf(link)
  if not name or name == "" or not (id or ours) then return false end
  if not ours then
    for _, e in ipairs(UI.searches or {}) do
      if e.HasFocus and e:HasFocus() and e:IsVisible() then put(e, name); return true end
    end
    local page = UI.frame and UI.frame:IsShown() and UI.pages and UI.pages[UI.current]
    if page then
      if UI.current == "sell" and UI.PickSell and UI.PickSell(id, link) then return true end
      for _, e in ipairs(UI.searches or {}) do
        if e.items and e.page == page then put(e, name); return true end
      end
    end
  end
  return UI.SearchAH(name, id)
end
GL:On("READY", function()
  GL.OnLinkClick(function(link)
    if GL.ChatOpen() or not link:find("item:", 1, true) then return end
    -- (a frame later: a box that asked for links itself has taken it by then, and it goes to one place only)
    C_Timer.After(0, function()
      if not (UI.linkTaken and GetTime() - UI.linkTaken < 0.2) then UI.ShiftItem(link) end
    end)
  end)
end)
