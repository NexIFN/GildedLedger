-- Part of Gilded Ledger (GPL-3.0-or-later). Written by tools/release.py: what the News window shows after an update.
-- Each line: icon, name, what changed, the page it opens (if any).
local _, GL = ...
GL.NEWS = { version = "2.111.0", date = "2 Jan", title = "Catch up, and a glow on Home", lines = {
  { "INV_Misc_Book_09", "See what you missed", "Earlier updates are listed on the left, and the ones since you last played are marked New." },
  { "Spell_Holy_MindVision", "Quest glow on Home", "Home has the glow's switch and all eight looks. Click one to use it.", "home" },
  { "INV_Misc_Note_02", "Shopping list on Home", "The Tools on Home have a button that shows or hides your shopping list window.", "home" },
  { "INV_Misc_PocketWatch_01", "Open this any time", "Click the version at the bottom right of Gilded Ledger, or type /gl news." },
} }
