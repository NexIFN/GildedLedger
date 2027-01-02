-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The shopping list as a window of its own: what you still need, counted as it lands in your bags. It shows everything on
-- the list, one leveling guide, or one craft (click the line under the title to choose, its x takes that one off the list).
-- Lists.lua has the list itself. What's done sinks to the bottom; the wheel scrolls.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local Lists = GL.Lists
local SW = {}
GL.ShopWindow = SW
GL.defaults.shopWindow = true

local WIDE, ROW, MAX = 280, 26, 9
local f, rows, lines, top, choosing, armed, plan = nil, {}, {}, 0, false, nil, nil
local function plain(copper) return GL.Money(copper, true) end

-- ---------------------------------------------------------------- what it shows
-- scope: nil = everything, "guide:Tailoring" = one guide, a number = one craft
local function state() GL.db.shopWin = GL.db.shopWin or {}; return GL.db.shopWin end
function SW.Scope()
  local s = state().scope
  if type(s) == "number" and Lists:Queue()[s] then return s end
  if type(s) == "string" and Lists:Guides()[s:match("^guide:(.+)$") or ""] then return s end
  return nil
end
function SW.Only(scope)
  if type(scope) == "number" then return { [scope] = Lists:Queue()[scope] } end
  return scope and Lists:Guides()[scope:match("^guide:(.+)$")] or nil
end
function SW.Name(scope)
  if type(scope) == "number" then
    local r = Lists:Recipe(scope)
    return ("%s  x%d"):format(r and r.name or "A craft", Lists:Queue()[scope] or 0)
  end
  return scope and scope:match("^guide:(.+)$") .. " guide" or "Everything"
end
function SW.Choices()
  local out, guides, crafts = { { scope = nil } }, {}, {}
  for prof in pairs(Lists:Guides()) do guides[#guides + 1] = prof end
  table.sort(guides)
  for _, prof in ipairs(guides) do out[#out + 1] = { scope = "guide:" .. prof } end
  for spell in pairs(Lists:Queue()) do crafts[#crafts + 1] = { scope = spell, name = SW.Name(spell) } end
  table.sort(crafts, function(a, b) return a.name < b.name end)
  for _, c in ipairs(crafts) do out[#out + 1] = c end
  return out
end
-- take one thing off the list (nil: all of it)
function SW.Drop(scope)
  if scope == nil then Lists:Clear()
  elseif type(scope) == "number" then Lists:Add(scope, -9999)
  else Lists:DropGuide(scope:match("^guide:(.+)$")) end
end

local WHERE = { Auction = "auction house", Vendor = "vendor", ["No price"] = "no price yet", ["Craft first"] = "make it", Convert = "convert" }
function SW.Lines()
  plan = Lists:Plan(SW.Only(SW.Scope()), true)
  local out, done = {}, 0
  for _, d in ipairs(plan.buy) do
    local full = (d.short or 0) <= 0
    if full then done = done + 1 end
    out[#out + 1] = { id = d.id, need = d.need, have = full and d.need or math.max(0, d.need - d.short), short = d.short or 0, full = full,
                      source = d.source, where = WHERE[d.source] or "", cost = d.cost, mail = d.mail or 0 }
  end
  return out, done
end

-- ---------------------------------------------------------------- the window
local function build()
  local kit = GL.UI.kit
  local C, text, tex, button = kit.C, kit.text, kit.tex, kit.button
  f = kit.box(UIParent, WIDE, 200, "window"); f:Hide()
  f:SetFrameStrata("MEDIUM"); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  local at = state().pos
  if at then f:SetPoint(at[1], UIParent, at[2], at[3], at[4]) else f:SetPoint("TOPRIGHT", UIParent, "RIGHT", -60, 160) end
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    -- held by its top edge, so it grows and shrinks downward
    local l, t = self:GetLeft(), self:GetTop()
    if l and t then self:ClearAllPoints(); self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", l, t); state().pos = { "TOPLEFT", "BOTTOMLEFT", l, t } end
  end)
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, d) top = top - d; SW.Paint() end)
  f.title = text(f, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.title:SetPoint("TOPLEFT", 14, -11); f.title:SetWidth(140); f.title:SetText("Shopping list")
  f.count = text(f, 11, C.muted, "RIGHT"); f.count:SetPoint("TOPRIGHT", -62, -14); f.count:SetWidth(80)
  f.close = button(f, "x", 20, 20, function() state().closed = true; f:Hide() end); f.close:SetPoint("TOPRIGHT", -10, -9)
  f.fold = button(f, "-", 20, 20, function() state().folded = not state().folded; SW.Paint() end); f.fold:SetPoint("TOPRIGHT", -34, -9)
  -- what it's showing: click to choose
  f.pick = button(f, "", WIDE - 24, 24, function() choosing = not choosing; top, armed = 0, nil; SW.Paint() end); f.pick:SetPoint("TOPLEFT", 12, -36)
  f.pick.label:ClearAllPoints(); f.pick.label:SetPoint("LEFT", 12, 0); f.pick.label:SetWidth(WIDE - 90); f.pick.label:SetJustifyH("LEFT")
  f.pick.hint = text(f.pick, 11, C.muted, "RIGHT"); f.pick.hint:SetPoint("RIGHT", -10, 0)
  f.track = tex(f, { 0, 0, 0, 0.5 }, "ARTWORK"); f.track:SetPoint("TOPLEFT", 14, -66); f.track:SetSize(WIDE - 28, 3)
  f.bar = tex(f, C.gold, "OVERLAY"); f.bar:SetPoint("TOPLEFT", 14, -66); f.bar:SetSize(1, 3)
  for i = 1, MAX do
    local r = CreateFrame("Button", nil, f); r:SetSize(WIDE - 24, ROW); r:SetPoint("TOPLEFT", 12, -74 - (i - 1) * ROW)
    r.hi = tex(r, C.gold, "BACKGROUND"); r.hi:SetAllPoints(); r.hi:SetAlpha(0.12); r.hi:Hide()
    r.icon = kit.icon(r, 18); r.icon:SetPoint("LEFT", 4, 0)
    r.name = text(r, 12); r.name:SetPoint("LEFT", 30, 0); r.name:SetWidth(WIDE - 130)
    r.n = text(r, 12, C.text, "RIGHT"); r.n:SetPoint("RIGHT", -4, 0); r.n:SetWidth(68)
    r.gone = button(r, "x", 20, 20, function() SW.Drop(r.d.scope) end); r.gone:SetPoint("RIGHT", -2, 0)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetScript("OnEnter", function(self) self.hi:Show(); SW.Tip(self) end)
    r:SetScript("OnLeave", function(self) self.hi:Hide(); GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self, mouse) SW.Click(self.d, mouse) end)
    rows[i] = r
  end
  f.empty = text(f, 12, C.muted); f.empty:SetPoint("TOPLEFT", 16, -80); f.empty:SetWidth(WIDE - 32); f.empty:SetWordWrap(true)
  f.more = text(f, 10, C.muted, "CENTER"); f.more:SetWidth(WIDE - 24)
  f.cost = text(f, 12, C.text); f.cost:SetWidth(WIDE - 110)
  f.clear = button(f, "Clear", 74, 22, function()
    if armed and GetTime() < armed then armed = nil; SW.Drop(not choosing and SW.Scope() or nil)
    else armed = GetTime() + 4; SW.Paint(); C_Timer.After(4.1, function() if armed then armed = nil; SW.Paint() end end) end
  end)
  -- at a vendor who sells some of it; two clicks, like every purchase here
  f.vendor = button(f, "", WIDE - 24, 24, function()
    local buy = f.vendor.rows
    if not buy or #buy == 0 then return end
    if f.vendor.sure and GetTime() >= f.vendor.sure then f.vendor.sure = nil; Lists:BuyFromVendor(buy)
    else f.vendor.sure = GetTime() + 0.5 end
    SW.Paint()
  end)
  return f
end

function SW.Tip(r)
  local d = r.d
  if not d or choosing then return end
  GameTooltip:SetOwner(r, "ANCHOR_LEFT"); GameTooltip:SetItemByID(d.id); GameTooltip:AddLine(" ")
  if d.full then GameTooltip:AddLine("You have all you need.", 0.45, 0.9, 0.55)
  else
    GameTooltip:AddLine(("%d more: %s%s"):format(d.short, d.where, (d.cost or 0) > 0 and (", about " .. plain(d.cost)) or ""), 1, 1, 1, true)
    if d.mail > 0 then GameTooltip:AddLine(("%d bought and still in the mail"):format(d.mail), 0.8, 0.8, 0.8) end
    GameTooltip:AddLine(d.source == "Vendor" and "Click: arrow to the nearest vendor" or "Click: find it on the auction house", 0.7, 0.7, 0.7)
    GameTooltip:AddLine("Right-click: arrow to where it's sold, gathered or dropped", 0.7, 0.7, 0.7, true)
  end
  GameTooltip:Show()
end
function SW.Click(d, mouse)
  if not d then return end
  if choosing then state().scope = d.scope; choosing, top = false, 0; SW.Refresh(); return end
  if GL.UI.ItemClick(d.id) then return end
  if mouse == "RightButton" then GL.Reagents.Go(d.id)
  elseif d.source == "Vendor" and GL.Reagents.NearestVendor(d.id) then GL.Reagents.GoVendor(d.id)
  else GL.UI.kit.findInAH(GL.ItemName(d.id), select(2, GL.ItemInfo(d.id))) end
end

function SW.Paint()
  if not (f and f:IsShown()) then return end
  local C = GL.UI.kit.C
  local scope, folded = SW.Scope(), state().folded
  local done = lines.done or 0
  f.fold.label:SetText(folded and "+" or "-")
  f.count:SetText(#lines > 0 and ("%d of %d"):format(done, #lines) or "")
  f.pick.label:SetText(SW.Name(scope)); f.pick.hint:SetText(choosing and "close" or "choose")
  f.bar:SetWidth(math.max(1, (WIDE - 28) * (#lines > 0 and done / #lines or 0)))
  for _, w in ipairs({ f.pick, f.track, f.bar }) do w:SetShown(not folded) end
  if folded then
    for _, r in ipairs(rows) do r:Hide() end
    for _, w in ipairs({ f.empty, f.more, f.cost, f.clear, f.vendor }) do w:Hide() end
    f:SetHeight(40)
    return
  end
  local data = choosing and SW.Choices() or lines
  top = math.max(0, math.min(top, #data - MAX))
  local shown = math.min(#data, MAX)
  for i, r in ipairs(rows) do
    local d = data[i + top]
    r.d = d; r:SetShown(d ~= nil)
    if d then
      r.gone:SetShown(choosing and d.scope ~= nil); r.n:SetShown(not choosing)
      for _, t in ipairs({ r.icon, r.icon.ring }) do t:SetShown(not choosing or d.scope ~= nil) end
      if choosing then
        local rec = type(d.scope) == "number" and Lists:Recipe(d.scope)
        r.icon:SetTexture(rec and GL.ItemIcon(rec.item) or "Interface\\Icons\\INV_Misc_Book_09"); r.icon:SetDesaturated(false)
        r.name:SetText(SW.Name(d.scope)); r.name:SetTextColor(unpack(d.scope == scope and C.gold or C.text))
      else
        r.icon:SetTexture(GL.ItemIcon(d.id)); r.icon:SetDesaturated(d.full)
        r.name:SetText(GL.ItemName(d.id)); r.name:SetTextColor(unpack(d.full and C.muted or C.text))
        r.n:SetText(("%d / %d"):format(d.have, d.need)); r.n:SetTextColor(unpack(d.full and C.green or d.have > 0 and C.amber or C.text))
      end
    end
  end
  local none = #data == 0
  f.empty:SetShown(none); f.empty:SetText("Nothing on the list. Add a craft, or a whole guide from the Leveling page.")
  local y = -74 - (none and 40 or shown * ROW)
  f.more:SetShown(#data > MAX)
  if #data > MAX then f.more:SetText(("%d-%d of %d, scroll for the rest"):format(top + 1, top + shown, #data)); f.more:ClearAllPoints(); f.more:SetPoint("TOPLEFT", 12, y - 3); y = y - 16 end
  local buy, total = {}, 0
  if not choosing and plan then buy, total = Lists:AtVendor(plan) end
  f.vendor.rows = buy; f.vendor:SetShown(#buy > 0)
  if #buy > 0 then
    f.vendor.label:SetText((f.vendor.sure and "Confirm: spend " or ("Buy %d here for "):format(#buy)) .. plain(total)); f.vendor:SetActive(f.vendor.sure ~= nil)
    f.vendor:ClearAllPoints(); f.vendor:SetPoint("TOPLEFT", 12, y - 6); y = y - 30
  else f.vendor.sure = nil end
  f.cost:SetShown(not choosing and #lines > 0); f.clear:SetShown(next(Lists:Queue()) ~= nil)
  f.cost:SetText(#lines > 0 and done == #lines and "|cff73e68cYou have everything|r" or plan and ("%s to go%s"):format(plan.spend > 0 and plain(plan.spend) or "No cost", plan.unknown > 0 and ", " .. plan.unknown .. " unpriced" or "") or "")
  f.cost:ClearAllPoints(); f.cost:SetPoint("TOPLEFT", 14, y - 12)
  f.clear.label:SetText(armed and "Sure?" or scope and not choosing and "Clear this" or "Clear all"); f.clear:SetActive(armed ~= nil)
  f.clear:ClearAllPoints(); f.clear:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, y - 8)
  f:SetHeight(-y + 40)
end

local owned = {}
function SW.Refresh()
  local on = GL.settings.shopWindow ~= false and not state().closed and next(Lists:Queue()) ~= nil
  if not on then choosing = false; if f then f:Hide() end return end
  if not f then build() end
  lines, lines.done = {}, 0
  local all, done = SW.Lines()
  for pass = 1, 2 do for _, d in ipairs(all) do if d.full == (pass == 2) then lines[#lines + 1] = d end end end
  lines.done = done
  wipe(owned); for _, d in ipairs(lines) do owned[d.id] = GL.Owned(d.id) end
  f:Show(); SW.Paint()
end
-- bring it up: on a guide when one was just added, otherwise on everything
function SW.Open(scope)
  if GL.settings.shopWindow == false and scope ~= nil then return end -- (turned off: only the Pop out button opens it)
  GL.settings.shopWindow = true
  state().closed, state().folded, choosing, top = nil, nil, false, 0
  if scope ~= nil then state().scope = type(scope) == "string" and scope or nil end
  if not next(Lists:Queue()) then GL:Print("Your shopping list is empty. Add a craft, or a whole guide from the Leveling page.") end
  SW.Refresh()
end
function SW.Toggle()
  if f and f:IsShown() then state().closed = true; f:Hide() else SW.Open() end
end
function SW.Frame() return f end

-- ---------------------------------------------------------------- keeping up
local queued
local function soon(wait)
  if queued then return end
  queued = true
  C_Timer.After(wait or 0.2, function() queued = false; SW.Refresh() end)
end
GL:On("LIST_CHANGED", function() soon() end)
GL:On("DATA_CHANGED", function() if f and f:IsShown() then soon(3) end end)
GL:On("BAG_UPDATE_DELAYED", GL.Timed("shopping window", function()
  if not (f and f:IsShown()) then return end
  for id, n in pairs(owned) do if GL.Owned(id) ~= n then soon(); return end end -- (only when something on it changed)
end))
GL:On("READY", function() C_Timer.After(4, SW.Refresh) end)
