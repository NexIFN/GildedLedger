-- Gilded Ledger, an all-in-one addon for WoW Forever. Copyright (C) 2026 Flint.
-- SPDX-License-Identifier: GPL-3.0-or-later
-- Free software under the GNU General Public License, version 3 or (at your option) any later version.
-- It comes with NO WARRANTY. See LICENSE.txt for the license and CREDITS.txt for sources.
-- Themes: artwork, colours, nine-slice borders, holiday effects, sounds and fades.
-- Every image in Media\ was drawn for this addon. Each theme has its own folder under Media\Themes\;
-- Gilded Leather uses the files at the top of Media\. Switching themes re-skins everything at once.
local _, GL = ...
local Art = {}
GL.Art = Art

local PATH = "Interface\\AddOns\\GildedLedger\\Media\\"
-- (2.80.0) paintings are JPEG, everything with see-through parts is PNG; the game needs a PNG's ending spelled out
local PNG, PAINT = ".png", ".jpg"
-- files every theme draws itself; the rest (rounded shapes, effects) are shared
local THEMED = { emblem = true, iconframe = true, divider = true, row = true, rowhi = true, glow = true, barfill = true }

-- palette keys: the same ones UI.lua's colour table uses
local function pal(t)
  local out = {}
  for k, v in pairs(t) do out[k] = { v[1], v[2], v[3], v[4] or 1 } end
  return out
end
Art.THEMES = {
  { id = "gilded", name = "Gilded Leather", note = "Tooled leather and gold",
    palette = pal { bg = { .07, .048, .034 }, panel = { .095, .068, .05 }, row = { .17, .12, .082, .62 }, rowAlt = { .12, .085, .062, .62 },
      edge = { .36, .29, .19 }, gold = { .98, .8, .4 }, goldDim = { .62, .48, .25 }, text = { .95, .91, .8 }, muted = { .7, .62, .49 },
      green = { .45, .9, .52 }, red = { .97, .43, .36 }, amber = { 1, .73, .28 } },
    tints = { head = { 1.35, 1.12, .95 }, side = { .62, .56, .52 }, light = { 1, 1, 1 } } },
  { id = "arcane", name = "Arcane Night", note = "Starlit velvet and silver",
    palette = pal { bg = { .04, .045, .09 }, panel = { .07, .08, .14 }, row = { .12, .13, .24, .62 }, rowAlt = { .09, .1, .19, .62 },
      edge = { .3, .33, .5 }, gold = { .64, .8, 1 }, goldDim = { .38, .46, .66 }, text = { .91, .93, .99 }, muted = { .6, .66, .82 },
      green = { .45, .92, .62 }, red = { .98, .47, .47 }, amber = { 1, .76, .36 } },
    tints = { head = { 1.3, 1.3, 1.45 }, side = { .6, .6, .72 }, light = { .55, .7, 1 } } },
  { id = "forge", name = "Dwarven Forge", note = "Riveted iron and copper",
    palette = pal { bg = { .06, .055, .05 }, panel = { .09, .08, .075 }, row = { .17, .155, .15, .62 }, rowAlt = { .125, .115, .11, .62 },
      edge = { .36, .3, .26 }, gold = { 1, .64, .32 }, goldDim = { .62, .38, .2 }, text = { .95, .91, .87 }, muted = { .7, .63, .57 },
      green = { .48, .9, .55 }, red = { 1, .46, .38 }, amber = { 1, .74, .3 } },
    tints = { head = { 1.3, 1.25, 1.2 }, side = { .62, .6, .6 }, light = { 1, .55, .25 } } },
  { id = "emerald", name = "Emerald Grove", note = "Mossy leather and bronze",
    palette = pal { bg = { .035, .06, .04 }, panel = { .055, .09, .06 }, row = { .1, .18, .11, .62 }, rowAlt = { .08, .14, .09, .62 },
      edge = { .25, .38, .26 }, gold = { .66, .93, .52 }, goldDim = { .38, .56, .3 }, text = { .91, .96, .88 }, muted = { .6, .73, .58 },
      green = { .55, .97, .6 }, red = { .98, .47, .42 }, amber = { 1, .78, .35 } },
    tints = { head = { 1.3, 1.4, 1.2 }, side = { .6, .66, .6 }, light = { .6, 1, .55 } } },
  { id = "shadow", name = "Shadowsteel", note = "Dark stone and silver",
    palette = pal { bg = { .05, .05, .06 }, panel = { .08, .08, .09 }, row = { .16, .16, .18, .62 }, rowAlt = { .12, .12, .14, .62 },
      edge = { .34, .34, .4 }, gold = { .88, .88, .96 }, goldDim = { .5, .5, .58 }, text = { .94, .94, .97 }, muted = { .63, .63, .71 },
      green = { .48, .92, .58 }, red = { .98, .47, .47 }, amber = { 1, .78, .36 } },
    tints = { head = { 1.3, 1.3, 1.36 }, side = { .6, .6, .66 }, light = { .8, .8, 1 } } },
  { id = "goblin", name = "Goblin Bazaar", note = "Planks, brass and cogs",
    palette = pal { bg = { .08, .055, .03 }, panel = { .11, .075, .045 }, row = { .2, .14, .08, .62 }, rowAlt = { .15, .1, .06, .62 },
      edge = { .4, .3, .15 }, gold = { .99, .86, .36 }, goldDim = { .62, .5, .2 }, text = { .97, .93, .81 }, muted = { .73, .65, .49 },
      green = { .5, .92, .5 }, red = { .98, .45, .36 }, amber = { 1, .74, .28 } },
    tints = { head = { 1.3, 1.15, 1 }, side = { .62, .56, .5 }, light = { 1, .9, .5 } } },
  -- dark modes: plain and flat, easy on the eyes at night
  { id = "dark", name = "Dark Mode", note = "Graphite, flat and calm",
    palette = pal { bg = { .09, .095, .105 }, panel = { .115, .12, .135 }, row = { .17, .175, .195, .72 }, rowAlt = { .135, .14, .155, .72 },
      edge = { .27, .28, .32 }, gold = { .62, .78, 1 }, goldDim = { .4, .5, .66 }, text = { .9, .91, .93 }, muted = { .58, .6, .65 },
      green = { .45, .86, .55 }, red = { .95, .45, .45 }, amber = { .98, .74, .36 } },
    tints = { head = { 1.15, 1.15, 1.2 }, side = { .55, .56, .6 }, light = { .45, .5, .6 } } },
  { id = "midnight", name = "Midnight Black", note = "True black and gold",
    palette = pal { bg = { .02, .02, .022 }, panel = { .045, .045, .05 }, row = { .09, .09, .095, .75 }, rowAlt = { .06, .06, .065, .75 },
      edge = { .22, .2, .16 }, gold = { .98, .8, .42 }, goldDim = { .6, .48, .26 }, text = { .9, .88, .84 }, muted = { .56, .53, .48 },
      green = { .45, .86, .52 }, red = { .95, .45, .4 }, amber = { 1, .74, .3 } },
    tints = { head = { 1.1, 1.05, 1 }, side = { .5, .5, .5 }, light = { .35, .3, .2 } } },
  -- more looks
  { id = "glacier", name = "Glacier", note = "Cracked ice and silver",
    fx = { file = "snow", count = 12, dir = "fall", size = { 4, 9 }, time = { 14, 22 }, drift = 30, alpha = .5 },
    palette = pal { bg = { .05, .08, .12 }, panel = { .07, .11, .16 }, row = { .12, .19, .27, .62 }, rowAlt = { .09, .15, .21, .62 },
      edge = { .32, .45, .58 }, gold = { .7, .9, 1 }, goldDim = { .42, .58, .72 }, text = { .93, .97, 1 }, muted = { .6, .72, .82 },
      green = { .5, .95, .7 }, red = { 1, .5, .5 }, amber = { 1, .8, .45 } },
    tints = { head = { 1.25, 1.35, 1.45 }, side = { .6, .66, .74 }, light = { .6, .85, 1 } } },
  { id = "desert", name = "Desert Sands", note = "Sandstone and turquoise",
    palette = pal { bg = { .1, .072, .042 }, panel = { .13, .092, .055 }, row = { .23, .165, .095, .62 }, rowAlt = { .18, .13, .075, .62 },
      edge = { .46, .35, .2 }, gold = { 1, .84, .5 }, goldDim = { .66, .52, .28 }, text = { .98, .94, .85 }, muted = { .76, .67, .52 },
      green = { .4, .9, .8 }, red = { .98, .45, .38 }, amber = { 1, .76, .3 } },
    tints = { head = { 1.3, 1.18, 1 }, side = { .64, .58, .5 }, light = { 1, .8, .45 } } },
  { id = "fel", name = "Fel Fire", note = "Runed stone and green flame",
    fx = { file = "ember", count = 18, dir = "rise", size = { 3, 7 }, time = { 6, 11 }, drift = 25, alpha = .85, add = true, color = { .45, 1, .25 } },
    palette = pal { bg = { .035, .055, .03 }, panel = { .05, .08, .045 }, row = { .09, .15, .08, .62 }, rowAlt = { .07, .11, .06, .62 },
      edge = { .24, .4, .18 }, gold = { .6, 1, .38 }, goldDim = { .36, .62, .22 }, text = { .9, .97, .87 }, muted = { .56, .7, .52 },
      green = { .55, 1, .45 }, red = { 1, .48, .4 }, amber = { 1, .82, .35 } },
    tints = { head = { 1.2, 1.4, 1.15 }, side = { .55, .64, .52 }, light = { .4, 1, .3 } } },
  { id = "tide", name = "Tidal Depths", note = "Deep sea and pearl",
    fx = { file = "bubble", count = 16, dir = "rise", size = { 5, 12 }, time = { 9, 15 }, drift = 20, alpha = .6 },
    palette = pal { bg = { .025, .07, .085 }, panel = { .04, .1, .12 }, row = { .07, .18, .21, .62 }, rowAlt = { .05, .14, .16, .62 },
      edge = { .2, .42, .45 }, gold = { .55, .95, .9 }, goldDim = { .32, .6, .58 }, text = { .9, .98, .97 }, muted = { .55, .74, .74 },
      green = { .5, .95, .7 }, red = { 1, .5, .48 }, amber = { 1, .8, .45 } },
    tints = { head = { 1.15, 1.35, 1.35 }, side = { .52, .64, .66 }, light = { .4, .9, .9 } } },
  { id = "bloodmoon", name = "Blood Moon", note = "Black stone and crimson",
    fx = { file = "ember", count = 14, dir = "rise", size = { 3, 6 }, time = { 8, 14 }, drift = 35, alpha = .75, add = true, color = { 1, .3, .18 } },
    palette = pal { bg = { .06, .02, .02 }, panel = { .085, .028, .026 }, row = { .17, .05, .045, .62 }, rowAlt = { .13, .04, .035, .62 },
      edge = { .42, .14, .12 }, gold = { 1, .45, .38 }, goldDim = { .66, .24, .2 }, text = { .97, .9, .88 }, muted = { .72, .55, .52 },
      green = { .5, .9, .5 }, red = { 1, .42, .36 }, amber = { 1, .7, .3 } },
    tints = { head = { 1.35, 1.1, 1.05 }, side = { .6, .5, .5 }, light = { 1, .3, .2 } } },
  { id = "neon", name = "Gnomish Neon", note = "Dark grid and neon light",
    palette = pal { bg = { .045, .025, .08 }, panel = { .07, .035, .12 }, row = { .13, .06, .2, .7 }, rowAlt = { .1, .045, .16, .7 },
      edge = { .45, .18, .6 }, gold = { .4, .92, 1 }, goldDim = { .55, .3, .75 }, text = { .95, .93, 1 }, muted = { .68, .58, .82 },
      green = { .4, 1, .7 }, red = { 1, .4, .6 }, amber = { 1, .8, .35 } },
    tints = { head = { 1.3, 1.15, 1.45 }, side = { .6, .5, .7 }, light = { .9, .3, 1 } } },
  { id = "royal", name = "Royal Azure", note = "Navy leather and gold",
    palette = pal { bg = { .04, .055, .11 }, panel = { .06, .08, .15 }, row = { .1, .14, .26, .62 }, rowAlt = { .075, .105, .2, .62 },
      edge = { .3, .34, .5 }, gold = { 1, .84, .45 }, goldDim = { .66, .52, .26 }, text = { .95, .95, .98 }, muted = { .65, .68, .8 },
      green = { .48, .9, .58 }, red = { .98, .47, .45 }, amber = { 1, .76, .32 } },
    tints = { head = { 1.25, 1.25, 1.4 }, side = { .58, .6, .7 }, light = { .7, .75, 1 } } },
  -- 2.70.0: a look with a painting of its own (sceneAlpha: a bright one is calmed so text on it reads well)
  { id = "cottoncandy", name = "Cotton Candy", note = "Paws, neon and fairy lights", scene = true, sceneAlpha = .64,
    fx = { file = "paw", count = 14, dir = "rise", size = { 9, 15 }, time = { 13, 20 }, drift = 35, alpha = .5, colors = { { 1, .66, .85 }, { .6, .82, 1 } } },
    palette = pal { bg = { .085, .06, .155 }, panel = { .12, .085, .215 }, row = { .22, .13, .32, .62 }, rowAlt = { .12, .15, .32, .62 },
      edge = { .46, .52, .82 }, gold = { 1, .73, .88 }, goldDim = { .5, .62, .88 }, text = { .98, .95, 1 }, muted = { .76, .74, .92 },
      green = { .55, .96, .72 }, red = { 1, .5, .56 }, amber = { 1, .8, .5 } },
    tints = { head = { 1.3, 1.18, 1.35 }, side = { .62, .58, .7 }, light = { 1, .65, .9 } } },
  -- holidays: their dates are when "Switch to holiday themes automatically" uses them
  { id = "winterveil", name = "Winter Veil", note = "Dec 1 - Jan 2", season = { 12, 1, 1, 2 },
    fx = { file = "snow", count = 30, dir = "fall", size = { 5, 13 }, time = { 10, 18 }, drift = 40, alpha = .8 },
    palette = pal { bg = { .1, .03, .035 }, panel = { .13, .035, .045 }, row = { .25, .06, .08, .62 }, rowAlt = { .19, .05, .06, .62 },
      edge = { .52, .22, .2 }, gold = { 1, .88, .6 }, goldDim = { .7, .55, .3 }, text = { .99, .96, .93 }, muted = { .82, .7, .66 },
      green = { .5, .96, .56 }, red = { 1, .6, .55 }, amber = { 1, .8, .4 } },
    tints = { head = { 1.3, 1.15, 1.15 }, side = { .62, .55, .55 }, light = { 1, .85, .7 } } },
  { id = "lunar", name = "Lunar Festival", note = "Jan 20 - Feb 6", season = { 1, 20, 2, 6 },
    fx = { file = "spark", count = 22, dir = "rise", size = { 4, 9 }, time = { 7, 12 }, drift = 30, alpha = .9, add = true },
    palette = pal { bg = { .11, .03, .025 }, panel = { .14, .035, .03 }, row = { .27, .06, .05, .62 }, rowAlt = { .21, .05, .04, .62 },
      edge = { .56, .3, .15 }, gold = { 1, .85, .46 }, goldDim = { .72, .52, .2 }, text = { .99, .95, .89 }, muted = { .82, .7, .6 },
      green = { .5, .95, .55 }, red = { 1, .6, .5 }, amber = { 1, .8, .4 } },
    tints = { head = { 1.3, 1.15, 1.05 }, side = { .62, .55, .52 }, light = { 1, .8, .5 } } },
  { id = "loveair", name = "Love is in the Air", note = "Feb 7 - Feb 20", season = { 2, 7, 2, 20 },
    fx = { file = "heart", count = 16, dir = "rise", size = { 8, 14 }, time = { 12, 18 }, drift = 30, alpha = .55 },
    palette = pal { bg = { .09, .03, .055 }, panel = { .12, .04, .07 }, row = { .23, .08, .14, .62 }, rowAlt = { .18, .06, .11, .62 },
      edge = { .52, .26, .36 }, gold = { 1, .7, .84 }, goldDim = { .66, .4, .5 }, text = { .99, .93, .96 }, muted = { .8, .64, .72 },
      green = { .5, .95, .6 }, red = { 1, .5, .48 }, amber = { 1, .78, .4 } },
    tints = { head = { 1.3, 1.15, 1.2 }, side = { .62, .55, .58 }, light = { 1, .6, .8 } } },
  { id = "hallowsend", name = "Hallow's End", note = "Oct 18 - Nov 1", season = { 10, 18, 11, 1 },
    fx = { file = "leaf", count = 14, dir = "fall", size = { 10, 16 }, time = { 10, 16 }, drift = 60, alpha = .7, spin = true },
    palette = pal { bg = { .05, .03, .06 }, panel = { .075, .045, .09 }, row = { .15, .08, .18, .62 }, rowAlt = { .11, .06, .13, .62 },
      edge = { .36, .23, .4 }, gold = { 1, .65, .22 }, goldDim = { .62, .38, .15 }, text = { .96, .91, .97 }, muted = { .72, .62, .76 },
      green = { .55, .95, .45 }, red = { 1, .48, .42 }, amber = { 1, .72, .3 } },
    tints = { head = { 1.3, 1.2, 1.35 }, side = { .6, .55, .62 }, light = { 1, .55, .2 } } },
}

-- ---------------------------------------------------------------- class and spec themes (2.51.0)
-- One theme per spec, each with its own painted backdrop behind the window (scene.jpg) and emblem; the rest of its
-- artwork (frame, buttons, rows) is its class's. "Match my class" picks yours from where your talent points are.
local function mixc(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t } end
local function scale(c, k, a) return { math.min(1, c[1] * k), math.min(1, c[2] * k), math.min(1, c[3] * k), a } end
local function specPal(bg, acc)
  local text = mixc({ 0.97, 0.97, 0.97 }, acc, 0.1)
  return pal { bg = bg, panel = scale(bg, 1.4), row = scale(bg, 2.4, 0.62), rowAlt = scale(bg, 1.8, 0.62),
    edge = mixc(scale(bg, 3), acc, 0.35), gold = acc, goldDim = scale(acc, 0.62), text = text, muted = mixc(text, bg, 0.32),
    green = { 0.5, 0.95, 0.55 }, red = { 1, 0.48, 0.42 }, amber = { 1, 0.78, 0.36 } }
end
local GOO = { file = "edge_goo", h = 40, drops = { tips = { { 26, 46 }, { 78, 28 }, { 128, 58 }, { 180, 24 }, { 226, 40 } }, every = 2, fall = 80, file = "drip", size = 10 } }
local ICE = { file = "edge_ice", h = 28 }
local function fxOf(file, color, dir, extra)
  local t = { file = file, count = 14, dir = dir or "rise", size = { 3, 7 }, time = { 7, 12 }, drift = 25, alpha = 0.8, add = file ~= "leaf" and file ~= "feather" and file ~= "drip" and file ~= "bubble", color = color }
  for k, v in pairs(extra or {}) do t[k] = v end
  return t
end
-- { class, spec id, name, what's in the picture, bg, accent, effect, edge }
Art.SPECS = {
  { "WARRIOR", "arms", "Arms", "Battlefield at dusk", { .07, .04, .03 }, { 1, .62, .32 }, fxOf("ember", { 1, .5, .2 }) },
  { "WARRIOR", "fury", "Fury", "Blood rage and fire", { .075, .02, .02 }, { 1, .4, .28 }, fxOf("ember", { 1, .3, .15 }, "rise", { count = 20, time = { 5, 9 } }) },
  { "WARRIOR", "protection", "Protection", "Shield wall in the rain", { .05, .06, .075 }, { .72, .82, 1 } },
  { "PALADIN", "holy", "Holy", "Cathedral light", { .065, .05, .06 }, { 1, .86, .55 }, fxOf("spark", { 1, .9, .65 }, "rise", { time = { 10, 16 }, alpha = .6 }) },
  { "PALADIN", "protection", "Protection", "Bastion of light", { .035, .04, .08 }, { 1, .85, .45 }, fxOf("spark", { 1, .85, .5 }, "rise", { time = { 10, 16 }, alpha = .6 }) },
  { "PALADIN", "retribution", "Retribution", "Judgement and holy fire", { .08, .04, .02 }, { 1, .72, .3 }, fxOf("ember", { 1, .7, .3 }) },
  { "HUNTER", "beastmastery", "Beast Mastery", "Wolf at moonrise", { .045, .05, .045 }, { .95, .78, .45 }, fxOf("feather", nil, "fall", { count = 8, size = { 10, 16 }, time = { 12, 18 }, drift = 70, alpha = .55, spin = true }) },
  { "HUNTER", "marksmanship", "Marksmanship", "Mountain wind and a steady aim", { .04, .055, .055 }, { .78, .92, .82 }, fxOf("feather", nil, "fall", { count = 8, size = { 9, 14 }, time = { 9, 14 }, drift = 120, alpha = .5, spin = true }) },
  { "HUNTER", "survival", "Survival", "Campfire in the wilds", { .03, .045, .025 }, { .78, 1, .42 }, fxOf("spark", { .75, 1, .4 }, "rise", { count = 16, time = { 9, 15 }, drift = 45, alpha = .8 }) },
  { "ROGUE", "assassination", "Assassination", "Poison and blades", { .022, .028, .022 }, { .55, 1, .35 }, fxOf("drip", nil, "fall", { count = 10, size = { 6, 11 }, time = { 5, 9 }, drift = 0 }), GOO },
  { "ROGUE", "combat", "Combat", "Crossed blades and gold", { .06, .04, .025 }, { 1, .78, .35 }, fxOf("spark", { 1, .8, .4 }, "rise", { time = { 9, 14 }, alpha = .6 }) },
  { "ROGUE", "subtlety", "Subtlety", "Rooftops at moonrise", { .035, .028, .06 }, { .76, .64, 1 }, fxOf("ember", { .6, .45, 1 }, "rise", { time = { 10, 16 }, alpha = .55 }) },
  { "PRIEST", "discipline", "Discipline", "Light and shadow in balance", { .06, .055, .07 }, { 1, .93, .75 }, fxOf("spark", { 1, .95, .85 }, "rise", { time = { 10, 16 }, alpha = .55 }) },
  { "PRIEST", "holy", "Holy", "Wings and light", { .085, .08, .075 }, { 1, .93, .72 }, fxOf("feather", nil, "fall", { count = 9, size = { 9, 15 }, time = { 13, 19 }, drift = 60, alpha = .6, spin = true }) },
  { "PRIEST", "shadow", "Shadow", "The void stares back", { .035, .015, .055 }, { .76, .52, 1 }, fxOf("ember", { .65, .35, 1 }, "rise", { time = { 9, 15 }, alpha = .7 }) },
  { "SHAMAN", "elemental", "Elemental", "Storm over lava", { .03, .04, .07 }, { .6, .78, 1 }, fxOf("ember", { 1, .5, .15 }) },
  { "SHAMAN", "enhancement", "Enhancement", "Spirit wolves and thunder", { .03, .05, .07 }, { .55, .82, 1 }, fxOf("spark", { .45, .75, 1 }, "rise", { count = 18, time = { 4, 8 }, drift = 45 }) },
  { "SHAMAN", "restoration", "Restoration", "The healing tide", { .02, .07, .08 }, { .5, 1, .9 }, fxOf("bubble", nil, "rise", { count = 16, size = { 5, 12 }, time = { 9, 15 }, drift = 20, alpha = .6 }) },
  { "MAGE", "arcane", "Arcane", "Runes and starlight", { .045, .025, .08 }, { .9, .62, 1 }, fxOf("spark", { .85, .55, 1 }, "rise", { count = 18 }) },
  { "MAGE", "fire", "Fire", "The firebird", { .08, .03, .01 }, { 1, .62, .22 }, fxOf("ember", { 1, .5, .15 }, "rise", { count = 20, time = { 5, 9 } }) },
  { "MAGE", "frost", "Frost", "Glacier and aurora", { .03, .055, .09 }, { .6, .9, 1 }, fxOf("snow", { .75, .92, 1 }, "fall", { count = 16, size = { 4, 9 }, time = { 12, 18 }, drift = 30, alpha = .6 }), ICE },
  { "WARLOCK", "affliction", "Affliction", "Blight and curses", { .04, .045, .03 }, { .68, 1, .38 }, fxOf("ember", { .5, 1, .3 }, "rise", { time = { 10, 16 }, alpha = .7 }) },
  { "WARLOCK", "demonology", "Demonology", "The summoning circle", { .05, .02, .06 }, { .78, .6, 1 }, fxOf("ember", { .45, 1, .25 }) },
  { "WARLOCK", "destruction", "Destruction", "Rain of fire", { .075, .025, .015 }, { 1, .55, .2 }, fxOf("ember", { 1, .45, .15 }, "rise", { count = 20, time = { 5, 9 } }) },
  { "DRUID", "balance", "Balance", "Eclipse and starfall", { .035, .03, .08 }, { .85, .8, 1 }, fxOf("spark", { .85, .8, 1 }, "rise", { time = { 10, 16 }, alpha = .6 }) },
  { "DRUID", "feral", "Feral", "Claws in the dark forest", { .06, .04, .02 }, { 1, .65, .25 }, fxOf("leaf", nil, "fall", { count = 10, size = { 9, 15 }, time = { 11, 17 }, drift = 60, alpha = .65, spin = true }) },
  { "DRUID", "restoration", "Restoration", "The healing grove", { .04, .07, .035 }, { .72, 1, .5 }, fxOf("leaf", { .6, 1, .45 }, "fall", { count = 12, size = { 9, 15 }, time = { 11, 17 }, drift = 60, alpha = .65, spin = true }) },
}
Art.CLASS_NAMES = { WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" }
do
  local firstHoliday = #Art.THEMES + 1
  for i, t in ipairs(Art.THEMES) do if t.season then firstHoliday = i; break end end
  local tab = {}
  for n, d in ipairs(Art.SPECS) do
    local class, spec, name, note, bg, acc, fx, edge = unpack(d)
    tab[class] = (tab[class] or 0) + 1
    local t = { id = class:lower() .. "_" .. spec, name = name, note = note, class = class, tab = tab[class], base = class:lower(),
      scene = true, fx = fx, edge = edge, palette = specPal(bg, acc),
      tints = { head = { 1.15 + acc[1] * 0.15, 1.15 + acc[2] * 0.15, 1.15 + acc[3] * 0.15 }, side = { 0.6, 0.6, 0.62 }, light = acc } }
    table.insert(Art.THEMES, firstHoliday + n - 1, t)
  end
end
-- 2.49.0's one-per-class themes are now their first spec
Art.RENAMED = { warrior = "warrior_arms", paladin = "paladin_holy", hunter = "hunter_beastmastery", rogue = "rogue_assassination",
  priest = "priest_discipline", shaman = "shaman_elemental", mage = "mage_arcane", warlock = "warlock_affliction", druid = "druid_balance" }
Art.byId = {}
for _, t in ipairs(Art.THEMES) do Art.byId[t.id] = t end

local function today()
  local fn = date or (os and os.date)
  local d = fn and fn("*t")
  return d and d.month, d and d.day
end
local function inSeason(s, m, d)
  if not (s and m) then return false end
  local now, from, to = m * 100 + d, s[1] * 100 + s[2], s[3] * 100 + s[4]
  if from <= to then return now >= from and now <= to end
  return now >= from or now <= to -- wraps past New Year
end
function Art.Season()
  local m, d = today()
  for _, t in ipairs(Art.THEMES) do if inSeason(t.season, m, d) then return t end end
end
-- the spec you have the most talent points in: 1, 2 or 3 (nil when it can't be read or nothing is spent)
function Art.TalentTab()
  if not GetTalentTabInfo then return nil end
  local best, bestPts = nil, 0
  for i = 1, (GetNumTalentTabs and GetNumTalentTabs() or 3) do
    local r = { pcall(GetTalentTabInfo, i) }
    local pts = 0
    if r[1] then
      if type(r[2]) == "string" then pts = r[4] -- name, icon, points spent (the original game's order)
      elseif type(r[2]) == "number" and type(r[3]) == "string" then pts = r[6] end -- id, name, description, icon, points
    end
    if type(pts) == "number" and pts > bestPts then best, bestPts = i, pts end
  end
  return best
end
-- your class's theme for the spec you play (the first spec until you spend points)
function Art.ClassTheme()
  if not UnitClass then return end
  local _, class = UnitClass("player")
  if not class then return end
  local want = Art.TalentTab() or 1
  local first
  for _, t in ipairs(Art.THEMES) do
    if t.class == class then
      first = first or t
      if t.tab == want then return t end
    end
  end
  return first
end
-- the theme in use: a holiday when it is on and in season, otherwise the one picked
function Art.Current()
  local s = GL.settings or {}
  local season = s.seasonal ~= false and Art.Season()
  local picked = s.theme and (Art.RENAMED[s.theme] or s.theme) or "gilded"
  return season or (s.classTheme and Art.ClassTheme()) or Art.byId[picked] or Art.THEMES[1]
end

local current = Art.THEMES[1]
local function folder(theme) return theme.id == "gilded" and "" or ("Themes\\" .. theme.id .. "\\") end
local OWN = { scene = true, emblem = true } -- what a spec theme draws itself; the rest is its class's
function Art.path(name, theme)
  if name:find("\\") then return PATH .. name .. PNG end
  theme = theme or current
  if name == "scene" then return PATH .. folder(theme) .. "scene" .. PAINT end
  if theme.base and not OWN[name] then return PATH .. (THEMED[name] and ("Themes\\" .. theme.base .. "\\") or "") .. name .. PNG end
  return PATH .. (THEMED[name] and folder(theme) or "") .. name .. PNG
end

-- Everything drawn from theme files is remembered, so a new theme can re-skin it.
local textures = setmetatable({}, { __mode = "k" })
local fonts = setmetatable({}, { __mode = "k" })
local tints = setmetatable({}, { __mode = "k" })

function Art.image(parent, name, layer, sub, theme)
  local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub)
  t:SetTexture(Art.path(name, theme))
  if not theme then textures[t] = { name = name } end
  return t
end

-- Stretch an image over a frame without distorting its corners.
-- frac = corner size as a share of the image, size = corner size on screen, out = how far it sits outside.
-- theme = draw it from that theme for good (the theme picker's cards); otherwise it follows the current theme.
function Art.nine(f, name, frac, size, layer, sub, out, theme)
  out = out or 0
  local h = f:GetHeight()
  if h and h > 0 then size = math.min(size, (h + 2 * out) / 2) end
  local parts, entry = {}, { name = name }
  local u = { 0, frac, 1 - frac, 1 }
  for row = 1, 3 do
    for col = 1, 3 do
      local t = f:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
      t:SetTexture(Art.path(name, theme))
      t:SetTexCoord(u[col], u[col + 1], u[row], u[row + 1])
      if not theme then textures[t] = entry end
      parts[(row - 1) * 3 + col] = t
    end
  end
  local tl, t, tr, l, c, r, bl, b, br = unpack(parts)
  tl:SetSize(size, size); tl:SetPoint("TOPLEFT", -out, out)
  tr:SetSize(size, size); tr:SetPoint("TOPRIGHT", out, out)
  bl:SetSize(size, size); bl:SetPoint("BOTTOMLEFT", -out, -out)
  br:SetSize(size, size); br:SetPoint("BOTTOMRIGHT", out, -out)
  local function span(piece, a, aPoint, z, zPoint)
    piece:SetPoint("TOPLEFT", a, aPoint); piece:SetPoint("BOTTOMRIGHT", z, zPoint)
  end
  span(t, tl, "TOPRIGHT", tr, "BOTTOMLEFT")
  span(b, bl, "TOPRIGHT", br, "BOTTOMLEFT")
  span(l, tl, "BOTTOMLEFT", bl, "TOPRIGHT")
  span(r, tr, "BOTTOMLEFT", br, "TOPRIGHT")
  span(c, tl, "BOTTOMRIGHT", br, "TOPLEFT")

  local art = { parts = parts }
  function art:Set(newName)
    entry.name = newName
    for _, p in ipairs(parts) do p:SetTexture(Art.path(newName, theme)) end
  end
  function art:SetShown(on) for _, p in ipairs(parts) do p:SetShown(on) end end
  function art:Tint(cr, cg, cb, a) for _, p in ipairs(parts) do p:SetVertexColor(cr, cg, cb, a or 1) end end
  function art:Blend(mode) for _, p in ipairs(parts) do p:SetBlendMode(mode) end end
  return art
end

-- A font string whose colour comes from the palette (color is one of its colour tables).
function Art.font(fs, color) fonts[fs] = color end
-- A texture tinted by a palette colour (a table) or one of the theme's named tints ("head", "side", "light").
function Art.tint(tex, what)
  tints[tex] = what
  local c = type(what) == "table" and what or current.tints[what]
  if c then tex:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end
end

-- Copy the theme's colours into UI.lua's colour table, in place, so every reference sees them.
-- The card look (2.46.0) also needs a few shades worked out from each theme: a card a little lighter than the panel,
-- an open card lighter still, a hairline for edges and the dark ink that goes on an accent-coloured pill.
local function mix(a, b, t) return { a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t, 1 } end
function Art.Derived(p, theme)
  local white = { 1, 1, 1 }
  -- over a painted backdrop the cards let a little of it through
  local card, cardOn = mix(p.panel, white, 0.045), mix(p.panel, white, 0.09)
  if theme and theme.scene then card[4], cardOn[4] = 0.8, 0.86 end
  return { card = card, cardOn = cardOn, line = mix(p.panel, p.edge, 0.7),
    lineHi = mix(p.edge, white, 0.25), ink = mix(p.bg, { 0, 0, 0 }, 0.3), alert = { p.red[1], p.red[2], p.red[3], 1 },
    info = mix(p.gold, { 0.56, 0.78, 1 }, 0.65) }
end
local function applyPalette(theme)
  local C = Art.palette
  if not C then return end
  local function put(k, v) if C[k] then C[k][1], C[k][2], C[k][3], C[k][4] = v[1], v[2], v[3], v[4] or 1 else C[k] = { v[1], v[2], v[3], v[4] or 1 } end end
  for k, v in pairs(theme.palette) do put(k, v) end
  for k, v in pairs(Art.Derived(theme.palette, theme)) do put(k, v) end
end

-- ---------------------------------------------------------------- the card look (2.46.0)
-- Flat rounded shapes tinted from the theme's colours.
-- what each box style is drawn with: { fill, edge, pill }
Art.CARD = { window = { "bg", "line" }, panel = { "card", "line" }, card = { "card", "line" }, field = { "bg", "line" },
  button = { "card", "line", true }, button_on = { "gold", "gold", true }, pill = { "card", "line", true }, pill_on = { "gold", "gold", true },
  sub = { "bg", "line", true }, sub_on = { "cardOn", "lineHi", true }, open = { "cardOn", "gold" }, alert = { "card", "alert" }, badge = { "alert", "alert", true } }
function Art.round(f, style, layer)
  local h = f:GetHeight() or 20
  local spec = Art.CARD[style] or Art.CARD.panel
  local corner = spec[3] and math.floor((h > 0 and h or 24) / 2) or math.max(3, math.min(8, math.floor((h > 0 and h or 32) / 4)))
  local fill = Art.nine(f, spec[3] and "pill" or "round", spec[3] and 0.48 or 0.25, corner, layer or "BACKGROUND", 0)
  local edge = Art.nine(f, spec[3] and "pill_line" or "round_line", spec[3] and 0.48 or 0.25, corner, layer or "BACKGROUND", 1)
  local obj = { style = style, fill = fill, edge = edge }
  function obj:Set(newStyle)
    local sp = Art.CARD[newStyle] or Art.CARD.panel
    self.style = newStyle
    local C = Art.palette
    for _, t in ipairs(fill.parts) do Art.tint(t, C[sp[1]]) end
    for _, t in ipairs(edge.parts) do Art.tint(t, C[sp[2]]) end
  end
  function obj:SetShown(on) fill:SetShown(on); edge:SetShown(on) end
  function obj:Tint(r, g, b, a) fill:Tint(r, g, b, a) end
  function obj:Blend(mode) fill:Blend(mode) end
  obj:Set(style)
  return obj
end

-- Switch to the current theme. Before the window exists this only sets colours and paths.
function Art.Apply()
  current = Art.Current()
  applyPalette(current)
  for t, e in pairs(textures) do
    if e.name ~= "scene" or current.scene then t:SetTexture(Art.path(e.name)) end -- (not every look has a painting)
  end
  for fs, color in pairs(fonts) do fs:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
  for tex, what in pairs(tints) do
    local c = type(what) == "table" and what or current.tints[what]
    if c then tex:SetVertexColor(c[1], c[2], c[3], c[4] or 1) end
  end
  for t, a in pairs(Art.scenes) do t:SetShown(current.scene and true or false); t:SetAlpha(a * (current.sceneAlpha or 1)) end
  for t, place in pairs(Art.banners) do place(t) end
  if Art.effects then Art.effects:Set(current) end
  GL:Fire("THEME_CHANGED", current)
  return current
end

-- The painted backdrop of a spec theme (2.51.0), over the whole window and behind everything on it. The picture is
-- 2:1; the window's sides are trimmed off so it never stretches. Hidden for themes without one.
Art.scenes = setmetatable({}, { __mode = "k" })
function Art.Scene(parent, anchor, w, h, layer, sub, alpha)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
  t:SetPoint("TOPLEFT", anchor, "TOPLEFT", 1, -1); t:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", -1, 1)
  local u = math.min(1, (w / h) / 2)
  t:SetTexCoord(0.5 - u / 2, 0.5 + u / 2, 0, 1)
  t:SetAlpha((alpha or 1) * (current.sceneAlpha or 1))
  textures[t] = { name = "scene" }
  if current.scene then t:SetTexture(Art.path("scene")) end
  Art.scenes[t] = alpha or 1
  t:SetShown(current.scene and true or false)
  return t
end
-- A strip of the theme's own picture (2.74.0): a spec theme's painting, or the small landscape every other look has.
-- w, h: the size it's shown at. x, y: which part, 0 to 1 (the middle of the strip across, its top edge down); nil: the usual.
Art.banners = setmetatable({}, { __mode = "k" })
-- sceneAlpha: how strongly it shows for a spec theme, whose painting already fills the window (0: not at all).
function Art.Banner(parent, w, h, layer, sub, x, y, alpha, sceneAlpha)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
  t:SetSize(w, h)
  local function place(tx)
    local scene = current.scene and true or false
    tx:SetTexture(scene and Art.path("scene") or (PATH .. "Themes\\" .. current.id .. "\\banner" .. PAINT))
    local ratio = scene and 2 or 8 -- the picture's own shape
    local du, dv = 1, ratio * h / w
    local most = scene and 0.8 or 0.94
    if dv > most then du, dv = most / dv, most end
    local cx = x or 0.5
    local u = math.max(0, math.min(1 - du, cx - du / 2))
    local v = math.min(1 - dv, y or (scene and (current.sceneTop or 0.24) or 0.26))
    tx:SetTexCoord(u, u + du, v, v + dv)
    local a = scene and (sceneAlpha or 1) or alpha or 1
    tx:SetAlpha(a); tx:SetShown(a > 0)
  end
  place(t); Art.banners[t] = place
  return t
end
function Art.Theme() return current end

-- The theme picker's pictures (2.80.0): one sheet with a small piece of every theme, so opening the picker doesn't load
-- every painting at full size. In the order they sit on the sheet: 8 across, 256 x 170 a cell, a 224 x 168 picture in each.
Art.PICKS = "cottoncandy druid_balance druid_feral druid_restoration hunter_beastmastery hunter_marksmanship hunter_survival mage_arcane mage_fire mage_frost paladin_holy paladin_protection paladin_retribution priest_discipline priest_holy priest_shadow rogue_assassination rogue_combat rogue_subtlety shaman_elemental shaman_enhancement shaman_restoration warlock_affliction warlock_demonology warlock_destruction warrior_arms warrior_fury warrior_protection arcane bloodmoon dark desert emerald fel forge gilded glacier goblin hallowsend loveair lunar midnight neon royal shadow tide winterveil"
local cells
function Art.Pick(parent, theme, w, h, layer, sub)
  if not cells then cells = {}; local n = 0; for id in Art.PICKS:gmatch("%S+") do cells[id] = n; n = n + 1 end end
  local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
  t:SetTexture(PATH .. "picks" .. PAINT); t:SetSize(w, h)
  local n = cells[theme.id] or 0
  local x, y = (n % 8) * 256 + 128, math.floor(n / 8) * 170 + 1
  local half = math.min(112, 84 * w / h) -- trimmed at the sides to the card's shape
  t:SetTexCoord((x - half) / 2048, (x + half) / 2048, y / 1024, (y + 168) / 1024)
  return t
end

-- Holiday effects: snow, hearts, sparks or leaves drifting across the window, behind everything else.
-- They run on the client's own animation system, so they cost no Lua per frame.
function Art.Effects(f, w, h, top, bottom)
  local fx = { flakes = {} }
  local function rand(a, b) return a + math.random() * (b - a) end
  function fx:Set(theme)
    local spec = (GL.settings and GL.settings.effects ~= false) and theme.fx
    for _, t in ipairs(self.flakes) do
      if t.anim then t.anim:Stop() end
      t:Hide()
    end
    self:SetEdge((GL.settings and GL.settings.effects ~= false) and theme.edge)
    if not spec then return end
    local span = h - top - bottom
    for i = 1, spec.count do
      local t = self.flakes[i]
      if not t then
        t = f:CreateTexture(nil, "BACKGROUND", nil, -2)
        self.flakes[i] = t
      end
      t:SetTexture(Art.path("FX\\" .. spec.file))
      t:SetBlendMode(spec.add and "ADD" or "BLEND")
      local col = spec.colors and spec.colors[(i - 1) % #spec.colors + 1] or spec.color -- (colors: taking turns)
      t:SetVertexColor(col and col[1] or 1, col and col[2] or 1, col and col[3] or 1)
      local size = rand(spec.size[1], spec.size[2])
      t:SetSize(size, size)
      t:SetAlpha(rand(spec.alpha * 0.5, spec.alpha))
      t:ClearAllPoints()
      local x = rand(20, w - 20)
      if spec.dir == "fall" then t:SetPoint("TOP", f, "TOPLEFT", x, -top) else t:SetPoint("BOTTOM", f, "BOTTOMLEFT", x, bottom) end
      t:Show()
      if t.anim then t.anim:Stop() end
      local g = t.CreateAnimationGroup and t:CreateAnimationGroup()
      if g then
        g:SetLooping("REPEAT")
        local time = rand(spec.time[1], spec.time[2])
        local move = g:CreateAnimation("Translation")
        move:SetOffset(rand(-spec.drift, spec.drift), spec.dir == "fall" and -(span - size) or (span - size))
        move:SetDuration(time)
        move:SetStartDelay(rand(0, time))
        local fadeIn = g:CreateAnimation("Alpha")
        fadeIn:SetFromAlpha(0); fadeIn:SetToAlpha(1); fadeIn:SetDuration(time * 0.15); fadeIn:SetStartDelay(move:GetStartDelay())
        local fadeOut = g:CreateAnimation("Alpha")
        fadeOut:SetFromAlpha(1); fadeOut:SetToAlpha(0); fadeOut:SetDuration(time * 0.2)
        fadeOut:SetStartDelay(move:GetStartDelay() + time * 0.8)
        if spec.spin then
          local spin = g:CreateAnimation("Rotation")
          spin:SetDegrees(math.random() < 0.5 and 360 or -360); spin:SetDuration(time); spin:SetStartDelay(move:GetStartDelay())
        end
        t.anim = g
        g:Play()
      end
    end
  end
  -- class themes: something hanging along the top of the window (poison goo, icicles), and drops that
  -- gather at the tips and fall
  fx.drops = {}
  function fx:SetEdge(e)
    for _, d in ipairs(self.drops) do if d.anim then d.anim:Stop() end d:Hide() end
    if not e then if self.edge then self.edge:Hide() end return end
    local t = self.edge
    if not t then
      t = f:CreateTexture(nil, "ARTWORK", nil, 6); self.edge = t
    end
    local tile = 256 * e.h / 64 -- the art is 256 x 64
    t:SetTexture(Art.path("FX\\" .. e.file), "REPEAT", "CLAMP")
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -2); t:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -2)
    t:SetHeight(e.h); t:SetTexCoord(0, (w - 8) / tile, 0, 1); t:Show()
    local dr = e.drops
    if not dr then return end
    local n = 0
    for rep = 0, math.floor((w - 8) / tile) do
      for k, tip in ipairs(dr.tips) do
        local x = 4 + rep * tile + tip[1] * tile / 256
        if x < w - 12 and (k + rep) % dr.every == 0 then
          n = n + 1
          local d = self.drops[n]
          if not d then d = f:CreateTexture(nil, "ARTWORK", nil, 7); self.drops[n] = d end
          d:SetTexture(Art.path("FX\\" .. dr.file)); d:SetBlendMode("BLEND"); d:SetVertexColor(1, 1, 1)
          local size = dr.size * (0.8 + math.random() * 0.4)
          d:SetSize(size, size)
          d:ClearAllPoints(); d:SetPoint("TOP", f, "TOPLEFT", x, -2 - tip[2] * e.h / 64 + size * 0.45)
          d:SetAlpha(0); d:Show()
          if d.anim then d.anim:Stop() end
          local g = d.CreateAnimationGroup and d:CreateAnimationGroup()
          if g then
            g:SetLooping("REPEAT")
            local wait = rand(1.5, 7)
            local grow = g:CreateAnimation("Alpha")
            grow:SetFromAlpha(0); grow:SetToAlpha(1); grow:SetDuration(1.2); grow:SetStartDelay(wait)
            local drop = g:CreateAnimation("Translation")
            drop:SetOffset(0, -dr.fall); drop:SetDuration(0.7); drop:SetStartDelay(wait + 1.2); drop:SetSmoothing("IN")
            local fade = g:CreateAnimation("Alpha")
            fade:SetFromAlpha(1); fade:SetToAlpha(0); fade:SetDuration(0.35); fade:SetStartDelay(wait + 1.55)
            d.anim = g
            g:Play()
          else
            d:SetAlpha(1)
          end
        end
      end
    end
  end
  Art.effects = fx
  return fx
end

function Art.sound(kind)
  if not (PlaySound and SOUNDKIT) or (GL.settings and GL.settings.sound == false) then return end
  local id = (kind == "open" and SOUNDKIT.IG_CHARACTER_INFO_OPEN)
    or (kind == "close" and SOUNDKIT.IG_CHARACTER_INFO_CLOSE)
    or (kind == "tab" and SOUNDKIT.IG_CHARACTER_INFO_TAB)
    or (kind == "click" and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  if id then PlaySound(id) end
end

-- A short fade-in. Uses the client's animation system, so there is no per-frame Lua.
function Art.fade(f, seconds)
  if not f.CreateAnimationGroup then return end
  if not f.fadeIn then
    local group = f:CreateAnimationGroup()
    local a = group and group:CreateAnimation("Alpha")
    if not a then return end
    a:SetFromAlpha(0); a:SetToAlpha(1); a:SetDuration(seconds or 0.18); a:SetSmoothing("OUT")
    f.fadeIn = group
  end
  f.fadeIn:Stop(); f.fadeIn:Play()
end

-- a new talent point can change your spec's theme
GL.Register("CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED")
for _, ev in ipairs({ "CHARACTER_POINTS_CHANGED", "PLAYER_TALENT_UPDATE", "ACTIVE_TALENT_GROUP_CHANGED" }) do
  GL:On(ev, function() if GL.settings and GL.settings.classTheme and Art.Current() ~= current then Art.Apply() end end)
end

-- a holiday may start or end while you play: look again every 10 minutes
GL:On("READY", function()
  Art.Apply()
  if C_Timer and C_Timer.NewTicker then
    C_Timer.NewTicker(600, function() if Art.Current() ~= current then Art.Apply() end end)
  end
end)
