-- Part of Gilded Ledger (GPL-3.0-or-later). Written by tools/release.py: what the News window shows after an update.
-- Each line: icon, name, what changed, the page it opens (if any).
local _, GL = ...
GL.NEWS = { version = "2.101.1", title = "Shop Window Fixes", lines = {
  { "INV_Misc_Coin_02", "Buy with Merchant's Favor", "Favor, Reals and other tokens now work right in our shop window, with a second click before anything is spent." },
  { "INV_Misc_Bag_10", "The Game's Shop Is Back", "The Game window button no longer opens an invisible shop, and a new button takes you back to ours." },
} }
