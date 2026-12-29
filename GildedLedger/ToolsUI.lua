-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Tools: every window, switch, list and fix in one place, so nothing needs a typed command.
-- Also: Gilded Ledger in the game's Options > AddOns, and a key binding that opens it.
local _, GL = ...
local GameTooltip = GL.Tip -- (ours, not the game's: see Core.lua)
local UI = GL.UI
local kit = UI.kit
local C, text, button, input = kit.C, kit.text, kit.button, kit.input
local T = {}
GL.Tools = T

-- ---------------------------------------------------------------- texts that used to go to chat
local function show(txt, title) if GL.Diag and GL.Diag.Show then GL.Diag:Show(txt, title) else GL:Print(txt) end end
T.Show = show
local function count(t) local n = 0; for _ in pairs(t or {}) do n = n + 1 end; return n end

function T.JunkText()
  local names = {}
  for id in pairs(GL.QoL.JunkList()) do names[#names + 1] = GL.ItemName(id) end
  table.sort(names)
  if #names == 0 then return "Your junk list is empty.\n\nAlt + right-click an item in your bags to add it: it's sold at every vendor from then on." end
  return ("Your junk list (%d) - sold at every vendor:\n\n%s"):format(#names, table.concat(names, "\n"))
end
function T.LeftoversText()
  local M = GL.QoLMore
  local list, n = M.Leftovers()
  if n == 0 then return "No leftover quest items in your bags." end
  local lines = {}
  for _, e in pairs(list) do lines[#lines + 1] = ("%s x%d"):format(GL.ItemName(e.id), e.count) end
  table.sort(lines)
  return ("Leftover quest items (their quests are all done) - safe to throw away:\n\n%s"):format(table.concat(lines, "\n"))
end
function T.CheckItemsText()
  local bad, unknown, lines = 0, 0, {}
  for id, item in pairs(GL.Items) do
    local name = GL.ItemInfo(id)
    if not name then unknown = unknown + 1
    elseif name ~= item.n then bad = bad + 1; lines[#lines + 1] = ("ID %d: expected %s, the game says %s"):format(id, item.n, name) end
  end
  table.sort(lines)
  return ("Built-in item check: %d mismatches, %d not loaded yet (check again in a minute for those).\n\n%s"):format(bad, unknown, table.concat(lines, "\n"))
end
function T.ResetCpu()
  GL.cpu.events, GL.cpu.jobs, GL.cpu.slow, GL.cpu.since = {}, {}, {}, GetTime()
  GL:Print("CPU counts reset.")
end
function T.ClearKeep() GL.db.deKeep = {}; GL:Print("Keep list cleared."); if GL.Actions and GL.Actions.Disenchant then GL.Actions.Disenchant:Update() end end
function T.Unskip()
  GL.db.levelSkip = {}
  GL:Print("Every recipe is back in the leveling plans.")
  if UI.RefreshLevel then UI:RefreshLevel() end
end
function T.ClearJunk() wipe(GL.QoL.JunkList()); GL:Print("Junk list cleared.") end

-- ---------------------------------------------------------------- the page
-- each row: { kind, label, action, tip, state }  kind: "go" (a button), "two" (label + two small buttons), "track"
local function onOff(v) return v and "|cff73e68cOn|r" or "|cff8a7a62Off|r" end
T.COLUMNS = {
  { title = "Open", rows = {
    { "go", "Lockboxes", function() GL.Actions.Pick:Toggle() end, "The lockbox window: pick or open the next box with one button." },
    { "go", "Disenchant bags", function() GL.Actions.Disenchant:Toggle() end, "Disenchant what's in your bags, one press at a time." },
    { "go", "Buff icon on / off", function() GL.Buffer.ToggleIcon() end, "The small buff icon: the best buff for each player around you, one click each. Right-click it for the list (/gl buff)." },
    { "go", "Test loot roll", function() GL.LootRoll.Test() end, "A pretend Need / Greed roll: drag it where you want rolls to show, click a button to see a pretend result (/gl rolls test)." },
    { "go", "Experience bar", function() UI:ToggleXP() end, "Set up Gilded Ledger's experience bar." },
    { "go", "Everyday helpers", function() UI:Show(); UI:ToggleHelpers() end, "Settings, open at Loot & vendors: looting, repairs, junk and bags." },
    { "go", "Node and quest glow", function() GL.NodeGlowUI.Toggle() end, "Pick the look of the glow on nodes and quest things." },
    { icon = "INV_Misc_Coin_17", "go", "Farming session", function() GL.Farm.Show() end, "A small window that adds up what you loot and what that makes an hour (/gl farm)." },
    { icon = "INV_Misc_Spyglass_03", "go", "Price watch", function() UI:Show("watch") end, "Items you want at your price: Gilded Ledger tells you when they're listed." },
    { "go", "Item tracker", function() GL.Tracker.Slash("") end, "Show or hide the window that counts what you're collecting." },
    { "go", "Gear hunts", function() UI:ShowHunts() end, "Gear you're hunting, with the arrow to it." },
    { "go", "Trainers", function() UI:FindTrainer() end, "Where to train your profession's next rank." },
    { "go", "Boats and zeppelins", function() UI:Show("boats"); if GL.Transport and GL.Transport.Print then GL.Transport.Print() end end, "When the next boat or zeppelin leaves." },
    { "go", "Gold guide", function() UI:Show("goldguide") end, "Every gold-making method, with your realm's prices." },
    { "go", "Class quests", function() UI:Show("classquests") end, "Every class quest chain, what's done and the next step." },
    { "go", "Ask the assistant", function() GL.Assistant.Toggle(true) end, "Ask in plain words: what now, gold, prices, professions, quests." },
    { "go", "Lockpicking guide", function() UI:Show("lockpicking") end, "Rogues: the Lockpicking route, box spots on the map and the arrow." },
    { "go", "Settings", function() UI:ToggleSettings() end, "Everything that can be adjusted." },
  } },
  { title = "Arrow and switches", rows = {
    { icon = "INV_Pick_02", "two", "Nearest", { "Ore", function() GL.NodeArrow.GoNearest("Mining") end }, { "Herb", function() GL.NodeArrow.GoNearest("Herbalism") end },
      "Point the arrow at the nearest known ore or herb spot you can gather." },
    { "go", "Nearest node", function() GL.NodeArrow.GoNearest() end, "Point the arrow at the nearest ore or herb." },
    { icon = "INV_Misc_Map_01", "go", function() return "Quest route: " .. onOff(GL.QuestRoute.Running()) end, function() GL.QuestRoute.Toggle() end,
      "The arrow takes you round every quest in your log, the quickest way, with flights and ships (/gl route)." },
    { icon = "INV_Hammer_20", "two", "Nearest", { "Repair", function() GL.Near.Go("repair") end }, { "Vendor", function() GL.Near.Go("vendor") end },
      "The one you reach soonest, with the arrow to it (/gl repair, /gl vendor)." },
    { icon = "INV_Misc_Rune_01", "two", "Nearest", { "Inn", function() GL.Near.Go("inn") end }, { "Bank", function() GL.Near.Go("bank") end },
      "An innkeeper or a banker, with the arrow (/gl inn, /gl bank)." },
    { "go", "Nearest flight path", function() GL.Travel.GoNearest() end, "Point the arrow at the nearest flight master you haven't learned." },
    { "go", function() return "Arrow: " .. onOff(GL.settings.arrow ~= false) end, function()
        GL.settings.arrow = GL.settings.arrow == false; GL.Arrow:Refresh() end, "Show or hide the arrow." },
    { "go", function() return "Node glow: " .. onOff(GL.settings.nodeGlow) end, function() GL.NodeGlow.Toggle() end,
      "A glow on the herb, vein, skinnable corpse or chest in front of you." },
    { "go", function() return "Quest glow: " .. onOff(GL.settings.questGlow) end, function() GL.QuestGlow.Toggle() end,
      "A glow on quest objects, corpses with your quest items and quest mobs." },
    { "go", function() return "Class quest tracker: " .. onOff(GL.settings.classQuestTracker ~= false) end, function()
        GL.settings.classQuestTracker = GL.settings.classQuestTracker == false; GL.ClassQuests.RefreshWindow() end,
      "The small window with the class quest chains you track and the step to do now." },
    { "go", function() return "Leveling tips in chat: " .. onOff(GL.settings.levelTips ~= false) end, function()
        GL.settings.levelTips = GL.settings.levelTips == false end, "A line in chat when the cheapest skill-up changes." },
    { "go", function() return "My loot rolls: " .. onOff(GL.settings.lootRolls ~= false) end, function()
        GL.settings.lootRolls = GL.settings.lootRolls == false end,
      "Gilded Ledger's Need / Greed / Pass window with a suggestion, in place of the game's. Off: the game's own." },
    { "go", function() return "Window sounds: " .. onOff(GL.settings.sound) end, function() GL.settings.sound = not GL.settings.sound end,
      "Clicks and page sounds in Gilded Ledger's windows." },
    { "go", function() return "Minimap button: " .. onOff(not GL.settings.minimapHide) end, function() UI:ToggleMinimap() end,
      "Hidden, Gilded Ledger still opens from the game's AddOns menu, Options > AddOns, or a key (Key Bindings > AddOns)." },
    { "go", function() return "New lockbox: " .. GL.Actions.MODES[GL.Actions.Mode("pick")][1] end, function() GL.Actions.CycleMode("pick") end,
      "What happens when a lockbox lands in your bags: a small button with the count (click it when you're ready), the window opens by itself, or nothing." },
    { "go", function() return "To disenchant: " .. GL.Actions.MODES[GL.Actions.Mode("de")][1] end, function() GL.Actions.CycleMode("de") end,
      "What happens when something to disenchant lands in your bags: a small button, the window opens by itself, or nothing." },
    { "two", "Auction scan", { "Scan", function() GL.Scanner:Start() end }, { "Stop", function() GL.Scanner:Stop("Stopped.") end },
      "Scan the auction house (open it first)." },
    { icon = "INV_Misc_Bag_07", "go", function() return "Vendor window: " .. onOff(GL.settings.vendorUI ~= false) end, function()
        GL.settings.vendorUI = GL.settings.vendorUI == false end,
      "Gilded Ledger's shop window with 1x / 5x / any amount, in place of the game's. Hold Shift while talking to a vendor for the game's own." },
  } },
  { title = "Lists", rows = {
    { "two", function() return ("Junk list (%d)"):format(count(GL.QoL.JunkList())) end,
      { "Show", function() show(T.JunkText(), "Gilded Ledger junk list") end }, { "Clear", T.ClearJunk },
      "Items sold at every vendor. Alt + right-click an item in your bags to add or remove it." },
    { "two", function() return ("Keep list (%d)"):format(count(GL.db.deKeep)) end,
      nil, { "Clear", T.ClearKeep }, "Never disenchant: items you chose to keep in the disenchant window." },
    { "two", function() local _, n = GL.QoLMore.Leftovers(); return ("Leftovers (%d)"):format(n or 0) end,
      { "Show", function() show(T.LeftoversText(), "Gilded Ledger leftover quest items") end }, nil,
      "Quest leftovers: quest items whose quests are all done." },
    { "two", function() return ("Skipped (%d)"):format(count(GL.db.levelSkip)) end,
      nil, { "Put back", T.Unskip }, "Skipped recipes: the ones you took out of the leveling plans." },
    { "track", "Track", nil, "Type an amount and a name (\"20 Copper Ore\"), or shift-click an item into the box." },
    { "two", function() local l = GL.Tracker.List(); return ("Tracked items (%d)"):format(#(l.order or {})) end,
      { "Window", function() GL.Tracker.Slash("") end }, { "Clear", function() GL.Tracker.Clear() end },
      "What the item tracker counts." },
  } },
  { title = "Fix and report", col = 3, rows = {
    { "two", "Diagnostics", { "Run", function() GL.Diag:Run() end }, { "Clear errors", function() GL.ClearErrors() end },
      "Run: a report to copy if something goes wrong. Clear errors: empties the error log it shows." },
    { "two", "CPU report", { "Show", function() GL.CpuReport() end }, { "Reset", T.ResetCpu },
      "Where Gilded Ledger's time went, to trace a stutter. Reset starts counting again." },
    { "go", "Check built-in items", function() show(T.CheckItemsText(), "Gilded Ledger item check") end, "Compares the addon's item list with your game." },
    { "two", "Layout check", { "Open now", function() GL.Layout.Slash("") end }, { "Every page", function() GL.Layout.All() end },
      "Finds text that's cut off, buttons on top of each other and windows off screen, as the game really drew them. Copy the report into a message." },
    { icon = "INV_Misc_Spyglass_03", "two", function() return GL.Diag.Clicks.on and "Recording..." or "Can't click?" end,
      { "Boxes", function() GL.Diag.Boxes.Slash() end }, { function() return GL.Diag.Clicks.on and "Stop" or "Record" end, function() GL.Diag.Clicks.Toggle() end },
      "When you can't click an NPC or object. Boxes: outlines every invisible frame that catches the mouse and says whose it is (/gl boxes). Record: notes what's under the mouse at your next clicks; Stop shows the report (/gl clicks)." },
    { icon = "Spell_Arcane_PortalStormwind", "two", "Put back", { "Windows", function() GL.Screen.ResetWindows() end }, { "Clicking", function() GL.NodeGlow.ResetSoft() end },
      "Windows: every moved or resized Gilded Ledger window goes back. Clicking: the game's soft targeting (what it picks out in front of you) goes back to the game's defaults." },
  } },
  { title = "Rogue", col = 3, rows = {
    { "two", function() return "Pick marks: " .. onOff(GL.settings.pickMarks ~= false) end,
      { "On / off", function() GL.settings.pickMarks = GL.settings.pickMarks == false; GL.PickMarks.UpdateAll() end },
      { "Log", function() T.Show(GL.PickMarks.LogText(), "Gilded Ledger pickpocket marks") end },
      "A tick on the nameplate of every mob you've picked, counting down to when its pockets refill. Needs enemy nameplates on (V). Log: what happened with your last picks, to copy if marks don't show." },
    { "go", function() return ("Pockets refill after: %d min"):format(GL.settings.pickRefill or 10) end, function() GL.PickMarks.CycleRefill() end,
      "The game doesn't say when pockets refill; most mobs take 8 to 10 minutes. Click to change: 5, 8, 10, 12 or 15 minutes." },
    { "go", function() return "Coin on mobs I can pick: " .. onOff(GL.settings.pickReady) end, function()
        GL.settings.pickReady = not GL.settings.pickReady; GL.PickMarks.UpdateAll() end,
      "A coin pouch on humanoids you can pick now (alive, not fighting), and a cross on kinds of mob that said \"No pockets to pick\"." },
    { "go", function() return "Raid icon on picked mobs: " .. onOff(GL.settings.pickRaidIcon) end, function()
        GL.settings.pickRaidIcon = not GL.settings.pickRaidIcon end,
      "Puts the next raid icon (star, circle ... skull) on the mob you just picked: the game shows those over its head, in dungeons too, without nameplates. Your group sees them; there are 8, used in turn." },
  } },
}

-- a picture for every row, column by column, in order (game icons; "gl:" = one of Gilded Ledger's own)
local I = "Interface\\Icons\\"
T.ICONS = {
  { "INV_Misc_Bag_10_Black", "INV_Enchant_Disenchant", "Spell_Holy_WordFortitude", "INV_Misc_Coin_02", "INV_Misc_PocketWatch_01", "INV_Misc_Gear_01",
    "Spell_Holy_MindVision", "INV_Misc_Note_01", "Ability_Marksmanship", "Trade_BlackSmithing", "INV_Misc_Anchor",
    "INV_Misc_Coin_01", "INV_Scroll_03", "gl:ask", "Spell_Nature_MoonKey", "INV_Misc_Book_09", "Trade_Engraving" },
  { "INV_Ore_Copper_01", "INV_Misc_Herb_10", "INV_Misc_Bag_08", "Ability_Mount_Wyvern_01", "Ability_Hunter_Pathfinding",
    "Spell_Nature_ElementalShields", "INV_Misc_Book_07", "INV_Misc_Map_01", "INV_Misc_Book_11", "INV_Misc_Coin_02",
    "INV_Misc_Bag_10_Blue", "INV_Gizmo_02", "INV_Misc_Bag_10", "INV_Misc_Key_14", "INV_Enchant_Disenchant", "INV_Misc_Coin_17" },
  { "INV_Misc_Bomb_01", "INV_Misc_Key_11", "INV_Misc_Bag_11", "INV_Misc_Book_06", "INV_Misc_Note_01", "INV_Misc_Bag_10_Blue" },
  { "INV_Gizmo_RocketBoot_01", "INV_Misc_PocketWatch_01", "INV_Box_02", "INV_Misc_Map_01", "Spell_Arcane_PortalStormwind" },
  { "INV_Misc_Bag_11", "INV_Misc_PocketWatch_01", "INV_Misc_Coin_01", "Ability_Marksmanship" },
}
function T.IconPath(name)
  if not name then return nil end
  if name:sub(1, 3) == "gl:" then return "Interface\\AddOns\\GildedLedger\\Media\\Icons\\" .. name:sub(4) .. ".png" end
  return I .. name
end

local COLW, ROWH = 290, 27
local function labelOf(v) if type(v) == "function" then local ok, s = pcall(v); return ok and s or "?" end return v end
local function tip(owner, line)
  owner:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(line, 1, 1, 1, true); GameTooltip:Show()
  end)
  owner:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

function UI.BuildTools(page)
  page.title = text(page, 16, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); page.title:SetPoint("TOPLEFT", 0, -4); page.title:SetText("Tools")
  local sub = text(page, 11, C.muted); sub:SetPoint("TOPLEFT", 70, -9); sub:SetWidth(800)
  sub:SetText("Every window, switch, list and fix in one place - hover anything to see what it does.")
  page.items = {}
  local colX = { 0, 306, 612 }
  local colY = { -36, -36, -36 }
  for ci, col in ipairs(T.COLUMNS) do
    local c = col.col or ci
    local x, y = colX[c], colY[c]
    if c ~= ci then y = y - 4 end
    local h = text(page, 14, C.gold, "LEFT", "Fonts\\MORPHEUS.TTF"); h:SetPoint("TOPLEFT", x, y); h:SetText(col.title)
    y = y - 24
    for ri, row in ipairs(col.rows) do
      row.icon = row.icon or (T.ICONS[ci] and T.ICONS[ci][ri])
      local kind, label, a, b = row[1], row[2], row[3], row[4]
      local why
      local item = { row = row, label = label }
      if kind == "go" then
        why = b
        local bt = button(page, "", COLW - 8, 25, function() a(); UI:RefreshTools() end)
        bt:SetPoint("TOPLEFT", x, y); bt.label:SetWidth(COLW - 48)
        bt.label:ClearAllPoints(); bt.label:SetPoint("LEFT", 32, 0); if bt.label.SetJustifyH then bt.label:SetJustifyH("LEFT") end
        local ic = kit.icon(bt, 18); ic:SetPoint("LEFT", 7, 0); ic:SetTexture(T.IconPath(row.icon))
        tip(bt, why); item.button, item.icon = bt, ic
      else
        why = row[5] or row[4]
        local ic = kit.icon(page, 18); ic:SetPoint("TOPLEFT", x + 7, y - 4); ic:SetTexture(T.IconPath(row.icon))
        local l = text(page, 12, C.text); l:SetPoint("TOPLEFT", x + 32, y - 7); l:SetWidth(kind == "track" and 70 or COLW - 180)
        item.text, item.icon = l, ic
        local hover = CreateFrame("Frame", nil, page); hover:SetPoint("TOPLEFT", l, "TOPLEFT", -28, 4); hover:SetSize(COLW - 150, 20)
        hover:EnableMouse(true); tip(hover, why)
        if kind == "two" then
          local bx = x + COLW - 8
          for k = 4, 3, -1 do
            local spec = row[k]
            if spec then
              local bt = button(page, labelOf(spec[1]), 66, 24, function() spec[2](); UI:RefreshTools() end)
              bt:SetPoint("TOPRIGHT", page, "TOPLEFT", bx, y - 1); tip(bt, why)
              item["b" .. k] = bt
            end
            bx = bx - 70
          end
        elseif kind == "track" then
          local e = input(page, 104, "20 Copper Ore", function() end)
          e:SetPoint("TOPRIGHT", page, "TOPLEFT", x + COLW - 78, y)
          local add = function()
            local v = e:GetText()
            if v and v:match("%S") then GL.Tracker.Slash(v); e:SetText(""); e.hint:Show(); UI:RefreshTools() end
          end
          e:SetScript("OnEnterPressed", function(self) add(); self:ClearFocus() end)
          local bt = button(page, "Track", 66, 24, add); bt:SetPoint("TOPRIGHT", page, "TOPLEFT", x + COLW - 8, y - 1); tip(bt, why)
          item.edit, item.b4 = e, bt
          page.trackBox = e
        end
      end
      page.items[#page.items + 1] = item
      y = y - ROWH
    end
    colY[c] = y - 8
  end
  -- shift-clicking an item while the box has focus puts its name in
  GL.OnLinkClick(function(link)
    local e = page.trackBox
    if e and e.HasFocus and e:HasFocus() then
      local name = link:match("%[(.-)%]")
      if name then e:SetText(name); e.hint:Hide(); UI.linkTaken = GetTime() end
    end
  end)
end

function UI:RefreshTools()
  local page = self.pages.tools
  if not page or not page.items then return end
  for _, it in ipairs(page.items) do
    local s = labelOf(it.label)
    if it.button then it.button.label:SetText(s) elseif it.text then it.text:SetText(s) end
    for k = 3, 4 do local bt, spec = it["b" .. k], it.row[k]; if bt and type(spec[1]) == "function" then bt.label:SetText(labelOf(spec[1])) end end
  end
end
UI.AddPage("tools", "Tools", "tools", UI.BuildTools, function() UI:RefreshTools() end)

-- ---------------------------------------------------------------- the key binding
BINDING_NAME_GILDEDLEDGER_TOGGLE = "Open or close Gilded Ledger"
BINDING_NAME_GILDEDLEDGER_TOOLS = "Open Gilded Ledger's Tools"

-- ---------------------------------------------------------------- Options > AddOns
local function optionsPanel()
  local f = CreateFrame("Frame")
  f.name = "Gilded Ledger"
  local t = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge"); t:SetPoint("TOPLEFT", 16, -16); t:SetText("Gilded Ledger")
  local d = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight"); d:SetPoint("TOPLEFT", 16, -44); d:SetWidth(560); d:SetJustifyH("LEFT")
  d:SetText("Everything is in Gilded Ledger's own window. It also opens from the minimap button, the AddOns menu by the minimap, or a key you set under Key Bindings > AddOns.")
  local function btn(label, y, fn)
    local b = CreateFrame("Button", nil, f, "UIPanelButtonTemplate"); b:SetSize(200, 26); b:SetPoint("TOPLEFT", 16, y)
    b:SetText(label); b:SetScript("OnClick", fn)
    return b
  end
  local function leave() if HideUIPanel and SettingsPanel then HideUIPanel(SettingsPanel) end end
  btn("Open Gilded Ledger", -92, function() leave(); UI:Show() end)
  btn("Settings", -124, function() leave(); UI:Show(); UI:ToggleSettings() end)
  btn("Tools", -156, function() leave(); UI:Show("tools") end)
  f.minimap = btn("", -188, function() UI:ToggleMinimap(); f.minimap:SetText(GL.settings.minimapHide and "Show minimap button" or "Hide minimap button") end)
  f:SetScript("OnShow", function() f.minimap:SetText(GL.settings.minimapHide and "Show minimap button" or "Hide minimap button") end)
  return f
end
GL:On("READY", function()
  if T.options then return end
  local ok = pcall(function()
    local f = optionsPanel()
    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
      local cat = Settings.RegisterCanvasLayoutCategory(f, "Gilded Ledger")
      Settings.RegisterAddOnCategory(cat)
      T.options = f
    elseif InterfaceOptions_AddCategory then
      InterfaceOptions_AddCategory(f); T.options = f
    end
  end)
  if not ok then T.options = false end
end)
