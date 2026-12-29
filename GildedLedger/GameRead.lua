-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Things several parts ask the game (2.93.0). WoW Forever runs on the modern client: the old calls for skills, reputation,
-- talent tabs and spell ranks don't exist there, so whatever used only those said nothing. Everything goes through here now,
-- and tools/realgame.py checks every call against the list of what the real client has.
local _, GL = ...

local function plain(v) if issecretvalue and issecretvalue(v) then return nil end return v end

-- ---------------------------------------------------------------- skills (professions, Lockpicking, weapon skills)
-- rank, highest rank, name of a skill by its number (633 Lockpicking), nil when you don't have it
function GL.SkillLine(id)
  local S = C_SkillInfo
  if not (S and S.GetSkillLineInfoByID) then return nil end
  local ok, t = pcall(S.GetSkillLineInfoByID, id)
  if not ok or type(t) ~= "table" then return nil end
  local rank = tonumber(plain(t.rank))
  if not rank then return nil end
  return rank, tonumber(plain(t.maxRank)) or rank, plain(t.name), tonumber(plain(t.modifier)) or 0
end
-- the same by name (the game's list can hold a skill twice: the first one counts)
function GL.SkillByName(name)
  local S = C_SkillInfo
  if S and S.GetNumSkillLines and S.GetSkillLineInfo then
    local okN, n = pcall(S.GetNumSkillLines)
    for i = 1, okN and tonumber(n) or 0 do
      local ok, t = pcall(S.GetSkillLineInfo, i)
      if ok and type(t) == "table" and not t.isHeader and plain(t.name) == name then return tonumber(plain(t.rank)), tonumber(plain(t.maxRank)) end
    end
    return nil
  end
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, GetNumSkillLines() or 0 do
      local n, _, _, rank, _, _, max = GetSkillLineInfo(i)
      if n == name then return rank, max end
    end
  end
end

-- ---------------------------------------------------------------- reputation
-- your standing with a faction: 1 Hated ... 4 Neutral, 5 Friendly, 6 Honored, 7 Revered, 8 Exalted; nil when unknown
function GL.FactionStanding(id)
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local ok, d = pcall(C_Reputation.GetFactionDataByID, id)
    return ok and type(d) == "table" and tonumber(plain(d.reaction)) or nil
  end
  if GetFactionInfoByID then
    local ok, name, _, standing = pcall(GetFactionInfoByID, id)
    if ok and name then return standing end
  end
end
-- every faction in your list: { { n = name, st = standing, v = into it, m = out of } ... }
function GL.Factions()
  local out = {}
  local R = C_Reputation
  if R and R.GetNumFactions and R.GetFactionDataByIndex then
    for i = 1, R.GetNumFactions() or 0 do
      local ok, d = pcall(R.GetFactionDataByIndex, i)
      if ok and type(d) == "table" and plain(d.name) and d.reaction and (not d.isHeader or d.isHeaderWithRep) then
        local lo, hi, v = d.currentReactionThreshold or 0, d.nextReactionThreshold or 0, d.currentStanding or 0
        out[#out + 1] = { n = d.name, st = d.reaction, v = v - lo, m = hi - lo, id = d.factionID }
      end
    end
  elseif GetNumFactions and GetFactionInfo then
    for i = 1, GetNumFactions() or 0 do
      local name, _, standing, lo, hi, value, _, _, isHeader, _, hasRep = GetFactionInfo(i)
      if name and (not isHeader or hasRep) and standing then
        out[#out + 1] = { n = name, st = standing, v = (value or 0) - (lo or 0), m = (hi or 0) - (lo or 0) }
      end
    end
  end
  return out
end

-- ---------------------------------------------------------------- talents
-- points you've learned in each of your three trees { a, b, c }, or nil when the game can't say yet
local points, pointsAt
function GL.TalentPoints()
  if points and GetTime() - pointsAt < 5 then return points end
  local out
  local T = GL.Talents
  if C_ClassTalents and C_ClassTalents.GetActiveConfigID and T and T.Load then
    local ok, lay = pcall(T.Load, T.MyClass())
    if ok and lay and lay.trees and not lay.offline then
      local mine = { ranks = {}, order = {} }
      local okR, read = pcall(T.ReadMine, lay, mine)
      if okR and read then out = { T.Spent(mine, 1, lay), T.Spent(mine, 2, lay), T.Spent(mine, 3, lay) } end
    end
  elseif GetTalentTabInfo then
    for i = 1, 3 do
      local r = { pcall(GetTalentTabInfo, i) }
      -- classic: name, icon, points; later clients: id, name, description, icon, points
      out = out or {}
      out[i] = r[1] and tonumber(type(r[2]) == "number" and r[6] or r[4]) or 0
    end
  end
  points, pointsAt = out, GetTime()
  return out
end
function GL.ForgetTalents() points = nil end
-- the tree you have the most points in: 1, 2 or 3 (nil without points)
function GL.MainTree()
  local best, most
  for i, n in ipairs(GL.TalentPoints() or {}) do if n > (most or 0) then best, most = i, n end end
  return best
end
-- talent points you haven't spent
function GL.FreeTalents()
  if C_ClassTalents and C_ClassTalents.HasUnspentTalentPoints then
    local ok, any, a, b = pcall(C_ClassTalents.HasUnspentTalentPoints)
    if ok then return any and math.max(tonumber(a) or 0, tonumber(b) or 0) or 0 end
  end
  if UnitCharacterPoints then return tonumber((UnitCharacterPoints("player"))) or 0 end
  return 0
end
GL.Register("CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "ACTIVE_TALENT_GROUP_CHANGED")
for _, e in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "TRAIT_CONFIG_UPDATED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_LEVEL_UP" }) do
  GL:On(e, function()
    local was = GL.lastTree
    points = nil
    GL.lastTree = GL.MainTree()
    if was ~= GL.lastTree and GL.Gear then GL.Gear.dirty = true; GL:Fire("SPEC_CHANGED") end
  end)
end

-- ---------------------------------------------------------------- spell ranks
-- the highest rank of a spell in your spellbook: a number, true when you have it but no rank shows, 0 when you don't
function GL.SpellRank(name)
  local best, there = 0, false
  local FUTURE = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell or 2
  local function look(n, sub)
    if plain(n) ~= name then return end
    there = true
    local r = tonumber(tostring(plain(sub) or ""):match("(%d+)"))
    if r and r > best then best = r end
  end
  local B, bank = C_SpellBook, Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or 0
  if B and B.GetNumSpellBookSkillLines and B.GetSpellBookSkillLineInfo and B.GetSpellBookItemName then
    for t = 1, B.GetNumSpellBookSkillLines() or 0 do
      local ok, line = pcall(B.GetSpellBookSkillLineInfo, t)
      if ok and type(line) == "table" then
        for i = (line.itemIndexOffset or 0) + 1, (line.itemIndexOffset or 0) + (line.numSpellBookItems or 0) do
          local okI, n, sub = pcall(B.GetSpellBookItemName, i, bank)
          -- (2.98.2) the book also lists ranks you haven't learned yet: those can't be cast
          local future = false
          if okI and n and plain(n) == name and B.GetSpellBookItemType then
            local okT, kind = pcall(B.GetSpellBookItemType, i, bank)
            future = okT and kind == FUTURE
          end
          if okI and n and not future then look(n, sub) end
        end
      end
    end
  elseif GetNumSpellTabs and GetSpellTabInfo and GetSpellBookItemName then
    for t = 1, GetNumSpellTabs() or 0 do
      local _, _, off, num = GetSpellTabInfo(t)
      for i = (off or 0) + 1, (off or 0) + (num or 0) do look(GetSpellBookItemName(i, BOOKTYPE_SPELL or "spell")) end
    end
  end
  if best > 0 then return best end
  if there then return true end
  local known = (C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)) or (GetSpellInfo and GetSpellInfo(name))
  return known and true or 0
end

-- ---------------------------------------------------------------- shift-clicking an item
-- fn(link) when an item is shift-clicked (bags, chat, windows): through the game's own item-click function, which is safe to
-- listen to, and not through the chat's, which the modern client no longer calls by its old name
local clickers = {}
function GL.OnLinkClick(fn)
  clickers[#clickers + 1] = fn
  if clickers.on or not (hooksecurefunc and rawget(_G, "HandleModifiedItemClick")) then return end
  clickers.on = true
  hooksecurefunc("HandleModifiedItemClick", function(link)
    if type(link) ~= "string" or IsModifiedClick and not IsModifiedClick("CHATLINK") then return end
    for _, f in ipairs(clickers) do pcall(f, link) end
  end)
end

-- ---------------------------------------------------------------- the world map
-- The map may only be listened to, never opened, changed or hooked by an addon's own code: anything of ours that runs inside it
-- marks it, and the game then refuses its quest pins in the next fight ("action blocked"). The map tells its own news
-- (EventRegistry), and ours is drawn on the next frame, after the map has finished its work.
local mapFns, mapOn = {}, false
local function mapNews(what)
  return function(_, mapID)
    C_Timer.After(0, function() for _, m in ipairs(mapFns) do local f = m[what]; if f then pcall(f, mapID) end end end)
  end
end
-- t: { show = fn, hide = fn, map = fn } (map: another map is shown)
function GL.OnWorldMap(t)
  mapFns[#mapFns + 1] = t
  if mapOn then return end
  mapOn = true
  local R = rawget(_G, "EventRegistry")
  if not (R and R.RegisterCallback) then return end
  local owner = {}
  R:RegisterCallback("WorldMapOnShow", mapNews("show"), owner)
  R:RegisterCallback("WorldMapOnHide", mapNews("hide"), owner)
  R:RegisterCallback("MapCanvas.MapSet", mapNews("map"), owner)
end
-- opens the world map on a map, the game's own way; false in combat (the game refuses it then)
function GL.ShowMap(mapID)
  if InCombatLockdown and InCombatLockdown() then GL:Print("The map opens after the fight."); return false end
  if C_Map and C_Map.OpenWorldMap then return (pcall(C_Map.OpenWorldMap, mapID)) end
  return false
end

-- ---------------------------------------------------------------- chat
-- (the old names are only there while the game's setting for old addons is on)
function GL.InsertLink(link)
  local U = rawget(_G, "ChatFrameUtil")
  local fn = U and U.InsertLink or ChatEdit_InsertLink
  if not link then return end
  local chat = GL.ChatOpen()
  local ok = fn and fn(link)
  -- (nobody is typing: at the auction house it searches the item, ItemClick.lua)
  if not chat and GL.UI and GL.UI.ShiftItem then return GL.UI.ShiftItem(link, true) or ok end
  return ok
end
-- is someone typing in the chat?
function GL.ChatOpen()
  local U = rawget(_G, "ChatFrameUtil")
  local fn = U and U.GetActiveWindow or ChatEdit_GetActiveWindow
  return fn and fn() and true or false
end
function GL.Whisper(name)
  local U = rawget(_G, "ChatFrameUtil")
  local fn = U and U.SendTell or ChatFrame_SendTell
  if fn and name then fn(name) end
end
function GL.OpenChat(text)
  local U = rawget(_G, "ChatFrameUtil")
  local fn = U and U.OpenChat or ChatFrame_OpenChat
  if fn then fn(text) return true end
end
