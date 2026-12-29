-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- One search box for the whole addon (top right of every page): pages, crafts, dungeons and raids, bosses, talents of
-- every class, Merchant's Favor recipes, camp objects and Library Books. Enter opens the first result.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local S = {}
GL.Search = S
local UI = GL.UI

local function has(hay, q) return type(hay) == "string" and hay:lower():find(q, 1, true) ~= nil end

-- q -> { { text, sub, icon, go = function, rank } }, at most `limit`
function S.Find(q, limit)
  q = (q or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
  limit = limit or 10
  local out, seen = {}, {}
  if #q < 2 then return out end
  local function put(r)
    local key = (r.kind or "") .. ":" .. r.text
    if seen[key] then return end
    seen[key] = true
    -- names that start with the search come first
    r.rank = (r.text:lower():sub(1, #q) == q and 0 or 1) + (r.weight or 0)
    out[#out + 1] = r
  end
  -- pages
  for _, sec in ipairs(UI.SECTIONS or {}) do
    for _, key in ipairs(sec[4]) do
      local label = (UI.SUBLABEL or {})[key] or key
      if has(label, q) or has(sec[2], q) and #sec[4] == 1 then
        put({ kind = "page", text = label, sub = sec[2] .. " page", icon = "Interface\\Icons\\INV_Misc_Book_11", go = function() UI:Show(key) end, weight = -1 })
      end
    end
  end
  -- dungeons and raids, and their bosses
  local ix = GL.World and GL.World.index
  local dungeons = ix and ix.dungeons or {}
  for area, d in pairs(dungeons) do
    if has(d.name, q) then
      put({ kind = "dungeon", text = d.name, sub = (d.raid and "Raid" or "Dungeon") .. (d.min and (", level " .. d.min .. (d.open and "+" or ("-" .. d.max))) or ""),
        icon = "Interface\\Icons\\INV_Misc_Key_14", go = function() UI:Show("dungeons"); UI.ShowDungeon(area) end })
    end
    for _, b in ipairs(d.bosses or {}) do
      if has(b.name, q) then
        put({ kind = "boss", text = b.name, sub = "Boss in " .. d.name, icon = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull",
          go = function() UI:Show("dungeons"); UI.ShowDungeon(area, b.id) end })
      end
    end
  end
  if not ix then
    for name, info in pairs(GL.DUNGEON_INFO or {}) do
      if has(name, q) then
        put({ kind = "dungeon", text = name, sub = (info.raid and "Raid" or "Dungeon") .. (info.minLevel and (", level " .. info.minLevel .. "+") or ""),
          icon = "Interface\\Icons\\INV_Misc_Key_14", go = function() UI:Show("dungeons") end })
      end
    end
  end
  -- crafts
  local n = 0
  for _, r in ipairs(GL.Recipes or {}) do
    -- { spell, profession, name, item, skill, ... }
    local name, prof, item, skill = r.name or r[3], r.prof or r[2], r.item or r[4], r.skill or r[5]
    if type(name) == "string" and has(name, q) and n < 30 then
      n = n + 1
      put({ kind = "craft", text = name, sub = (prof or "Craft") .. (skill and skill > 0 and (" " .. skill) or ""), icon = item and GL.ItemIcon(item), item = item,
        go = function() UI.ShowCraft(name) end, weight = 0.5 })
    end
  end
  -- smelting (Data\Smelting.lua)
  for _, sm in ipairs(GL.SMELTING or {}) do
    if has(sm.n, q) then
      put({ kind = "smelt", text = "Smelt " .. sm.n, sub = ("Mining %d"):format(sm.req or 1), icon = GL.ItemIcon(sm.i), item = sm.i,
        go = function() UI.ShowCraft(sm.n) end, weight = 0.5 })
    end
  end
  -- Merchant's Favor recipes
  for _, r in ipairs(GL.MERCHANT_RECIPES or {}) do
    if has(r.name, q) then
      put({ kind = "favor", text = r.name, sub = ("Favor recipe, %s %d: %d Favor"):format(r.profession, r.skill or 0, r.cost or 0),
        icon = "Interface\\Icons\\INV_Scroll_03", go = function() UI.ShowFavor(r.profession) end, weight = 0.3 })
    end
  end
  -- talents: your class first
  local T = GL.Talents
  local mine = T and T.MyClass and T.MyClass()
  for classID, c in pairs(GL.TALENT_DATA or {}) do
    for _, e in ipairs(c.talents) do
      if has(e[5], q) then
        local sid = T.spellOf and T.spellOf(classID, e[5])
        local icon = sid and ((C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(sid)) or (GetSpellTexture and GetSpellTexture(sid)))
        put({ kind = "talent", text = e[5], sub = ("%s talent, %s"):format(c.name, c.trees[e[1]] or ""), icon = icon,
          go = function() UI.ShowTalents(classID) end, weight = classID == mine and 0.2 or 0.6 })
      end
    end
  end
  -- camping
  for _, g in ipairs(GL.CAMPING_PROFESSIONS or {}) do
    for _, it in ipairs(g.items or {}) do
      if has(it.name, q) then
        put({ kind = "camp", text = it.name, sub = ("Camp object, %s %d"):format(g.profession, it.skill or 0),
          icon = (it.id and GL.ItemIcon(it.id)) or it.icon, item = it.id, go = function() UI:Show("camping") end, weight = 0.4 })
      end
    end
  end
  -- items your characters own (bags and bank)
  local seenItem, ni = {}, 0
  for _, acc in pairs(GL.db and GL.db.account or {}) do
    for _, where in ipairs({ acc.bags or {}, acc.bank or {} }) do
      for id in pairs(where) do
        if not seenItem[id] and ni < 15 then
          seenItem[id] = true
          local name = (GL.ItemInfo(id)) or (GL.Items[id] and GL.Items[id].n)
          if name and has(name, q) then
            ni = ni + 1
            local owners, total = GL.Account.Owners(id)
            local who = {}
            for i, o in ipairs(owners) do if i <= 3 then who[#who + 1] = o.name .. " " .. (o.bags + o.bank) end end
            put({ kind = "item", text = name, sub = ("You own %d: %s"):format(total, table.concat(who, ", ")), icon = GL.ItemIcon(id),
              go = function()
                local parts = {}
                for _, o in ipairs(owners) do parts[#parts + 1] = ("%s %d%s"):format(o.name, o.bags + o.bank, o.bank > 0 and (" (bank " .. o.bank .. ")") or "") end
                GL:Print(("%s: %s"):format(name, table.concat(parts, ", ")))
              end, weight = 0.1 })
          end
        end
      end
    end
  end
  -- any piece of gear by name (Data\ItemNames.lua): where it comes from, and whether it's an upgrade
  if #q >= 3 and GL.ITEM_NAMES then
    if not S.gearNames then
      S.gearNames = {}
      for id, name in GL.ITEM_NAMES:gmatch("(%d+)\t([^\n]+)") do S.gearNames[#S.gearNames + 1] = { tonumber(id), name, name:lower() } end
    end
    local ng = 0
    for _, g in ipairs(S.gearNames) do
      if ng >= 8 then break end
      if not seenItem[g[1]] and g[3]:find(q, 1, true) then
        ng = ng + 1
        local id, name = g[1], g[2]
        local up = GL.Upgrades and GL.Upgrades.Line(select(2, GL.ItemInfo(id)))
        put({ kind = "gear", text = name, sub = "Gear" .. (up and ("  -  " .. up[1] .. " " .. up[2]) or ""), icon = GL.ItemIcon(id), item = id,
          go = function()
            local sources
            if GL.GearSources:Available() then sources = select(2, GL.GearSources:ForItem(id)) end
            local where = {}
            for i, src in ipairs(sources or {}) do if i <= 3 then where[#where + 1] = GL.Gear.Describe(src) end end
            local link = select(2, GL.ItemInfo(id)) or name
            GL:Print(("%s: %s"):format(link, #where > 0 and table.concat(where, "; ") or GL.GearSources:NoneText()))
          end, weight = 0.6 })
      end
    end
  end
  -- Library Books
  for _, b in ipairs(GL.Collect and GL.Collect.books or {}) do
    if has(b.name, q) then
      put({ kind = "book", text = b.name, sub = "Library Book", icon = GL.ItemIcon(b.item), item = b.item, go = function() UI:Show("library") end, weight = 0.4 })
    end
  end
  table.sort(out, function(a, b) if a.rank ~= b.rank then return a.rank < b.rank end return a.text < b.text end)
  for i = #out, limit + 1, -1 do out[i] = nil end
  return out
end

-- ------------------------------------------------------------------ the box and its drop-down
function UI.BuildSearch(parent, frameLevel)
  local kit = UI.kit
  local C = kit.C
  local box = kit.input(parent, 230, "Search everything...", function(v) S.Show(v) end)
  box:SetFrameLevel(frameLevel)
  S.box = box
  local drop = kit.box(parent, 340, 10, "panel")
  drop:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -2)
  drop:SetFrameLevel(frameLevel + 30)
  if drop.SetFrameStrata then drop:SetFrameStrata("DIALOG") end
  local back = kit.tex(drop, { 0.07, 0.03, 0.03, 0.97 }, "BACKGROUND"); back:SetPoint("TOPLEFT", 3, -3); back:SetPoint("BOTTOMRIGHT", -3, 3)
  drop:Hide()
  S.drop = drop
  drop.rows = {}
  for i = 1, 10 do
    local r = CreateFrame("Button", nil, drop); r:SetSize(324, 30); r:SetPoint("TOPLEFT", 8, -6 - (i - 1) * 31)
    r:SetFrameLevel(frameLevel + 31)
    r.hi = kit.tex(r, { 1, 0.82, 0.3, 0.12 }, "BACKGROUND"); r.hi:SetAllPoints(); r.hi:Hide()
    r.icon = kit.icon(r, 22); r.icon:SetPoint("LEFT", 4, 0)
    r.name = kit.text(r, 12); r.name:SetPoint("TOPLEFT", 34, -2); r.name:SetWidth(284); r.name:SetWordWrap(false)
    r.sub = kit.text(r, 9, C.muted); r.sub:SetPoint("BOTTOMLEFT", 34, 2); r.sub:SetWidth(284); r.sub:SetWordWrap(false)
    r:SetScript("OnEnter", function(self)
      self.hi:Show()
      if self.d and self.d.item then GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetItemByID(self.d.item); GameTooltip:Show() end
    end)
    r:SetScript("OnLeave", function(self) self.hi:Hide(); GameTooltip:Hide() end)
    r:SetScript("OnClick", function(self) if self.d and UI.ItemClick(self.d.item) then return end S.Open(self.d) end)
    drop.rows[i] = r
  end
  drop.none = kit.text(drop, 11, C.muted); drop.none:SetPoint("TOPLEFT", 12, -10); drop.none:SetWidth(316)
  box:SetScript("OnEnterPressed", function(self)
    local first = S.results and S.results[1]
    self:ClearFocus()
    if first then S.Open(first) end
  end)
  box:SetScript("OnEscapePressed", function(self) self:SetText(""); self.hint:Show(); self:ClearFocus(); drop:Hide() end)
  box:SetScript("OnEditFocusLost", function() C_Timer.After(0.2, function() if not (S.box and S.box:HasFocus()) then drop:Hide() end end) end)
  return box
end

function S.Show(q)
  local drop = S.drop
  if not drop then return end
  local res = S.Find(q, 10)
  S.results = res
  if #(q or "") < 2 then drop:Hide(); return end
  for i, r in ipairs(drop.rows) do
    local d = res[i]
    r:SetShown(d ~= nil)
    if d then
      r.d = d
      r.icon:SetTexture(d.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      r.name:SetText(d.text); r.sub:SetText(d.sub or "")
    end
  end
  drop.none:SetShown(#res == 0)
  drop.none:SetText("Nothing found.")
  drop:SetHeight(#res == 0 and 34 or (#res * 31 + 10))
  drop:Show()
end

function S.Open(d)
  if not d then return end
  if S.drop then S.drop:Hide() end
  if S.box then S.box:ClearFocus() end
  if d.go then d.go() end
end
