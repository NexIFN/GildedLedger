-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The arrow to the nearest ore or herb, when you ask for it (Professions > Gathering, /gl ore, /gl herb, or a key).
-- Nothing here runs by itself: the nodes on the minimap and the minimap check were taken out in 2.85.0.
local _, GL = ...
local P = {}
GL.NodeArrow = P
local G = GL.Gather

function P.MyGathering()
  local out = {}
  for prof in pairs({ Mining = true, Herbalism = true }) do
    local skill = G.Skill(prof)
    if skill then out[prof] = skill end
  end
  return out
end

function P.GoTo(points, title)
  GL.db.trip = { name = title or "Node", title = "gathering", points = points, text = "Nearest node", gather = true }
  GL.settings.arrow = true
  GL:Fire("TRIP_CHANGED")
end

-- prof: "Mining", "Herbalism" or nil (any you have). Nodes that still give points first; otherwise any you can gather.
function P.GoNearest(prof)
  local mine = P.MyGathering()
  local profs = {}
  if prof then if mine[prof] then profs[prof] = mine[prof] end else profs = mine end
  if not next(profs) then
    GL:Print(prof and ("You don't have %s."):format(prof) or "You have no gathering profession (Mining or Herbalism).")
    return false
  end
  local useful, any = {}, {}
  for p, skill in pairs(profs) do
    for _, e in pairs(G.Nodes(p)) do
      if e.need and e.need <= skill then
        local into = G.Chance(e.need, skill) > 0 and useful or any
        for _, pt in ipairs(e.points) do into[#into + 1] = pt end
      end
    end
  end
  local points = #useful > 0 and useful or any
  if #points == 0 then
    GL:Print(GL.GearSources and GL.GearSources:Available() and "No node spots for this here yet. Gather a few (they're remembered)."
      or "No node spots known yet. Gather a few (they're remembered), or install Questie (with QuestieDB on) for every spawn.")
    return false
  end
  local label = prof and (prof == "Mining" and "ore" or "herb") or "node"
  P.GoTo(points, ("Nearest %s%s"):format(label, #useful > 0 and " (skill-up)" or ""))
  return true
end

-- a key binding: Key Bindings > AddOns > Gilded Ledger
_G["BINDING_NAME_CLICK GildedLedgerNodeButton:LeftButton"] = "Arrow to the nearest ore or herb"
local keyButton = CreateFrame("Button", "GildedLedgerNodeButton", UIParent)
keyButton:SetSize(1, 1); keyButton:SetAlpha(0); keyButton:EnableMouse(false); keyButton:Show()
keyButton:SetScript("OnClick", function() P.GoNearest() end)

GL:On("READY", function()
  for _, k in ipairs({ "qMinimapNodes", "qNodePinMode", "nodeSweep", "nodeSweepEvery", "nodeSweepHide" }) do GL.settings[k] = nil end
  GL.db.sweepLog, GL.db.nodeSweepLog = nil, nil
end)
