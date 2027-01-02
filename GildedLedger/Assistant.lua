-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- The assistant: ask in plain words ("where should I level mining?", "what's Black Lotus worth?", "what now?") and it
-- answers from what Gilded Ledger knows about you - your skills, bags, prices, quests and the guides - with buttons
-- that do the thing (start the arrow, open the page). It runs in the game with no internet: it understands the
-- usual ways of asking about the things the addon knows, not free conversation.
local _, GL = ...
local AS = {}
GL.Assistant = AS

-- ---------------------------------------------------------------- reading the question
-- words that mean the same thing, folded before matching
AS.SAME = {
  lp = "lockpicking", lockpick = "lockpicking", picklock = "lockpicking", lockboxes = "box", lockbox = "box", footlocker = "box",
  footlockers = "box", mounts = "mount", horses = "horse", wolves = "wolf", raptors = "raptor", kodos = "kodo", boxes = "box", chest = "box", chests = "box",
  ah = "auction", auctions = "auction", auctioneer = "auction", money = "gold", g = "gold", rich = "gold", cash = "gold",
  xp = "experience", exp = "experience", lvl = "level", lvling = "leveling", levelling = "leveling", levle = "level",
  ore = "mining", mine = "mining", herbs = "herbalism", herb = "herbalism", herbing = "herbalism", skin = "skinning",
  leather = "skinning", fish = "fishing", cook = "cooking", fa = "first aid", alch = "alchemy", bs = "blacksmithing",
  ench = "enchanting", enchant = "enchanting", eng = "engineering", engi = "engineering", lw = "leatherworking", tailor = "tailoring",
  dungeons = "dungeon", instance = "dungeon", instances = "dungeon", dungeon = "dungeon", flips = "flip", deals = "flip", deal = "flip",
  quests = "quest", trainers = "trainer", spells = "spell", upgrades = "upgrade", talent = "talents", cds = "cooldown",
  cooldowns = "cooldown", thx = "thanks", ty = "thanks", u = "you", r = "are", whats = "what is", wheres = "where is",
  hows = "how is", im = "i am", dont = "do not", cant = "can not", worth = "worth", cost = "price", prices = "price",
  sell = "sell", selling = "sell", farming = "farm", farms = "farm", skillup = "level", skilling = "leveling",
}
AS.PROFS = { "Mining", "Herbalism", "Skinning", "Fishing", "Cooking", "First Aid", "Alchemy", "Blacksmithing", "Enchanting",
  "Engineering", "Leatherworking", "Tailoring", "Lockpicking" }
AS.GATHER = { Mining = true, Herbalism = true, Skinning = true }

function AS.Normalize(q)
  q = tostring(q or ""):lower()
  q = q:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|h", " "):gsub("|H[^|]*", "")
  q = q:gsub("'s%f[%A]", ""):gsub("[^%w%s]", " ")
  local out = {}
  for w in q:gmatch("%S+") do
    local s = AS.SAME[w] or w
    for part in s:gmatch("%S+") do out[#out + 1] = part end
  end
  return table.concat(out, " "), out
end

local function has(words, w) for _, x in ipairs(words) do if x == w then return true end end return false end
local function hasAny(words, list) for _, w in ipairs(list) do if has(words, w) then return true end end return false end
local function phrase(text, p) return (" " .. text .. " "):find(" " .. p .. " ", 1, true) ~= nil end

-- the profession the question is about
function AS.ProfIn(text)
  for _, p in ipairs(AS.PROFS) do if phrase(text, p:lower()) then return p end end
end

-- an item named in the question: the longest run of words that is an item's name
local byName
local function itemNames()
  if byName then return byName end
  byName = {}
  for id, it in pairs(GL.Items or {}) do if type(it) == "table" and it.n then byName[it.n:lower():gsub("[^%w%s]", " "):gsub("%s+", " ")] = id end end
  return byName
end
function AS.Forget() byName = nil end
function AS.ItemIn(raw)
  -- an item link wins
  local id = tonumber(tostring(raw or ""):match("item:(%d+)"))
  if id then return id, GL.ItemName(id) end
  -- keep the user's own words here (no folding), so "Black Lotus" stays itself
  local plainWords = {}
  for w in tostring(raw or ""):lower():gsub("'s%f[%A]", ""):gsub("[^%w%s]", " "):gmatch("%S+") do plainWords[#plainWords + 1] = w end
  local names = itemNames()
  for len = math.min(6, #plainWords), 1, -1 do
    for i = 1, #plainWords - len + 1 do
      local s = table.concat(plainWords, " ", i, i + len - 1)
      if #s >= 4 and names[s] then return names[s], GL.ItemName(names[s]) or s end
    end
  end
  -- the game itself may know the name (items it has seen)
  for len = math.min(6, #plainWords), 2, -1 do
    for i = 1, #plainWords - len + 1 do
      local s = table.concat(plainWords, " ", i, i + len - 1)
      local found = GL.Collect and GL.Collect.ItemIdByName and GL.Collect.ItemIdByName(s)
      if found then return found, GL.ItemName(found) or s end
    end
  end
end

-- ---------------------------------------------------------------- helpers for answers
local GOLD, MUTED, GOOD, WARN = "|cffffd16e", "|cff8a7a62", "|cff73e68c", "|cffffb347"
local function money(c) return c and c > 0 and GL.Money(c) or "-" end
local function level() return UnitLevel and UnitLevel("player") or 1 end
local function show(page) return function() if GL.UI and GL.UI.Show then GL.UI:Show(page) end end end
local function reply(lines, actions, chips) return { lines = lines, actions = actions or {}, chips = chips } end
local function mapName(m) local i = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m); return i and i.name end
local function skillOf(prof)
  if prof == "Lockpicking" and GL.LockGuide then return GL.LockGuide.Skill(), GL.LockGuide.Cap() end
  if GL.Gather and GL.Gather.Skill then return GL.Gather.Skill(prof) end
end

-- ---------------------------------------------------------------- what it can answer
AS.INTENTS = {}
local function intent(key, words, fn, opts)
  opts = opts or {}
  AS.INTENTS[#AS.INTENTS + 1] = { key = key, words = words, fn = fn, phrases = opts.phrases or {}, needProf = opts.needProf,
    needItem = opts.needItem, weight = opts.weight or 0 }
end

-- hello / what can you do
intent("help", { "help", "hi", "hello", "hey", "commands", "can", "do" }, function()
  return reply({ "Ask me about your character and I'll answer from what Gilded Ledger knows. For example:",
    MUTED .. "  what should I do now?   how do I make gold?   what's Black Lotus worth?|r",
    MUTED .. "  where do I level mining?   lockpicking   my next class quest   any flips?|r",
    MUTED .. "  what should I sell?   where should I level?   cooldowns   junk|r" },
    {}, { "What should I do now?", "How do I make gold?", "Where do I level my professions?", "Any good flips?" })
end, { phrases = { "what can you do", "how does this work" } })

intent("thanks", { "thanks", "thank", "cheers", "nice", "great", "awesome" }, function()
  return reply({ "Any time." })
end)

-- what now
intent("todo", { "what", "now", "next", "do", "bored", "plan", "today", "should" }, function()
  local A = GL.Agenda
  local list = A and A.List() or {}
  if #list == 0 then return reply({ "Nothing is waiting for you right now. Try: how do I make gold?" }, {}, { "How do I make gold?", "Where should I level?" }) end
  local lines, acts = { "Here's what's worth doing now, most useful first:" }, {}
  for i = 1, math.min(5, #list) do
    local e = list[i]
    lines[#lines + 1] = ("%s%d.|r %s%s"):format(GOLD, i, e.text, e.sub and (MUTED .. " - " .. e.sub .. "|r") or "")
    if e.go then acts[#acts + 1] = { ("%d. %s"):format(i, (e.text or ""):sub(1, 22)), e.go } end
  end
  return reply(lines, acts)
end, { phrases = { "what should i do", "what now", "what next", "what to do" }, weight = -0.5 })

-- making gold
intent("gold", { "gold", "make", "farm", "earn", "money" }, function(q)
  local G = GL.GoldGuide
  local lines, acts = {}, {}
  local blocks = G and G.ForYou and G.ForYou() or {}
  local spots = {}
  for _, b in ipairs(blocks) do if b[1] == "s" then spots[#spots + 1] = b end end
  if #spots > 0 then
    lines[1] = ("Gold farms that fit you (level %d) from the gold guide:"):format(level())
    for i = 1, math.min(4, #spots) do
      local b = spots[i]
      lines[#lines + 1] = ("%s%d.|r %s%s%s"):format(GOLD, i, b.n or "?", b.z and (MUTED .. " - " .. b.z .. "|r") or "",
        b.g and ("  " .. GOOD .. (type(b.g) == "number" and ("~" .. b.g .. "g/h") or tostring(b.g)) .. "|r") or "")
    end
  else
    lines[1] = "The gold guide has farms for every level."
  end
  local F = GL.Flips
  local ok, deals = pcall(function() return F and F:Query({ sort = "profit" }) or {} end)
  if ok and deals[1] and (deals[1].profit or 0) > 0 then
    lines[#lines + 1] = ("Best flip from your last scan: %s for about %s profit."):format(deals[1].name or "?", money(deals[1].profit))
    acts[#acts + 1] = { "Flips", show("flips") }
  end
  acts[#acts + 1] = { "Gold guide: for you", function() GL.GoldGuideUI.Open("foryou") end }
  return reply(lines, acts)
end, { phrases = { "make gold", "make money", "get gold", "gold farm", "farm gold" } })

-- price of an item
intent("price", { "price", "worth", "much", "value", "sells", "sell", "go" }, function(q, raw, ctx)
  local id, name = ctx.item, ctx.itemName
  if not id then return reply({ "Which item? Name it, or shift-click it into the box: \"what's Linen Cloth worth?\"" }) end
  local ah = GL.AuctionPrice and GL.AuctionPrice(id)
  local vendor = GL.SellPrice and GL.SellPrice(id)
  local owned = GL.Owned and GL.Owned(id) or 0
  local lines = { ("%s%s|r"):format(GOLD, name or ("item " .. id)) }
  lines[#lines + 1] = ("Auction house: %s%s|r   Vendor: %s"):format(GOOD, ah and money(ah) or "not seen yet - scan the auction house", money(vendor))
  if owned and owned > 0 then
    local best = math.max(ah or 0, vendor or 0)
    lines[#lines + 1] = ("You have %d%s."):format(owned, best > 0 and (" - about " .. money(best * owned) .. " in all") or "")
  end
  if ah and vendor and vendor > 0 and ah < vendor then lines[#lines + 1] = WARN .. "It vendors for more than it sells for: sell it to a vendor.|r" end
  local acts = { { "Sell page", show("sell") } }
  return reply(lines, acts)
end, { needItem = true, phrases = { "how much", "worth", "price of", "sell for" } })

-- flips
intent("flips", { "flip", "snipe", "resell", "buy", "cheap", "underpriced" }, function()
  local F = GL.Flips
  local ok, deals = pcall(function() return F and F:Query({ sort = "profit" }) or {} end)
  deals = ok and deals or {}
  if #deals == 0 then
    return reply({ "No flips yet: scan the auction house first (Scan auctions, top of the window, at an auctioneer)." }, { { "Flips page", show("flips") } })
  end
  local lines = { "Best flips from your last scan:" }
  for i = 1, math.min(5, #deals) do
    local d = deals[i]
    lines[#lines + 1] = ("%s%d.|r %s  %s+%s|r%s"):format(GOLD, i, d.name or "?", GOOD, money(d.profit), d.kind and (MUTED .. "  (" .. d.kind .. ")|r") or "")
  end
  return reply(lines, { { "Open Flips", show("flips") } })
end, { phrases = { "any flips", "good deals" } })

-- what to sell from the bags
intent("sellbags", { "sell", "bags", "bag", "inventory", "vendor" }, function()
  local S = GL.Sell
  local groups = S and S.Bags and S:Bags() or {}
  local rows = {}
  for _, g in ipairs(groups) do
    local ah, v = GL.AuctionPrice and GL.AuctionPrice(g.id), GL.SellPrice and GL.SellPrice(g.id)
    local each = math.max(ah or 0, v or 0)
    if each > 0 then rows[#rows + 1] = { g = g, total = each * g.count, ah = (ah or 0) >= (v or 0) and ah and ah > 0 } end
  end
  table.sort(rows, function(a, b) return a.total > b.total end)
  if #rows == 0 then return reply({ "Nothing in your bags has a price yet. Scan the auction house and ask again." }, { { "Sell page", show("sell") } }) end
  local lines = { "Most valuable things in your bags:" }
  for i = 1, math.min(5, #rows) do
    local r = rows[i]
    lines[#lines + 1] = ("%s%d.|r %s x%d  %s%s|r  %s"):format(GOLD, i, GL.ItemName(r.g.id) or "?", r.g.count, GOOD, money(r.total),
      r.ah and (MUTED .. "auction house|r") or (MUTED .. "vendor|r"))
  end
  return reply(lines, { { "Sell page", show("sell") } })
end, { phrases = { "what should i sell", "what to sell", "sell my", "in my bags" } })

-- leveling a profession
intent("prof", { "level", "leveling", "skill", "up", "train", "raise", "best", "where", "how" }, function(q, raw, ctx)
  local prof = ctx.prof
  if not prof then
    local list = GL.Chars and GL.Chars.Professions() or {}
    if #list == 0 then return reply({ "You have no professions yet. Ask me about one: \"how do I level mining?\"" }) end
    local lines, chips = { "Your professions:" }, {}
    for _, p in ipairs(list) do
      lines[#lines + 1] = ("  %s %s%d|r / %d"):format(p.name, GOLD, p.rank, p.max)
      chips[#chips + 1] = "Level " .. p.name
    end
    return reply(lines, {}, chips)
  end
  if prof == "Lockpicking" then return AS.INTENTS_BY.lockpicking.fn(q, raw, ctx) end
  local skill, max = skillOf(prof)
  local lines, acts = {}, {}
  if not skill then
    lines[1] = ("You don't have %s yet - any profession trainer in a city teaches it."):format(prof)
    local line = (AS.GATHER[prof] or prof == "Fishing") and GL.Gather and GL.Gather.GuideLine and GL.Gather.GuideLine(prof, 1)
    if line then lines[#lines + 1] = "Once you have it: " .. line end
    return reply(lines, { { "Leveling page", show("level") } })
  end
  lines[1] = ("%s%s %d|r / %d"):format(GOLD, prof, skill, max or 0)
  if max and skill >= max and max < 300 then lines[#lines + 1] = WARN .. ("You're at your cap: train the next rank to go past %d."):format(max) .. "|r"
    acts[#acts + 1] = { "Trainer", function() local T = GL.Trainers; local f = T and T:Find(prof, T.NextTier(max)); if f then T:Go(f, prof, T.NextTier(max)) else GL.UI:Show("level") end end }
  end
  local G = GL.Gather
  if AS.GATHER[prof] or prof == "Fishing" then
    local line = G and G.GuideLine and G.GuideLine(prof, skill)
    if line then lines[#lines + 1] = line end
    if AS.GATHER[prof] then
      local zones = G.WhereToFarm(prof, skill, 3)
      if zones[1] then
        local names = {}
        for _, z in ipairs(zones) do names[#names + 1] = z.name or "?" end
        lines[#lines + 1] = ("Most %s for you: %s."):format(prof == "Skinning" and "creatures" or "nodes", table.concat(names, ", "))
        acts[#acts + 1] = { "Arrow to the zone", function() G.Go(prof, zones[1].map) end }
      end
    end
    acts[#acts + 1] = { prof == "Fishing" and "Fishing page" or "Gathering page", show(prof == "Fishing" and "fishing" or "gathering") }
  else
    local P = GL.Planner
    local ok, row = pcall(function() return P and P:Now(prof, skill) end)
    if ok and row then
      lines[#lines + 1] = ("Cheapest next: craft %s%s|r x%d (%d-%d)%s."):format(GOLD, row.name or "?", row.crafts or 1, row.from or skill, row.to or skill,
        (row.cost or 0) > 0 and (", about " .. money(row.cost)) or "")
      if row.source and row.source ~= "" then lines[#lines + 1] = MUTED .. row.source .. "|r" end
    else
      lines[#lines + 1] = "Open Leveling for the cheapest path (it needs auction prices: scan first)."
    end
    acts[#acts + 1] = { "Leveling page", show("level") }
  end
  return reply(lines, acts)
end, { needProf = true, phrases = { "how do i level", "where do i level", "level my", "skill up" } })

-- where to farm a gathering profession
intent("farm", { "where", "find", "farm", "nodes", "spots" }, function(q, raw, ctx)
  if ctx.prof and (AS.GATHER[ctx.prof] or ctx.prof == "Fishing") then return AS.INTENTS_BY.prof.fn(q, raw, ctx) end
  if ctx.item then
    return reply({ ("Where to get %s: open the item on the Gathering page or ask about its profession."):format(ctx.itemName or "it") }, { { "Gathering page", show("gathering") } })
  end
end, { needProf = true })

-- lockpicking
intent("lockpicking", { "lockpicking", "box", "lock" }, function()
  local LG = GL.LockGuide
  if not (LG and LG.IsRogue()) then return reply({ "Lockpicking is for rogues: log in on one and ask again." }) end
  local skill, cap = LG.Skill(), LG.Cap()
  local best = LG.Best(skill)
  local lines = { ("%sLockpicking %d|r / 300  (cap %d at level %d)"):format(GOLD, skill, cap, level()) }
  if skill >= cap and skill < 300 then lines[#lines + 1] = WARN .. "You're at your cap: each level gives 5 more.|r" end
  if best then lines[#lines + 1] = ("Go to: %s%s|r, %s%s."):format(GOLD, best.place, best.zone, LG.Distance(best) and (" (" .. LG.Distance(best) .. " yd)") or "") end
  local acts = {}
  if best then acts[#acts + 1] = { LG.Running() and "Stop box run" or "Start box run", function() if LG.Running() then LG.StopRun() else LG.GoTo(best) end end } end
  acts[#acts + 1] = { "Lockpicking page", show("lockpicking") }
  return reply(lines, acts)
end, { phrases = { "pick lock", "lock box" }, weight = 0.5 })

-- mounts and riding
intent("mounts", { "mount", "riding", "ride", "swift", "epic", "wolf", "raptor", "kodo", "horse", "galestrider", "turtle", "moose" }, function()
  local MT = GL.Mounts
  if not MT then return reply({ "Mounts aren't loaded." }) end
  local lines = MT.Summary()
  local ready = {}
  for _, s in ipairs(MT.List(nil)) do if s.ready and s.m.cost then ready[#ready + 1] = s end end
  if #ready > 0 then
    local names = {}
    for i = 1, math.min(3, #ready) do names[i] = ("%s (%s)"):format(ready[i].m.n, GL.Money(ready[i].price, true)) end
    lines[#lines + 1] = "You can buy now: " .. table.concat(names, ", ") .. (#ready > 3 and (" and %d more"):format(#ready - 3) or "") .. "."
  end
  return reply(lines, { { "Mounts page", show("mounts") }, { "Arrow to my riding trainer", function() MT.GoTrainer() end } })
end, { phrases = { "riding skill", "epic mount", "get a mount", "first mount", "journeyman riding", "apprentice riding" }, weight = 0.5 })

-- class quests
intent("classquest", { "class", "quest", "quests", "chain", "pet", "mount", "felhunter", "succubus", "voidwalker", "imp" }, function()
  local CQ = GL.ClassQuests
  if not CQ then return reply({ "Class quests aren't loaded." }) end
  local ok, chains = pcall(function() return CQ.Mine() end)
  chains = ok and chains or {}
  if not ok or chains == nil or #chains == 0 then
    return reply({ "Class quests are still being read - ask again in a moment, or open the page." }, { { "Class quests", show("classquests") } })
  end
  local active, ready = {}, {}
  for _, ch in ipairs(chains) do
    local okS, st = pcall(CQ.Status, ch)
    if okS and st then
      if st.state == "active" then active[#active + 1] = { ch, st } elseif st.state == "ready" then ready[#ready + 1] = { ch, st } end
    end
  end
  local lines, acts = {}, {}
  if #active + #ready == 0 then
    lines[1] = "No class quest is open or ready for you right now."
  else
    lines[1] = "Your class quests:"
    for _, e in ipairs(active) do
      local cq = e[2].current and e[1].q and e[1].q[e[2].current]
      lines[#lines + 1] = ("  %s%s|r - in progress%s"):format(GOLD, e[1].title or "?", cq and cq.name and (": " .. cq.name) or "")
    end
    for i, e in ipairs(ready) do if i <= 4 then lines[#lines + 1] = ("  %s%s|r - ready to start"):format(GOLD, e[1].title or "?") end end
    local first = (active[1] or ready[1])[1]
    acts[#acts + 1] = { "Arrow to it", function() CQ:Track(first.key, true); CQ:Follow(first.key) end }
  end
  acts[#acts + 1] = { "Class quests", show("classquests") }
  return reply(lines, acts)
end, { phrases = { "class quest", "next quest", "my quest" } })

-- training
intent("training", { "trainer", "train", "spell", "learn", "rank", "ranks" }, function()
  local TN = GL.Training
  local n = TN and TN.Ready and TN.Ready() or 0
  local lines = { n > 0 and ("You have %s%d|r spell%s ready to learn at your class trainer."):format(GOOD, n, n == 1 and "" or "s")
    or "Nothing new to learn at your class trainer right now." }
  return reply(lines, { { "Training page", show("training") } })
end, { phrases = { "new spells", "class trainer", "what can i learn" } })

-- leveling the character
intent("leveling", { "level", "leveling", "experience", "zone", "where", "quest", "ding", "rested", "long" }, function()
  local XP = GL.XP
  local v = XP and XP.Values and XP:Values()
  local lines, acts = {}, {}
  if v then
    lines[#lines + 1] = ("%sLevel %d|r: %d%% of the way%s."):format(GOLD, v.lvl, math.floor(v.cur / v.max * 100), v.rest > 0 and (", " .. math.floor(v.rest / v.max * 100) .. "% rested") or "")
    if v.ttl then lines[#lines + 1] = ("At this pace: about %d min to level %d."):format(math.ceil(v.ttl / 60), v.lvl + 1) end
    if v.quest and v.quest > 0 then lines[#lines + 1] = GOOD .. ("Hand in your finished quests: %d XP waiting."):format(v.quest) .. "|r" end
  end
  local me, zones = level(), {}
  for map, r in pairs(GL.ZONE_LEVELS or {}) do
    if me >= r[1] and me <= r[2] - 1 then
      local n = mapName(map)
      if n then zones[#zones + 1] = { name = n, mid = math.abs((r[1] + r[2]) / 2 - me) } end
    end
  end
  table.sort(zones, function(a, b) if a.mid ~= b.mid then return a.mid < b.mid end return a.name < b.name end)
  if #zones > 0 then
    local names = {}
    for i = 1, math.min(4, #zones) do names[#names + 1] = zones[i].name end
    lines[#lines + 1] = ("Zones for your level: %s."):format(table.concat(names, ", "))
  end
  local d = AS.DungeonFor(me)
  if d then
    lines[#lines + 1] = ("Dungeon for your level: %s%s|r."):format(GOLD, d.d.name)
    acts[#acts + 1] = { d.d.name, function() GL.UI:Show("dungeons"); GL.UI.ShowDungeon(d.area) end }
  end
  return reply(lines, acts)
end, { phrases = { "where should i level", "where do i level", "level up", "how long", "next level", "where to quest" }, weight = -0.3 })

function AS.DungeonFor(me)
  local ix = GL.World and GL.World.index
  if not ix then return nil end
  local best, bestD
  for area, d in pairs(ix.dungeons or {}) do
    if not d.raid and d.min and d.max and me >= d.min - 1 and me <= d.max + 1 then
      local dist = math.abs(me - (d.rec or (d.min + d.max) / 2))
      if not bestD or dist < bestD then best, bestD = { area = area, d = d }, dist end
    end
  end
  return best
end

intent("dungeon", { "dungeon", "run", "group", "loot" }, function()
  local d = AS.DungeonFor(level())
  if not d then return reply({ "Open Dungeons for every dungeon and raid." }, { { "Dungeons", show("dungeons") } }) end
  local dd = d.d
  local lines = { ("For level %d: %s%s|r (%s)."):format(level(), GOLD, dd.name, dd.open and (dd.min .. "+") or (dd.min .. "-" .. dd.max)) }
  if dd.quests and #dd.quests > 0 then lines[#lines + 1] = ("%d quest%s for it - pick them up first."):format(#dd.quests, #dd.quests == 1 and "" or "s") end
  return reply(lines, { { dd.name, function() GL.UI:Show("dungeons"); GL.UI.ShowDungeon(d.area) end }, { "All dungeons", show("dungeons") } })
end, { phrases = { "which dungeon", "what dungeon" } })

intent("gear", { "gear", "upgrade", "bis", "slot", "armor", "weapon", "equip" }, function()
  return reply({ "Best in slot for your level and spec - with where each piece drops - is on the Gear page. Ctrl-click a piece there to hunt it with the arrow." },
    { { "Best in slot", show("gear") }, { "Enchants", show("enchants") } })
end, { phrases = { "best in slot", "better gear" } })

intent("talents", { "talents", "points", "build", "spec" }, function()
  local T = GL.Talents
  local n = T and T.Pending and T.Pending() or 0
  return reply({ n > 0 and ("You have %s%d|r talent point%s to spend from your plan."):format(GOOD, n, n == 1 and "" or "s") or "No talent points waiting." },
    { { "Talents", show("talents") } })
end)

intent("cooldowns", { "cooldown", "transmute", "mooncloth", "salt", "ready" }, function()
  local CD = GL.Cooldowns
  local ok, rows = pcall(function() return CD and CD.Rows() or {} end)
  rows = ok and rows or {}
  if #rows == 0 then return reply({ "No crafting cooldowns known yet (they show once you've used one)." }, { { "Cooldowns", show("cooldowns") } }) end
  local lines = { "Your crafting cooldowns:" }
  for i = 1, math.min(6, #rows) do
    local r = rows[i]
    lines[#lines + 1] = ("  %s%s - %s"):format(r.name or "?", r.who and (MUTED .. " (" .. r.who .. ")|r") or "", (r.left or 0) <= 0 and (GOOD .. "ready|r") or (MUTED .. CD.Left(r.left) .. "|r"))
  end
  return reply(lines, { { "Cooldowns", show("cooldowns") } })
end)

intent("junk", { "junk", "clean", "space", "full", "leftover", "throw", "delete", "trash" }, function()
  local M = GL.QoLMore
  local okL, _, count = pcall(function() return M.Leftovers() end)
  local n = okL and count or 0
  local junk = 0
  for _ in pairs(GL.QoL and GL.QoL.JunkList and GL.QoL.JunkList() or {}) do junk = junk + 1 end
  local lines = { ("%d leftover quest item%s you can throw away, and %d item%s on your junk list (sold at every vendor)."):format(n, n == 1 and "" or "s", junk, junk == 1 and "" or "s") }
  return reply(lines, { { "Leftovers", function() GL.Diag:Show(GL.Tools.LeftoversText(), "Leftover quest items") end }, { "Junk list", function() GL.Diag:Show(GL.Tools.JunkText(), "Junk list") end } })
end, { phrases = { "bag space", "bags full", "bags are full", "bag is full", "need space", "clean my bags" }, weight = 0.5 })

intent("mygold", { "much", "gold", "have", "my", "alts", "account", "total", "net" }, function()
  local mine = GetMoney and GetMoney() or 0
  local total, n = 0, 0
  for _, c in pairs(GL.Chars and GL.Chars:All() or {}) do if type(c) == "table" and c.gold then total, n = total + c.gold, n + 1 end end
  local lines = { ("You have %s%s|r."):format(GOLD, money(mine)) }
  if n > 1 then lines[#lines + 1] = ("All %d characters: %s%s|r."):format(n, GOLD, money(total)) end
  return reply(lines, { { "Ledger", show("ledger") }, { "Alts", show("alts") } })
end, { phrases = { "how much gold", "my gold", "gold do i have" } })

intent("repair", { "repair", "durability", "broken" }, function()
  local d = GL.Chars and GL.Chars.Durability and GL.Chars.Durability()
  return reply({ d and ("Your gear is at %s%d%%|r durability%s"):format(d < 30 and WARN or GOOD, d, d < 30 and " - repair soon." or ".") or "Nothing to repair." })
end)

intent("stop", { "stop", "cancel", "clear", "arrow" }, function()
  if GL.db and GL.db.trip then GL.db.trip = nil; GL:Fire("TRIP_CHANGED"); GL:Fire("LOCK_GUIDE"); return reply({ "Arrow stopped." }) end
  return reply({ "The arrow isn't leading you anywhere." })
end, { phrases = { "stop arrow", "stop the arrow" } })

-- open a page by its name
intent("open", { "open", "show", "go", "page" }, function(q)
  for key, label in pairs(GL.UI and GL.UI.SUBLABEL or {}) do
    if phrase(q, label:lower()) then GL.UI:Show(key); return reply({ ("Opened %s."):format(label) }) end
  end
end)

AS.INTENTS_BY = {}
for _, it in ipairs(AS.INTENTS) do AS.INTENTS_BY[it.key] = it end

-- ---------------------------------------------------------------- choosing an answer
function AS.Score(it, text, words, ctx)
  local s = it.weight
  for _, w in ipairs(it.words) do if has(words, w) then s = s + 1 end end
  for _, p in ipairs(it.phrases) do if phrase(text, p) then s = s + 2.5 end end
  if it.needProf then if ctx.prof then s = s + 1.5 else s = s - 1 end end
  if it.needItem then if ctx.item then s = s + 1.5 else s = s - 2 end end
  return s
end

function AS.Answer(raw)
  local text, words = AS.Normalize(raw)
  local ctx = { prof = AS.ProfIn(text) }
  local okI, id, name = pcall(AS.ItemIn, raw)
  if okI and id then ctx.item, ctx.itemName = id, name end
  -- "open <page>": straight there
  if hasAny(words, { "open", "show" }) and GL.UI and GL.UI.SUBLABEL then
    for key, label in pairs(GL.UI.SUBLABEL) do
      if phrase(text, label:lower()) then
        local r = reply({ ("Opened %s."):format(label) }); r.intent = "open"
        pcall(GL.UI.Show, GL.UI, key)
        return r
      end
    end
  end
  local best, bestS
  for _, it in ipairs(AS.INTENTS) do
    local s = AS.Score(it, text, words, ctx)
    if not bestS or s > bestS then best, bestS = it, s end
  end
  -- a bare profession or item: what it most likely means
  if (not bestS or bestS < 1.5) and ctx.prof then best, bestS = AS.INTENTS_BY.prof, 2 end
  if (not bestS or bestS < 1.5) and ctx.item then best, bestS = AS.INTENTS_BY.price, 2 end
  if best and bestS >= 1 then
    local ok, r = pcall(best.fn, text, raw, ctx)
    if ok and r then r.intent = best.key; return r end
    if not ok then GL.LogError("Assistant " .. best.key .. ": " .. tostring(r)) end
  end
  return AS.Fallback(raw, text)
end

-- not one of its topics: the addon's search, then a nudge
function AS.Fallback(raw, text)
  local S = GL.Search
  local res = S and S.Find and S.Find(text, 4) or {}
  if #res == 0 and S and S.Find then
    local tries = { (text:gsub("(%w%w%w)e?s%f[%W]", "%1")) }
    local _, words = AS.Normalize(raw)
    table.sort(words, function(a, b) return #a > #b end)
    for _, w in ipairs(words) do if #w >= 5 then tries[#tries + 1] = w; tries[#tries + 1] = (w:gsub("e?s$", "")) end end
    for _, t in ipairs(tries) do
      if #t >= 4 then res = S.Find(t, 4); if #res > 0 then break end end
    end
  end
  if #res > 0 then
    local lines, acts = { "I found these in Gilded Ledger:" }, {}
    for _, r in ipairs(res) do
      lines[#lines + 1] = ("  %s%s|r%s"):format(GOLD, r.text, r.sub and (MUTED .. " - " .. r.sub .. "|r") or "")
      if r.go then acts[#acts + 1] = { r.text:sub(1, 22), r.go } end
    end
    local out = reply(lines, acts); out.intent = "search"; return out
  end
  local out = reply({ "I don't know that one yet. I can help with gold, prices, flips, your professions, lockpicking, class quests, leveling, dungeons, cooldowns and bag space." },
    {}, { "What should I do now?", "How do I make gold?", "Help" })
  out.intent = "none"
  return out
end
