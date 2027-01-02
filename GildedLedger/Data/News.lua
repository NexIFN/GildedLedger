-- Part of Gilded Ledger (GPL-3.0-or-later). Written by tools/release.py: what the News window shows after an update.
-- Each line: icon, name, what changed, the page it opens (if any).
local _, GL = ...
GL.NEWS = { version = "2.104.0", title = "A New Quest Glow", lines = {
  { "Spell_Holy_MindVision", "Eight New Looks", "A bouncy arrow, a party balloon, a saucer with its beam and more now mark what your quests need." },
  { "INV_Misc_Gem_Variety_01", "Your Color", "Pick one of seven colors, or let it slowly change through the rainbow." },
  { "INV_Misc_EngGizmos_20", "One Window", "Type /gl glow to turn it on and choose everything about it." },
  { "INV_Misc_Herb_10", "Quests Only", "Herbs, ore and chests no longer glow, and the arrow to the nearest node is gone." },
} }
