-- Part of Gilded Ledger (GPL-3.0-or-later). Written by tools/release.py: what the News window shows after an update.
local _, GL = ...
GL.NEWS = { version = "2.98.2", title = "buffs + disenchant", lines = {
  "the buff button works on people outside your group now, not just your party",
  "it doesnt try to cast ranks you havent learned yet",
  "if someone cant be buffed it tells you and goes to the next person",
  "disenchant page finds a lot more, small profits arent hidden anymore",
  "it checks what the materials sell for before every quick scan, so no full scan needed first",
  "stuff that only makes a tiny profit shows in grey, set \"has to bring\" to any if you want to buy those too",
} }
