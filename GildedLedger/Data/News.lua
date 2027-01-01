-- Part of Gilded Ledger (GPL-3.0-or-later). Written by tools/release.py: what the News window shows after an update.
-- Each line: icon, name, what changed, the page it opens (if any).
local _, GL = ...
GL.NEWS = { version = "2.102.1", title = "The Game's Shop Window Is Fixed", lines = {
  { "INV_Misc_Coin_01", "Prices Are Back", "Switching to the game's own shop window shows every price again." },
  { "INV_Misc_Bag_10", "No More Stretched Tab", "The Merchant tab at the bottom is its normal size." },
  { "INV_Sword_04", "Also New: Loot Rolls", "What you wear is now shown next to what dropped, with every stat side by side." },
} }
