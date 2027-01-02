-- Part of Gilded Ledger (GPL-3.0-or-later). Written by tools/release.py: what the News window shows after an update.
-- Each line: icon, name, what changed, the page it opens (if any).
local _, GL = ...
GL.NEWS = { version = "2.109.0", title = "No more bars over NPCs", lines = {
  { "INV_Misc_QuestionMark", "Quest glow, tidied", "NPCs you walk past no longer get a health bar or the game's little icon." },
  { "INV_Misc_Herb_04", "More quest objects", "Piles, mounds and other plain-looking quest objects are marked too." },
  { "Trade_Tailoring", "New leveling page", "See what to make now, what it still needs, and the next three steps.", "level" },
  { "INV_Misc_Note_01", "Shopping list window", "One click puts a step or the whole guide on a list you can keep on screen.", "list" },
} }
