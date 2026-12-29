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
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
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
  -- on your wish list: that decides it (2.89.0)
  if d.wish then
    a.pick = LR.NEED
    a.why = d.wishToken and ("Makes %s, on your wish list"):format(GL.Wish.Name(d.wish)) or "It's on your wish list"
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
    if c:IsShown() then shown[#shown + 1] = c; total = total + (c.h or CARD_H) + (c.lead and c.lead + 10 or 0) end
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
    y = y - (c.lead or 0) -- (a wished item's banner sits above its card)
    c:ClearAllPoints(); c:SetPoint("TOP", a, "CENTER", 0, y); y = y - (c.h or CARD_H) - 6 - (c.lead and 10 or 0)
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
  c.rollHead = text(c, 12, C.muted); c.rollHead:SetWidth(CARD_W - 80)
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
    self.time:SetText(("%ds"):format(d.doneAt and math.max(0, math.ceil(d.doneAt + LR.KEEP - GetTime())) or math.ceil(left / 1000)))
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
  if d.wish == nil and GL.Wish then d.wish, d.wishToken = GL.Wish.Match(d.id) end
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
  if GL.Wish then GL.Wish.Dress(c, d.wish, d.wishToken and "TOKEN FOR YOUR WISH LIST!") end
  c:Show()
  LR.PaintRolls(c)
  if d.wish then GL.Wish.Alert(d.link or d.name) end
  return c
end

-- ------------------------------------------------------------------ 2.61.0: everyone's rolls
LR.KEEP, LR.KEEP_NO_RESULT = 5, 15   -- seconds the card stays once the result is in (2.69.0), or when none ever came
LR.MAX_ROWS = 10
local RANK = { [LR.NEED] = 4, [LR.DE] = 2, [LR.GREED] = 3, [LR.PASS] = 1 }
local CHOICE_COL = { [LR.NEED] = "|cff73e68c", [LR.GREED] = "|cffffd36a", [LR.DE] = "|cffb48cff", [LR.PASS] = "|cff9a8f80" }
local function base(name) return (tostring(name or ""):match("^[^%s%-]+")) or name end
-- the name as shown: all of it, realm too for someone from another realm (your own realm is left off)
function LR.FullName(name)
  local first, realm = tostring(name or "?"):match("^([^-]+)%-(.+)$")
  if not first then return name end
  local clean = GL.FullName(name)
  if clean:find(" ", 1, true) then return clean end -- ("First-Surname")
  local mine = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName())
  return mine and mine ~= "" and realm == mine:gsub("[%s%-]", "") and first or name
end
function LR.AddRoll(d, who, choice, roll)
  d.rolls = d.rolls or {}
  who = LR.FullName(who)
  for _, r in ipairs(d.rolls) do
    if r.who == who or (base(r.who) == base(who) and (r.who == base(who) or who == base(who))) then
      if #who > #r.who then if d.winner == r.who then d.winner = who end r.who = who end
      r.choice = choice or r.choice; r.roll = roll or r.roll
      return r
    end
  end
  local r = { who = who, choice = choice, roll = roll, me = GL.IsMe(who) }
  d.rolls[#d.rolls + 1] = r
  return r
end
-- the result is in: who won, with their line (made if nobody saw them roll); the closing clock starts once
function LR.SetWinner(d, who, choice, roll)
  local w = LR.AddRoll(d, who, choice, roll)
  d.winner, d.winnerRoll = w.who, w
  d.doneAt = d.doneAt or GetTime()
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
    head = ("|cffffd36aWon by %s%s|r"):format(w and w.me and "you" or d.winner,
      w and (w.choice or w.roll) and (" - %s%s"):format(LABEL[w.choice] or "rolled", w.roll and (" " .. w.roll) or "") or "")
  elseif d.allPassed then head = "|cff9a8f80Everyone passed|r"
  elseif #list > 0 then head = chosen and ("You chose %s%s|r - waiting for the others"):format(CHOICE_COL[d.chosen] or "", LABEL[d.chosen] or "?") or "Rolls so far"
  end
  if chosen and d.chosen and not d.winner and not d.allPassed and #list > 0 and not head then head = "" end
  c.rollHead:ClearAllPoints(); c.rollHead:SetPoint("TOPLEFT", 64, top)
  c.rollHead:SetText(head or ""); c.rollHead:SetShown(head ~= nil)
  local y0 = top - (head and 20 or 0)
  local ROW = 17
  for i = 1, math.max(shown, #c.rows) do
    local fs = c.rows[i]
    if not fs and i <= shown then
      fs = text(c, 12, C.text)          -- the name: as wide as it needs to be, never cut off
      fs.pick = text(c, 12, C.text, "RIGHT"); fs.pick:SetWidth(76)
      fs.num = text(c, 13, C.text, "RIGHT"); fs.num:SetWidth(34)
      c.rows[i] = fs
    end
    if fs then
      local r = list[i]
      local on = i <= shown and r ~= nil
      if on then
        local y = y0 - (i - 1) * ROW
        local won = d.winner and r.who == d.winner
        fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", 64, y)
        fs.num:ClearAllPoints(); fs.num:SetPoint("TOPRIGHT", c, "TOPRIGHT", -16, y)
        fs.pick:ClearAllPoints(); fs.pick:SetPoint("TOPRIGHT", c, "TOPRIGHT", -54, y)
        fs:SetText(("%s%s%s|r"):format(won and "|cffffd36a* |r" or "", nameCol(r.who), r.me and "You" or r.who))
        fs.pick:SetText((CHOICE_COL[r.choice] or "|cffb39e7d") .. (r.choice and LABEL[r.choice] or "...") .. "|r")
        fs.num:SetText(r.roll and ((won and "|cffffd36a" or "|cffffffff") .. r.roll .. "|r") or (r.choice and r.choice ~= LR.PASS and "|cff8a7a62...|r" or ""))
      end
      fs:SetShown(on); fs.pick:SetShown(on); fs.num:SetShown(on)
    end
  end
  c.more:ClearAllPoints(); c.more:SetPoint("TOPLEFT", 64, y0 - shown * ROW)
  c.more:SetText(#list > shown and ("and %d more"):format(#list - shown) or ""); c.more:SetShown(#list > shown)
  c.close:SetShown(chosen)
  if d.wish and c.wishFrame then
    c.wishFrame.calm = chosen -- (you've chosen: the pulsing stops, the banner stays)
    if d.winnerRoll and d.winnerRoll.me then c.wishFrame.words:SetText("YOU WON IT!") end
  end
  local lines = shown + (#list > shown and 1 or 0)
  local need = -y0 + lines * ROW + 20
  c.h = math.max(chosen and 96 or CARD_H, (shown > 0 or head) and need or 0)
  c:SetHeight(c.h)
  layout()
end

-- the game's loot messages, turned back into who chose what and who rolled what. The patterns come from the
-- game's own text (so they follow the client's language), with the English as a fallback.
-- On Forever most of them start with a link to the loot history ("|HlootHistory:12|h[Loot]|h: Need Roll - 87 for ..."),
-- which holds a number of its own: that part is taken off both the format and the message (2.69.0).
local MSGS = {   -- (in the order they're tried: the most specific first)
  -- with "Detailed Loot Information" off, the game only says who won, and with what
  { "LOOT_ROLL_YOU_WON_NO_SPAM_NEED", "You (Need - %d, Main-Spec) Won: %s", "won", LR.NEED, { "roll", "item" }, true },
  { "LOOT_ROLL_YOU_WON_NO_SPAM_NEED_OFF_SPEC", "You (Need - %d, Off-Spec) Won: %s", "won", LR.NEED, { "roll", "item" }, true },
  { "LOOT_ROLL_YOU_WON_NO_SPAM_GREED", "You (Greed - %d) Won: %s", "won", LR.GREED, { "roll", "item" }, true },
  { "LOOT_ROLL_YOU_WON_NO_SPAM_DE", "You (Disenchant - %d) Won: %s", "won", LR.DE, { "roll", "item" }, true },
  { "LOOT_ROLL_WON_NO_SPAM_NEED", "%s (Need - %d, Main-Spec) Won: %s", "won", LR.NEED, { "who", "roll", "item" } },
  { "LOOT_ROLL_WON_NO_SPAM_NEED_OFF_SPEC", "%s (Need - %d, Off-Spec) Won: %s", "won", LR.NEED, { "who", "roll", "item" } },
  { "LOOT_ROLL_WON_NO_SPAM_GREED", "%s (Greed - %d) Won: %s", "won", LR.GREED, { "who", "roll", "item" } },
  { "LOOT_ROLL_WON_NO_SPAM_DE", "%s (Disenchant - %d) Won: %s", "won", LR.DE, { "who", "roll", "item" } },
  { "LOOT_ROLL_NEED_SELF_OFF_SPEC", "You have selected Need for: %s", "choice", LR.NEED, { "item" }, true },
  { "LOOT_ROLL_ROLLED_NEED_ROLE_BONUS", "Need Roll - %d for %s by %s + Role Bonus", "roll", LR.NEED, { "roll", "item", "who" } },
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
  { "LOOT_ROLL_LOST_ROLL", "You have rolled %s - %d for: %s", "roll", nil, { "how", "roll", "item" }, true },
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
function LR.Unlink(s)
  local bare, n = s:gsub("|HlootHistory:[^|]*|h.-|h%s*:?%s*", "")
  return bare, n > 0
end
local compiled
local function patterns()
  if compiled then return compiled end
  compiled = {}
  for _, m in ipairs(MSGS) do
    local fmt = rawget(_G, m[1])
    if type(fmt) ~= "string" or fmt == "" then fmt = m[2] end
    local bare, linked = LR.Unlink(fmt)
    local pat, order = LR.Pattern(bare)
    if linked and bare:find("%%%d%$") then for k, n in ipairs(order) do order[k] = n - 1 end end -- (numbered: the link was number 1)
    compiled[#compiled + 1] = { pat = pat, order = order, kind = m[3], choice = m[4], args = m[5], self = m[6] }
  end
  return compiled
end
function LR.Recompile() compiled = nil end
function LR.ParseLoot(msg)
  msg = LR.Unlink(msg)
  for _, m in ipairs(patterns()) do
    local caps = { msg:match(m.pat) }
    if caps[1] then
      local v = {}
      for k, c in ipairs(caps) do v[m.args[m.order[k]] or k] = c end
      if m.self then v.who = GL.CharName() end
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
local function lateCard(item)
  local id, best = itemID(item), nil
  for _, c in ipairs(LR.cards) do
    local d = c.d
    if d and c:IsShown() and d.doneAt and id and d.id == id and (not best or d.doneAt > best.d.doneAt) then best = c end
  end
  return best
end
LR.CardFor = cardFor
function LR.OnLoot(msg)
  if GL.QoL and GL.QoL.Plain then msg = GL.QoL.Plain(msg) end -- (hidden from addons in some places)
  if type(msg) ~= "string" then return end
  local kind, choice, v = LR.ParseLoot(msg)
  if not kind then return end
  local c = cardFor(v.item) or (kind ~= "won" and lateCard(v.item))
  if not c then return end
  local d = c.d
  if kind == "choice" then LR.AddRoll(d, v.who, choice, nil)
  elseif kind == "roll" then LR.AddRoll(d, v.who, choice, tonumber(v.roll))
  elseif kind == "won" then
    LR.SetWinner(d, v.who, choice, tonumber(v.roll))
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
  LR.AddRoll(d, GL.CharName(), t, nil)
  LR.PaintRolls(c)
  if d.rollID < 0 then LR.PlayTest(c, d) end
end
-- a test card plays a pretend result, so the names, the numbers and the closing can be seen without a group
function LR.PlayTest(c, d)
  local function step(after, fn) C_Timer.After(after, function() if c.d == d then fn(); LR.PaintRolls(c) end end) end
  local me = GL.CharName()
  step(1, function() LR.AddRoll(d, "Thunderhoofs", LR.GREED); LR.AddRoll(d, "Wintermourne-BloodsailBuccaneers", LR.NEED); LR.AddRoll(d, "Grok", LR.PASS) end)
  step(2.5, function()
    LR.AddRoll(d, me, nil, d.chosen ~= LR.PASS and 42 or nil); LR.AddRoll(d, "Thunderhoofs", nil, 63)
    LR.SetWinner(d, "Wintermourne-BloodsailBuccaneers", LR.NEED, 87)
  end)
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
  local ok, d = pcall(LR.FromGame, rollID, rollTime)
  if not ok or not d or not d.id then return end -- (the game's own window stays)
  if GL.settings.lootRolls == false then
    -- the game's own roll window: a wished item still gets its alert, on a banner of its own
    local wish = GL.Wish and GL.Wish.Match(d.id)
    if wish then GL.Wish.Banner(d.id, d.link, (rollTime or 20000) / 1000); GL.Wish.Alert(d.link or d.name) end
    return
  end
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

-- The game's roll frames, for the rolls this window has (2.66.0): they stay open but can't be seen or clicked, so the
-- game itself closes them when the roll ends. Hiding them, as before, skipped the game's cleanup: their holder is a
-- 256 wide BUTTON near the bottom middle of the screen, it stayed up with nothing in it, and it took the clicks meant
-- for whatever stood behind it (NPCs, quest objects) until a /reload. The holder itself never needs the mouse.
local function eachChild(f, fn, depth)
  fn(f)
  if (depth or 0) > 5 or not f.GetChildren then return end
  for _, c in ipairs({ f:GetChildren() }) do eachChild(c, fn, (depth or 0) + 1) end
end
function LR.Ghost(f)
  if GL.Own(f).ghost then return end
  GL.Own(f).ghost = { alpha = f:GetAlpha() or 1, mouse = {} }
  f:SetAlpha(0)
  eachChild(f, function(c)
    if c.IsMouseEnabled and c:IsMouseEnabled() then GL.Own(f).ghost.mouse[#GL.Own(f).ghost.mouse + 1] = c; c:EnableMouse(false) end
  end)
end
function LR.Unghost(f)
  local g = GL.Own(f).ghost
  if not g then return end
  GL.Own(f).ghost = nil
  f:SetAlpha(g.alpha)
  for _, c in ipairs(g.mouse) do c:EnableMouse(true) end
end
function LR.FreeHolder()
  local holder = rawget(_G, "GroupLootContainer")
  if holder and holder.EnableMouse then holder:EnableMouse(false) end
end
function LR.HideGame()
  LR.FreeHolder()
  for i = 1, NUM_GROUP_LOOT_FRAMES or 4 do
    local f = _G["GroupLootFrame" .. i]
    if f and not GL.Own(f).hooked and f.HookScript then
      GL.Own(f).hooked = true
      f:HookScript("OnShow", function(self) if self.rollID and LR.mine[self.rollID] then LR.Ghost(self) else LR.Unghost(self) end end)
      f:HookScript("OnHide", function(self) LR.Unghost(self) end)
    end
    if f and f.IsShown and f:IsShown() and f.rollID and LR.mine[f.rollID] then LR.Ghost(f) end
  end
end
GL:On("READY", function() LR.FreeHolder() end)

-- Boss loot: the game keeps the whole roll (who, what, the number, the winner) in its loot history. That works in
-- dungeons, where chat lines can be hidden from addons.
local STATE = { [0] = LR.NEED, [1] = LR.NEED, [2] = LR.GREED, [3] = LR.GREED, [5] = LR.PASS } -- (4: hasn't chosen yet)
local plain = function(v) if GL.QoL and GL.QoL.Plain then return GL.QoL.Plain(v) end return v end
function LR.OnHistory(encounterID, key)
  local H = rawget(_G, "C_LootHistory")
  if not (H and H.GetSortedInfoForDrop) then return end
  local ok, info = pcall(H.GetSortedInfoForDrop, encounterID, key)
  local link = ok and info and plain(info.itemHyperlink)
  local tag, c = tostring(encounterID) .. ":" .. tostring(key), nil
  for _, x in ipairs(LR.cards) do if x.d and x:IsShown() and x.d.history == tag then c = x end end
  c = c or link and LR.CardFor(link)
  if not c then return end
  local d, me = c.d, GL.CharName()
  d.history = tag -- (two of the same item: each update goes to its own card)
  local function who(r) return r.isSelf and me or plain(r.playerName) or "?" end
  for _, r in ipairs(info.rollInfos or {}) do
    local choice = STATE[plain(r.state) or 4]
    if choice then LR.AddRoll(d, who(r), choice, plain(r.roll)) end
  end
  if info.winner then
    LR.SetWinner(d, who(info.winner), STATE[plain(info.winner.state) or 4], plain(info.winner.roll))
  elseif info.allPassed then d.allPassed = true; d.doneAt = d.doneAt or GetTime() end
  LR.PaintRolls(c)
end
GL.Register("LOOT_HISTORY_UPDATE_DROP")
GL:On("LOOT_HISTORY_UPDATE_DROP", function(e, k) LR.OnHistory(e, k) end)

-- ------------------------------------------------------------------ /gl rolls test: a pretend roll to place the window
function LR.Test(id, wish)
  id = id or 6094 -- (any item; a test roll does nothing when you click)
  local name, link, quality, _, _, _, _, _, equipLoc, tex = GL.ItemFull(id)
  local classID = GL.ItemClass(id)
  LR.testN = (LR.testN or 0) + 1
  local d = { rollID = -LR.testN, total = 30000, ends = GetTime() * 1000 + 30000, texture = tex, name = name or ("Item " .. id), count = 1,
    quality = quality or 2, bop = true, canNeed = true, canGreed = true, link = link or ("item:" .. id), id = id, classID = classID, equipLoc = equipLoc, wish = wish and id or nil }
  LR.Show(d)
  GL:Print("A test roll: drag it where you want rolls to appear. Click a button to see a pretend result (nothing is really rolled).")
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
