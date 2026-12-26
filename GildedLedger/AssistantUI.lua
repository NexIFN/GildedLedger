-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The assistant's window: a chat of your questions and its answers, each answer with buttons that do the thing,
-- suggestions to tap, and a box to type in (shift-click an item into it to ask about it).
-- Open it from Home > Tools, a key binding, or /gl ask (with a question after it to ask straight away).
local _, GL = ...
local AS, UI = GL.Assistant, GL.UI
local kit = UI.kit
local C, text, button, tex = kit.C, kit.text, kit.button, kit.tex
local W, H, PAD = 460, 540, 14
local TW = W - PAD * 2 - 30 -- text width inside the scroll
AS.log = AS.log or {}
AS.MAX = 40
AS.DEFAULT_CHIPS = { "What should I do now?", "How do I make gold?", "Level my professions", "Any good flips?" }

local f
local function scrollToEnd()
  if not f then return end
  local function go() if f.scroll.SetVerticalScroll then f.scroll:SetVerticalScroll(math.max(0, (f.content:GetHeight() or 0) - (f.scroll:GetHeight() or 0))) end end
  go()
  if C_Timer and C_Timer.After then C_Timer.After(0, go) end
end

-- rows are made once and reused
local pool = { text = {}, bubble = {}, btn = {} }
local used = { text = 0, bubble = 0, btn = 0 }
local function take(kind, make)
  used[kind] = used[kind] + 1
  local o = pool[kind][used[kind]]
  if not o then o = make(); pool[kind][used[kind]] = o end
  o:Show()
  return o
end

function AS.Render()
  if not f then return end
  for _, k in ipairs({ "text", "bubble", "btn" }) do for _, o in ipairs(pool[k]) do o:Hide() end; used[k] = 0 end
  local y = -6
  for _, m in ipairs(AS.log) do
    local mine = m.who == "you"
    local bub = take("bubble", function() return tex(f.content, { 0, 0, 0, 0.3 }, "BACKGROUND") end)
    local top = y
    y = y - 6
    for _, l in ipairs(m.lines) do
      local fs = take("text", function()
        local t = text(f.content, 12, C.text); t:SetWidth(TW - 16)
        if t.SetWordWrap then t:SetWordWrap(true) end
        if t.SetNonSpaceWrap then t:SetNonSpaceWrap(true) end
        return t
      end)
      fs:ClearAllPoints()
      fs:SetJustifyH(mine and "RIGHT" or "LEFT")
      fs:SetTextColor(unpack(mine and C.gold or C.text))
      fs:SetText(l)
      fs:SetPoint("TOPLEFT", f.content, "TOPLEFT", 8, y)
      local h = fs.GetStringHeight and fs:GetStringHeight() or 14
      if type(h) ~= "number" or h <= 0 then h = 14 end
      y = y - h - 3
    end
    -- the answer's buttons, three to a row
    local x, rowH = 8, 0
    for i, a in ipairs(m.actions or {}) do
      local b = take("btn", function()
        local bb = button(f.content, "", 130, 22, function(self) if self.fn then local ok, err = pcall(self.fn); if not ok then GL.LogError("Assistant action: " .. tostring(err)) end end end)
        return bb
      end)
      b.fn = a[2]
      b.label:SetText(a[1])
      local w = math.min(TW - 16, math.max(70, ((b.label.GetStringWidth and b.label:GetStringWidth()) or 80) + 22))
      if x + w > TW - 8 then x, y = 8, y - 26 end
      b:SetSize(w, 22); b:ClearAllPoints(); b:SetPoint("TOPLEFT", f.content, "TOPLEFT", x, y - 2)
      x, rowH = x + w + 6, 26
    end
    y = y - rowH - 6
    bub:ClearAllPoints()
    bub:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, top)
    bub:SetSize(TW, top - y)
    bub:SetColorTexture(mine and 0.25 or 0, mine and 0.18 or 0, mine and 0.05 or 0, mine and 0.25 or 0.32)
    y = y - 6
  end
  f.content:SetHeight(math.max(-y, 10))
  scrollToEnd()
  -- suggestions: the last answer's, or the defaults
  local last = AS.log[#AS.log]
  local chips = last and last.chips or AS.DEFAULT_CHIPS
  for i, c in ipairs(f.chips) do
    local s = chips[i]
    c:SetShown(s ~= nil)
    if s then
      c.q = s; c.label:SetText(s)
      local w = math.min(200, ((c.label.GetStringWidth and c.label:GetStringWidth()) or 100) + 18)
      c:SetWidth(w)
    end
  end
end

function AS.Say(who, lines, actions, chips)
  AS.log[#AS.log + 1] = { who = who, lines = lines, actions = actions, chips = chips }
  while #AS.log > AS.MAX do table.remove(AS.log, 1) end
end

function AS.Ask(q)
  q = tostring(q or ""):gsub("^%s+", ""):gsub("%s+$", "")
  if q == "" then return end
  AS.Say("you", { q })
  local r = AS.Answer(q)
  AS.Say("gl", r.lines, r.actions, r.chips)
  AS.lastIntent = r.intent
  AS.Render()
  return r
end

local function build()
  f = kit.box(UIParent, W, H, "window")
  f:SetFrameStrata("HIGH"); f:SetClampedToScreen(true); f:SetMovable(true); f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local p, _, rp, x, y = self:GetPoint(); GL.db.askPos = { p, rp, x, y } end)
  local pos = GL.db and GL.db.askPos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("CENTER", UIParent, "CENTER", 360, 40) end
  f:Hide()
  if UISpecialFrames then table.insert(UISpecialFrames, "GildedLedgerAssistant") end
  _G.GildedLedgerAssistant = f
  f.title = text(f, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); f.title:SetPoint("TOPLEFT", PAD + 2, -14); f.title:SetText("Ask Gilded Ledger")
  f.note = text(f, 10, C.muted, "LEFT"); f.note:SetPoint("TOPLEFT", PAD + 2, -34); f.note:SetWidth(W - 120)
  f.note:SetText("Answers from your character and the addon's guides. Works offline.")
  f.close = button(f, "X", 24, 24, function() f:Hide() end); f.close:SetPoint("TOPRIGHT", -12, -12)
  f.clear = button(f, "Clear", 54, 24, function() for i = #AS.log, 1, -1 do AS.log[i] = nil end; AS.Greet(); AS.Render() end); f.clear:SetPoint("RIGHT", f.close, "LEFT", -6, 0)
  -- the chat
  local back = tex(f, { 0.02, 0.015, 0.01, 0.45 }, "BORDER"); back:SetPoint("TOPLEFT", PAD, -52); back:SetPoint("BOTTOMRIGHT", -PAD, 104)
  f.scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  f.scroll:SetPoint("TOPLEFT", PAD + 4, -56); f.scroll:SetPoint("BOTTOMRIGHT", -PAD - 24, 108)
  f.content = CreateFrame("Frame", nil, f.scroll); f.content:SetSize(TW, 10)
  f.scroll:SetScrollChild(f.content)
  -- suggestions
  f.chips = {}
  for i = 1, 4 do
    local c = button(f, "", 100, 22, function(self) AS.Ask(self.q) end)
    if i == 1 then c:SetPoint("BOTTOMLEFT", PAD, 70) elseif i == 3 then c:SetPoint("BOTTOMLEFT", PAD, 44)
    else c:SetPoint("LEFT", f.chips[i - 1], "RIGHT", 6, 0) end
    f.chips[i] = c
  end
  -- the question box
  f.input = kit.input(f, W - PAD * 2 - 70, "Ask anything... (shift-click an item in)", function() end)
  f.input:SetPoint("BOTTOMLEFT", PAD, 12)
  f.input:SetScript("OnEnterPressed", function(self) local q = self:GetText(); self:SetText(""); self.hint:Show(); AS.Ask(q); self:SetFocus() end)
  f.send = button(f, "Ask", 62, 26, function() local q = f.input:GetText(); f.input:SetText(""); f.input.hint:Show(); AS.Ask(q) end)
  f.send:SetPoint("LEFT", f.input, "RIGHT", 6, 0)
  f:SetScript("OnShow", function() AS.Render(); if f.input.SetFocus then f.input:SetFocus() end end)
  -- shift-click an item while typing: its link goes into the box
  if hooksecurefunc and ChatEdit_InsertLink then
    hooksecurefunc("ChatEdit_InsertLink", function(link)
      if f:IsShown() and f.input.HasFocus and f.input:HasFocus() and link then f.input:Insert(link) end
    end)
  end
  return f
end

function AS.Greet()
  AS.Say("gl", { ("Hi %s. Ask me what to do next, how to make gold, what something's worth, where to level a profession, your class quests or your lockpicking."):format(UnitName and UnitName("player") or "there") },
    {}, AS.DEFAULT_CHIPS)
end

function AS.Window() return f end
function AS.Toggle(show)
  if not f then build() end
  if #AS.log == 0 then AS.Greet() end
  if show == nil then show = not f:IsShown() end
  if show then f:Show(); AS.Render() else f:Hide() end
end
function AS.Open(q)
  AS.Toggle(true)
  if q and q ~= "" then AS.Ask(q) end
end

BINDING_NAME_GILDEDLEDGER_ASK = "Ask Gilded Ledger (the assistant)"

-- The on-screen button: a small round seal you can put anywhere. Click opens or closes the assistant,
-- drag moves it, right-click opens Gilded Ledger, Shift-right-click hides it (Helpers or /gl askbutton brings it back).
GL.defaults.askButton = true
GL.defaults.askButtonSize = 40
GL.defaults.askButtonAnim = true
local btn
local function placeButton()
  btn:ClearAllPoints()
  local pos = GL.db.askButtonPos
  if pos then btn:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
  else btn:SetPoint("RIGHT", UIParent, "RIGHT", -60, 80) end
end
local function buildButton(again) -- again: a fresh one (tests)
  if btn and not again then return btn end
  if btn then btn:Hide() end
  btn = CreateFrame("Button", "GildedLedgerAskButton", UIParent)
  btn:SetFrameStrata("MEDIUM"); btn:SetFrameLevel(20)
  btn:SetMovable(true); btn:SetClampedToScreen(true)
  btn:RegisterForClicks("LeftButtonUp", "RightButtonUp"); btn:RegisterForDrag("LeftButton")
  local icon = btn:CreateTexture(nil, "ARTWORK"); icon:SetAllPoints()
  icon:SetTexture("Interface\\AddOns\\GildedLedger\\Media\\Icons\\ask.png")
  btn.icon = icon
  local hi = btn:CreateTexture(nil, "HIGHLIGHT"); hi:SetPoint("CENTER"); hi:SetTexture("Interface\\AddOns\\GildedLedger\\Media\\glow.png")
  hi:SetBlendMode("ADD"); hi:SetVertexColor(1, 0.85, 0.4, 0.6)
  btn.hi = hi
  -- the animation: a slow breathing glow behind, and now and then a glint on each sparkle (Helpers can switch it off)
  local P = "Interface\\AddOns\\GildedLedger\\Media\\"
  local aura = btn:CreateTexture(nil, "BACKGROUND"); aura:SetPoint("CENTER"); aura:SetTexture(P .. "glow.png")
  aura:SetBlendMode("ADD"); aura:SetVertexColor(1, 0.75, 0.3); aura:SetAlpha(0)
  local function glint(x, y)
    local t = btn:CreateTexture(nil, "OVERLAY"); t:SetTexture(P .. "Icons\\askglint.png"); t:SetBlendMode("ADD"); t:SetAlpha(0)
    t.x, t.y = x, y
    return t
  end
  local big, small = glint(-0.023, 0.05), glint(0.133, 0.133)
  btn.aura, btn.glints = aura, { big, small }
  local groups = {}
  local function group(region, loop)
    local g = region.CreateAnimationGroup and region:CreateAnimationGroup()
    if g then g:SetLooping(loop); groups[#groups + 1] = g end
    return g
  end
  local function add(g, kind, fn) if g then local a = g:CreateAnimation(kind); if a then fn(a) end end end
  local breathe = group(aura, "BOUNCE")
  add(breathe, "Alpha", function(a) a:SetFromAlpha(0.12); a:SetToAlpha(0.45); a:SetDuration(2.2); if a.SetSmoothing then a:SetSmoothing("IN_OUT") end end)
  -- a glint: dark for a while, then flares (grows, turns a little) and fades; the small one follows the big one
  local function twinkle(t, wait)
    local g = group(t, "REPEAT")
    add(g, "Alpha", function(a) a:SetFromAlpha(0); a:SetToAlpha(0); a:SetDuration(wait); a:SetOrder(1) end)
    add(g, "Alpha", function(a) a:SetFromAlpha(0); a:SetToAlpha(0.85); a:SetDuration(0.3); a:SetOrder(2) end)
    add(g, "Scale", function(a)
      if a.SetScaleFrom then a:SetScaleFrom(0.3, 0.3); a:SetScaleTo(1, 1) elseif a.SetFromScale then a:SetFromScale(0.3, 0.3); a:SetToScale(1, 1) end
      a:SetDuration(0.3); a:SetOrder(2)
    end)
    add(g, "Rotation", function(a) a:SetDegrees(-45); a:SetDuration(0.9); a:SetOrder(2) end)
    add(g, "Alpha", function(a) a:SetFromAlpha(0.85); a:SetToAlpha(0); a:SetDuration(0.6); a:SetOrder(3) end)
    add(g, "Alpha", function(a) a:SetFromAlpha(0); a:SetToAlpha(0); a:SetDuration(4.6 - wait); a:SetOrder(4) end)
  end
  twinkle(big, 3.2); twinkle(small, 3.7)
  btn.anims = groups
  btn:SetScript("OnMouseDown", function() icon:SetVertexColor(0.8, 0.8, 0.8) end)
  btn:SetScript("OnMouseUp", function() icon:SetVertexColor(1, 1, 1) end)
  btn:SetScript("OnClick", function(_, mouse)
    if mouse == "RightButton" then
      if IsShiftKeyDown and IsShiftKeyDown() then
        AS.SetButton(false)
        GL:Print("Assistant button hidden. Bring it back with /gl askbutton or in Settings.")
      else GL.UI:Toggle() end
      return
    end
    AS.Toggle()
  end)
  btn:SetScript("OnDragStart", function(self) GameTooltip:Hide(); self:StartMoving() end)
  btn:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    GL.db.askButtonPos = { p, rp, x, y }
  end)
  btn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Ask Gilded Ledger", 1, 0.82, 0)
    GameTooltip:AddLine("Click: open or close the assistant", 1, 1, 1)
    GameTooltip:AddLine("Right-click: Gilded Ledger", 1, 1, 1)
    GameTooltip:AddLine("Drag to move - Shift-right-click to hide", 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  placeButton()
  return btn
end
AS.BuildButton = buildButton
function AS.Button() return btn end
function AS.ApplyButton()
  if not GL.settings.askButton then if btn then btn:Hide() end return end
  buildButton()
  local s = math.max(24, math.min(72, tonumber(GL.settings.askButtonSize) or 40))
  btn:SetSize(s, s); btn.hi:SetSize(s * 1.6, s * 1.6); btn.aura:SetSize(s * 1.7, s * 1.7)
  for i, t in ipairs(btn.glints) do
    local g = s * (i == 1 and 0.55 or 0.32)
    t:SetSize(g, g); t:ClearAllPoints(); t:SetPoint("CENTER", btn, "CENTER", t.x * s, t.y * s)
  end
  btn:Show()
  AS.AnimateButton(GL.settings.askButtonAnim)
end
function AS.AnimateButton(on)
  if not btn then return end
  for _, g in ipairs(btn.anims) do if on then if not (g.IsPlaying and g:IsPlaying()) then g:Play() end else g:Stop() end end
  btn.aura:SetAlpha(on and 0.12 or 0)
  for _, t in ipairs(btn.glints) do t:SetAlpha(0) end
end
function AS.SetButton(on)
  GL.settings.askButton = on and true or false
  AS.ApplyButton()
  GL:Fire("ASK_BUTTON")
end
function AS.ResetButton()
  GL.db.askButtonPos = nil
  if btn then placeButton() end
end
if GL.QoL and GL.QoL.OnChange then
  GL.QoL.OnChange("askButton", AS.ApplyButton)
  GL.QoL.OnChange("askButtonAnim", AS.AnimateButton)
end
GL:On("READY", function() C_Timer.After(0.5, AS.ApplyButton) end)
