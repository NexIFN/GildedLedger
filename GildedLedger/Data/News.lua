-- Part of Gilded Ledger (GPL-3.0-or-later). Written by tools/release.py: what the News window shows after an update.
local _, GL = ...
GL.NEWS = { version = "2.99.0", title = "better flips", lines = {
  "resale flips are a lot more careful, items that are dropping in price or got hyped for a day dont show up as fake deals anymore",
  "it remembers what you bought to flip so it wont tell you to keep buying the same thing",
  "tells you how many more scans you need before resale deals start",
  "less redrawing while youre buying stuff, home page opens faster",
} }
