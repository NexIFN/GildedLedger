-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- /gl layout: measure Gilded Ledger's windows as the game really drew them, and list what looks wrong:
--   text cut off (an ellipsis or a clipped line), buttons and boxes overlapping each other, pieces poking out of their
--   window, and windows off screen. /gl layout all walks through every page of the main window and checks each.
-- The addon's own tests run outside the game and can't see the real layout; this can. Paste the report in a message.
-- (Measuring the real layout in game is an idea from Broke Goblin's layout check; no code of it is used.)
local _, GL = ...
local LY = {}
GL.Layout = LY

local SLACK = 1 -- pixels allowed for rounding

function LY.Rect(r)
  if not (r and r.GetLeft) then return nil end
  if r.IsVisible and not r:IsVisible() then return nil end
  local ok, l, rt, t, b = pcall(function() return r:GetLeft(), r:GetRight(), r:GetTop(), r:GetBottom() end)
  if not (ok and l and rt and t and b) then return nil end
  if rt - l <= 0 or t - b <= 0 then return nil end
  return { l = l, r = rt, t = t, b = b }
end

-- how far a sticks out of b, as text; nil when it's inside
function LY.Outside(a, b)
  if not (a and b) then return nil end
  local out = {}
  if a.l < b.l - SLACK then out[#out + 1] = ("%d px left"):format(math.floor(b.l - a.l + 0.5)) end
  if a.r > b.r + SLACK then out[#out + 1] = ("%d px right"):format(math.floor(a.r - b.r + 0.5)) end
  if a.t > b.t + SLACK then out[#out + 1] = ("%d px above"):format(math.floor(a.t - b.t + 0.5)) end
  if a.b < b.b - SLACK then out[#out + 1] = ("%d px below"):format(math.floor(b.b - a.b + 0.5)) end
  return #out > 0 and table.concat(out, ", ") or nil
end

function LY.Overlap(a, b)
  if not (a and b) then return false end
  return a.l < b.r - SLACK and b.l < a.r - SLACK and a.b < b.t - SLACK and b.b < a.t - SLACK
end

-- is a font string cut off? The game says so where it can (IsTruncated); otherwise a one-line string wider than its box.
function LY.Cut(fs)
  if not (fs and fs.GetText) then return false end
  local okT, text = pcall(fs.GetText, fs)
  if not okT or type(text) ~= "string" or text == "" then return false end
  if fs.IsTruncated then
    local ok, v = pcall(fs.IsTruncated, fs)
    if ok then return v and true or false end
  end
  local w = fs.GetWidth and fs:GetWidth()
  local sw = fs.GetStringWidth and fs:GetStringWidth()
  local wraps = fs.CanWordWrap and fs:CanWordWrap()
  return (w and w > 0 and sw and not wraps and sw > w + SLACK) or false
end

local function plain(t)
  return (tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "*"):gsub("\n", " "))
end

local function label(r)
  local name = r.GetName and r:GetName()
  if name and name ~= "" then return name end
  if r.label and r.label.GetText then return ("button \"%s\""):format(plain(r.label:GetText()):sub(1, 30)) end
  if r.GetObjectType then
    local kind = r:GetObjectType()
    if kind == "FontString" then return ("text \"%s\""):format(plain(r:GetText()):sub(1, 40)) end
    if r.GetText then
      local ok, t = pcall(r.GetText, r)
      if ok and type(t) == "string" and t ~= "" then return ("%s \"%s\""):format(kind:lower(), plain(t):sub(1, 30)) end
    end
    return kind:lower()
  end
  return "?"
end

-- the frames people click or type in: the ones that must never sit on top of each other
local INTERACTIVE = { Button = true, CheckButton = true, EditBox = true, Slider = true }

-- Walk a window: text that's cut off, interactive pieces poking out of the window, and siblings that overlap.
function LY.CheckWindow(root, name, res)
  res = res or { fails = {}, checked = 0 }
  local box = LY.Rect(root)
  if not box then return res end
  local screen = LY.Rect(UIParent)
  local function fail(fmt, ...) res.fails[#res.fails + 1] = name .. ": " .. fmt:format(...) end
  if screen then
    local o = LY.Outside(box, screen)
    res.checked = res.checked + 1
    if o then fail("the window is off screen (%s)", o) end
  end
  local seen, depthMax = 0, 8
  local function walk(f, depth, inScroll)
    if depth > depthMax or seen > 3000 then return end
    if f.GetRegions then
      for _, r in ipairs({ f:GetRegions() }) do
        if r.GetObjectType and r:GetObjectType() == "FontString" and LY.Rect(r) then
          seen, res.checked = seen + 1, res.checked + 1
          if LY.Cut(r) then fail("text cut off: \"%s\"", plain(r:GetText()):sub(1, 60)) end
        end
      end
    end
    if not f.GetChildren then return end
    local kids, buttons = { f:GetChildren() }, {}
    for _, c in ipairs(kids) do
      local rc = LY.Rect(c)
      if rc then
        seen = seen + 1
        local kind = c.GetObjectType and c:GetObjectType()
        local scroll = inScroll or kind == "ScrollFrame"
        if INTERACTIVE[kind] then
          buttons[#buttons + 1] = { c, rc }
          -- a scroll list's rows run past its box on purpose
          if not scroll then
            res.checked = res.checked + 1
            local o = LY.Outside(rc, box)
            if o then fail("%s pokes out of the window (%s)", label(c), o) end
          end
        end
        walk(c, depth + 1, scroll)
      end
    end
    for i = 1, #buttons do
      for j = i + 1, #buttons do
        res.checked = res.checked + 1
        if LY.Overlap(buttons[i][2], buttons[j][2]) then
          fail("%s overlaps %s", label(buttons[i][1]), label(buttons[j][1]))
        end
      end
    end
  end
  walk(root, 1, false)
  return res
end

-- the windows Gilded Ledger draws, by name
function LY.Windows()
  local out = {}
  local add = function(f, name) if f and LY.Rect(f) then out[#out + 1] = { f, name } end end
  add(GL.UI and GL.UI.frame, "Main window (" .. tostring(GL.UI and GL.UI.current or "?") .. ")")
  add(_G.GildedLedgerAssistant, "Assistant")
  add(_G.GildedLedgerAskButton, "Assistant button")
  add(GL.LockGuide and GL.LockGuide.window, "Box run tracker")
  add(GL.Diag and GL.Diag.frame, "Report window")
  for k, v in pairs(_G) do
    if type(k) == "string" and k:find("^GildedLedger") and type(v) == "table" and v.GetObjectType then
      local ok, kind = pcall(v.GetObjectType, v)
      if ok and kind == "Frame" and v.GetParent and v:GetParent() == UIParent then
        local dup = false
        for _, w in ipairs(out) do if w[1] == v then dup = true end end
        if not dup then add(v, k) end
      end
    end
  end
  return out
end

function LY.Run()
  local res = { fails = {}, checked = 0 }
  for _, w in ipairs(LY.Windows()) do LY.CheckWindow(w[1], w[2], res) end
  return res
end

function LY.Report(res, pages)
  local version = GetBuildInfo and select(2, GetBuildInfo()) or "?"
  local scale = UIParent and UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
  local lines = {
    ("Gilded Ledger %s layout check - build %s, UI scale %.2f, %s"):format(GL.version or (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata("GildedLedger", "Version")) or "?", tostring(version), scale,
      date("%Y-%m-%d %H:%M")),
    ("%d checks%s, %d problem%s"):format(res.checked, pages and (" over %d pages"):format(pages) or "", #res.fails,
      #res.fails == 1 and "" or "s"),
    "",
  }
  if #res.fails == 0 then lines[#lines + 1] = "Nothing cut off, overlapping or off screen." end
  local seen = {}
  for _, f in ipairs(res.fails) do
    if not seen[f] then seen[f] = true; lines[#lines + 1] = "- " .. f end
  end
  if not pages then
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Only the windows open now were checked. /gl layout all checks every page of the main window."
  end
  return table.concat(lines, "\n")
end

-- every page of the main window, one after another (each needs a frame to be drawn)
function LY.All()
  local UI = GL.UI
  if not (UI and UI.Show) then return end
  if InCombatLockdown and InCombatLockdown() then return GL:Print("Not in combat - try again after.") end
  UI:Show()
  local keys, was = {}, UI.current
  for _, sec in ipairs(UI.SECTIONS or {}) do for _, k in ipairs(sec[4]) do keys[#keys + 1] = k end end
  for _, e in ipairs(UI.EXTRA or {}) do
    local dup = false
    for _, k in ipairs(keys) do if k == e.key then dup = true end end
    if not dup then keys[#keys + 1] = e.key end
  end
  local res, i = { fails = {}, checked = 0 }, 0
  GL:Print(("Checking %d pages..."):format(#keys))
  local function step()
    if i > 0 then
      local key = keys[i]
      LY.CheckWindow(UI.frame, "Page " .. key, res)
    end
    i = i + 1
    if i > #keys then
      if was then pcall(UI.Select, UI, was) end
      for _, w in ipairs(LY.Windows()) do if w[1] ~= UI.frame then LY.CheckWindow(w[1], w[2], res) end end
      LY.last = res
      GL.Diag:Show(LY.Report(res, #keys), "Layout check")
      return
    end
    pcall(UI.Select, UI, keys[i])
    C_Timer.After(0.25, step)
  end
  step()
end

function LY.Slash(arg)
  if (arg or ""):lower():match("^all") then return LY.All() end
  local res = LY.Run()
  LY.last = res
  GL.Diag:Show(LY.Report(res), "Layout check")
end
