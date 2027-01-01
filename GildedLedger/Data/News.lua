-- Part of Gilded Ledger (GPL-3.0-or-later). Written by tools/release.py: what the News window shows after an update.
-- Each line: icon, name, what changed, the page it opens (if any).
local _, GL = ...
GL.NEWS = { version = "2.102.0", title = "Your gear against the drop", lines = {
  { "INV_Sword_04", "A New Roll Window", "What you wear is now shown next to what dropped, with every stat side by side." },
  { "INV_Misc_Coin_02", "The Better Choice Stands Out", "The suggested button is the big one, and your party's choices show while you decide." },
  { "INV_Misc_Note_01", "Works With Pawn", "If you have Pawn installed, upgrades and the gear pages use your own Pawn scale.", "levelgear" },
} }
