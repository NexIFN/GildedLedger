-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- World > Group finder: the dungeons for your level on the left, with how many groups are asking for each; the one
-- you pick on the right - its level and entrance, your role, a post to send, the game's Group Finder, and every
-- group or player asking for it, each with Whisper and Invite.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI, GF = GL.UI, GL.GroupFinder
local kit = UI.kit
local C, text, button, box = kit.C, kit.text, kit.button, kit.box
local view = { all = false }
GF.view = view
local LW, RW = 330, 566

function UI.BuildGroups(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Group finder")
  page.note = text(page, 11, C.muted); page.note:SetPoint("TOPLEFT", 130, -9); page.note:SetWidth(560)
  page.note:SetText("Forever has no automatic dungeon finder: here are the groups asking in chat and on the game's Group Finder.")
  page.all = button(page, "", 150, 24, function() view.all = not view.all; UI:RefreshGroups() end)
  page.all:SetPoint("TOPRIGHT", page, "TOPLEFT", LW, -32)
  page.mine = text(page, 11, C.muted); page.mine:SetPoint("TOPLEFT", 0, -38); page.mine:SetWidth(LW - 160)
  -- the dungeons
  page.dungeons = kit.list(page, LW, 38, 12, function(r)
    r.name = text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 10, -5); r.name:SetWidth(LW - 90)
    r.sub = text(r, 10, C.muted); r.sub:SetPoint("BOTTOMLEFT", 10, 5); r.sub:SetWidth(LW - 90)
    r.count = text(r, 13, C.green, "RIGHT"); r.count:SetPoint("TOPRIGHT", -14, -5); r.count:SetWidth(60)
    r.watch = text(r, 10, C.gold, "RIGHT"); r.watch:SetPoint("BOTTOMRIGHT", -14, 5); r.watch:SetWidth(70)
    r:SetScript("OnClick", function(self) if self.d then view.key = self.d.key; UI:RefreshGroups() end end)
  end, function(r, d)
    r.d = d
    local sel = view.key == d.key
    r.name:SetText(d.name); r.name:SetTextColor(unpack(sel and C.gold or C.text))
    r.sub:SetText(("level %d-%d%s - %s"):format(d.min, d.max, d.raid and (", " .. d.size .. " players") or "", d.zone or "?"))
    local n = GF.Count(d.key)
    r.count:SetText(n > 0 and tostring(n) or "")
    r.watch:SetText(GF.Watching()[d.key] and "watching" or "")
  end)
  page.dungeons:SetPoint("TOPLEFT", 0, -66)
  -- the one picked
  local p = box(page, RW, 520, "card"); p:SetPoint("TOPLEFT", LW + 12, -32)
  page.panel = p
  p.name = text(p, 18, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); p.name:SetPoint("TOPLEFT", 16, -14); p.name:SetWidth(RW - 200)
  p.sub = text(p, 11, C.muted); p.sub:SetPoint("TOPLEFT", 16, -40); p.sub:SetWidth(RW - 32)
  p.arrow = button(p, "Arrow to entrance", 150, 24, function() if view.key then GF.GoTo(view.key) end end)
  p.arrow:SetPoint("TOPRIGHT", -14, -12)
  -- you: your role, watch it, post
  p.roleL = text(p, 11, C.muted); p.roleL:SetPoint("TOPLEFT", 16, -68); p.roleL:SetText("I'm a")
  p.roles = {}
  local x = 60
  for _, r in ipairs({ { "tank", "Tank" }, { "healer", "Healer" }, { "dps", "DPS" } }) do
    local b = button(p, r[2], 80, 22, function() GL.settings.gfRole = r[1]; UI:RefreshGroups() end)
    b:SetPoint("TOPLEFT", x, -64); b.key = r[1]; x = x + 86
    p.roles[#p.roles + 1] = b
  end
  p.watch = button(p, "", 170, 22, function() if view.key then GF.Watch(view.key, not GF.Watching()[view.key]); UI:RefreshGroups() end end)
  p.watch:SetPoint("TOPRIGHT", -14, -64)
  p.watch:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Watch this dungeon", 1, 0.82, 0.3)
    GameTooltip:AddLine("When a group for it asks for your role in chat, a line with their name (click to whisper) and a sound tell you.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  p.watch:HookScript("OnLeave", function() GameTooltip:Hide() end)
  p.postText = text(p, 11, C.text); p.postText:SetPoint("TOPLEFT", 16, -98); p.postText:SetWidth(RW - 200)
  p.post = button(p, "Write my post", 150, 24, function() if view.key then GF.Post(view.key) end end)
  p.post:SetPoint("TOPRIGHT", -14, -92)
  p.post:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Opens your chat box with this post in the LookingForGroup channel (else General). Press Enter to send it.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  p.post:HookScript("OnLeave", function() GameTooltip:Hide() end)
  p.search = button(p, "Search the Group Finder", 180, 24, function() if GF.Search() then UI:RefreshGroups() end end)
  p.search:SetPoint("TOPLEFT", 14, -124)
  p.board = button(p, "Open Group Finder", 150, 24, function() GF.OpenBoard() end)
  p.board:SetPoint("LEFT", p.search, "RIGHT", 8, 0)
  p.boardNote = text(p, 10, C.muted); p.boardNote:SetPoint("LEFT", p.board, "RIGHT", 10, 0); p.boardNote:SetWidth(RW - 380)
  -- who's asking
  p.list = kit.list(p, RW - 28, 46, 7, function(r)
    r.who = text(r, 13, C.text); r.who:SetPoint("TOPLEFT", 10, -6); r.who:SetWidth(170)
    r.what = text(r, 11, C.green); r.what:SetPoint("TOPLEFT", 180, -7); r.what:SetWidth(200)
    r.msg = text(r, 10, C.muted); r.msg:SetPoint("BOTTOMLEFT", 10, 6); r.msg:SetWidth(RW - 200)
    r.whisper = button(r, "Whisper", 70, 20, function(self) if r.p then GF.Whisper(r.p, view.key) end end)
    r.whisper:SetPoint("TOPRIGHT", -84, -4)
    r.invite = button(r, "Invite", 70, 20, function(self) if r.p then GF.Invite(r.p) end end)
    r.invite:SetPoint("TOPRIGHT", -10, -4)
  end, function(r, item)
    r.p = item
    r.who:SetText(item.who .. (item.board and "  |cff8fc8ff(Group Finder)|r" or ""))
    r.what:SetText(item.board and (item.members and (item.members .. " in the group") or "listed") or GF.NeedText(item))
    r.what:SetTextColor(unpack((item.board or GF.Wanted(item)) and C.green or C.muted))
    r.msg:SetText(((item.text or ""):gsub("|c%x+|H.-|h(.-)|h|r", "%1")) .. "  -  " .. GL.TradeBoard.Ago(item.t or time()))
    r.invite:SetShown(item.kind == "LFG")
    r.whisper:SetShown(true)
  end)
  p.list:SetPoint("TOPLEFT", 14, -158)
  p.empty = text(p, 12, C.muted); p.empty:SetPoint("TOPLEFT", 18, -170); p.empty:SetWidth(RW - 40); p.empty:SetWordWrap(true)
end

function UI:RefreshGroups()
  local page = self.pages and self.pages.groups
  if not page or not page.dungeons or not page:IsShown() then return end
  local level = UnitLevel and UnitLevel("player") or 1
  local list = view.all and GF.Dungeons() or GF.ForLevel(level)
  if #list == 0 then list = GF.Dungeons() end
  -- the ones with groups asking first, then by level
  local sorted = {}
  for i, d in ipairs(list) do sorted[i] = d end
  table.sort(sorted, function(a, b)
    local na, nb = GF.Count(a.key), GF.Count(b.key)
    if (na > 0) ~= (nb > 0) then return na > 0 end
    return a.min < b.min
  end)
  if not view.key or not GF.ByKey(view.key) then view.key = sorted[1] and sorted[1].key end
  page.dungeons:Set(sorted, true)
  page.all.label:SetText(view.all and "Every dungeon" or "For my level")
  page.mine:SetText(("Level %d %s - %d groups asking"):format(level, GF.Role(), #GF.Posts()))
  local p, d = page.panel, GF.ByKey(view.key)
  if not d then return end
  p.name:SetText(d.name)
  p.sub:SetText(("Level %d-%d%s - entrance in %s%s"):format(d.min, d.max, d.raid and (", raid of " .. d.size) or ", 5 players", d.zone or "?",
    d.territory and d.territory ~= "Contested" and (" (" .. d.territory .. ")") or ""))
  for _, b in ipairs(p.roles) do b:SetActive(b.key == GF.Role()) end
  p.watch.label:SetText(GF.Watching()[d.key] and "Watching: alerts on" or "Watch: alert me")
  p.watch:SetActive(GF.Watching()[d.key] and true or false)
  p.postText:SetText("Your post: " .. GF.Compose(d.key))
  p.boardNote:SetText(not GF.HasBoard() and "can't be read here" or GF.searching and "searching..." or (#GF.listings > 0 and (#GF.listings .. " listings read") or ""))
  local items = {}
  for _, l in ipairs(GF.listings) do if l.key == d.key then items[#items + 1] = l end end
  for _, post in ipairs(GF.Posts(d.key)) do items[#items + 1] = post end
  p.list:Set(items, true)
  p.empty:SetShown(#items == 0)
  p.empty:SetText(("Nobody has asked for %s in the last 15 minutes. Write your post and send it, search the Group Finder, or tick Watch: you'll hear when a group needs a %s."):format(d.short, GF.Role()))
end

GL:On("GROUP_FINDER_CHANGED", function()
  if UI.frame and UI.frame:IsShown() and UI.current == "groups" and not GF.refreshing then
    GF.refreshing = true
    C_Timer.After(0.5, function() GF.refreshing = false; UI:RefreshGroups() end)
  end
end)
UI.AddPage("groups", "Group finder", "world", UI.BuildGroups, function() UI:RefreshGroups() end)
