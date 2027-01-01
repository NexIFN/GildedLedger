-- Part of Gilded Ledger (GPL-3.0-or-later). Written by tools/release.py: what the News window shows after an update.
-- Each line: icon, name, what changed, the page it opens (if any).
local _, GL = ...
GL.NEWS = { version = "2.103.0", title = "Never miss a buff", lines = {
  { "INV_Potion_32", "Buff Reminders", "A small row of icons shows what is missing or running out. Click one to fix it." },
  { "Ability_Poisons", "Every Class", "Your own buffs, pets, poisons, weapon stones, food and elixirs are all covered." },
  { "Spell_Nature_Regeneration", "Ask Your Group", "See which buffs a group member can give you, and click to ask for them." },
  { "INV_Misc_GroupLooking", "Ready Checks", "A ready check shows who in the group is missing a buff." },
  { "INV_Misc_EngGizmos_20", "Make It Yours", "Right-click hides an icon, drag the row anywhere, and the rest is in Settings." },
} }
