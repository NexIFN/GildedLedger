-- Part of Gilded Ledger (GPL-3.0-or-later). Written by tools/release.py: what the News window shows after an update.
-- Each line: icon, name, what changed, the page it opens (if any).
local _, GL = ...
GL.NEWS = { version = "2.101.0", title = "Gear for Every Level", lines = {
  { "INV_Chest_Plate06", "Gear by Level", "Pick any class, spec and level to see the best piece for every slot.", "levelgear" },
  { "INV_Misc_Map_01", "How to Get It", "See the quest giver, boss, drop chance, vendor or recipe, with an arrow to the spot." },
  { "INV_Misc_Book_09", "Better Item Data", "More than 10,000 pieces of gear now say where they come from, and gear that isn't in the game is gone.", "gear" },
  { "INV_Misc_Gem_Topaz_01", "Plan Ahead", "Star any piece to add it to your wish list, and compare it with the next best choices.", "wishlist" },
} }
