-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Market intelligence: how fast things sell, whether today's price is unusual, and item tooltips.
local _, GL = ...
local Market = {}
GL.MarketInfo = Market

-- From the scan history of one listing key: usual price, how much sells per day, and today's price against usual.
-- Sales are estimated from listings disappearing between scans. Auctions also just run out (24 hours at most), so the part
-- of a drop that running out explains is taken off (2.81.0: every listing gone used to count as a sale), and scans more
-- than 30 hours apart say nothing. Still rough: new listings hide some sales.
function Market:Stats(key)
  local m = GL:Market()
  local h = m.history[key]
  if not h or #h == 0 then return end
  h = GL.FlatHistory(h)
  local usual, samples = GL.Median(h)
  local sold, hours = 0, 0
  for i = 4, #h, 3 do
    local gap = (h[i] - h[i - 3]) / 3600
    if gap >= 0.5 and gap <= 30 then
      local had, has = h[i - 1], h[i + 2]
      sold, hours = sold + math.max(0, had - has - had * math.min(0.25, gap / 96)), hours + gap
    end
  end
  local e = m.items[key]
  local now = e and e.min
  -- counted auction by auction when there have been two full scans (FullScan.lua); by what's listed otherwise
  local real = e and not e.itemSuffix and GL.FullScan.PerDay(e.itemID, m)
  return {
    usual = usual, samples = samples, now = now, sure = real and true or nil,
    perDay = real or hours >= 1 and (sold / hours * 24) or nil,
    change = (now and usual and usual > 0) and (now - usual) / usual or nil,
  }
end

-- What one of these would really sell for now (2.81.0), for everything that needs a value and not just today's lowest
-- listing: the price you'd post at (just under the wall, past a few stray cheap ones; see Pricing.lua), and never more than
-- a tenth over its usual price, because an asking price nobody has paid isn't a value.
-- Returns it, the lowest listing, whether only the lowest listing is known, and the usual price.
function GL.Worth(e)
  if not (e and e.min) then return end
  local key = GL.KeyOf(e)
  local st = key and Market:Stats(key)
  local v, rough = e.min, not (e.depth and #e.depth > 0)
  if not rough then
    local perDay = st and st.perDay
    if (perDay or 0) <= 0 then -- not known: a fifth of what's listed, 20 at most
      local listed = 0
      for _, t in ipairs(e.depth) do listed = listed + t[2] end
      perDay = math.max(1, math.min(listed * GL.Pricing.WALL_SHARE, 20)) * 24 / GL.Pricing.WALL_HOURS
    end
    local _, wall = GL.Pricing.Wall(e.depth, perDay)
    if wall then v = math.max(v, wall.price) end
  end
  local usual = st and st.samples >= 3 and st.usual or nil
  if usual then v = math.min(v, math.floor(usual * 1.1)) end
  return math.max(1, v), e.min, rough, usual
end

function Market.Age(secs)
  if secs < 3600 then return ("%d min"):format(math.max(1, math.floor(secs / 60))) end
  if secs < 86400 then return ("%d h"):format(math.floor(secs / 3600)) end
  return ("%d days"):format(math.floor(secs / 86400))
end

-- "sells about 12 a day" / "slow seller" text, or nil when there is too little history
function Market.RateText(stats)
  if not stats or not stats.perDay then return end
  local r = stats.perDay
  if r < 0.5 then return "slow seller" end
  return ("sells ~%s a day"):format(r >= 10 and tostring(math.floor(r + 0.5)) or ("%.1f"):format(r):gsub("%.0$", ""))
end

-- Which crafts use an item, and how many of them this character knows.
function Market:UsedIn(id)
  local all = GL.Profit:All()
  if self.usedFor ~= all then
    local idx = {}
    for _, r in ipairs(all) do
      for _, mat in ipairs(r.mats) do
        idx[mat[1]] = idx[mat[1]] or {}
        table.insert(idx[mat[1]], r)
      end
    end
    self.used, self.usedFor = idx, all
  end
  local list = self.used[id]
  if not list then return 0, 0 end
  local known, k = GL.Profit:Known(), 0
  for _, r in ipairs(list) do if known[r.prof] and known[r.prof][r.spell] then k = k + 1 end end
  return #list, k
end

-- ---------------------------------------------------------------- tooltips
local GOLD = { 1, 0.82, 0 }
local function money(c) return GL.Money(c, true) end

Market.extraLines = {} -- other parts add their own lines: function(itemID, link, lines)
local function addLines(tt, link)
  if not GL.db or GL.settings.tooltips == false or not link then return end
  local id = tonumber(tostring(link):match("item:(%d+)"))
  if not id or GL.Own(tt).done == link then return end
  GL.Own(tt).done = link
  local lines = {}
  local p = GL.Prices.Info(id, link)
  if p then
    local right = money(p.price)
    local change = p.usual and p.usual > 0 and (p.price - p.usual) / p.usual
    if change and math.abs(change) >= 0.15 then
      right = right .. (change < 0 and ("  |cff73e68c%d%% below usual|r"):format(-change * 100) or ("  |cfff26b6b%d%% above usual|r"):format(change * 100))
    end
    lines[#lines + 1] = { p.kind and "Auction (this kind)" or p.otherKinds and "Auction (cheapest kind)" or "Auction", right }
    if p.kind and p.any and p.any < p.price then lines[#lines + 1] = { "Cheapest other kind", money(p.any) } end
    if p.usual then lines[#lines + 1] = { "Usual price", money(p.usual) } end
    if p.worth and math.abs(p.worth - p.price) > p.price * 0.05 then lines[#lines + 1] = { "Would sell for about", money(p.worth) } end
    local rate = Market.RateText(p)
    if rate then lines[#lines + 1] = { p.region and "Demand (all realms)" or "Demand", rate } end
    -- auction or vendor: what the auction house pays after its cut against what a merchant pays (2.43.0)
    local vendor = GL.SellPrice and GL.SellPrice(id)
    local call, pays, gain
    if GL.Pricing then call, pays, gain = GL.Pricing.VendorCall(p.price, vendor) end
    if call == "vendor" then
      lines[#lines + 1] = { "|cfffab84dVendor it|r", ("|cfffab84dAH pays only %s after the cut|r"):format(money(pays)) }
    elseif call and vendor and vendor > 0 then
      lines[#lines + 1] = { "AH pays", ("%s  |cff73e68c+%s vs vendor|r"):format(money(pays), money(gain)) }
    end
    -- where it's from and how old it is, always
    lines[#lines + 1] = { "|cff8a7a62Price from|r", ("|cff8a7a62%s, %s ago|r"):format(GL.Prices.WORDS[p.from] or p.from, Market.Age(p.age or 0)) }
  end
  local DE = GL.Disenchant
  if DE then
    local info = DE:Info({ itemID = id, link = link })
    if info then
      local v = DE:Value(DE:Outcomes(info.quality, info.ilvl, info.weapon))
      if v then lines[#lines + 1] = { "Disenchants for", "~" .. money(math.floor(v * (1 - GL.Cut() / 100))) } end
    end
  end
  local total, known = Market:UsedIn(id)
  if total > 0 then lines[#lines + 1] = { "Used in crafts", known > 0 and ("%d (%d you know)"):format(total, known) or tostring(total) } end
  for _, more in ipairs(Market.extraLines) do pcall(more, id, link, lines) end
  if #lines == 0 then return end
  tt:AddLine(" ")
  tt:AddLine("Gilded Ledger", GOLD[1], GOLD[2], GOLD[3])
  for _, l in ipairs(lines) do tt:AddDoubleLine(l[1], l[2], 0.8, 0.75, 0.6, 1, 1, 1) end
  -- (no Show() from here: the game shows it itself right after, and calling it runs the game's tooltip code as ours)
  if not TooltipDataProcessor then tt:Show() end
end
Market.AddLines = addLines

GL:On("READY", function()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt)
      if tt.GetItem then local _, link = tt:GetItem(); addLines(tt, link) end
    end)
  else
    for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
      if tt and tt.HookScript then
        tt:HookScript("OnTooltipSetItem", function(self) local _, link = self:GetItem(); addLines(self, link) end)
      end
    end
  end
  for _, tt in ipairs({ GameTooltip, ItemRefTooltip, GL.Tip }) do
    if tt and tt.HookScript then tt:HookScript("OnTooltipCleared", function(self) GL.Own(self).done = nil end) end
  end
end)
