-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Group finder: WoW Forever has no automatic dungeon finder - only the game's Group Finder board, where groups are
-- listed and you invite people yourself, and players asking in chat. This gathers both in one place, by dungeon:
--   * every "LFM SFK need heal" / "LFG ZF" from the chat channels (LookingForGroup, General, Trade, World), read and
--     sorted: which dungeon, a group looking for players or a player looking for a group, which roles, how many
--   * the game's Group Finder listings, when you search from here (a click: the game wants a real one)
--   * whisper or invite in one click, write your own post (you press Enter), open the game's Group Finder, and an
--     arrow to the entrance
--   * an alert when a group for a dungeon you watch needs your role
-- Nothing is sent for you: posts and whispers open in your chat box for you to send.
local _, GL = ...
local Q = GL.QoL
local GF = { posts = {}, listings = {} }
GL.GroupFinder = GF
GL.defaults.gfRole = nil       -- "tank", "healer", "dps" (nil: guessed from your class)
GL.defaults.gfAlerts = true
GL.Register("CHAT_MSG_CHANNEL", "LFG_LIST_SEARCH_RESULTS_RECEIVED", "LFG_LIST_SEARCH_RESULT_UPDATED", "GROUP_ROSTER_UPDATE")
GF.KEEP = 15 * 60 -- a post is forgotten after 15 minutes

-- ------------------------------------------------------------------ the dungeons and what players call them
-- key -> words people write for it (lower case, matched as whole words); the names come from Data\DungeonInfo.lua
GF.ALIASES = {
  rfc = { "rfc", "ragefire" }, deadmines = { "deadmines", "vc", "dm" }, wc = { "wc", "wailing" }, sfk = { "sfk", "shadowfang" },
  bfd = { "bfd", "blackfathom" }, stockade = { "stockade", "stocks", "stock" }, gnomeregan = { "gnomer", "gnomeregan", "gnomeragan" },
  rfk = { "rfk", "kraul" }, smlib = { "lib", "library", "sm lib" }, smgy = { "gy", "graveyard", "sm gy" },
  smarm = { "arm", "armory", "armoury", "sm arm" }, smcath = { "cath", "cathedral", "sm cath" }, rfd = { "rfd", "downs" },
  uldaman = { "ulda", "uldaman", "uld" }, zf = { "zf", "zul'farrak", "zulfarrak", "farrak" }, maraudon = { "mara", "maraudon" },
  st = { "st", "sunken temple", "atal'hakkar", "temple" }, brd = { "brd", "depths" }, lbrs = { "lbrs" }, ubrs = { "ubrs" },
  dme = { "dme", "dm east", "dm:e", "dm e" }, dmw = { "dmw", "dm west", "dm:w", "dm w" }, dmn = { "dmn", "dm north", "dm:n", "dm n", "tribute", "trib" },
  scholo = { "scholo", "scholomance" }, stratlive = { "strat live", "strat living", "live strat", "stratl" },
  stratud = { "strat ud", "strat undead", "ud strat", "baron run", "stratud" },
  hall = { "hall of thanes", "thanes" }, lordaeron = { "ruins of lordaeron", "lordaeron" }, excavation = { "excavation", "excav" },
  dalaran = { "dalaran" }, drowned = { "drowned city", "drowned" }, kroldok = { "krol'dok", "kroldok", "krol" }, alcaz = { "alcaz" },
  blackmaw = { "blackmaw" }, shapers = { "shaper's terrace", "shapers", "shaper's" },
  onyxia = { "ony", "onyxia" }, barrow = { "barrow deeps", "barrow" }, hyjal = { "hyjal summit", "hyjal" },
}
-- words that stand for more than one wing
GF.GROUPS = { sm = { "smgy", "smlib", "smarm", "smcath" }, strat = { "stratlive", "stratud" }, ["dire maul"] = { "dme", "dmw", "dmn" } }
function GF.Dungeons()
  if GF.list then return GF.list end
  local list, byKey = {}, {}
  for name, d in pairs(GL.DUNGEON_INFO or {}) do
    local e = { key = d.key, name = name, short = d.short or name, min = d.minLevel or 1, max = (d.minLevel or 1) + (d.raid and 0 or 10),
      zone = d.mapZone, x = d.mapX, y = d.mapY, raid = d.raid, size = d.size or 5, territory = d.territory }
    list[#list + 1] = e; byKey[d.key] = e
  end
  table.sort(list, function(a, b) if (a.raid and 1 or 0) ~= (b.raid and 1 or 0) then return not a.raid end return a.min < b.min end)
  GF.list, GF.byKey = list, byKey
  return list
end
function GF.ByKey(key) GF.Dungeons(); return GF.byKey[key] end
-- the dungeons for a level: from a couple of levels under its start to the top of its range
function GF.ForLevel(level)
  local out = {}
  for _, d in ipairs(GF.Dungeons()) do
    if level >= d.min - 2 and level <= d.max then out[#out + 1] = d end
  end
  return out
end

-- ------------------------------------------------------------------ reading a post
local function words(text)
  return " " .. text:lower():gsub("|c%x+|h.-|h(.-)|h|r", "%1"):gsub("|h.-|h(.-)|h", "%1"):gsub("[%s,/%-%.!%?%(%)%[%]]+", " ") .. " "
end
local function has(low, w) return low:find(" " .. w:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1") .. " ", 1) ~= nil end
GF.ROLES = {
  tank = { "tank", "tanks", "mt" }, healer = { "heal", "heals", "healer", "healers", "heala" }, dps = { "dps", "dd", "damage" },
}
-- { keys = { dungeon keys }, kind = "LFM" / "LFG", need = { tank = true, ... }, count } or nil when it isn't a group post
function GF.Read(text)
  if type(text) ~= "string" or text == "" then return nil end
  local low = words(text)
  local lfm = low:find(" lf%dm ") or has(low, "lfm") or low:find(" lf %d ") or has(low, "need") or low:find(" lf tank ")
    or low:find(" lf heal") or low:find(" lf dps ") or low:find(" lf more ")
  local lfg = has(low, "lfg") or low:find(" lf group ") or low:find(" lf grp ") or low:find(" looking for group ") or low:find(" lf party ")
  if not (lfm or lfg) then return nil end
  -- which dungeon(s)
  local keys, seen = {}, {}
  local function addKey(k) if not seen[k] then seen[k] = true; keys[#keys + 1] = k end end
  for key, list in pairs(GF.ALIASES) do
    for _, w in ipairs(list) do
      if has(low, w) then
        -- plain "dm" is the Deadmines unless a Dire Maul wing is named
        if not (key == "deadmines" and w == "dm" and (has(low, "east") or has(low, "west") or has(low, "north") or has(low, "e") or has(low, "w") or has(low, "n"))) then addKey(key) end
        break
      end
    end
  end
  for word, group in pairs(GF.GROUPS) do
    if has(low, word) then
      local any = false
      for _, k in ipairs(group) do if seen[k] then any = true end end
      if not any then for _, k in ipairs(group) do addKey(k) end end
    end
  end
  if #keys == 0 then return nil end
  table.sort(keys)
  local need, count = {}, tonumber(text:lower():match("lf(%d)m"))
  for role, list in pairs(GF.ROLES) do for _, w in ipairs(list) do if has(low, w) then need[role] = true; break end end end
  if has(low, "all") and lfm then need.tank, need.healer, need.dps = true, true, true end
  return { keys = keys, kind = lfm and "LFM" or "LFG", need = need, count = count }
end

function GF.Add(text, sender, channel, now)
  text, sender = Q.Plain(text), Q.Plain(sender)
  if type(text) ~= "string" or type(sender) ~= "string" then return end
  local r = GF.Read(text)
  if not r then return end
  now = now or time()
  local who = sender:match("^([^%-]+)") or sender
  local me = UnitName and Q.Plain(UnitName("player"))
  local p = GF.posts[who]
  local fresh = not p or p.text ~= text or now - p.t > 300
  if p then p.n = p.n + 1 else p = { who = who, sender = sender, n = 1 }; GF.posts[who] = p end
  p.text, p.t, p.keys, p.kind, p.need, p.count, p.channel = text, now, r.keys, r.kind, r.need, r.count, channel
  GF.Trim(now)
  if fresh and who ~= me then GF.Alert(p) end
  GL:Fire("GROUP_FINDER_CHANGED")
  return p
end
function GF.Trim(now)
  now = now or time()
  for who, p in pairs(GF.posts) do if now - p.t > GF.KEEP then GF.posts[who] = nil end end
end
GL:On("CHAT_MSG_CHANNEL", function(text, sender, _, channel, _, _, _, _, base)
  local name = Q.Plain(base)
  if type(name) ~= "string" or name == "" then name = tostring(Q.Plain(channel) or ""):gsub("^%d+%.%s*", "") end
  GF.Add(text, sender, (name:match("^([^%s%-]+)")) or "chat")
end)

-- the posts for a dungeon (nil: all), newest first
function GF.Posts(key, kind)
  GF.Trim()
  local out = {}
  for _, p in pairs(GF.posts) do
    local match = not key
    if key then for _, k in ipairs(p.keys) do if k == key then match = true end end end
    if match and (not kind or p.kind == kind) then out[#out + 1] = p end
  end
  table.sort(out, function(a, b) return a.t > b.t end)
  return out
end
function GF.Count(key)
  local n = #GF.Posts(key)
  for _, l in ipairs(GF.listings) do if l.key == key then n = n + 1 end end
  return n
end
function GF.NeedText(p)
  local roles = {}
  for _, r in ipairs({ "tank", "healer", "dps" }) do if p.need and p.need[r] then roles[#roles + 1] = r end end
  if p.kind == "LFG" then return "looking for a group" end
  return (p.count and ("needs " .. p.count .. " more") or "needs players") .. (#roles > 0 and (": " .. table.concat(roles, ", ")) or "")
end

-- ------------------------------------------------------------------ you
local DEFAULT_ROLE = { WARRIOR = "tank", PRIEST = "healer", PALADIN = "healer", SHAMAN = "healer", DRUID = "healer" }
function GF.Role()
  if GL.settings.gfRole then return GL.settings.gfRole end
  local class = UnitClass and select(2, UnitClass("player"))
  return DEFAULT_ROLE[class or ""] or "dps"
end
function GF.Wanted(p)
  if p.kind ~= "LFM" then return false end
  local any = false
  for _ in pairs(p.need or {}) do any = true end
  return not any or (p.need and p.need[GF.Role()]) or false
end
-- watched dungeons: a group for one of them that needs your role gets a line in chat (and a sound)
function GF.Watching() GL.db.gfWatch = GL.db.gfWatch or {}; return GL.db.gfWatch end
function GF.Watch(key, on) GF.Watching()[key] = on and true or nil; GL:Fire("GROUP_FINDER_CHANGED") end
function GF.Alert(p)
  if GL.settings.gfAlerts == false or not GF.Wanted(p) then return end
  local w = GF.Watching()
  for _, k in ipairs(p.keys) do
    if w[k] then
      local d = GF.ByKey(k)
      GL:Print(("|Hplayer:%s|h[%s]|h is looking for a %s for %s: \"%s\""):format(p.sender, p.who, GF.Role(), d and d.short or k, p.text))
      if PlaySound then pcall(PlaySound, SOUNDKIT and (SOUNDKIT.READY_CHECK or SOUNDKIT.RAID_WARNING) or 8960) end
      GF.lastAlert = p
      return true
    end
  end
end

-- what to write: LFG when you're alone, LFM with what the group still needs when you lead one
function GF.Party()
  local n = (GetNumGroupMembers and GetNumGroupMembers()) or 0
  return math.max(1, n)
end
function GF.Compose(key)
  local d = GF.ByKey(key)
  local name = d and d.short or key
  local level = UnitLevel and UnitLevel("player") or 0
  local class = UnitClass and UnitClass("player") or ""
  local n = GF.Party()
  if n <= 1 then return ("LFG %s - %d %s %s"):format(name, level, class, GF.Role()) end
  local size = d and d.size or 5
  return ("LF%dM %s - need %s, whisper me"):format(math.max(1, size - n), name, GF.Role() == "tank" and "healer and dps" or GF.Role() == "healer" and "tank and dps" or "tank and healer")
end
-- the chat box, opened with the text (you send it): the LookingForGroup channel if you're in it, else General
function GF.ChannelPrefix()
  for _, c in ipairs({ "LookingForGroup", "World", "General" }) do
    local id = GetChannelName and GetChannelName(c)
    if type(id) == "number" and id > 0 then return "/" .. id .. " " end
  end
  return "/1 "
end
local function openChat(text)
  if ChatFrame_OpenChat then ChatFrame_OpenChat(text) elseif ChatEdit_ActivateChat and DEFAULT_CHAT_FRAME then
    local eb = DEFAULT_CHAT_FRAME.editBox; ChatEdit_ActivateChat(eb); eb:SetText(text)
  end
  GF.lastChat = text
end
function GF.Post(key) openChat(GF.ChannelPrefix() .. GF.Compose(key)) end
function GF.Whisper(p, key)
  local d = GF.ByKey(key or p.keys[1])
  local msg = p.kind == "LFM" and ("Hi! %d %s %s for %s, if you still need one."):format(UnitLevel and UnitLevel("player") or 0, UnitClass and UnitClass("player") or "", GF.Role(), d and d.short or "it")
    or ("Hi! Want to join my group for %s?"):format(d and d.short or "it")
  openChat("/w " .. p.who .. " " .. msg)
end
function GF.Invite(p)
  local invite = (C_PartyInfo and C_PartyInfo.InviteUnit) or InviteUnit
  if invite then pcall(invite, p.sender or p.who); GL:Print(("Invited %s."):format(p.who)) end
end
function GF.GoTo(key)
  local d = GF.ByKey(key)
  if not (d and d.zone and d.x) then GL:Print("No entrance known for that one."); return false end
  local map = GL.Nav and GL.Nav.MapByName and GL.Nav.MapByName(d.zone)
  if not map then GL:Print(("%s: %s, %.1f, %.1f."):format(d.name, d.zone, d.x, d.y)); return false end
  GL.db.trip = { name = d.name, title = "dungeon", points = { { map = map, x = d.x / 100, y = d.y / 100, label = d.name } }, text = d.name .. " - entrance" }
  GL.settings.arrow = true
  GL:Fire("TRIP_CHANGED")
  GL:Print(("Heading to the %s entrance in %s."):format(d.name, d.zone))
  return true
end

-- ------------------------------------------------------------------ the game's Group Finder
-- the board's listings for the dungeon category, read when you search from here (the game wants a click for it)
local L = rawget(_G, "C_LFGList")
function GF.HasBoard() L = L or rawget(_G, "C_LFGList"); return type(L) == "table" and type(L.Search) == "function" end
function GF.Category()
  if not GF.HasBoard() then return nil end
  local ok, cats = pcall(L.GetAvailableCategories)
  for _, id in ipairs(ok and type(cats) == "table" and cats or {}) do
    local okI, info = pcall(L.GetLfgCategoryInfo, id)
    local name = okI and type(info) == "table" and Q.Plain(info.name) or ""
    if type(name) == "string" and name:lower():find("dungeon") then return id end
  end
  return ok and type(cats) == "table" and cats[1] or 2
end
function GF.Search()
  if not GF.HasBoard() then GL:Print("The game's Group Finder can't be read from here: use Open Group Finder."); return false end
  local cat = GF.Category()
  GF.searching = true
  local ok, err = pcall(L.Search, cat)
  if not ok then GF.searching = false; GF.problem = tostring(err); GL:Print("The Group Finder didn't answer the search; use Open Group Finder."); return false end
  return true
end
-- an activity's name -> a dungeon key
function GF.KeyFor(name)
  if type(name) ~= "string" then return nil end
  local low = name:lower()
  for _, d in ipairs(GF.Dungeons()) do
    if low == d.name:lower() or low == d.short:lower() or low:find(d.name:lower(), 1, true) then return d.key end
  end
  local r = GF.Read("lfm " .. name)
  return r and r.keys[1]
end
function GF.ReadBoard()
  if not GF.HasBoard() then return end
  local out = {}
  local ok, n, ids = pcall(L.GetSearchResults)
  if ok and type(n) == "table" then ids = n end
  for _, id in ipairs(type(ids) == "table" and ids or {}) do
    local okI, info = pcall(L.GetSearchResultInfo, id)
    if okI and type(info) == "table" and not info.isDelisted then
      local act = info.activityID or (type(info.activityIDs) == "table" and info.activityIDs[1])
      local okA, a = pcall(L.GetActivityInfoTable, act)
      local aname = okA and type(a) == "table" and Q.Plain(a.fullName) or nil
      local leader = Q.Plain(info.leaderName) or "?"
      out[#out + 1] = { id = id, who = leader:match("^([^%-]+)") or leader, sender = leader, key = GF.KeyFor(aname), activity = aname,
        members = info.numMembers, text = Q.Plain(info.comment) or Q.Plain(info.name) or "", t = time() - (tonumber(info.age) or 0), board = true }
    end
  end
  GF.listings, GF.searching = out, false
  GL:Fire("GROUP_FINDER_CHANGED")
end
GL:On("LFG_LIST_SEARCH_RESULTS_RECEIVED", function() GF.ReadBoard() end)
GL:On("LFG_LIST_SEARCH_RESULT_UPDATED", function() if not GF.pendingRead then GF.pendingRead = true; C_Timer.After(1, function() GF.pendingRead = false; GF.ReadBoard() end) end end)
-- open the game's own Group Finder window (to list yourself, or apply)
function GF.OpenBoard()
  for _, fn in ipairs({ "ToggleLFGParentFrame", "ToggleLFGFrame", "PVEFrame_ToggleFrame" }) do
    local f = rawget(_G, fn)
    if type(f) == "function" and pcall(f) then return true end
  end
  for _, name in ipairs({ "LFGParentFrame", "LFGListingFrame", "LFGBrowseFrame", "PVEFrame" }) do
    local f = rawget(_G, name)
    if type(f) == "table" and f.Show then pcall(f.Show, f); return true end
  end
  GL:Print("Open the game's Group Finder from the micro menu (the eye button) or with its key.")
  return false
end
GL:On("GROUP_ROSTER_UPDATE", function() GL:Fire("GROUP_FINDER_CHANGED") end)
