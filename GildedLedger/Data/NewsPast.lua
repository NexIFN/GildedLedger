-- Part of Gilded Ledger (GPL-3.0-or-later). What's New: the updates before this one, newest first. tools/release.py adds to it.
-- Each line: icon, name, what changed, the page it opens (if any).
local _, GL = ...
GL.NEWS_PAST = {
{ version = "2.109.0", date = "2 Jan", title = "Leveling and your shopping list", lines = {
  { "Trade_Tailoring", "New leveling page", "It opens on the one thing to make now: what it still needs, what it costs, and the next three steps.", "level" },
  { "INV_Misc_Note_01", "Shopping list window", "Add a craft or a whole leveling guide, and a small window counts what you still need as you loot, buy and craft.", "list" },
  { "INV_Misc_Herb_04", "Quest glow finds more", "Leaf piles, dirt mounds and other plain-looking quest objects are marked too. It remembers the ones you've looted." },
  { "INV_Misc_QuestionMark", "No more bars over NPCs", "NPCs you walk past no longer get a health bar or a little icon while the quest glow is on." },
} },
{ version = "2.104.0", date = "2 Jan", title = "A new quest glow", lines = {
  { "Spell_Holy_MindVision", "Eight animated looks", "A bouncy arrow, a party balloon, a saucer with its beam and more mark what your quests need." },
  { "INV_Misc_Gem_Variety_01", "Your color", "Pick one of six colors, or let it slowly change through the rainbow." },
  { "INV_Misc_Herb_10", "Quests only", "Herbs, ore and chests no longer glow, and the arrow to the nearest node is gone." },
  { "INV_Misc_PocketWatch_01", "Lighter in the background", "The boat and zeppelin check and the Pawn link both do much less." },
  { "INV_Misc_Wrench_01", "Diagnostics fixed", "The report always opens in a window you can copy from." },
} },
{ version = "2.103.0", date = "1 Jan", title = "Never miss a buff", lines = {
  { "INV_Potion_32", "Buff reminders", "A small row of icons shows what is missing or running out. Click one to fix it." },
  { "Ability_Poisons", "Every class", "Your own buffs, pets, poisons, weapon stones, food and elixirs are all covered." },
  { "Spell_Nature_Regeneration", "Ask your group", "See which buffs a group member can give you, and click to ask for them." },
  { "INV_Misc_GroupLooking", "Ready checks", "A ready check shows who in the group is missing a buff." },
  { "INV_Misc_EngGizmos_20", "Make it yours", "Right-click hides an icon, drag the row anywhere, and the rest is in Settings." },
} },
{ version = "2.102.1", date = "31 Dec", title = "Your gear against the drop", lines = {
  { "INV_Sword_04", "New loot roll window", "What you wear is shown next to what dropped, with every stat side by side." },
  { "INV_Misc_Coin_02", "The better choice stands out", "The suggested button is the big one, and your party's rolls show while you decide." },
  { "INV_Misc_Note_01", "Works with Pawn", "If you have Pawn installed, upgrades and the gear pages use your own Pawn scale.", "levelgear" },
  { "INV_Misc_Bag_10", "The game's shop, fixed", "Switching to the game's own shop window shows every price again." },
} },
{ version = "2.101.1", date = "31 Dec", title = "Gear for every level", lines = {
  { "INV_Chest_Plate06", "Gear by level", "Pick any class, spec and level to see the best piece for every slot.", "levelgear" },
  { "INV_Misc_Map_01", "How to get it", "See the quest giver, boss, drop chance, vendor or recipe, with an arrow to the spot." },
  { "INV_Misc_Gem_Topaz_01", "Plan ahead", "Star any piece to add it to your wish list, and compare it with the next best choices.", "wishlist" },
  { "INV_Misc_Coin_02", "Merchant's Favor", "Favor, Reals and other tokens work right in our shop window, with a second click before anything is spent.", "favor" },
} },
{ version = "2.100.1", date = "30 Dec", title = "Macros for every class", lines = {
  { "INV_Misc_Note_01", "A macros page", "Find 120 ready-made macros under Tools, with at least ten for every class and ten that anyone can use.", "macros" },
  { "INV_Misc_Gear_01", "One-click setup", "Press Make macro and it's on your mouse, ready for an action bar." },
  { "INV_Shield_06", "Your macros are safe", "Macros you already have are never changed or replaced." },
} },
{ version = "2.99.0", date = "30 Dec", title = "Flips you can trust", lines = {
  { "INV_Misc_Coin_01", "Careful resale deals", "Items that are dropping in price, or were only hot for a day, no longer show up as deals.", "flips" },
  { "INV_Misc_Bag_08", "No buying the same thing twice", "It remembers what you bought to flip, so it won't tell you to keep buying more.", "flips" },
  { "INV_Misc_Spyglass_03", "Scans to go", "It tells you how many more scans you need before resale deals start.", "flips" },
} },
{ version = "2.98.4", date = "29 Dec", title = "Lighter in dungeons", lines = {
  { "Ability_Rogue_Sprint", "Less lag in dungeons", "Background work waits while you fight in a dungeon, raid or battleground." },
  { "Spell_Holy_WordFortitude", "Buff report", "Type /gl buff report if the buff button gives you trouble. It says why a buff didn't go off." },
} },
{ version = "2.98.2", date = "28 Dec", title = "Shift-click, buffs and disenchanting", lines = {
  { "INV_Misc_Bag_10", "Shift-click to search", "Shift-click an item in your bags or chat, and the auction house searches for it." },
  { "Spell_Holy_WordFortitude", "Buff people outside your group", "The buff button works on players near you, not only your party." },
  { "INV_Enchant_Disenchant", "More to disenchant", "The disenchant page finds a lot more deals, and checks what the materials sell for first.", "dis" },
} },
{ version = "2.97.3", date = "27 Dec", title = "Disenchant deals in one click", lines = {
  { "INV_Enchant_Disenchant", "One-click buying", "One click buys the best deal right away. Use the mouse wheel or a key to go even faster.", "dis" },
  { "INV_Misc_PocketWatch_01", "Quick scan", "It looks only at gear worth disenchanting, which is much faster than a full scan.", "dis" },
  { "INV_Misc_Book_09", "Learns from you", "It uses your own disenchants to judge what you'll get, and leaves out items that can't be disenchanted.", "dis" },
  { "INV_Chest_Chain_05", "Gear stats fixed", "Stats were corrected on almost 5,000 pieces of gear, and missing raid set pieces were added.", "gear" },
} },
{ version = "2.96.1", date = "27 Dec", title = "Price watch, farming and quest routes", lines = {
  { "INV_Misc_Spyglass_02", "Price watch", "It tells you when an item is listed at the price you want.", "watch" },
  { "INV_Misc_Herb_07", "Farming session", "Type /gl farm to see what you loot and your gold per hour." },
  { "INV_Misc_Map_01", "Quest route", "Type /gl route for the quickest round through your quest log." },
  { "INV_Misc_Bone_HumanSkull_01", "Dungeon run window", "See your time, bosses, loot and best run." },
  { "Ability_Hunter_Pet_Cat", "Rare alerts", "You get an alert when a rare monster is nearby." },
  { "INV_Misc_PocketWatch_01", "Smoother scans", "Scanning the auction house causes much less lag." },
} },
}
