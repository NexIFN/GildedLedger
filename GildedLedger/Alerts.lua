-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- After a scan: a sound and a chat line when deals worth more than your alert amount turn up.
local _, GL = ...
local Alerts = { waitFlips = false, waitDE = false }
GL.Alerts = Alerts

local function check()
  if Alerts.waitFlips or Alerts.waitDE or not Alerts.pending then return end
  Alerts.pending = false
  local floor, deals = GL.settings.alertProfit or 10000, {}
  -- the same listings can be a vendor, resale and disenchant deal at once: count each item once, at its best
  local best = {}
  local function consider(d)
    if d.profit >= floor and not d.unchecked and (not best[d.key] or d.profit > best[d.key].profit) then best[d.key] = d end
  end
  for _, d in ipairs(GL.Flips.cache or {}) do consider(d) end
  for _, d in ipairs(GL.Disenchant.cache or {}) do if not d.close then consider(d) end end
  for _, d in pairs(best) do
    -- (a "usual price" nobody pays, or that another source flatly contradicts, isn't news)
    local s = d.kind == "Resale" and GL.Watch and select(3, GL.Watch.Trust(d.itemID, d.key))
    if not s or s >= -1 then deals[#deals + 1] = d end
  end
  Alerts.last = deals
  if #deals == 0 then return end
  table.sort(deals, function(a, b) return a.profit > b.profit end)
  local total = 0
  for _, d in ipairs(deals) do total = total + d.profit end
  local top = deals[1]
  GL:Print(("%d deals over %s, worth %s together. Best: %s, +%s (%s). Open Gilded Ledger to see them."):format(#deals,
    GL.Money(floor, true), GL.Money(total, true), top.name or GL.ItemName(top.itemID), GL.Money(top.profit, true), top.kind))
  if PlaySound and SOUNDKIT and GL.settings.sound ~= false then
    local id = SOUNDKIT.UI_70_ARTIFACT_FORGE_TRAIT_GOLD_TRAIT or SOUNDKIT.READY_CHECK or SOUNDKIT.RAID_WARNING
    if id then PlaySound(id) end
  end
end

GL:On("SCAN_DONE", function()
  if GL.settings.alerts == false then return end
  Alerts.pending, Alerts.waitFlips, Alerts.waitDE = true, true, true
  GL.Flips.dirty, GL.Disenchant.dirty, GL.Disenchant.itemsOnly = true, true, false
  GL.Flips:Refresh(); GL.Disenchant:Refresh()
end)
GL:On("FLIPS_READY", function(partial) if partial then return end Alerts.waitFlips = false; check() end)
GL:On("DISENCHANT_READY", function() Alerts.waitDE = false; check() end)
