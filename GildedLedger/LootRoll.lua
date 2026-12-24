-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Loot rolls: Gilded Ledger's own Need / Greed / Pass window in place of the game's. Each roll shows the item, what
-- it means for you and a suggestion, lit up:
--   Need  - an upgrade you can wear now (scored like the "Upgrade +12%" tooltip line: your spec's stat weights against
--           what you wear in that slot), or a recipe for one of your professions that you don't know yet.
--   Greed - everything else, with what it's worth: the auction house, a vendor, or disenchanting it.
-- The suggestion only lights a button; you still click. Your roll is the game's own (RollOnLoot), and a Bind on Pickup
-- item still asks the game's usual "are you sure" first. If anything goes wrong building a roll, the game's own roll
-- window stays for that roll.
local _, GL = ...
local UI = GL.UI
local kit = UI.kit
local C, box, text, button = kit.C, kit.box, kit.text, kit.button
local LR = {}
GL.LootRoll = LR
GL.defaults.lootRolls = true
GL.Register("START_LOOT_ROLL", "CANCEL_LOOT_ROLL", "LOOT_ROLLS_COMPLETE", "CHAT_MSG_LOOT")

LR.NEED, LR.GREED, LR.DE, LR.PASS = 1, 2, 3, 0
LR.MIN_GAIN = 0.02 -- an upgrade has to be at least 2% better to suggest Need
LR.cards, LR.mine = {}, {} -- the cards on screen; roll IDs this window handles (the game's frame hides for them)

local function money(c) return c and c > 0 and GL.Money(c, true) or nil end
local function qualityHex(q)
  local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
  return c and c.hex or "|cffffffff"
end

-- ------------------------------------------------------------------ what the item means for you
-- the lines of an item's tooltip, for a roll (or a link, in the test roll)
local scan
local function tipLines(rollID, link)
  local lines = {}
  if C_TooltipInfo then
    local data = rollID and rollID > 0 and C_TooltipInfo.GetLootRollItem and C_TooltipInfo.GetLootRollItem(rollID)
      or (link and C_TooltipInfo.GetHyperlink and C_TooltipInfo.GetHyperlink(link))
    for _, l in ipairs(data and data.lines or {}) do
      lines[#lines + 1] = { l.leftText or "", l.leftColor }
    end
    if #lines > 0 then return lines end
  end
  if not CreateFrame then return lines end
  if not scan then
    scan = CreateFrame("GameTooltip", "GildedLedgerRollScan", nil, "GameTooltipTemplate")
    if scan.SetOwner then scan:SetOwner(WorldFrame, "ANCHOR_NONE") end
  end
  if not (scan.ClearLines and scan.NumLines) then return lines end
  scan:ClearLines()
  if rollID and rollID > 0 and scan.SetLootRollItem then scan:SetLootRollItem(rollID) elseif link and scan.SetHyperlink then scan:SetHyperlink(link) end
  for i = 1, scan:NumLines() or 0 do
    local fs = _G["GildedLedgerRollScanTextLeft" .. i]
    if fs then
      local r, g, b = fs:GetTextColor()
      lines[#lines + 1] = { fs:GetText() or "", { r = r, g = g, b = b } }
    end
  end
  return lines
end
local function red(color) return color and (color.r or 0) > 0.9 and (color.g or 1) < 0.2 and (color.b or 1) < 0.2 end

-- your professions and their skill: { ["Tailoring"] = 125 }
function LR.Skills()
  local out = {}
  if GetProfessions and GetProfessionInfo then
    for _, i in ipairs({ GetProfessions() }) do
      if i then local name, _, rank = GetProfessionInfo(i); if name then out[name] = rank end end
    end
  end
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() do
      local name, header, _, rank = GetSkillLineInfo(i)
      if name and not header and rank then out[name] = out[name] or rank end
    end
  end
  return out
end

-- a recipe: { prof, need, known, mine }
function LR.Recipe(id, rollID, link)
  local classID = GL.ItemClass(id)
  if classID ~= 9 then return nil end
  local r = {}
  local known = ITEM_SPELL_KNOWN or "Already known"
  for _, l in ipairs(tipLines(rollID, link)) do
    local t = l[1]
    if t == known then r.known = true end
    local prof, n = t:match("^Requires (%a[%a ]-) %((%d+)%)$")
    if prof then r.prof, r.need, r.tooLow = prof, tonumber(n), red(l[2]) end
  end
  if r.prof then
    local skill = LR.Skills()[r.prof]
    r.mine = skill ~= nil
    r.skill = skill
    if skill and r.need then r.tooLow = skill < r.need end
  end
  return r
end

-- what it's worth to sell: best of the auction house (after the cut), a vendor, and disenchanting (if you can)
function LR.Worth(id, link, quality, bop)
  local out = {}
  local cut = 1 - GL.Cut() / 100
  local e = not bop and GL.Lowest and GL.Lowest(id)
  if e and e.min then out.ah = math.floor(e.min * cut) end
  out.vendor = GL.SellPrice(id)
  local DE = GL.Disenchant
  if DE and DE.Info and (LR.Skills()["Enchanting"] or 0) > 0 then
    local info = DE:Info({ itemID = id, link = link })
    if info then out.de = DE:Value(DE:Outcomes(info.quality, info.ilvl, info.weapon)); if out.de then out.de = math.floor(out.de * cut) end end
  end
  local best, how = 0, nil
  for k, v in pairs({ ah = out.ah, vendor = out.vendor, de = out.de }) do if v and v > best then best, how = v, k end end
  out.best, out.how = best, how
  return out
end

-- The advice for a roll: { pick = LR.NEED / LR.GREED / LR.PASS, why = "...", worth = "..." }
function LR.Advise(d)
  local id, link = d.id, d.link
  local a = { pick = LR.GREED }
  local w = LR.Worth(id, link, d.quality, d.bop)
  local parts = {}
  if w.ah and w.ah > 0 then parts[#parts + 1] = "AH " .. money(w.ah) end
  if w.vendor and w.vendor > 0 then parts[#parts + 1] = "vendor " .. money(w.vendor) end
  if w.de and w.de > 0 then parts[#parts + 1] = "disenchant " .. money(w.de) end
  a.worth = table.concat(parts, "  -  ")
  a.value = w.best
  -- gear: an upgrade for your spec?
  local U = GL.Upgrades
  local score, worn, role, req
  if U and U.Compare and link then score, worn, role, req = U.Compare(link) end -- (not "U and U.Compare(link)": that keeps one value)
  local level = UnitLevel and UnitLevel("player") or 1
  if score then
    local gain = worn > 0 and (score - worn) / worn or math.huge
    if gain >= LR.MIN_GAIN then
      local pct = worn > 0 and ("+%d%%"):format(math.floor(gain * 100 + 0.5)) or "empty slot"
      if req and req > level then
        a.why = ("Upgrade for %s (%s) once you're level %d"):format(role or "you", pct, req)
        a.later = true
      else
        a.pick = LR.NEED
        a.why = ("Upgrade for %s: %s"):format(role or "you", pct)
      end
    else
      a.why = gain > -0.005 and ("About the same as yours for %s"):format(role or "you") or ("Worse than yours for %s"):format(role or "you")
    end
  elseif d.classID == 2 or d.classID == 4 then
    local equip = d.equipLoc and d.equipLoc ~= "" and d.equipLoc ~= "INVTYPE_NON_EQUIP_IGNORE" and d.equipLoc ~= "INVTYPE_NON_EQUIP"
    if equip then a.why = "Not for you (your class or spec can't use it well)" end
  end
  -- a recipe for your profession that you don't know
  local r = LR.Recipe(id, d.rollID, link)
  if r then
    if r.known then a.why = "Recipe you already know"
    elseif r.mine then
      a.pick = LR.NEED
      a.why = r.tooLow and ("Recipe for your %s (needs %d, you have %d)"):format(r.prof, r.need or 0, r.skill or 0)
        or ("Recipe for your %s - you don't know it"):format(r.prof)
    elseif r.prof then a.why = ("Recipe for %s (not one of yours)"):format(r.prof) end
  end
  -- what the game allows
  if a.pick == LR.NEED and d.canNeed == false then a.pick = LR.GREED; a.why = (a.why or "") .. "  (Need isn't allowed for this)" end
  if a.pick == LR.GREED and d.canGreed == false then a.pick = LR.PASS end
  if a.pick == LR.GREED and not a.why then
    a.why = (w.best or 0) > 0 and ("Worth %s to sell%s"):format(money(w.best), w.how == "de" and " (disenchanted)" or w.how == "vendor" and " (vendor)" or "")
      or "Nothing in it for you"
  end
  return a
end

-- ------------------------------------------------------------------ the cards
local CARD_W, CARD_H = 400, 116
local anchor
-- 2.63.0: the cards sit around the middle of the screen. They used to grow up from near the bottom, and a card with
-- everyone's rolls and the winner on it got tall enough to go off the top. rollPos is now the stack's center,
-- relative to the screen's center (older saved spots are dropped once: they were the bottom edge's).
local function getAnchor()
  if anchor then return anchor end
  anchor = CreateFrame("Frame", "GildedLedgerRollAnchor", UIParent)
  anchor:SetSize(CARD_W, 20); anchor:SetMovable(true)
  local pos = GL.settings.rollPos
  if pos and pos.center then anchor:SetPoint("CENTER", UIParent, "CENTER", pos[1] or 0, pos[2] or 0)
  else GL.settings.rollPos = nil; anchor:SetPoint("CENTER", UIParent, "CENTER", 0, 0) end
  return anchor
end
LR.Anchor = getAnchor
local LABEL = { [LR.NEED] = "Need", [LR.GREED] = "Greed", [LR.DE] = "Disenchant", [LR.PASS] = "Pass" }

local function layout()
  local a = getAnchor()
  local shown, total = {}, 0
  for _, c in ipairs(LR.cards) do
    if c:IsShown() then shown[#shown + 1] = c; total = total + (c.h or CARD_H) end
  end
  if #shown == 0 then return end
  total = total + (#shown - 1) * 6
  -- the stack's middle on the anchor, moved back inside the screen if it would cross an edge
  local sh = (UIParent.GetHeight and UIParent:GetHeight()) or 768
  local _, ay = a:GetCenter(); ay = ay or sh / 2
  local top = ay + total / 2
  local shift = 0
  if top > sh - 10 then shift = (sh - 10) - top end
  if top + shift - total < 10 then shift = shift + (10 - (top + shift - total)) end
  if total > sh - 20 then shift = (sh - 10) - top end   -- taller than the screen: keep the top (newest) in view
  local y = total / 2 + shift
  for _, c in ipairs(shown) do
    c:ClearAllPoints(); c:SetPoint("TOP", a, "CENTER", 0, y); y = y - (c.h or CARD_H) - 6
  end
  LR.lastShift = shift
end
LR.Layout = layout

local function newCard()
  local c = box(UIParent, CARD_W, CARD_H, "window")
  c:SetFrameStrata("HIGH"); c:SetClampedToScreen(true)
  c:EnableMouse(true); c:RegisterForDrag("LeftButton")
  c:SetScript("OnDragStart", function() getAnchor():StartMoving() end)
  c:SetScript("OnDragStop", function()
    local a = getAnchor(); a:StopMovingOrSizing()
    local x, y = a:GetCenter(); local ux, uy = UIParent:GetCenter()
    a:ClearAllPoints(); a:SetPoint("CENTER", UIParent, "CENTER", (x or ux) - ux, (y or uy) - uy)
    GL.settings.rollPos = { (x or ux) - ux, (y or uy) - uy, center = true }
    layout()
  end)
  c.icon = kit.icon(c, 40); c.icon:SetPoint("TOPLEFT", 14, -14)
  c.iconHit = CreateFrame("Button", nil, c); c.iconHit:SetAllPoints(c.icon)
  c.iconHit:SetScript("OnEnter", function(self)
    local d = c.d
    if not d then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    if d.rollID > 0 and GameTooltip.SetLootRollItem then GameTooltip:SetLootRollItem(d.rollID) else GameTooltip:SetHyperlink(d.link) end
    GameTooltip:Show()
  end)
  c.iconHit:SetScript("OnLeave", function() GameTooltip:Hide() end)
  c.iconHit:SetScript("OnClick", function() if c.d and IsModifiedClick and IsModifiedClick() and HandleModifiedItemClick then HandleModifiedItemClick(c.d.link) end end)
  c.count = text(c, 11, C.text, "RIGHT"); c.count:SetPoint("BOTTOMRIGHT", c.icon, "BOTTOMRIGHT", -1, 2)
  c.name = text(c, 13, C.text); c.name:SetPoint("TOPLEFT", 64, -13); c.name:SetWidth(CARD_W - 120)
  c.sub = text(c, 10, C.muted); c.sub:SetPoint("TOPLEFT", 64, -31); c.sub:SetWidth(CARD_W - 80)
  c.why = text(c, 11, C.text); c.why:SetPoint("TOPLEFT", 64, -46); c.why:SetWidth(CARD_W - 80)
  c.time = text(c, 10, C.muted, "RIGHT"); c.time:SetPoint("TOPRIGHT", -14, -14); c.time:SetWidth(50)
  -- the time left
  c.track = c:CreateTexture(nil, "ARTWORK"); c.track:SetPoint("BOTTOMLEFT", 14, 9); c.track:SetSize(CARD_W - 28, 3)
  c.track:SetColorTexture(1, 1, 1, 0.08)
  c.bar = c:CreateTexture(nil, "OVERLAY"); c.bar:SetPoint("LEFT", c.track, "LEFT"); c.bar:SetSize(CARD_W - 28, 3)
  c.bar:SetColorTexture(0.85, 0.68, 0.3, 0.9)
  c.buttons = {}
  local x = 64
  for _, t in ipairs({ LR.NEED, LR.GREED, LR.DE, LR.PASS }) do
    local b = button(c, LABEL[t], t == LR.DE and 92 or 72, 24, function() LR.Roll(c, t) end)
    b.rollType = t
    b:SetPoint("TOPLEFT", x, -66)
    b:HookScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(LABEL[t], 1, 0.82, 0)
      if self.reason then GameTooltip:AddLine(self.reason, 1, 0.4, 0.4, true) end
      if c.d and c.d.advice and c.d.advice.pick == t then GameTooltip:AddLine("Gilded Ledger suggests this one.", 0.45, 0.9, 0.55, true) end
      GameTooltip:Show()
    end)
    b:HookScript("OnLeave", function() GameTooltip:Hide() end)
    c.buttons[t] = b
    x = x + (t == LR.DE and 96 or 76)
  end
  c.star = text(c, 10, { 0.45, 0.9, 0.55, 1 }, "CENTER"); c.star:SetText("suggested")
  -- 2.61.0: everyone's choices and rolls, in two columns under the buttons (or in their place once you've chosen)
  c.rows = {}
  c.rollHead = text(c, 10, C.muted); c.rollHead:SetWidth(CARD_W - 80)
  c.more = text(c, 10, C.muted)
  c.close = button(c, "x", 20, 18, function() if c.d then LR.Remove(c.d.rollID) end end)
  c.close:SetPoint("TOPRIGHT", -8, -30); c.close:Hide()
  c:SetScript("OnUpdate", function(self, dt)
    self.tick = (self.tick or 0) + dt
    if self.tick < 0.1 then return end
    self.tick = 0
    local d = self.d
    if not d then return end
    local left = d.rollID > 0 and GetLootRollTimeLeft and GetLootRollTimeLeft(d.rollID) or math.max(0, d.ends - GetTime() * 1000)
    local frac = d.total > 0 and math.max(0, math.min(1, left / d.total)) or 0
    self.bar:SetWidth(math.max(1, (CARD_W - 28) * frac))
    self.time:SetText(d.doneAt and "" or ("%ds"):format(math.ceil(left / 1000)))
    self.bar:SetShown(not d.doneAt); self.track:SetShown(not d.doneAt)
    -- a finished roll stays up a little so you can see who got it; one that ended with no result goes sooner
    local now = GetTime()
    if d.doneAt and now - d.doneAt > LR.KEEP then LR.Remove(d.rollID)
    elseif d.endedAt and now - d.endedAt > LR.KEEP_NO_RESULT then LR.Remove(d.rollID)
    elseif d.rollID < 0 and left <= 0 and not d.chosen then LR.Remove(d.rollID) end
  end)
  c:Hide()
  return c
end

function LR.Show(d)
  local c
  for _, x in ipairs(LR.cards) do if not x:IsShown() then c = x; break end end
  if not c then c = newCard(); LR.cards[#LR.cards + 1] = c end
  c.d = d
  d.rolls = d.rolls or {}
  d.advice = LR.Advise(d)
  local a = d.advice
  c.icon:SetTexture(d.texture or (GL.ItemIcon and GL.ItemIcon(d.id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
  local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[d.quality or 1]
  if c.icon.ring and q then c.icon.ring:SetVertexColor(q.r, q.g, q.b) end
  c.count:SetText((d.count or 1) > 1 and d.count or "")
  c.name:SetText(qualityHex(d.quality) .. (d.name or "?") .. "|r")
  local kind = {}
  kind[#kind + 1] = d.bop and "Binds when picked up" or "Binds when equipped / tradable"
  local _, _, _, ilvl, _, _, sub = GL.ItemFull(d.id)
  if sub and sub ~= "" then kind[#kind + 1] = sub end
  if ilvl and ilvl > 1 then kind[#kind + 1] = "item level " .. ilvl end
  c.sub:SetText(table.concat(kind, "  -  ") .. (a.worth ~= "" and ("     |cffd8b86a" .. a.worth .. "|r") or ""))
  local col = a.pick == LR.NEED and "|cff73e68c" or a.pick == LR.PASS and "|cffb39e7d" or "|cffffd36a"
  c.why:SetText(("%s%s:|r %s"):format(col, LABEL[a.pick], a.why or ""))
  local allowed = { [LR.NEED] = d.canNeed ~= false, [LR.GREED] = d.canGreed ~= false, [LR.DE] = d.canDE == true, [LR.PASS] = true }
  local reason = { [LR.NEED] = d.reasonNeed, [LR.GREED] = d.reasonGreed, [LR.DE] = d.reasonDE }
  for t, b in pairs(c.buttons) do
    b:SetShown(t ~= LR.DE or d.canDE ~= nil)
    if b.SetEnabled then b:SetEnabled(allowed[t]) end
    b:SetAlpha(allowed[t] and 1 or 0.4)
    b.reason = not allowed[t] and (type(reason[t]) == "string" and reason[t] or "Not allowed for this item.") or nil
    if b.art and b.art.Set then b.art:Set(t == a.pick and "button_on" or "button") end
  end
  -- Pass moves left when there's no Disenchant
  c.buttons[LR.PASS]:ClearAllPoints()
  c.buttons[LR.PASS]:SetPoint("TOPLEFT", d.canDE ~= nil and 312 or 216, -66)
  local sb = c.buttons[a.pick]
  c.star:ClearAllPoints(); c.star:SetPoint("TOP", sb, "BOTTOM", 0, -1); c.star:SetShown(sb ~= nil)
  c:Show()
  LR.PaintRolls(c)
  return c
end

-- ------------------------------------------------------------------ 2.61.0: everyone's rolls
LR.KEEP, LR.KEEP_NO_RESULT = 20, 30   -- seconds a finished roll stays up
LR.MAX_ROWS = 10
local RANK = { [LR.NEED] = 4, [LR.DE] = 2, [LR.GREED] = 3, [LR.PASS] = 1 }
local CHOICE_COL = { [LR.NEED] = "|cff73e68c", [LR.GREED] = "|cffffd36a", [LR.DE] = "|cffb48cff", [LR.PASS] = "|cff9a8f80" }
function LR.AddRoll(d, who, choice, roll)
  d.rolls = d.rolls or {}
  local me = UnitName and UnitName("player")
  for _, r in ipairs(d.rolls) do
    if r.who == who then
      r.choice = choice or r.choice; r.roll = roll or r.roll
      return r
    end
  end
  local r = { who = who, choice = choice, roll = roll, me = who == me }
  d.rolls[#d.rolls + 1] = r
  return r
end
local function nameCol(who)
  local ok, _, cls = pcall(function() return UnitClass(who) end)
  local cc = ok and cls and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
  return cc and ("|cff%02x%02x%02x"):format(cc.r * 255, cc.g * 255, cc.b * 255) or "|cffe8dcc8"
end
function LR.PaintRolls(c)
  local d = c.d
  if not d then return end
  local list = {}
  for _, r in ipairs(d.rolls or {}) do list[#list + 1] = r end
  table.sort(list, function(a, b)
    if (a.who == d.winner) ~= (b.who == d.winner) then return a.who == d.winner end
    local ra, rb = RANK[a.choice] or 0, RANK[b.choice] or 0
    if ra ~= rb then return ra > rb end
    if (a.roll or -1) ~= (b.roll or -1) then return (a.roll or -1) > (b.roll or -1) end
    return a.who < b.who
  end)
  local chosen = d.chosen ~= nil or d.doneAt ~= nil or d.endedAt ~= nil
  for _, b in pairs(c.buttons) do if chosen then b:Hide() end end
  if chosen then c.star:Hide() end
  local top = chosen and -66 or -104
  local shown = math.min(#list, LR.MAX_ROWS)
  -- the heading: what happened
  local head
  if d.winner then
    local w = d.winnerRoll
    head = ("|cffffd36aWon by %s%s|r"):format(d.winner == (UnitName and UnitName("player")) and "you" or d.winner,
      w and (" - %s %d"):format(LABEL[w.choice] or "", w.roll or 0) or "")
  elseif d.allPassed then head = "|cff9a8f80Everyone passed|r"
  elseif #list > 0 then head = chosen and ("You chose %s%s|r - waiting for the others"):format(CHOICE_COL[d.chosen] or "", LABEL[d.chosen] or "?") or "Rolls so far"
  end
  if chosen and d.chosen and not d.winner and not d.allPassed and #list > 0 and not head then head = "" end
  c.rollHead:ClearAllPoints(); c.rollHead:SetPoint("TOPLEFT", 64, top)
  c.rollHead:SetText(head or ""); c.rollHead:SetShown(head ~= nil)
  local y0 = top - (head and 16 or 0)
  for i = 1, math.max(shown, #c.rows) do
    local fs = c.rows[i]
    if not fs and i <= shown then fs = text(c, 11, C.text); fs:SetWidth((CARD_W - 84) / 2); c.rows[i] = fs end
    if fs then
      local r = list[i]
      if i <= shown and r then
        local colI, line = (i - 1) % 2, math.floor((i - 1) / 2)
        fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", 64 + colI * ((CARD_W - 84) / 2 + 4), y0 - line * 16)
        local nm = r.me and "You" or r.who
        local mark = (d.winner and r.who == d.winner) and "|cffffd36a* |r" or ""
        fs:SetText(("%s%s%s|r  %s%s|r%s"):format(mark, nameCol(r.who), nm, CHOICE_COL[r.choice] or "|cffb39e7d", r.choice and LABEL[r.choice] or "...",
          r.roll and ("  |cffffffff%d|r"):format(r.roll) or ""))
        fs:Show()
      else fs:Hide() end
    end
  end
  c.more:ClearAllPoints(); c.more:SetPoint("TOPLEFT", 64, y0 - math.ceil(shown / 2) * 16)
  c.more:SetText(#list > shown and ("and %d more"):format(#list - shown) or ""); c.more:SetShown(#list > shown)
  c.close:SetShown(chosen)
  local lines = math.ceil(shown / 2) + (#list > shown and 1 or 0)
  local need = -y0 + lines * 16 + 22
  c.h = math.max(chosen and 96 or CARD_H, (shown > 0 or head) and need or 0)
  c:SetHeight(c.h)
  layout()
end

-- the game's loot messages, turned back into who chose what and who rolled what. The patterns come from the
-- game's own text (so they follow the client's language), with the English as a fallback.
local MSGS = {   -- (in the order they're tried: the most specific first)
  { "LOOT_ROLL_NEED_SELF", "You have selected Need for: %s", "choice", LR.NEED, { "item" }, true },
  { "LOOT_ROLL_GREED_SELF", "You have selected Greed for: %s", "choice", LR.GREED, { "item" }, true },
  { "LOOT_ROLL_DISENCHANT_SELF", "You have selected Disenchant for: %s", "choice", LR.DE, { "item" }, true },
  { "LOOT_ROLL_PASSED_SELF_AUTO", "You automatically passed on: %s because you cannot loot that item.", "choice", LR.PASS, { "item" }, true },
  { "LOOT_ROLL_PASSED_SELF", "You passed on: %s", "choice", LR.PASS, { "item" }, true },
  { "LOOT_ROLL_YOU_WON", "You won: %s", "won", nil, { "item" }, true },
  { "LOOT_ROLL_ALL_PASSED", "Everyone passed on: %s", "allpass", nil, { "item" } },
  { "LOOT_ROLL_PASSED_AUTO", "%s automatically passed on: %s because he cannot loot that item.", "choice", LR.PASS, { "who", "item" } },
  { "LOOT_ROLL_PASSED_AUTO_FEMALE", "%s automatically passed on: %s because she cannot loot that item.", "choice", LR.PASS, { "who", "item" } },
  { "LOOT_ROLL_ROLLED_NEED", "Need Roll - %d for %s by %s", "roll", LR.NEED, { "roll", "item", "who" } },
  { "LOOT_ROLL_ROLLED_GREED", "Greed Roll - %d for %s by %s", "roll", LR.GREED, { "roll", "item", "who" } },
  { "LOOT_ROLL_ROLLED_DE", "Disenchant Roll - %d for %s by %s", "roll", LR.DE, { "roll", "item", "who" } },
  { "LOOT_ROLL_NEED", "%s has selected Need for: %s", "choice", LR.NEED, { "who", "item" } },
  { "LOOT_ROLL_GREED", "%s has selected Greed for: %s", "choice", LR.GREED, { "who", "item" } },
  { "LOOT_ROLL_DISENCHANT", "%s has selected Disenchant for: %s", "choice", LR.DE, { "who", "item" } },
  { "LOOT_ROLL_PASSED", "%s passed on: %s", "choice", LR.PASS, { "who", "item" } },
  { "LOOT_ROLL_WON", "%s won: %s", "won", nil, { "who", "item" } },
}
-- a format string ("%s won: %s", or "%2$s ... %1$s") as a pattern, and which argument each capture is
function LR.Pattern(fmt)
  local order, n = {}, 0
  local p = fmt:gsub("%%(%d)%$([sd])", function(i, t) n = n + 1; order[n] = tonumber(i); return "\1" .. t end)
  p = p:gsub("%%([sd])", function(t) n = n + 1; order[n] = n; return "\1" .. t end)
  p = p:gsub("([%(%)%.%+%-%*%?%[%]%^%$%%])", "%%%1")
  p = p:gsub("\1s", "(.-)"):gsub("\1d", "(%%d+)")
  return "^" .. p .. "$", order
end
local compiled
local function patterns()
  if compiled then return compiled end
  compiled = {}
  for _, m in ipairs(MSGS) do
    local fmt = rawget(_G, m[1])
    if type(fmt) ~= "string" or fmt == "" then fmt = m[2] end
    local pat, order = LR.Pattern(fmt)
    compiled[#compiled + 1] = { pat = pat, order = order, kind = m[3], choice = m[4], args = m[5], self = m[6] }
  end
  return compiled
end
function LR.ParseLoot(msg)
  for _, m in ipairs(patterns()) do
    local caps = { msg:match(m.pat) }
    if caps[1] then
      local v = {}
      for k, c in ipairs(caps) do v[m.args[m.order[k]] or k] = c end
      if m.self then v.who = UnitName and UnitName("player") or "You" end
      return m.kind, m.choice, v
    end
  end
end
local function itemID(s) return s and tonumber(s:match("item:(%d+)")) end
-- the card a message is about: the same item, still open (the oldest first)
local function cardFor(item)
  local id = itemID(item)
  for _, c in ipairs(LR.cards) do
    local d = c.d
    if d and c:IsShown() and not d.doneAt and ((id and d.id == id) or (not id and item == d.name)) then return c end
  end
end
function LR.OnLoot(msg)
  if type(msg) ~= "string" then return end
  local kind, choice, v = LR.ParseLoot(msg)
  if not kind then return end
  local c = cardFor(v.item)
  if not c then return end
  local d = c.d
  if kind == "choice" then LR.AddRoll(d, v.who, choice, nil)
  elseif kind == "roll" then LR.AddRoll(d, v.who, choice, tonumber(v.roll))
  elseif kind == "won" then
    d.winner = v.who; d.doneAt = GetTime()
    for _, r in ipairs(d.rolls) do if r.who == v.who then d.winnerRoll = r end end
  elseif kind == "allpass" then d.allPassed = true; d.doneAt = GetTime() end
  LR.PaintRolls(c)
end
GL:On("CHAT_MSG_LOOT", function(msg) LR.OnLoot(msg) end)

function LR.Remove(rollID)
  for _, c in ipairs(LR.cards) do
    if c.d and c.d.rollID == rollID then c.d = nil; c:Hide() end
  end
  LR.mine[rollID] = nil
  layout()
end

function LR.Roll(c, t)
  local d = c.d
  if not d then return end
  if d.rollID > 0 and RollOnLoot then RollOnLoot(d.rollID, t) end
  if d.rollID < 0 then GL:Print(("Test roll: you'd %s on %s."):format(LABEL[t], d.link or d.name or "it")) end
  LR.chosen = { rollID = d.rollID, type = t }
  -- 2.61.0: the card stays, showing everyone's choices and then the rolls and the winner
  -- (a Bind on Pickup Need or Greed still asks the game's own "are you sure" first)
  d.chosen = t
  LR.AddRoll(d, UnitName and UnitName("player") or "You", t, nil)
  LR.PaintRolls(c)
end

-- ------------------------------------------------------------------ the game's rolls
function LR.FromGame(rollID, rollTime)
  local texture, name, count, quality, bop, canNeed, canGreed, canDE, reasonNeed, reasonGreed, reasonDE = GetLootRollItemInfo(rollID)
  if not name then return nil end
  local link = GetLootRollItemLink and GetLootRollItemLink(rollID)
  local id = link and tonumber(link:match("item:(%d+)"))
  local classID, equipLoc
  if id then local _; classID, _, equipLoc = GL.ItemClass(id) end
  -- (the game's reasons are numbers on some clients: show its own text when it has one)
  local function why(r) return type(r) == "number" and _G["LOOT_ROLL_INELIGIBLE_REASON" .. r] or r end
  return { rollID = rollID, total = rollTime or 60000, ends = GetTime() * 1000 + (rollTime or 60000), texture = texture, name = name,
    count = count, quality = quality, bop = bop and true or false, canNeed = canNeed, canGreed = canGreed,
    canDE = canDE == true or nil, reasonNeed = why(reasonNeed), reasonGreed = why(reasonGreed), -- (Disenchant: only where the game offers it)
    reasonDE = why(reasonDE), link = link, id = id, classID = classID, equipLoc = equipLoc }
end

GL:On("START_LOOT_ROLL", function(rollID, rollTime)
  if GL.settings.lootRolls == false then return end
  local ok, d = pcall(LR.FromGame, rollID, rollTime)
  if not ok or not d or not d.id then return end -- (the game's own window stays)
  local shown = pcall(LR.Show, d)
  if shown then LR.mine[rollID] = true; LR.HideGame() end
end)
GL:On("CANCEL_LOOT_ROLL", function(rollID)
  -- the game closes the roll when everyone has chosen or time runs out; keep the card for the results
  for _, c in ipairs(LR.cards) do
    local d = c.d
    if d and d.rollID == rollID then
      if d.chosen or #d.rolls > 0 then d.endedAt = d.endedAt or GetTime(); LR.PaintRolls(c) else LR.Remove(rollID) end
    end
  end
end)

-- the game's roll frames: hidden for the rolls this window has
function LR.HideGame()
  local n = NUM_GROUP_LOOT_FRAMES or 4
  for i = 1, n do
    local f = _G["GroupLootFrame" .. i]
    if f and not f.glHooked and f.HookScript then
      f.glHooked = true
      f:HookScript("OnShow", function(self) if self.rollID and LR.mine[self.rollID] then self:Hide() end end)
    end
    if f and f.IsShown and f:IsShown() and f.rollID and LR.mine[f.rollID] then f:Hide() end
  end
  -- (newer clients put them in a container)
  local holder = rawget(_G, "GroupLootContainer")
  if holder and holder.rollFrames then
    for _, f in pairs(holder.rollFrames) do
      if f and f.rollID and LR.mine[f.rollID] and f.IsShown and f:IsShown() then f:Hide() end
    end
  end
end

-- ------------------------------------------------------------------ /gl rolls test: a pretend roll to place the window
function LR.Test(id)
  id = id or 6094 -- (any item; a test roll does nothing when you click)
  local name, link, quality, _, _, _, _, _, equipLoc, tex = GL.ItemFull(id)
  local classID = GL.ItemClass(id)
  LR.testN = (LR.testN or 0) + 1
  local d = { rollID = -LR.testN, total = 30000, ends = GetTime() * 1000 + 30000, texture = tex, name = name or ("Item " .. id), count = 1,
    quality = quality or 2, bop = true, canNeed = true, canGreed = true, link = link or ("item:" .. id), id = id, classID = classID, equipLoc = equipLoc }
  LR.Show(d)
  GL:Print("A test roll: drag it where you want rolls to appear. Clicking a button does nothing.")
end
function LR.Slash(arg)
  arg = (arg or ""):lower()
  if arg == "test" then LR.Test()
  elseif arg:match("^test%s+%d+") then LR.Test(tonumber(arg:match("%d+")))
  else
    GL.settings.lootRolls = GL.settings.lootRolls == false
    GL:Print("Gilded Ledger's loot rolls: " .. (GL.settings.lootRolls and "on" or "off (the game's own window)") .. ".  /gl rolls test shows a pretend roll.")
  end
end
