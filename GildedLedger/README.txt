GILDED LEDGER 2.111.0 - for World of Warcraft: Forever (interface 16001, 16002)
Copyright (C) 2026 Flint. Free software under the GPL-3.0-or-later (LICENSE.txt). Sources and thanks: CREDITS.txt.

INSTALL
1. Unzip so you have  <Forever game folder>\Interface\AddOns\GildedLedger\GildedLedger.toc
2. Fully restart the game (/reload does not pick up new addons).

USE
  Everything is in the window - no commands needed. The tabs along the top: Home (your day, and Tools: every
  command as a button), Auctions, Crafting, Professions (Leveling, Gathering, Fishing, Camping, Lockpicking),
  Ledger (and the Gold guide), Gear, World (Dungeons, Class quests, Attunements...) and Alts. The search box at the
  top right finds any page, craft, dungeon, boss or talent.
  Ask the assistant (Home > Tools, a key binding, or /gl ask) in plain words: "what should I do now?",
  "how do I make gold?", "what's Black Lotus worth?", "how do I level mining?".
  Key bindings for the window, Tools and the assistant: Options > Key Bindings > AddOns.

  The commands still work for anyone who likes them:
  /gl           open or close the window (also the coin button beside the auction house)
  /gl ask       the assistant (/gl ask how do I make gold - asks straight away)
  /gl tools     every command as a button                /gl gold   the gold guide
  /gl lockpicking   the Lockpicking guide (rogues)        /gl boxrun   start or stop the box run
  /gl scan      scan (auction house must be open)      /gl stop   stop scanning
  /gl level     open the leveling planner              /gl replan  start your leveling plans over
  /gl profit    open crafting profit
  /gl list      open the shopping list
  /gl minimap   hide or show the minimap button
  /gl check     verify the built-in item IDs against your client
  /gl cpu       where Gilded Ledger's time went        /gl unskip  use every leveling recipe again
  /gl helpers   the everyday helpers                     /gl fp      arrow to a flight path you lack
  /gl junk      your junk list (/gl junk clear)
  /gl talents   the talent planner                       /gl track   the item tracker (/gl track 20 Copper Ore)
  /gl books, /gl reals, /gl favor, /gl dungeons, /gl attune, /gl trade, /gl cd, /gl fish, /gl camp   open those pages
  /gl boats   boat, zeppelin and tram times from here    /gl training   your class trainer's spells
  /gl leftovers   leftover quest items in your bags     /gl windows reset   Blizzard window places and sizes
  /gl find <words>   search everything            /gl scale <60-140>   window size in percent
  /gl enchants   the best enchant for every slot       /gl pets   hunter pets
  /gl armory     item sets, reputation gear, cheap BoE upgrades
  /gl ore, /gl herb, /gl node   arrow to the nearest ore vein / herb / either
  /gl glow       the node glow: pick its look (/gl glow on, /gl glow off)
  /gl gather     every gathering helper: switches and tracking

Minimap button
  Left-click opens or closes, right-click goes to leveling, drag to move it. Position is saved.

Flip Finder
  Press "Scan auctions" at an auctioneer. It reads every item's lowest price, then pulls full
  listings for likely deals and crafting materials. Don't run your own searches while it works.
  Shift-click the Scan button to pull listings for EVERY item (much slower).
  Sort with the Price / Profit buttons or any column header; click again to reverse.
  See "Buying a flip" below. Nothing is bought without your confirmation.
    Vendor deal - listed below what a vendor pays. "Sure".
    Resale deal - buy the cheap listings, relist just under the next price. A GUESS that someone
                  will buy at that price. High = backed by 3+ earlier scans (at least an hour apart),
                  Medium/Low = based on today's listings only. Be careful with Low.
  Profit subtracts the AH cut (button: 5% faction, 15% neutral). Deposits are not subtracted.
  Buy price and profit assume up to 200 units of one item.

Buying a flip
  Click a deal (or its Buy button) with the auction house open. The panel names the exact item
  (suffix, item level, stats on hover), fetches live listings and marks which are worth buying.
  Buy, then Confirm. Nothing is spent until you press Confirm.
  Stackable goods: choose a quantity and the server quotes the final price before you confirm.
  Gear and other single items: one auction per Buy and Confirm.
  Stackable goods open ready to buy straight away, from your last scan's prices, while the live
  prices load behind; the server always quotes the final total before you confirm.
  Scans don't block buying any more: the purchase's search goes ahead of the scan's next one.
  Enter presses Buy / Confirm, Escape closes. A silent server is asked again (4 times in all,
  6 seconds each) before you get a Try again button. If gold leaves your bags but the game's
  "bought" message never arrives, it still counts as bought. If someone buys the listing first,
  the next cheapest is shown.
  Purchases arrive in your mailbox. Shift-click a row to link the item in chat.

Best in Slot  (/gl gear)
  Shows the top 10 for each slot for your class and level (or any level you type), against what you wear.
  Hover a row to see how to get it.
  Sources: quest rewards, dungeon/raid/world drops and vendor gear for every item from Questie's
  database (read in the game when Questie is installed; nothing is copied from it), plus crafted items,
  your auction house scans, and vendors, quest rewards and loot you come across yourself.
  Without Questie it only knows what you have seen.
  One list per slot holds everything: quest rewards, dungeon boss drops, creature drops, vendor gear,
  the auction house and crafts, plus gear up to 3 levels ahead ("At level N"). Small pictures on each
  row show every way to get it: quest, dungeon, drop, world drop, vendor, auction house, craft.
  Filters (play style): No dungeons, Dungeons only, Get it now (vendors, auction house, crafting),
  Only this zone.
  Click an item for its detail: every way to get it, the facts for each (quest level and level to
  take it, how long the quest chain is, the boss's level and dungeon, the vendor and price) and the
  steps from where you are now. Press Hunt it to track it (Stop hunting removes it). Shift-click links the item in chat.
  Alt-click a slot on your character sheet to jump to that slot's upgrades.
  Scores use rough stat values per role. Special effects on items are not counted.
  Items the game hasn't sent yet are listed straight away from Questie's data (name and item level),
  with an estimated score ("about +12%"); the real stats replace the estimate as they arrive.

Gear hunts  (Best in Slot > Hunting, under the slots, or /gl hunts; arrow on/off: /gl arrow)
  Each one shows its next step (pick up, objective, turn in, or go to the dungeon), and a Hunting
  row under the slots lists everything you are hunting, from every slot and every kind of source,
  with the next step for each. Click one for its steps, to follow it, switch how to get it, or stop.
  The one you Follow (marked >>) drives the arrow.
  Quest rewards follow the whole chain using your quest log: pick up the first quest you still
  need (from whom, where), the objectives with your progress (kill, collect, use), then turn it in,
  through to the quest that gives the item. Drops point to the nearest spawn of the creature;
  dungeon bosses point to the dungeon entrance. Vendors point to the vendor.
  The arrow shows the distance and turns as you do; it says when you've arrived, and when the next
  step is on another continent. Drag it to move it, right-click to hide it, left-click for your hunts.
  A pin goes on the world map for each step (Settings can turn it off). With TomTom installed you
  can use TomTom's arrow instead (Settings).
  When the item is in your bags or on you, a toast says so (with an Equip button) and the hunt
  moves to Completed. Hunted items say so in their tooltips, with the current step.
  Maps, quest steps and spawn points need Questie and its QuestieDB addon installed and enabled (read
  in the game, nothing copied). If gear stays empty, the page says why; /gl diagnose shows
  how many quest rewards and dungeon drops Questie's database gave.
  Without it, hunts still track items and finish by themselves, without the arrow.

Window
  Sections are down the left side. Crafting Profit and Leveling add a profession list under them.
  Sell to (button at the top): Auction house (lowest listing, after the auction house cut),
  Vendor (what a vendor pays for the result, no cut; works for crafts nobody lists), or Best of both
  (whichever pays more for each craft, marked AH or vendor). Profitable only and the sorting follow it.

  /gl sound turns the window sounds off or on.
  Artwork in the Media folder was made for this addon.

Themes  (Themes button at the top, or /gl theme)
  Six everyday looks: Gilded Leather, Arcane Night, Dwarven Forge, Emerald Grove, Shadowsteel and
  Goblin Bazaar. Four holiday looks: Winter Veil (Dec 1 - Jan 2), Lunar Festival (Jan 20 - Feb 6),
  Love is in the Air (Feb 7 - Feb 20) and Hallow's End (Oct 18 - Nov 1), with falling snow, sparks,
  hearts or leaves. With "Switch to holiday themes automatically" ticked, each holiday's look turns on
  by itself during its dates and your own pick comes back afterwards. Effects can be turned off.
  /gl theme <name> switches directly, e.g. /gl theme arcane night.

Sell  (/gl sell)
  My bags: everything you could sell, with the best way to do it - auction house (after the cut),
  vendor, or disenchant - and how fast it sells. Pick one and press Check price: the live listings
  show, and the price is set 1 copper under the cheapest one that isn't yours (never silently below
  what a vendor pays). Choose quantity and 12/24/48 hours, see the deposit, then Post (two clicks).
  My auctions: your listings, marked when someone has undercut you (from your latest scan) or when
  they have sold. Cancel takes two clicks; the auction house keeps the deposit.
  If the game warns that a price is far below the market, nothing is posted until you confirm again.

Ledger  (/gl ledger)
  Real money in and out. Purchases through Gilded Ledger are recorded at once; auction house sales and
  anything bought another way are read from the auction house's mail when you open your mailbox.
  Totals for today, 7 days, 30 days and all time, and profit per item on what has actually sold.

Deal alerts and Buy all
  Scans only start when you press "Scan auctions" (opening the auction house no longer starts one). After any scan,
  deals over your alert amount (1 gold to start) are announced in chat with a sound.
  "Buy all" on the Flip Finder and Disenchanting steps through every deal shown: each opens with
  live prices, buy it with two clicks or press Skip.

Market info and tooltips
  Scans now remember how many were listed, so the addon estimates how many sell per day. Resales that
  would take many days to sell are marked lower confidence. Item tooltips everywhere show the lowest
  auction price, the usual price (and if today's is unusually low or high), demand, disenchant value
  and how many crafts use the item.

Settings and diagnostics
  The Settings button holds everything adjustable. /gl diagnose (or Run diagnostics in Settings) checks
  every game function the addon uses, runs a tiny live search, lists recent errors, and opens a report
  you can copy (Ctrl+C) and send if something misbehaves.

Leveling: "Add route to shopping list" puts every craft of the route on the Shopping List.

Lockboxes  (/gl pl)
  Lists every locked box in your bags with the Lockpicking it needs, then boxes you've unlocked but not
  opened. The big button casts Pick Lock on the next box you can open, then opens unlocked ones.
  A box only counts as unlocked once your Pick Lock has worked on it (or its tooltip clearly shows no lock).
  Click a box in the list to do that one next. Blizzard only lets
  an addon cast from a real click or key press, so it's one click per box; set a key under
  Key Bindings > AddOns ("Pick or open the next lockbox") and just keep pressing it. Opens by itself
  for rogues when a new locked box lands in your bags. Non-rogues can use it to open unlocked boxes.

Disenchant my bags  (/gl de, or the button on Disenchanting)
  Lists the gear in your bags worth more disenchanted than sold (or everything, if you tick that), with
  the material value of each. The big button disenchants the next one: one click or key press per item
  ("Disenchant the next item" under Key Bindings > AddOns). Purple items are only included when ticked.
  Gear in equipment sets is never listed; right-click a row to always keep that item (/gl dekeep resets).
  Opens by itself when new gear to disenchant lands in your bags.

Experience bar  (/gl xp, or Settings > Experience bar)
  Replaces Blizzard's XP bar with one showing percentages. Customize: width, height, position (unlock and
  drag), bar and rested colours (presets or any colour), texture, tick marks every 5/10/20/25%, background,
  border, text size and position, decimals, text only on hover, and the text itself - five presets or your
  own using {pct} {cur} {max} {left} {leftpct} {rest} {restpct} {lvl} {next} {perhour} {ttl}.
  Hovering it shows everything, including XP per hour this session and time to level.
  Hiding Blizzard's bar also hides what shares its spot (such as a tracked reputation); untick to bring it back.

Scanning
  Scan auctions reads the auction house page by page for every item's lowest price, then checks the
  best candidates and your crafting materials in detail - all their listings, your own left out
  (shift-click Scan to check everything). Settings sets how many items get the detailed check.
  Searching in Blizzard's window during a scan restarts its list; nothing partial is saved.

Disenchanting  (/gl disenchant)
  Lists green, blue and purple gear listed for less than the enchanting materials it breaks into.
  Results go by item level, armor and weapons differ, using foreverdb.net's Forever tables (Classic data).
  Each material is valued at the average of its cheapest 15% of listings, so one stray cheap or pricey
  listing doesn't skew it, then the 5% auction cut is taken off. Gear prices are the real per-item
  buyouts; one known only from the browse list counts as a single listing and is marked
  "price not confirmed" until a scan reads its full listings. A single disenchant is random, so values
  are averages; the panel shows the range one disenchant can give. Gear a vendor pays more for is left to
  the Flip Finder. On Forever any Enchanting skill can disenchant any item.

Shopping List
  Pick a craft on Crafting Profit and press "Add to shopping list". The list totals the materials,
  counts what this character (bags and bank) and your other characters on the same faction have,
  and prices the rest. Log in to each character once so its materials are counted, and open the
  bank once so bank counts are available. Alts' materials still have to be mailed to you.
  Auction rows have a Buy button (Buy, then Confirm). At a vendor, one button buys everything the
  list needs from them, after a second click to confirm.

Crafting Profit
  Click a craft to see each material, what you have, the gold needed and how many you can make.
  Recipe colors and "Gives skill-ups" come from your profession window, so open it once.
  Craft works while that profession's window is open.

  Pricing:
  Material cost of one craft (vendor or auction, whichever is cheaper) against the lowest current
  listing of the result, minus the AH cut. Deposits are not subtracted.
  "All recipes" uses a bundled list of Forever recipes. "Known recipes" shows only this character's;
  open each profession window once so the addon can read them (again after learning new ones).
  Until then every craft is assumed to make 1 item, which understates things like ammunition.
  A lowest listing is an asking price, not proof of a sale. Heed the orange warnings.
  Enchants are left out because they make no item to sell.
  Every matching craft is listed. "not listed" means nobody is selling the result; "unknown" cost
  names the material with no price. Visiting trade-goods vendors teaches the addon their prices.
  A material you can make in the same profession (bolts, bars if you tick "I can smelt bars" on the
  leveling tab) is priced as crafted when that is cheaper.
  Scans take longer than before, since materials for promising crafts are checked in detail.

Profession Leveling
  "Update prices" checks only the selected profession's materials (and anything that goes into
  crafted parts) at the auction house. Much quicker than a full scan.
  Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking, Tailoring, Cooking, First Aid.
  Prices each step from your latest scan, compares buying parts with crafting them, and where
  there are alternative finishes (Alchemy, Blacksmithing, Tailoring) picks the cheaper one.
  "Cheapest" means cheapest among these guide routes, not every recipe in the game.
  Not included: training fees, vendor-sold recipes, tools/rod-making skill requirements, and any
  income from selling what you craft. Craft counts are averages; skill-ups are random.
  Vendor prices marked "estimate" are replaced with real ones once you open that vendor.

LEVELING: CHEAPEST NOW OR CLASSIC GUIDE (2.14)
  The choice at the top of the Leveling page is a switch: both options always show, and a gold knob sits on
  the one in use. Click either side to pick it.

THE TABS (2.14)
  Eight tabs across the top, each holding its pages as sub-tabs under it (a tab remembers the page you
  were on):
    Home | Auctions: Flips, Sell, Disenchant, Trade board | Crafting: Crafting profit, Shopping list,
    Cooldowns, Merchant's Favor | Professions: Leveling, Fishing | Ledger | Gear: Best in slot, Talents |
    World: Dungeons, Attunements, Library Books, Undermine Reals | Alts
  The window is 30 pixels taller for the sub-tab row; it still shrinks itself to fit small screens.

PROFESSION EXTRAS (2.14)  -  switches in Helpers > Professions & more
  Card under the profession window: the recipe you pick, its skill-up colour, what it costs to make, sells for
    and earns, the materials you're short on (and how many your bank and alts hold), who on your account knows
    it, and Track (Shift: 10 crafts).
  Item tracker: a small window counting what you collect ("Copper Ore 12 / 20") with a bar, - / + (Shift: 10)
    and a message when a goal is reached. Alt + left-click any item to track it, "Track" on the Shopping List,
    or /gl track 20 Copper Ore. At the auction house, click a line to search for it; right-click stops it.
  Cooldowns (Crafting > Cooldowns, /gl cd): transmutes, Mooncloth and the like on every character, with a line
    in chat when one is ready. Noted when that character's profession window shows it.
  Trade board (Auctions > Trade board, /gl trade): WTS and WTB posts from Trade chat, the same post again on one
    line, the auction price of the item it links, and who of yours can make it. Click to whisper, Shift-click
    to link, right-click to hide that player for an hour. When someone wants something you can craft, a line
    in chat says so.
  Fishing: hold a fishing pole and a bar opens with Cast, the best lure in your bags, your skill and this
    session's catch, its worth and gold per hour. Every catch is noted by zone (Professions > Fishing). "Louder
    splashes" turns sound effects up and music down while you fish, and back after.
  (The bank pop-up that moved items in and out of the bank was removed in 2.53.1.)

MAP, DUNGEONS, ATTUNEMENTS (2.14)  -  World > Dungeons / Attunements, /gl dungeons, /gl attune
  World map: flight masters (red: one you haven't learned; click for the arrow), dungeon and raid entrances
    (click for the dungeon's page), Library Books you still need, guild members who also use Gilded Ledger
    (in class colours; Helpers > "Share my spot with my guild's map" turns it off both ways), and the zone's
    level range in the corner. Each part has a switch in Helpers.
  Dungeons (World > Dungeons): the list is sorted by level, lowest first, under level headings (Level 10-19,
    20-29 ...), with raids among them tagged "raid", each coloured by how hard it is at your level (Around my
    level / All / Raids). Pick one for where its entrance is (with an arrow), whether you're saved, and three views:
    Bosses: the bosses on the left; the one you pick shows its 3D model (a skull until the game has the creature's
      model, which usually means you've seen it), its title, level, health, the quests that want it dead (done or
      not), and its loot below (best first, auction prices, Shift-click to link, Ctrl-click to try on).
    Trash: everything else that lives there, with its level, whether it's elite, about how many there are, and any
      loot worth noting (hover for the full list and its health).
    Quests: the dungeon's quests with an arrow to whoever gives them.
    A boss is a creature marked "boss", or one whose own loot drops from it alone: two pieces, or one piece and
    it's a rare, spawns only once, or a quest wants it killed. Most dungeon bosses aren't marked "boss" in
    Questie's database, so this is how they're told apart from the trash.
  Attunements: each raid attunement chain, how far along you are, and the next quest with an arrow to who
    gives it.
  All of it is read from Questie's database in the game (zone levels from its quests' levels), so new
  WoW Forever zones and dungeons show up as Questie adds them.

LIBRARY BOOKS, UNDERMINE REALS, MERCHANT'S FAVOR (2.14)  -  World > Library Books and Undermine Reals, Crafting > Merchant's Favor; or /gl books, /gl reals, /gl favor
  Library Books: every book the librarian takes, where it lies, and whether you've turned it in, have it in
    your bags or still need it; Go points the arrow there. "Tell me when one is nearby" puts a line in chat
    when you pass within about 120 yards of a book you still need. The books, the librarian and the places
    come from Questie's database, so Questie is needed.
  Undermine Reals: how many you have and got today, which bosses give them (each boss you loot one from is
    noted, and whether it gave yours today), and what Pix Xizzix sells for them (open his window once).
  Merchant's Favor: your Favor, the crates you've had with the bundles each one takes (read from the crates
    in your bags) and the Favor each brings (noted when you hand one in), what the quartermasters sell for
    Favor (open their windows once), and the cheapest way to a Favor target with today's auction prices,
    with a shopping list to send to Auctionator or TSM. It learns as you play: plan once a crate's Favor
    and bundles are known.

TALENTS (2.14)  -  Gear > Talents, or /gl talents
  Plan any class's 51 points: left-click adds a point, right-click takes one away; the talent rules (5 points
  per row, arrows) are kept. The top line shows the points per tree and the level the plan needs; "Next
  points" lists what to learn from your level on, in the order you clicked them.
  Import a build link from talentsforever.com or wowforevertalents.com (or a Gilded Ledger string); Export
  gives your own string. "My talents" starts the plan from what you have; "Learn" learns the planned points
  you have free right now, in order (if the client lets addons do that; otherwise use the plan as a guide).
  The trees are read from the game itself (WoW Forever's talent system), so new patches show up by themselves.

HELPERS (2.14)  -  /gl helpers, or Settings > Helpers
  Everyday chores, each with its own switch. Most start off so they don't fight other addons that do the
  same. Hold Shift to pause the automations for a moment.
  Merchants and loot: loot everything at once; repair (with guild funds when allowed); sell grey items and
    your own junk list (Alt + right-click an item in your bags; /gl junk lists it); restock (keep 20 of an
    item: shift-click it into the restock box); a loot feed of items, money and skill-ups beside your
    character; help when your bags are full (names the cheapest thing, with a button to throw it away);
    free slots on the bag button.
  Quests and NPCs: accept and turn in quests (never grey or repeatable ones, never when you pick a reward,
    never quests that take battleground marks; optionally only while holding Shift); straight to the
    flight map; skip the talk at vendors, bankers, trainers and other services; a gold coin on the quest
    reward that sells for most; XP waiting in finished quests on the experience bar.
  Social: accept group invites, invite on a whispered keyword, decline duels (each from friends and guild,
    friends, guild or anyone); a /thank to players outside your group who give you a long buff.
  Warnings: durability warning; hide the red error messages (full bags and the like still show); buff
    reminder (your buffs from a list: a card when one runs low, click it to cast again); further camera zoom.
  Tooltips: who drops an item (Questie), which of your characters know or could learn a recipe, a unit's
    target, the tooltip at the mouse, no "appearance not collected" line, the skill a node needs.
  Screen and map: arrow keys for chat history, a copy button on chat windows, movable Blizzard windows,
    class colours on health bars, the map fades while you move, flight paths you haven't learned named as
    you enter their zone (/gl fp points the arrow at the nearest one), a minimap button collector, quest
    marks on nameplates (a sword on mobs to kill, a bag on mobs that drop what you need, with progress).

SMARTER LEVELING, EXPORTS AND CRAFTING HELPERS (2.13)
  The cheapest leveling plan now looks at the whole way at once instead of one point at a time. A
  recipe with a trainer fee or a recipe to buy is chosen only when it saves more over the points it
  covers than it costs to learn, and the fee is counted once.
  Bad luck: skill-ups are random, so the average craft count falls short about half the time. Each
  step now shows a range, "12-15": about 12 crafts, and 15 covers bad luck 9 times in 10. The extra
  goes to yellow and green steps, never to sure orange ones. Materials are bought for the higher
  number; Settings > Crafting and gathering turns that off.
  Right-click a step on the journey to leave that recipe out of the plan (you can't get it, you don't
  want to make it). "N left out" at the top right brings them back (/gl unskip for every profession).
  Recipes with a cooldown (transmutes, Mooncloth) are never planned.
  A vendor seen with only a few in stock (two or three Kingsblood) isn't planned from any more,
  unless another vendor sells it without a limit.
  Auctionator: its prices are used like TSM's when your own scan is old or missing (Settings >
  Auction prices from). The leveling shopping list and the Shopping List page get a button that makes
  an Auctionator shopping list of what to buy, or, with TSM, a search to paste into TSM's Browse tab.
  Crafting several in a row: "12 left - 0:36" above your cast bar.
  Herb and ore nodes: their tooltip in the world shows the skill they need and yours, coloured like the
  profession window.
  /gl cpu lists the events and background jobs that took Gilded Ledger's time since login (/gl cpu
  reset starts again), so a stutter can be traced.

FLIGHTS, ALTS AND STEADINESS (2.12)
  Flight timer: while you fly, a small bar shows where you're going, the time left and how far
  along you are (drag it to move it). Each route's time is learned from your own flights; routes
  you haven't flown are estimated from your pace ("~"). The flight map's tooltips show the time to
  each destination. Settings > Travel and gear hunts turns it off.
  Characters with the same first name (WoW Forever's "Name Surname" characters) are now kept apart:
  each character is remembered by its own ID, with its full name. What earlier versions saved moves
  over by itself the first time each character logs in. (Two such characters that earlier versions
  already merged stay merged in that one entry.)
  A part of Gilded Ledger that fails on an event (the Forever client can hand out values in combat
  that can't be read) no longer stops the rest: the error is noted for /gl diagnose and shown once.
  Owning a worn item is now checked on the client's gear slots when the old function is missing.
  Gilded Ledger is also in the game's AddOns menu by the minimap, and on broker bars (Titan Panel,
  Bazooka, ChocolateBar) when one is installed.

GATHERING AND MISSING RECIPES (2.11)
  The Leveling page now has Mining, Herbalism and Skinning too.
    The node ladder: every node by the skill it needs, coloured as the game colours it at your skill
    (orange, yellow, green, grey) with your chance of a point. Needs start from the game's usual
    numbers (marked ~) and are replaced by what your own game says: mouse over a node you can't
    gather yet, or try to, and its "Requires Mining 160" is remembered.
    Where to farm now: the zones where gathering gives you points right now, best first, from the
    nodes you've gathered (every one is remembered, spot and zone) and, with Questie installed,
    every spawn it knows. Go on a zone, or "Arrow to the nearest useful node", points the arrow at
    the nearest node that still gives you skill-ups, and picks the next nearest as you move.
    Skinning: what level of creature gives you points at your skill, and the zones you've skinned in.
  This session: the points you've gained in each profession, how many an hour, and for gathering
  what you've picked up and what it's worth an hour.
  Missing recipes (a button on the Leveling page for each crafting profession): every recipe you
  haven't learned, the skill it needs (green when you can learn it now) and where to get it - a
  trainer you've visited (with its fee), the vendors that sell its recipe item or the creatures that
  drop it (from Questie), or the auction house. Go points the arrow at the nearest one. Tick "Only
  ones I can learn now" to hide the rest.

AUCTION HOUSE OPENING (2.10.2)
  Opening the auction house no longer freezes the game. Blizzard's window asks for item names in a
  burst of hundreds of messages as it opens, and Gilded Ledger used to look through its whole
  flip list for every one of them (seconds of work on a busy server). Names are now noted and
  patched in one go half a second later. The automatic full scan waits 4 seconds after opening.
  If you still get a short freeze every 15 minutes or so when opening, that's Blizzard sending the
  full auction list; untick "Start a full scan when I open the auction house" in Settings to stop it.

CHEAPEST LEVELING (2.10)
  The Leveling page no longer follows one fixed guide. In "Cheapest now" mode (the button at the
  top; click it for the classic guide) every skill point is priced from today's auction house, TSM,
  vendors and your bags, and the recipe that costs least per skill-up wins:
    cost of one craft (materials the cheapest way, crafting parts when cheaper)
    less what a vendor pays for the result (untick "Vendor what I make" to leave that out)
    divided by the chance of a skill-up at that skill (orange 100%, falling through yellow and green).
  Consecutive points with the same winner become one step; it only switches recipe when another
  is more than 10% cheaper, so you aren't swapping every point. Recipes with under a 20% chance are
  only used when nothing better exists.
  The plan is worked out again whenever prices change (a scan, Update prices, TSM every minute),
  your bags change, or your skill goes up, and it follows your skill as you craft. When the cheapest
  recipe changes while you level, a line in chat says what to switch to (/gl tips turns that off).
  Which recipes: ones you know, ones a trainer you've visited offers (its training fee is counted),
  the ones the classic guide uses, and (2.10.1) WoW Forever's recipe-item recipes whenever the
  recipe itself can be bought right now (auction house, TSM price, a vendor you've visited) or is in
  your bags. The recipe's price is counted once, in the step that first uses it, and Update prices
  checks recipe items too. Enchants that make no item are included as well.
  Where a recipe turns yellow, green and grey isn't in the game's data, so it starts as an estimate
  from the skill it's learned at (marked "estimated"). Every time you open your profession window,
  the colours the game shows at your skill are noted, so the plan gets sharper the more you play.
  Open the window and visit your trainer once each rank for the best results.

TRAINERS (2.9.2)
  Finds the nearest trainer who can teach your next rank (Apprentice, Journeyman, Expert, Artisan)
  and sends the arrow and a map pin there. Open it with "Find a trainer" on the Leveling page,
  "Route to trainer" in the warning when your rank will stop you, "Trainer" next to a capped
  profession on Home, or /gl trainer [profession] (gathering professions too).
  The finder lists up to six trainers on your side, nearest first, with the level and skill the rank
  needs. Click Go to head to one. Right-click the arrow to stop; the trip ends when you open that
  trainer.
  How it knows: trainers come from Questie's database (when installed), by their title. Any
  trainer teaches Apprentice and Journeyman. For Expert and Artisan, a trainer whose title names the
  rank (like "Artisan Alchemist") is listed first. A plain "<Alchemy Trainer>" is marked "may not
  teach this rank". Every trainer whose window you open is remembered with the ranks it offered,
  so after one visit it is certain. Without Questie, only trainers you've visited are known.
  Titles are matched in English, so other client languages need visits.

THE LEDGER BOOK (2.9.1)
  Gilded Ledger now looks like a merchant's account book: a leather cover with a stitched edge and
  brass corner caps, a ribbed spine down the left, a red wax seal stamped with scales, and index tabs
  across the top for each page. Every theme, holidays included, draws the book in its own leather,
  metal and wax. The window shrinks itself on small screens. Professions for Crafting Profit and
  Leveling are a row of icons above the page, with your skill under each.
  Home: the front page of your book. Who you are with experience and rest; your balance and how it
  moved this week, with a bead for each of the last 14 days; this week's book (bought, sold, net
  trade, bag space, durability, rest) on ruled lines; "Gold to be made right now", the best flips,
  crafts you know and disenchants, each opening its page when clicked; and your professions, with
  a "Level it" button for those that have a leveling route.
  Alts: an account table, one line per character: gold, crafting materials held (and their worth),
  rest (estimated for the others), free bag space, professions and when you last saw them. Click a
  column heading to sort by it; the foot of the table totals your account. The x forgets a
  character (click twice).
  Leveling: your journey down the left, every step on one line with the trainer ranks as chapter
  breaks and the step you're on marked; click a step to see its receipt on the right: the materials
  it needs, how many you have and what they cost, this step's total and the rest of the way, where
  the recipe comes from and whether you know it, and a stamped warning when your trainer rank will
  stop you. Shopping list shows everything to buy for the whole route.

SMOOTH PLAY (2.8.1)
  All background work (reading scans, finding flips, crafting profit, disenchanting, Best in Slot)
  shares one small time budget per frame instead of each job taking its own. Settings > Background
  work: Smooth (2 ms a frame), Balanced (4 ms, default), Fast (10 ms). In combat it drops to 1 ms,
  and it halves when your frame rate is under 30.
  Item details are requested gently (Smooth 40 a second, Balanced 80, Fast 400) and not at all in
  combat. While a scan runs, the flip list redraws at most every 20 seconds.

TSM PRICES (2.8)
  With TradeSkillMaster installed, Gilded Ledger reads TSM's prices, which TSM keeps up to date by
  itself. Settings > Auction prices from:
    Auto (default): your own scan of an item when it's under 30 minutes old, TSM's Min Buyout
      otherwise (its market value if it has no Min Buyout), your older scan if TSM has nothing.
    TSM: TSM's price whenever it has one.   My scans: never TSM.
  Used for material costs, crafted goods' sale prices, disenchanting materials, Best in Slot
  auction gear, your bags' worth on the Sell page, and items you have never scanned.
  TSM's VendorBuy gives exact vendor costs before you visit the vendor, and VendorSell gives what
  vendors pay before the game has sent the item. Flips use TSM's market value as the usual price
  when your own price history is thin. Open pages refresh with TSM's newest prices every minute.
  Crafts priced from TSM say "TSM price". /gl diagnose shows TSM's price for Linen Cloth.

AUCTION HOUSE REQUESTS (2.6)
  Every search Gilded Ledger makes (scans, the Buy and Sell panels, checking your auctions,
  /gl diagnose, the full scan) goes through one queue. One request is out at a time, the most
  urgent first (buying and selling, then your auctions, then scans), and only when the auction
  house's throttle allows it. A request with no answer is retried after 1 s and 3 s, then given up
  with a message; one the server drops is simply sent again. Searches pause while a purchase,
  post or cancel goes through, and wait a second after Blizzard's window or another addon searches.
  Purchases, posts and cancels themselves are never queued: they happen on your click.
  /gl diagnose shows how many requests were sent, retried, dropped and given up.

ONEFORALL'S DATA, PART TWO (2.20)  -  more of the Data\ folder, see CREDITS.txt
  Dungeon maps (World > Dungeons > Map): the rooms from the game's own minimap pictures, the way through (gold, side ways
    grey), numbered bosses (click one for its loot), the entrance, quest givers and rares. Instances in parts (Scarlet
    Monastery, Dire Maul, Blackrock Spire, Stratholme) get a button per part. Trash and bosses show which wing they're in.
    Not every dungeon has a map: Blackfathom Deeps, The Drowned City, Blackmaw Hold, Alcaz Prison, Shaper's Terrace and
    Krol'dok Stronghold were left out (their map data isn't free to share).
  Dungeon quests: "needs a quest first" when a quest has a step before it; the tooltip lists the steps and where to pick
    them up, and Go points to the first one you still need.
  Gear: the values are now Geared Forever's stat weights per talent spec (Arms, Fury, Protection ...), for your level.
    Best in slot picks your spec from your talents until you choose one. Upgrade tooltips count item set bonuses
    ("set bonus at 2"). Search finds any piece of gear by name: hover for the item, click for where it comes from.
  Enchants (Gear > Enchants, /gl enchants): for every slot, the best enchant, armor kit, scope, spur, arcanum or
    shoulder enchant for your spec, what's on it now, how much better, and how to get it. Up next: "slots you can
    enchant yourself".
  Hunter pets (Gear > Hunter pets, /gl pets): every family with its diet, abilities and stats, and where to tame each
    (Go); every ability with its ranks, which you know, and the beasts that teach them; the nearest pet trainer.
    Up next for hunters: "pet ability ranks to learn".
  Leveling: every recipe a trainer teaches is planned with its fee; recipes with an hour-long cooldown, recipes for a
    specialization you don't have and reputation recipes you can't buy yet are left out; vendor prices come from the
    client, and reagents every vendor has only a few of aren't planned from a vendor. The rank breaks say what training
    costs ("Expert at 125 - book: Expert Cookbook").
  Gathering: the leveling guide's zones and notes for your skill (Leveling > gathering view), smelting included; the
    Fishing page shows where to fish next and what to cook along.
  Merchant's Favor: every Waylaid Crate is known (the reported Favor, "~"), with its cheapest bundle at today's prices.
  Flights: the time of a route you haven't flown comes from its real length; your own flights tune the pace.
  World map: boat docks, zeppelin towers, airships and the tram with where they go and when the next one leaves; flight
    masters without Questie; and "Show unexplored areas" (Helpers, off at first).

ONEFORALL'S DATA (2.19)  -  the Data\ folder, see CREDITS.txt
  Boats (World > Boats, /gl boats): every boat, zeppelin, airship and the Deeprun Tram with when it leaves or arrives,
    worked out from the server's clock (no need to have seen one), the ones from where you are first. Updates live.
  Training (Gear > Training, /gl training): the spells and ranks your class trainer has for you now and at the next
    levels (quest-taught ones marked), the weapon skills you can still learn with Go to the nearest weapon master, and for
    warlocks the demon grimoires you lack with Go to a seller. Up next on Home: "12 spells to train".
  World map: zone exits (click one to open that map) and Skyborne spots (Ley Lines / Elemental Convergences), each with
    a switch in Helpers; the zone's level range now from the known list (new Forever zones included).
  Leveling: recipes that need a campsite station (Iron Oven, Sewing Machine) aren't planned, and a step whose recipe
    needs a tool you don't carry says so ("needs Blacksmith Hammer").
  Tooltips: "Get it" on crafting reagents - the nearest vendor on your side, or the mobs, nodes, waters it comes from.
    In the Shopping List, clicking a vendor item points the arrow at the nearest vendor that sells it.
  Trainers: the profession trainer finder also knows the new Forever trainers, and works without Questie.
  Attunements and quest chains: the Onyxia attunement step by step for your side (where to pick up each quest, the
    objective, Go to the next step, or to where the objective is done once it's in your log), and special quest chains
    (class and event chains).
  Dungeons: quests that close for good once you do another are marked "missable", with which one in the tooltip.
  Undermine Reals: every reward Pix sells, with a starting price (~) until you open his window.
  Leftover quest items work without Questie too. Search finds smelting recipes.

MORE FROM ONEFORALL (2.18)  -  ported from OneForAll's code (GPL-3), see CREDITS.txt
  Your whole account: every character's bags and bank (the bank is read when you open it), gear and reputations are
    kept. Item tooltips show who owns how many ("Owned (52): Flint 12, Mule 40 (bank 8)"); the search box finds an item
    on any character; hovering a character on the Alts page shows its reputations and average item level.
  Guild attunements: guild members with Gilded Ledger share how far along each attunement they are; World >
    Attunements shows "Guild: 3 attuned, 2 on the way" and, on hover, where each of them is.
  Undermine Reals on the boss card: whether a boss gives one a day (learned from your loot; a level 55+ dungeon boss
    "probably" does) and whether you got it today.
  Merchant's Favor: your first crate ever brings the Shipping Label's 50 Favor more (counted in Cheapest way), and a
    "Performance Bonus (+15%)" box for the Legacy bonus.
  Helpers > Professions & more, new: who on my account owns an item, short green stats ("+1% Hit"), leftover quest
    items (all their quests done: marked in the tooltip, /gl leftovers, Up next), ammo on the quiver slot counts all of
    it, compare items only with Shift, quest loot sparkles, resize Blizzard windows (Ctrl + right-drag), chat font size.
  Move windows now also grabs the title bars of newer windows and keeps them where you put them when the game lines
    its windows up again.

ONE ADDON, ONE PLACE (2.17)
  Search everything: the box at the top right of every page (or /gl find <words>) finds pages, crafts, dungeons and
    raids, bosses, the talents of every class, Merchant's Favor recipes, camp objects and Library Books. Click one, or
    press Enter for the first, and it opens on the right page (a boss opens its dungeon with the boss picked).
  Home: "Gold right now" (the best flips, crafts and disenchants) and a new "Up next": what is worth doing now, from
    every part of the addon - a repair, talent points from your plan you can learn, full bags, Library Books to hand
    in, profession cooldowns that are ready, a flight path in this zone you haven't learned, Favor recipes you can
    afford, the dungeon for your level, the next attunement step, Undermine Reals to spend. Click one to go there.
  Upgrades in item tooltips: gear you can wear shows "Upgrade +12% for Damage" (or a downgrade) against what you wear,
    scored for the role you picked on Gear > Best in slot (remembered now). Rings and trinkets are compared with the
    weaker one you wear. Helpers > Tooltips > "Upgrade or not, for your role".
  Flight bar: a Land button stops at the next flight master on the way (the game's own Request Stop).
  Window size: Settings > "Window size" or /gl scale 60-140.

WOW FOREVER REFERENCE DATA (2.16)  -  from OneForAll (GPL-3), see CREDITS.txt
  Talents: every class's trees come from a reference layout (TalentData.lua), so every class can be planned even
    before the game shows its trees, rows and columns are exact, and talentsforever.com / wowforevertalents.com links
    land on the right talents. The game's own talents are matched to it by spell ID, so Learn and "My talents" work
    once your talents have loaded; a plan made before that carries over.
  Dungeons: every WoW Forever dungeon and raid is listed, also the new ones Questie doesn't have yet (Hall of Thanes,
    Krol'dok Stronghold, Alcaz Prison, Barrow Deeps, Hyjal Summit ...), with the recommended level, the raid size, the
    entrance (with the arrow and a map pin) and "new in WoW Forever". Without Questie the list still works; bosses,
    loot and quests still come from Questie.
  Merchant's Favor: "What Favor buys" lists every Favor recipe of every profession (pick one with the button) with
    the skill it needs and its Favor cost; prices you see at a quartermaster replace the listed ones. Quartermaster
    and Hand in crates put the arrow on your faction's NPC at the trade hub. Crates you haven't handed in yet use the
    reported Favor for their kind (shown with ~), so Cheapest way works from the first crate.
  Library Books: the librarian's three reward tiers and their items, with how close you are to each.
  Camping (Professions > Camping, /gl camp): what each profession can build for a campsite, the skill it needs,
    what it does and what it takes; the ones your skill reaches are bright.

LICENSE AND CREDITS (2.15)
  Gilded Ledger is free software: GPL-3.0-or-later, Copyright (C) 2026 Flint (full text in LICENSE.txt).
  You may share and change it; anything built from it must stay under the GPL with its source available.
  CREDITS.txt names every source: the files included in the addon (ProfessionData.lua by Pimptasty, MIT;
  the recipe list from bparish628's wow-profession-journal, MIT; leveling routes from Wowhead's Forever guides
  and gamertagmythras.com), the addons it reads in the game (Questie, TradeSkillMaster, Auctionator, TomTom),
  and the addons whose ideas it follows (OneForAll by Smoergi; Mastercraft by Shadowblade, ideas only).

KNOWN LIMITS
  - Not yet run inside the real game; it was tested against a simulated one.
  - Skill auto-detect and /gl check assume an English client.
  - Some Forever builds failed to reload saved addon data after a restart. If your scan history
    or settings vanish, that is the likely cause.


ONEFORALL'S DATA, PART THREE (2.21)  -  more of the Data\ folder, see CREDITS.txt
  Keys and attunements: every dungeon and raid key now has its quest chain on World > Attunements. Owning the key
    marks the whole chain done; keys shared by several wings are listed once ("Crescent Key (Dire Maul: North, West)").
    The dungeon card has a Key button that jumps there.
  Dungeon card: faint loading-screen art, boss creature type, "You killed it 2 days ago" (from ENCOUNTER_END),
    boss abilities with icons, and drop chances measured on Forever next to each loot row.
  Dungeon maps: numbered marks where the data has them (the Sunken Temple statue order).
  Class quests (Training page): your class's quest chains, which one is next and who gives it, plus an agenda entry.
    Warlocks switch between Grimoires and Class quests.
  BiS lists: item tooltips say which spec lists the item as best in slot (Helpers > "BiS lists in item tooltips"),
    and the Enchants page shows the enchant the guides pick for your spec.
  Armory (Gear > Armory, /gl armory): item sets with their pieces and bonuses; every reputation's quartermaster
    goods with the standing each needs; and cheap BoE upgrades ranked by upgrade per gold at today's prices.
  Not used from this batch: Disenchant (Gilded Ledger has its own outcome tables), DungeonAnchors and DungeonEdge
    (they only serve OneForAll's camera-based locator), AttunementGraph (chains here are plain lists).
    DungeonMapExtras loads as DungeonMapsExtras without its floor data and room mask (map-author rights and
    OneForAll-only art); DungeonLoadscreens without OneForAll's own art paths.

2.21.1
  Bags-full helper: never offers profession tools - mining picks, blacksmith hammers, skinning knives, runed rods,
    spanners, the Philosopher's Stone, fishing poles, Flint and Tinder, Thieves' Tools and the like.

2.22.0  -  a faster Best in slot page
  Questie's gear is read in the background 20 seconds after login (out of combat), not when you first open the page.
  The lists are ranked ahead of time - once that read is done, on level up and after you change gear - so the page
    opens with them ready.
  While you're looking at the page, its work gets a bigger slice of each frame (Smooth 8 ms, Balanced 12, Fast 20;
    the normal small one in combat) and goes first.
  Only items that could make a top 15 are asked for from the server (about 200 instead of 2,000+); the rest are
    ranked by Questie's item level until they climb up. Far less server traffic, and the lists settle much sooner.
  Clicking slots while items are still arriving just redraws; the re-rank waits up to 2 seconds. Changing level,
    role or filters clears the old rows at once instead of showing stale ones.
  Each item's type and slot is looked up once per session instead of on every ranking.


2.23.0  -  Best in slot follows you around
  Ways to get gear fit your character: quest rewards for another race or class (and the other faction's race-only
    quests) are dropped, and so are drops from creatures friendly to your side (guards and the like).
  Character sheet: a green arrow on each slot with an upgrade for your level and role. Its tooltip names the best
    one, its gain and where it comes from; Alt-click the slot for the whole list, as before.
  Creature and vendor tooltips: "Your upgrades here" - what this one drops or sells that beats what you wear, with
    the slot, the gain and the dungeon drop chance where it is known.
  Upgrade in your bags: when loot, a quest reward or a purchase beats what you wear, a card with an Equip button
    (rings and trinkets replace the weaker one). What you log in with doesn't count.
  Best in slot page: each slot button shows its upgrade's gain (+12%, "new" for an empty slot, "worn" when you
    already have the best); rows mark items already in your bags and show the drop chance of dungeon bosses.
  All three can be switched off under Helpers > Professions & more > Gear upgrades. They use the ranking for your
    own level (not a level typed into the page), refreshed as before: after login, on level up, after gear changes.
  Ideas from GearQuest Forever by Henrik8210. Its files carry no license, so none of its code or data is in here;
    all of this is Gilded Ledger's own, built on the Questie data the page already uses.

2.23.1  -  auction scans without the lag
  Page-by-page scan: the client hands back the whole list so far after every page, and Gilded Ledger read all of
    it each time, so every page took longer than the last (on 15,000 items, close to 200 stutters, the worst over
    100 ms). Now only the new rows are read; the same scan holds the game up for more than a frame about once.
  Ranking what to check in detail no longer stops the game: big sorts (GL.Sort), the cheapest-price index and
    the profit check now pause between pieces like the rest of the background work.
  A scan finishing no longer starts the deal, disenchant and other lists all in the same frame; they take turns.
  Settings > Full list scan: the full list is fastest, but the game itself stops for a few seconds while the
    server's answer arrives - Gilded Ledger can't change that. Untick it to always scan page by page (slower,
    smooth). /gl cpu shows where Gilded Ledger's time went if something still stutters.

2.23.2  -  clicks land where you click
  Tick boxes in Settings, Helpers and elsewhere only answer clicks on the box and its label. Their click area used
    to run far past the label - in Settings over the setting beside it ("Alert me about big deals" reached over
    "Full list scan"), so a click on one changed the other.
  Helpers: the choice buttons and number boxes beside a tick sit above it, so a click on them is theirs.

2.24.0  -  page by page only, and a faster deal list
  Scans are page by page only. The auction house's "full list" (ReplicateItems) is gone: it froze the game for
    seconds while it arrived. The Settings option for it is gone too, and a full list another addon asks for is
    no longer read along. Shift-click Scan auctions still checks every item in detail.
  The deal list fills much sooner after a scan: items that can't be a deal (no full listings and not under their
    vendor price - most of a scan) skip the price history and TSM lookups. In a test with 15,000 items the list
    was ready in 4 frames instead of 49.
  The list is worked out the moment the scan ends, with the bigger per-frame share while you have the Auctions,
    Home or Disenchant page open. A run started on older prices is restarted instead of finishing and running again.

2.24.1  -  names and pictures that show up the first time
  "Item 12345" only when nothing knows the item: while the game is still loading one, its name comes from the
    game's quick name lookup, Gilded Ledger's own lists or Questie's database.
  Items something on screen is waiting for are asked for at once instead of queueing behind a scan's thousands,
    and asked again if no answer came within a few seconds or the server had nothing the first time (it used to
    ask only once, so a lost answer left the name missing until you reloaded).
  Every page redraws half a second after its items arrive (deal lists after 3 seconds), instead of waiting for
    the next click; the Armory does this for all its lists, not only cheap upgrades.
  Dungeons: a boss the game hadn't seen yet showed a skull for good; now it keeps trying for a few seconds and
    shows the model as soon as it arrives.
  Deal lists: items finishing loading no longer restart a list that's being worked out, so a stream of them
    can't keep it from finishing.

2.24.2
  /gl cpu opens its report in a window, selected so Ctrl+C copies it (it used to print to chat). It now also
    says the addon and game version, the background-work setting, the frame rate, what the scanner is doing,
    how many items are priced and how many item loads are pending. Escape closes it.
  2.24.2 fix: the game version in that report showed "?" (only the first of GetBuildInfo's values was kept).

2.24.3  -  big auction houses (30,000+ items)
  From a /gl cpu report on a 31,847-item auction house: events were cheap, but background jobs now and then held
    a frame for 12-31 ms.
  Listing every auction item (for prices, deals, disenchanting, gear and the scan's ranking) now pauses every 500
    items (GL.ListOf) instead of walking 30,000 at once; in a test the scan's ranking went from 11 ms to 5 ms at worst.
  Old price history is tidied once a day instead of after every scan; the scan's ranking reuses the item list
    the pages already built.
  The bigger share for the page you're watching is capped at half a frame (about 6 ms at 85 fps, instead of 12),
    so the list still fills quickly without the game stuttering.
  Best in slot during a scan: new prices re-rank the gear page at most every 30 seconds (and fully once the scan
    ends) instead of with every batch of prices; the per-slot sorting pauses too.
  Dungeon index: its sorting steps pause as well.

2.24.4  -  "Checking prices" no longer takes an hour
  After reading the pages, a scan checks some items in detail (every listing, one search each, about a second
    apiece). Every possible deal used to get checked - on a 30,000-item auction house over 5,000 of them, well
    over an hour. Now the deals compete: the biggest profit first, up to "Items checked in detail" in Settings
    (200 by default, a few minutes). Shift-click Scan auctions still checks everything.
  Materials checked every scan are only those of professions your characters have (any character Gilded Ledger
    has seen), not every profession's leveling route.

2.24.5
  The deal list during a scan: new prices and thousands of items finishing loading kept it being worked out
    again and again (3.7 s of a 2-minute scan on 32,000 items). Now at most every 20 seconds while scanning,
    every 8 when only items arrived, and at once when the scan ends.
  /gl cpu has a "Longest pauses" part: for each background job, its longest single slice and where it ran
    (from the pause before it to the pause that ended it), so a stall in the real game can be pinned to a line.

2.24.6
  From the "Longest pauses" in a real /gl cpu report:
    scanqueue, 11 ms inside one recipe (Profit.lua:321): working out one craft's chain of materials, each with
      a price lookup (TSM's too), now pauses between materials.
    world, 11 ms at the end of building the dungeon index: matching dungeons against the reference list pauses too.

2.24.7  -  "Checking prices" only checks what it needs to
  Each detailed check is one auction house search, about a second each, so they're now skipped when they can't
    tell anything new:
    an item with a single listing - its price and amount are already in the page it came from;
    an item whose lowest price and amount are the same as at its last check (within 3 hours) - that check's
      listings are kept. On a second scan soon after the first, most items need no search at all.
  Shift-click Scan auctions still checks every item with more than one listing again.
  The status says roughly how long the checks have left ("Checking prices 40 / 200 - about 3 min left").
  An answer the server files under a different item level is still taken as the item's answer (the scan could
    otherwise wait on it for good).

2.24.8  -  bags-full card
  The card when your bags are full shows the item's icon (hover for its tooltip, shift-click to link it), its
    amount and what it's worth, and arrows to go through the next-cheapest things you could lose (up to 10;
    the mouse wheel over the card does the same). Throwing away still takes two clicks, and picking another item
    resets that. The card can be dragged, and stays while the mouse is over it.

2.24.9
  Bags-full card: "Throw it away" with a corpse or chest still open loots what didn't fit as soon as the freed
    slot shows up in your bags. If they fill again, the card comes back for the next thing to lose.

2.24.10  -  lockbox and disenchant buttons that don't get stuck
  A box your Pick Lock just worked on counts as unlocked straight away, even while its tooltip still says
    "Locked" for a moment (the button used to cast Pick Lock on it again and stop there).
  A box or item the game refuses twice (an error or a failed cast right after your click) is skipped and marked
    "couldn't - skipped", so the button moves on. Clicking too early ("Another action is in progress"),
    cooldowns, full bags and the like don't count. Closing and reopening the window tries skipped ones again.
  Both windows look again a moment after each cast, when loot closes and when an item unlocks, instead of
    waiting for the next bag change.

2.24.11
  Lockbox and disenchant windows move and close in combat. Their big button casts through Blizzard's secure
    system, and a window holding such a button gets locked in combat; the button now sits over the window
    instead of inside it, steps aside when combat starts (it can't cast in combat anyway) and comes back after.
    /gl pl and /gl de open them in combat too.

2.24.12
  Best in slot: listing the auction house's gear pauses after every item (it paused every 50, and in the game
    those 50, with their auction and TSM prices, took 17 ms). The cheapest-price list pauses every 20 instead of 100.

2.25.0  -  gold coming in the mail
  Auction sales whose gold is still on its way (the auction house mails it about an hour after the sale), and
    gold sitting in your mailbox, per character:
    Home, under your balance: "Mail: 131g on its way, 45g 20s in mailbox".
    The minimap button's tooltip, and the Auctions > Sell page under your auctions: the same with how many sales
      and when the next one arrives ("next in ~25 min").
  Sales are noticed at the auction house (your sold auctions) and anywhere else from the "A buyer has been
    found for your auction of ..." message, priced from your auctions as last seen (one posted some other way
    is counted, its amount shows once it reaches the mailbox). After the 5% cut.
  The mailbox amount is what was in it when you last opened it, plus sales delivered since; it updates as you
    take the gold.

2.26.0  -  gathering on the minimap, and fuller leveling guides
  Minimap: ore and herbs of the gathering professions you have, only nodes your skill can gather (spots from what
    you've gathered and Questie's spawn data). Nodes that still give skill-ups pulse; the nearest has a turning
    glow. Hover a pin for what it needs and its skill-up chance; click it for the arrow. Works with a rotating
    minimap and every zoom level.
  The arrow to the nearest node: /gl ore, /gl herb, /gl node, or a key (Key Bindings > AddOns > Gilded Ledger).
    Nodes that give skill-ups first; if none, the nearest you can gather.
  Bags: quest items glow gold, gathering tools (mining pick, skinning knife, fishing pole...) green, in Blizzard's
    bags (separate or combined).
  Both under Helpers > Professions & more > Minimap and bags.
  Leveling (Professions > Leveling):
    The journey shows a stop before each step whose recipe you don't know yet: "Learn ..." (a trainer) or
      "Get recipe: ..." (a vendor, the auction house or a drop); click it for the way there. The step's card has a
      button for it too (Go to a trainer / Go to the vendor / Find on auctions / Where it drops).
    Materials: hover one for where it comes from; click it for the arrow to the nearest vendor that sells it, or
      to where it's gathered or dropped. "(gather)" marks what your own gathering skill can pick up. The shopping
      list says "or gather" for those, names where to farm the rest, and right-click gives the arrow.
    Lockpicking (rogues) is on the profession strip, with its leveling guide as a ladder (which boxes, where,
      which step you're on).
    The cheapest plan already prices every skill point from today's market (and buyable recipes); this release
      adds the stops and directions around it.

2.27.0  -  a glow on the node in front of you
  Herbs, ore veins, skinnable corpses, chests and fishing pools glow in the world, with their name and the skill they
    need over them. Addons can't see objects in the world; the game's soft targeting (the Interact Key) picks the
    one you're about to use and gives it a nameplate, and the glow hangs there. So it's one at a time: the one the
    game picks, usually the nearest in front of you.
  Six looks, each playing live on a sample ore vein in the chooser (/gl glow, or Helpers > Professions & more >
    Minimap and bags > Looks...): Sparkle, Pulse rings, Beacon, Rune circle, Bouncing arrow, Soft halo.
    Colour by skill-up chance (orange, yellow, green, grey), by kind (ore gold, herbs green, skinning tan, chests
    purple, fish blue) or always gold; small, medium or large; name and skill label on or off; a soft sound for each
    new one.
  Turning it on changes two game settings (SoftTargetInteract, SoftTargetNameplateInteract); your own values are
    saved and put back when it's turned off (/gl glow off, or the switch). Turn it off before removing the addon:
    the game keeps those settings otherwise.

2.27.1  -  Professions > Gathering
  One page for every gathering helper (/gl gather): an On / Off switch each for the minimap nodes, the node glow
    (with its Looks), the glow in your bags, node skill on tooltips, the arrow and the fishing bar - and All on /
    All off.
  What they're tracking, live: the node spots around you you can gather and how many give skill-ups, the nearest
    one and how far, what the glow is on, where the arrow points; buttons for the nearest ore, herb or node and to
    stop the arrow. This session for Mining, Herbalism, Skinning and Fishing: skill, points gained (and an hour),
    what you gathered and its worth, gold an hour, and the goods you picked up.

2.27.2  -  minimap nodes where one is actually up
  The minimap showed every known spawn spot, up or not. The game's own tracking dots (Find Minerals, Find Herbs)
    can't be read by addons any more since WoW Forever's November 2026 change, so Gilded Ledger now shows a node
    where one was seen up in the last 10 minutes:
    your mouse over a dot on the minimap (its tooltip names it; the spot under the mouse is worked out),
    your mouse over the node in the world,
    the node the node glow picks in front of you.
  A node you gather goes away until it can be back (15 minutes). Its pin snaps to the known spawn spot.
  Professions > Gathering: "Seen only" (the default) or "All spots" (every known spawn spot too, faint until seen).
  Keep Find Minerals / Find Herbs on: their dots show what's up, and hovering one turns it into a pin with its
    skill, colour and the arrow.

2.27.3  -  richer node glows
  Five new looks, built in layers - a ring of light on the ground, a column of light, the effect itself and sparks:
    Arcane seal (the new default): an ornate seal turning over the node, sparks rising.
    Aurora: a fan of light rising from the node, shimmering and swaying.
    Crystal lantern: a crystal floating over the node, bobbing.
    Wisps: two wisps circling the node.
    Starfall: sparks drifting down onto a ring of light.
  Sparkle, Pulse rings and Soft halo stay as the smaller ones. Beacon, Rune circle and Bouncing arrow became Aurora,
    Arcane seal and Crystal lantern (a saved choice moves over by itself).
  The name goes under the node on a banner in the glow's colour: "Iron Deposit - Mining 125" (or plain text, or off).
  The chooser (/gl glow) shows all eight playing live, and a sample of the name banner.
  All art is Gilded Ledger's own (Media\FX\Nodes).

2.28.0  -  the minimap check (a way round the hidden minimap dots)
  Since November the game only tells addons that a Find Minerals / Find Herbs dot is under the real mouse cursor -
    not what it is, and never from afar. So the new minimap check, while your mouse rests on the open world, slides
    the minimap under the cursor for a few frames, one known ore or herb spot per frame, and puts it straight back.
    A dot at a spot: the node there is up (it goes on the minimap, the arrow and "Nearest"). No dot: it's gone.
  Off unless you turn it on: Professions > Gathering > "Check the minimap for nodes". Every 4, 8, 15 or 30 seconds,
    and soon after a spot nobody has checked comes into range. A dark stand-in covers the minimap while it's away.
  It waits in combat, instances, cities and inns, on flights, while dead, while the mouse is on a window, a unit,
    a node or a tooltip, while turning the camera or aiming a spell, and with a vendor, mailbox, bank, auction
    house, trade or quest window open. It stops the moment you click or combat starts, and the minimap always
    goes back.
  Only spots Gilded Ledger knows can be checked: ones you've gathered, and Questie's spawn data if you have it.
    Two spots of the same kind within a few yards share a check.
  /gl sweep checks now (and says why not, if it can't); /gl sweep log shows what each check found, to copy;
    /gl sweep on, /gl sweep off, /gl sweep every 8.
  "Nodes on the minimap" is the new name for "Ore and herbs on the minimap".

2.29.0  -  quest glow
  The node glow's looks, in gold, on quest things in the world, with your progress on the banner ("Food Crate - 3/8"):
    Quest objects in front of you - a crate, a plant, a pile, anything you click for a quest (picked by the game's
      Interact Key, like the node glow).
    Corpses that still hold a quest item you need ("Kobold Vermin - 2/8"); a corpse that was only for a kill count
      doesn't glow.
    Quest mobs you still need to kill or loot: the glow on them, under their nameplate (enemy nameplates must be on).
  What counts: your quest log's objectives not done yet (finished quests and objectives drop out at once), the
    game's own quest lines on tooltips and, with Questie, which objects and mobs give the items you need.
  Turn it on: /gl glow (the new Quests row: "Quest objects and loot", "Quest mobs too"), Helpers > "Glow on quest
    objects and mobs", or /gl questglow (on / off). It uses the look, size and banner you picked for nodes; it works
    on its own too, with the node glow off. No glow inside instances (the game hides quest data there).

2.30.0  -  the gold guide
  Ledger > Gold guide (or /gl gold): everything WoW Forever players and guide sites reported about making gold, up to
    20 December 2026, in 16 chapters:
    Read me first, For you, Forever's rules, Gold by level, Mob farms, Elementals and essences, Cloth, Skinning,
    Herbs and ore, Dungeons and solo runs, Rogue pickpocketing, Crafting and cooldowns, Auction house,
    Waylaid Crates and Favor, Side money, Not worth it, Sources.
  For you: the farms that fit your level, professions and class, yours first.
  Every farm lists where, what level, the reported gold an hour and the items worth having - each item with YOUR
    realm's auction price (from your last scan, or TSM). Hover an item for its tooltip; click it to look it up at the
    auction house; shift-click to link it.
  The box at the top searches the whole guide ("devilsaur", "essence of water", "rogue"...).
  The gold-per-hour figures are reports and estimates, mostly from sites that also sell gold: rough. The guide is
    written in Gilded Ledger's own words; every source is listed in its last chapter.

2.31.0  -  everything in the window, no commands needed
  New page: Home > Tools. Every window, switch, list and fix that used to need a typed command, as buttons:
    Open: Lockboxes, Disenchant bags, Experience bar, Helpers, Node and quest glow, Item tracker, Gear hunts,
      Trainers, Boats and zeppelins, Gold guide, Themes, Settings.
    Arrow and switches: Nearest ore / herb / node / flight path; Arrow, Node glow, Quest glow, Minimap check
      (with Check now), Leveling tips in chat, Window sounds and Minimap button, each showing On or Off; Auction scan
      and Stop.
    Lists: Junk list (Show, Clear), Never disenchant (Clear), Quest leftovers (Show), Skipped recipes (Put back),
      Track an item (type "20 Copper Ore" or shift-click one in), Tracked items (Window, Clear).
    Fix and report: Run diagnostics, CPU report (Show, Reset), Check built-in items, Minimap check log,
      Reset window positions.
  Lists that used to print in chat (junk list, leftover quest items, the item check) open in a window you can copy.
  Every message and tooltip that said to type a /gl command now says where the button is.
  Ways to open Gilded Ledger without the minimap button: the game's AddOns menu by the minimap, the new entry in
    Options > AddOns (Open, Settings, Tools, Show minimap button), and two new key bindings under
    Key Bindings > AddOns ("Open or close Gilded Ledger", "Open Gilded Ledger's Tools").
  The /gl commands still work for anyone who likes them; nothing needs them any more.

2.32.0  -  class quests
  New page: World > Class quests (also on Home > Tools). Every class quest chain, linked in the order to do them:
    With Questie installed: every class quest in its database (your race's version of race-only steps). Chains
      named after their milestone when they have one (Summon Voidwalker, Whirlwind Axe, the totems...).
    Without Questie: the built-in list of each class's main milestones (from OneForAll's class quest data), with
      the givers and where they stand.
  It knows what's done: the game's completed-quest record; a step you skipped counts as done once a later one is,
    and a chain is done when its final quest is (other ways in you didn't take drop out).
  For the chain you pick: done steps ticked, the quest to do now in full - pick up from whom and where, each
    objective with its progress, turn in to whom - then what follows, with the level each needs.
  It moves on by itself: accept, finish or turn in a quest and the next step, the tracker window and the arrow
    follow. A line in chat says what's next ("Halgar's Summons done. Next: ..."), and when a chain is done.
  Chains are tracked by themselves once you reach their level (switch off on the page); Track / Untrack any chain.
  Arrow: the arrow follows the chain's current step (giver, objective spots, turn-in). Click any step for the
    arrow to point there. Following a gear hunt or a class quest: whichever you picked last.
  Tracker window: the chains you track with the step to do now; click one for the arrow, right-click to open it.
    Drag to move; switch it on and off on the page or Home > Tools.
  Other classes: pick any class to look at its chains (all races).

2.32.1  -  the lockbox window no longer pops up for every box
  A new lockbox now brings up a small button with the count instead of the window. Click it when you're ready to
    open the lockbox window; right-click hides it until more boxes come; drag it anywhere. It comes back if you
    close the window with boxes left.
  Your choice, in Settings ("New lockbox:" and "To disenchant:") or on Home > Tools: Small button, Open the window
    (as before), or Nothing. The disenchant window still opens by itself unless you change it.

2.33.0  -  nine new themes, including a dark mode
  Dark modes:
    Dark Mode: graphite, flat and calm, with a soft blue accent and a thin clean edge instead of the leather cover.
    Midnight Black: near-black with gold.
  More looks:
    Glacier (cracked ice and silver, light snowfall), Desert Sands (sandstone and turquoise), Fel Fire (runed stone,
    green embers rising), Tidal Depths (deep sea and pearl, bubbles rising), Blood Moon (black stone and crimson,
    embers), Gnomish Neon (a dark grid in neon pink and cyan), Royal Azure (navy leather and gold).
  The Themes window shows all 19 in rows of six. Every theme's art is drawn for Gilded Ledger (Media\Themes).
  "Holiday effects" is now "Theme effects": it switches the snow, embers and bubbles of the new themes too.

2.34.0  -  pickpocket marks (rogues)
  A tick on the nameplate of every mob you've picked, beside its health bar, counting down to when its pockets
    refill ("6:00"). When the time is up the mark goes. Works with picks from your target, mouseover macros and the
    soft target. A mob that says "already had its pockets picked" gets a mark from then too.
  The game doesn't say when pockets refill: the countdown uses a set time, 10 minutes unless you change it
    (5, 8, 10, 12 or 15).
  Open world: the mark stays with the mob even when it leaves view and comes back.
  Dungeons (Blackrock Depths...): the game hides which mob is which, so there the mark sits on the nameplate itself
    and lasts while that nameplate stays up. For marks that last in dungeons, turn on "Raid icon on picked mobs":
    the next raid icon (star ... skull, 8 in turn) goes over the head of each mob you pick - your group sees them.
  Optional: a coin pouch on humanoids you can pick now, and a cross on kinds of mob that said "No pockets to pick"
    (remembered).
  Needs enemy nameplates on (V). Switches: Home > Tools > Rogue. Only for rogues.

2.34.1  -  fixes from a diagnostics report
  Fixed: "MailGold.lua:108: attempt to index local 'msg' (a secret string value)". Inside instances the game hands
    addons chat as secrets; the auction-sold message reader passed one on anyway. Secret chat is now skipped, and
    the check for secret values also catches values that are secret only while an addon's code is running.
  Diagnostics no longer report GetMerchantItemInfo as missing: Gilded Ledger uses the newer C_MerchantFrame.GetItemInfo,
    which your client has, and only falls back to the old one. Vendors were never affected.

2.34.2  -  a tidier error log
  Diagnostics shows only the errors logged by the version you're running; errors from before an update are counted
    on one line, not listed (they were fixed or no longer apply).
  Home > Tools > Diagnostics: Run, and Clear errors to empty the log.

2.34.3  -  pickpocket marks fixed
  Marks weren't showing: WoW Forever hides some of the game's yes/no answers from addons ("can I attack it?",
    "does it exist?"), and a hidden answer was taken as "no". Hidden answers now count as "don't know".
  A pick is now noticed three ways: the cast succeeding, Pick Pocket matched by name as well as number, and the
    loot window opening right after the cast.
  Home > Tools > Rogue > Pickpocket marks: On / off and a Log of your last picks (what the game said, which mob,
    whether it had a nameplate) - copy it if marks still don't show.

2.35.0  -  Lockpicking guide
  Professions > Lockpicking (rogues): your skill against the cap (five times your level), how this session is going
    (points gained, points an hour, picks since your last point), and where to go next.
  The route from 1 to 300 for your side, from the Barrens pirate ship or Alther's Mill through Windshear Crag,
    Durnholde, Desolace and Angor Fortress to the Slag Pit, Lost Rigger Cove and Tyr's Hand. Your stop is marked >,
    finished ones +, and stops above your cap show the level you need.
  Each stop lists its box spots with coordinates and distance: click one and the arrow leads you there.
    Lead me to a box picks the nearest box you can open.
  Box pins on the world map: just your stop, every stop, or off. With Questie, more box spawns show as smaller pins.
  Tabs for the level 16 training quests, junkboxes and keyed doors, and tips.
  A small tracker window shows your skill, the box to pick and picks since your last point, and says "move on" after
    six picks without a point. Click it for the arrow, right-click it for the guide, drag to move.
  Also in Home > Tools. The short Lockpicking ladder on the Leveling page now follows the same route.

2.36.0  -  box run arrow for Lockpicking
  The arrow now leads you box to box at your Lockpicking stop. It points to the nearest box you can open and shows
    the distance, the box's name and the skill it needs. When you're there it says "Here: <box>".
  Boxes you pick drop out of the run until they respawn, and the arrow moves on to the next one. When all of them are
    picked it says when the next one is back and points you to it.
  Reach a spot and the box isn't there (someone got it first): after five seconds the run skips it. This uses soft
    targeting, which Gilded Ledger turns on for the node glow. Shift-click the arrow to skip a box yourself.
  The run starts when you arrive in your stop's zone (Professions > Lockpicking > Start the run when I arrive), or
    with Start box run. Right-click the arrow to stop it, left-click to open the guide.
  Box comes back after: 3, 5, 8 or 10 minutes - how long a picked box is skipped. The stop's spot list shows which
    boxes are picked and when they're back.
  With the node glow on, footlockers glow and name the Lockpicking skill they need: red when it's too hard for you.
  The tracker window shows how many boxes are ready. Click it to start or stop the run, shift-click to skip a box.
  Fixed: the arrow could break when a gear hunt's step had no details.

2.36.1  -  Lockpicking skill fixed
  The Lockpicking guide read your skill as 0 ("not learned yet"), so no stop fit and the box run wouldn't start.
    It now reads it more ways: the skill list with its collapsed headers opened for a moment (and closed again),
    the game's profession info, and the chat line "Your skill in Lockpicking has increased to N". The last value
    it found is kept for each character.
  If it still can't read it: type your Lockpicking on Professions > Lockpicking (Set) and everything works from that.
    Skill check shows what each way of reading it gave - copy it to me if it says it can't find it.
  The lockbox button uses the same skill.
  Start box run without a skill says how to fix it rather than "no stop fits your skill".

2.37.0  -  box beacon
  During the box run, the footlocker the game picks out gets a beacon: a tall pillar of light, a ring on the ground
    and a big bouncing arrow pointing down at it, with the box's name and the skill it needs. Gold when you can open
    it, red when it's too hard.
  The game picks boxes all round you (not only in front) and from further away while the run is on: 30 yards by
    default; Beacon reach sets 20, 30, 45 or 60 (the game may cap it). Your settings go back when the run stops.
  Works with the node glow off. Professions > Lockpicking > Beacon over boxes turns it off.

2.38.0  -  many more box spots
  The Lockpicking route had about 30 box spots; it now has 187, from WoW Forever's own spawn records (wowforever.gg,
    wow-forever.gg, foreverquestlog.com, outof.games, forg.gg) and players' coordinates on Wowhead:
    Windshear Crag 19, Bluegill Marsh 25, Durnholde Keep 15, Lake Everstill 7, the Zoram Strand 15, the Desolace coast
    14, Angor Fortress 8, the Pool of Tears 12, the Slag Pit 24, Lost Rigger Cove 7, the Azshara coast 25 (it had
    none) and Tyr's Hand 14.
  Fixed spots that were wrong: the Zoram Strand has one 110 box in Forever (the two listed weren't real), and the
    Tyr's Hand boxes were placed west of the town.
  Each stop's spot list puts the boxes you can open first, nearest first, and says how many spots it has.
  The box run, the beacon, the map pins and the arrow all use the new spots. With Questie, its extra spawns still
    add to them.

2.38.1  -  beacon fixes
  The beacon didn't show. WoW Forever can hide things from addons: whether something is targeted, the object's
    name and its ID. A hidden "is something targeted?" was taken as "no", and a hidden name slipped through as if
    it were readable. Now:
    - a hidden answer counts as "maybe", not "no";
    - a hidden name never passes as a name (fixed in the node glow, quest glow, Lockpicking guide and loot helpers);
    - when the name is hidden, the box is known from its object ID;
    - when everything is hidden but you stand at the arrow's box, that box is used.
  During the box run, the game's own interact icon is turned on over boxes too (your settings go back when it stops).
  Professions > Lockpicking > Beacon check: what the game gave the beacon (target, name, ID, nameplate) and the
    last changes - copy it if the beacon still doesn't show.

2.38.2  -  Beacon check button
  The Beacon check button was placed off the screen. It's now at the top right of Professions > Lockpicking,
    left of Show on map.

2.38.3  -  beacon (and node glow) really fixed
  Thanks to the Beacon check: the game answers "is something targeted?" only for creatures. For a game object - a
    footlocker, an ore vein, a herb - it says "no" even while it has the object targeted, and the glow stopped
    there. Now a name or an ID is enough. This was also why the node glow could stay dark over nodes.

2.39.0  -  a new look for the box beacon
  The beacon over footlockers is redrawn (all new art): a soft light beam with a bright core, sparks drifting up it,
    a slowly turning rune circle and a glow on the ground, and a double chevron gliding down at the box.
  A small banner names the box and the skill it needs - "Pick Lock" when you can open it, or what you need and what
    you have when it's too hard. Gold when you can open it, red when you can't.
  It fades in when a new box is picked out.

2.39.1  -  a calmer beacon
  The beacon was far too bright and covered the box. Now:
    - it's much softer by default, and Beacon over boxes cycles Off / Soft / Medium / Bright;
    - the light starts above the box, so the box itself stays in plain sight;
    - the circle on the ground is smaller and fainter, and no longer spins (it turned into tilted ovals in game);
    - the node glow's own rings and label step aside while the beacon marks a box, so they don't pile up.

2.39.2  -  the beacon sits right
  The circle on the ground landed on top of the box (the game's nameplate sits a different height above each box,
    depending on distance and camera), and the beam ended in a hard edge. Now nothing is drawn on the ground:
    the chevron hangs just above the box and dips towards it, the name sits right above it, and the light rises
    from there with soft ends.

2.40.0  -  the assistant
  Ask Gilded Ledger in plain words and it answers from what it knows about you - your level, skills, bags, gold,
    auction prices, quests and the addon's guides - with buttons that do the thing (start the box run, set the
    arrow, open the right page). It runs inside the game with no internet: it understands the usual ways of asking
    about these topics, not free conversation.
  Things to ask:
    what should I do now?          - your to-do list, most useful first
    how do I make gold?            - gold farms that fit your level, and your best flip
    what's Black Lotus worth?      - auction and vendor price, and what yours are worth (or shift-click an item in)
    any good flips?                - the best deals from your last scan
    what should I sell?            - the most valuable things in your bags
    how do I level mining?         - your skill, the guide step, the best zones (gathering) or the cheapest
                                     next craft (crafting), and the trainer when you're at your cap
    lockpicking                    - your skill, cap and stop, and Start box run
    my class quest                 - class quests in progress or ready, with the arrow
    what spells can I learn?       - spells waiting at your trainer
    where should I level?          - XP to go, rested, zones and the dungeon for your level
    which dungeon / best in slot / talents / cooldowns / my bags are full / how much gold do I have / repair /
    stop the arrow / open <page>
  Anything else is looked up in the addon's search (pages, dungeons, bosses, crafts, talents...).
  Open it from Home > Tools (Ask the assistant), a key binding (Options > Key Bindings > AddOns), or /gl ask - with
    a question after it to ask straight away: /gl ask how do I make gold

2.40.1  -  polish pass
  Every file checked with luacheck (a Lua code checker): no stray globals; leftover variables and dead code removed
    from 30-odd files.
  Fixed: the assistant never noticed you were at a profession's skill cap (so it couldn't point you to the trainer).
  Box run: the Lockpicking page and tracker no longer refresh every second while every box is picked (once a minute
    now); picking a junkbox from your bags near a box spot no longer counts that spot as picked; arriving at a new
    stop switches an old box run over; the run's once-a-second watch only runs during a run.
  Loot, vendor and trainer reading never trip over names and IDs the game hides from addons in dungeons.
  New commands: /gl lockpicking, /gl boxrun. The README's USE section now starts with where things are in the window.

2.41.0  -  ready for patch 1.60.2, gold guide brought up to date
  Patch 1.60.2 (on the test realm now, expected around Hardcore's launch on 4 February) changes a few things addons use:
    Your name: the game can now hide the name UnitFullName gives; Gilded Ledger falls back to a name it can read.
    Map pins: inside dungeons the game refuses to "super-track" a waypoint; the pin is still set, nothing errors.
    Minimap check: the game call that helped it is gone. It keeps trying, but if 40 looks in a row show no dot at all
      it pauses itself (instead of marking good spots empty) and says so; Check now tries again. The node glow and
      box beacon don't depend on it.
  Auction house: the first answer to a search can list every row with quantity 0. Scans, Sell and Buy now ask again
    (up to 3 times) instead of believing it - before, a scan could drop an item's price and Sell could say "no one
    else is selling this".
  Box run: Forever hides nameplates of things far above or below you, which could hide the beacon on a box on a ledge
    or under water. During a run that limit is widened (only if yours is tighter) and put back after. Beacon check
    shows both settings.
  Gold guide (as of 23 December): herb nodes give twice the herbs and top herbs can carry a bonus Black Lotus (17 Dec),
    mana potions drop twice as often, eight cooking recipes now sell for 5s and aren't Bind-on-Pickup, writs are
    one-time with level 20 / 35 needs for Expert / Artisan, the 7,000-reputation Trading Company quests, the second
    crafted-armor vendor cut, group-wide quest drops in Blackmaw Hold and Maraudon. Herb farm gold-an-hour figures
    are marked as from before the herb change.

2.42.0  -  assistant button on screen
  A round gold-and-crimson button (new art) that opens the assistant. It's on by default, on the right of the screen.
    Click: open or close the assistant. Right-click: Gilded Ledger. Drag: move it anywhere (remembered).
    Shift-right-click: hide it. Turn it back on in Helpers (Screen and map > Assistant button on screen)
    or with /gl askbutton. /gl askbutton reset puts it back in its first spot; /gl askbutton size 48 sets its size
    (24 to 72).

2.42.1  -  the assistant button is animated
  A slow breathing glow around it, and every few seconds a glint twinkles on each of its two sparkles (new art).
  Switch it off in Helpers (Assistant button on screen > Animated) or with /gl askbutton still (/gl askbutton animate
  turns it back on).

2.43.0  -  bank tabs, reagent bag, real auction lengths, better selling, Mounts page, layout check
  Fixes
    Bank: Forever's bank is a row of tabs, not the old bank bags. Grab tracked, Deposit materials and what your
      characters own now read every tab (before, most of the bank was missed).
    Reagent bag: bag 5 now counts everywhere - junk selling, item counts, disenchanting, bag space.
    Auction lengths: Forever's are 2, 8 and 24 hours. The Sell page said 12 / 24 / 48 h, so its "24 h" listed for 8.
      The default is now 24 hours and your choice is remembered.
    Gear prices: for gear and other things that don't stack, the auction house groups identical listings and
      "quantity" counts them; dividing by it made a 1g 71s bag look like 3s. Scans, Buy and Sell now read it right
      (a stack of a stackable item is still split per unit).
    Mail: sales whose details reach the game late are read again (every half second, up to 10 times), a sale
      shown for a moment with no item name isn't booked twice, and taking a mail reads it first.
    Blackwater: the goblin auction houses in Gadgetzan, Booty Bay and Everlook are their own market with a 15% cut.
      Scans there no longer mix into your faction's prices, and the cut switches by itself (the old 5% / 15% switch
      in Settings is gone; a saved 15% goes back to 5%).
  Selling
    The Sell page prices 1c under the "wall" - the price where other sellers hold about 3 hours of sales - not under
      one stray cheap listing; it never goes under what a vendor pays. Settings > Sell page prices switches back to
      "1c under the cheapest".
    Undercut war: when the cheapest listing dropped 3 times in 2 hours, the Sell page says waiting is cheaper.
    Your auctions: each undercut one says what to do - "Cancel & relist at X", "wait, cancelling costs more" (when
      the deposit, fee and lower price come to 20% of it or more), or "sells first" (a short queue ahead of you).
    Tooltips: "Vendor it" when a merchant pays more than the auction house after its cut, or what the auction pays
      over a vendor; and how old the price is when it's over an hour.
    Junk selling: greys first, then at most 12 of your junk-list items a visit, so anything not grey stays in the
      merchant's buyback list.
  Mounts page (World > Mounts)
    Every Forever mount and how to get it - racial, new in Forever, class, PvP, reputation, drops, paid editions
      and the ones not in the game yet - with the ones you have ticked and the ones you can buy now in green.
    Your riding, what the next step costs with your Honored discount, and how far off you are.
    Click a mount for the arrow to its vendor; "Arrow to my riding trainer". The assistant answers "how do I get a
      mount" and "when can I get journeyman riding".
  Layout check
    /gl layout (or Tools > Layout check) measures Gilded Ledger's windows as the game really drew them and lists text
      that's cut off, buttons on top of each other and windows off screen. "Every page" walks through all pages.
      Copy the report into a message.
  Also: crowded sub-tab rows size each tab to its label (Undermine Reals was cut off); the Minimap check log moved to
    /gl sweep log.

2.44.0  -  prices per ruleset, Blackwater in any language
  Rulesets: Forever has separate auction houses for Normal, PvP, Roleplay, Roleplay PvP and (from 4 February)
    Hardcore. Gilded Ledger now asks the game which one you're on and keeps each ruleset's prices apart, so an alt
    on another ruleset no longer mixes its prices with yours. Your existing prices move to the ruleset of the first
    character of that faction you log in with.
  Blackwater: the goblin auction houses are now recognised by the auctioneer you're talking to, or by the zone while
    the auction house is open - in any game language - and the town's name in your language is learned from then on.
    (2.43.0 knew only the English names.)
  Auction lengths: the Sell page takes its 2 / 8 / 24 h labels from the game's own words when it has them.
  Diagnostics: a few lines of what the game actually answers - your ruleset, which auction house and cut, the
    auctioneer and map ids, auction lengths, bag and bank containers, the sale-mail subject - to paste with a report.

2.45.0  -  fishing, in depth
  One-key fishing: choose a key on Professions > Fishing (or in Key Bindings > AddOns). With a pole in your hands it
    casts - or first puts on the lure this water needs - and once the bobber is out the same key reels in, through the
    game's Interact key and soft targeting. Out of combat only: in combat, or without a pole, the key is yours again.
    If reeling in does nothing, clear your target (Interact goes to a target before the bobber).
  Double right-click on the world casts too (off by default; tick it on the Fishing page).
  Lures: only when your skill is short of the water's sure-catch skill, and the cheapest one that's enough - the
    Wide-Brimmed Fishing Hat first when you wear it. "Lure even when not needed" for Luremaster.
  The splash: the game doesn't tell addons when a fish bites (on purpose), so Gilded Ledger makes the game's own splash
    the loudest thing you hear while you hold a pole - "loud" turns sound effects up and music, ambience and dialog off
    and keeps sound playing with the game in the background; "loudest" turns the main volume up too. Your volumes come
    back when the pole goes (even after a crash). The fishing bar also times each cast with your usual bite time marked,
    and a sound and note say "no bite, cast again" when a cast runs out.
  The fishing bar also shows your skill against this water's (bites from / nothing gets away at), got-aways, and skill
    gained this session.
  The Fishing page: where you stand (skill, catches to go, this water, the next rank with an arrow to Old Man Heming or
    Nat Pagle, the nearest trainer) and tabs for the leveling route (where, cooking along, pools, tips, Nat Pagle's four
    fish), where to fish (every zone's skill), gear and lures (what you have), every trainer with an arrow, WoW Forever's
    additions (Find Fish, Fish Bowl / Rack / Hut, Luremaster, trophy fish, the Extravaganza) and your catches.
  /gl fish key [KEY|off] | double | sound [off|focus|loud] | lure | trainer

2.46.0  -  the card look (step one of the new UI)
  A new look for the whole window: flat rounded panels in your theme's colours, the sections as pill tabs along the
    top (a red count on Auctions, Crafting and Gear when something there wants you: auctions to relist, a cooldown
    ready, talent points to spend), quieter pill sub-tabs, and a status line at the foot (last scan, which market).
    Every theme works in it. Every page comes along; the next steps rebuild them one section at a time as cards
    on the left with the one you open on the right.
  Home is rebuilt that way: you along the top, eight cards (Do next, Gold, Gold right now, Your auctions,
    Cooldowns, Professions, Bags and gear, All characters) and the open card on the right - a path, a title, one main
    button, three numbers, a two-week chart for Gold, and rows that each end in the button that does them. It
    remembers which card you had open.
  Prefer the tooled leather? Themes > Window look > Classic ledger (or /gl look classic), then reload.

2.46.1  -  "install Questie" when you have it
  Looking up gear with no source (a world drop like the Flurry Axe) said to install Questie even with Questie on. Now,
    when Questie's database is read, it says the item has no quest, vendor or named drop there - most likely a world
    drop - and only when the database can't be read does it say why (Questie off, QuestieDB off, or not shared).
    The node-spot messages on the Gathering pages got the same fix.

2.47.0  -  the box run's beacon for every glow
  The beacon pillar (the soft light pillar, rising sparks and the chevron dipping towards it, with a two-line name
    banner over it) is now a look for the node and quest glows too, and the default: herbs, veins, skinnable corpses,
    chests, fishing pools, quest objects, corpses with your quest items and quest mobs. The banner's second line says
    what it means for you: "Mining 125 - you have 100: too hard for you yet", "Fishing pool - some get away below
    300", "1/5 - Supplies", "Treasure - open it". Nothing is drawn on the ground (it landed on the thing itself).
    The older looks are still in the chooser (/gl glow) and work as before.
  Every glow now gets the box run's improvements: it reaches further (Reach: 20 / 30 / 45 / 60 yd, 30 by default),
    it can look all round you instead of only in front ("Look all around me"), it finds things far above or below you
    (a herb on a cliff, a quest crate under water), it fades in, and its Brightness (Soft / Medium / Bright) is the
    same setting as the box beacon's. Your game settings still come back when the glows are off.
  When the game hides an object's name, Questie's name for that object's id says what it is (as footlockers did).

2.48.0  -  group finder
  World > Group finder (or /gl lfg). WoW Forever has no automatic dungeon finder - only the game's Group Finder board
    and players asking in chat - so this puts both in one place, by dungeon:
    - every "LF2M SFK need heal" or "LFG ZF" from the chat channels (LookingForGroup, General, Trade, World), read and
      sorted: which dungeon (SFK, DM east, SM cath, strat UD and the rest, Forever's new dungeons too), a group looking
      for players or a player looking for a group, which roles, how many. Posts older than 15 minutes drop off.
    - the game's Group Finder listings, when you press Search the Group Finder (the game wants a real click for it),
      and a button to open the game's own window to list yourself.
    - the dungeons for your level on the left, the busiest first; the one you pick on the right with its level, its
      entrance (and an arrow there), your role (Tank / Healer / DPS), and everyone asking for it with Whisper and
      Invite.
    - Write my post: your LFG (or LFM with what your group still needs) opens in your chat box, in the
      LookingForGroup channel - you press Enter. Whispers open the same way. Nothing is ever sent for you.
    - Watch a dungeon: when a group for it asks for your role, a line with their name (click to whisper) and a sound.

2.49.0  -  class themes
  Nine new themes in Themes, one for each class, drawn from scratch:
    - Rogue: black leather, green poison goo hanging along the top of the window, drops that gather at the drips and
      fall, more falling behind the pages. Dagger emblem.
    - Warrior: battered steel and red war embers. Paladin: rose velvet, holy gold and rising light.
    - Hunter: wild leather and falling feathers. Priest: white silk and soft light.
    - Shaman: storm stone and blue sparks. Mage: arcane velvet, icicles along the top and frost falling.
    - Warlock: shadow stone, fel runes and green embers. Druid: oak bark and drifting leaves.
  "Match my class" (in Themes): every character gets its own class's theme, so each alt looks different. Picking
    another theme turns it off. They work in both the card look and the classic ledger.
  The moving parts follow the "Theme effects" tick, so you can keep the colours and turn the drips off.

2.50.0  -  mount pictures
  World > Mounts now shows what each mount looks like. Click a mount: its model turns slowly in the panel on the
    right (drag it to turn it yourself), with its name, whether you have it, where to get it, what it needs and costs,
    the game's own description, and "Show me the way" for the arrow. Every row has the mount's icon too (grey until
    you can get it).
  The pictures come from the game's mount journal, matched by name. A mount the journal doesn't know shows its icon
    instead. /gl diagnose has a "Mount pictures:" line saying how many matched.

2.51.0  -  spec themes
  Every class now has a theme for each of its three specs (27 in all), each with its own painted backdrop behind
    the whole window, its own emblem, colours and effects. Some of them:
    - Holy Paladin: a cathedral, light pouring through a stained-glass rose window, candles.
    - Feral Druid: a dark forest, a big cat and a bear lit from behind, claw marks, paw prints.
    - Assassination Rogue: poison shelves, crossed dripping daggers, green mist, the goo along the top.
    - Shadow Priest: a void that stares back. Frost Mage: glacier, aurora and icicles. Demonology: the summoning circle.
  Themes > "Classes & specs" shows them nine classes across, specs down; hover one for what's in the picture.
    "Looks" and "Holidays" hold the others.
  "Match my class and spec" picks the theme for the spec you have the most talent points in, and changes when you
    respec. (2.49.0's one-per-class pick becomes that class's first spec.)
  /gl theme holy paladin (or paladin holy) works too.
  The pictures show best in the card look; in the classic ledger they frame the header. All art is original.

2.52.0  -  the gear planner, rebuilt
  Its own item database: every classic piece of gear (8,870) with its stats, effects, who may wear it and where it
    comes from is now built in. So:
    - every slot fills straight away, Questie or not: quest rewards (for your faction), vendor gear, boss drops with
      their drop chance, world and zone drops. Questie still adds the quest chains, spawn maps and WoW Forever's new
      gear.
    - items are ranked by their real stats before the game sends them - no more "about +12%" guesses. Once the
      game sends an item, its own WoW Forever stats take over.
    - class and race gear (set pieces, a race's quest rewards) only shows for those who can wear it.
  Better picks:
    - on-hit and on-use effects count (Destiny's strength proc, a trinket's attack power, extra attacks...).
    - random "of the Bear" items are scored by what they can roll: an average roll for a drop, the exact roll for
      one on the auction house. An item's detail names its best roll for you and how often it drops.
    - a main hand is ranked together with the off hand you'd carry with it, so one-handers and two-handers compare
      fairly; off hands that are weapons only show for classes that can dual wield, and they count at off-hand value.
    - a hunter's bow now counts as the ranged weapon it is (melee weapons count far less for hunters), and so on for
      every class: weapon damage uses the right weight for its kind.
    - armor below your class's best kind (leather on a hunter past 40) counts a little less.
  Level path (Best in slot > Level path): from your level to 60, the next better piece for every slot and the
    level you can wear it, where it comes from and what it replaces. Click one for its steps and Hunt it.
  Sets (Best in slot > Sets): save what you wear (one per spec), or save the planner's picks as a wish list. Each
    piece says whether it's worn, in your bags, in the bank or still to get, and how much it beats what you wear;
    Put it on swaps everything you carry in one click; Try it on shows the whole set in the dressing room.
  Compare (in an item's detail): its stats line by line against what you wear, with its effects. Try on shows it on
    your character.
  Item tooltips' "Upgrade +12%" uses the same scoring. /gl diagnose has a "Gear planner:" line.

2.53.0  -  every dungeon and raid filled in
  The Dungeons page no longer needs Questie: bosses in order, their loot and the quests are built in for every
  dungeon and raid in the game (Questie, if you have it, still adds its spawns and quest chains on top).
    - the original dungeons: every boss with its level, and all their quests (about 450), for your faction and class.
    - WoW Forever's nine new dungeons: every boss with its loot (the missing ones too: Moontouched Wanderer, Tunnelweb
      Matriarch, Mopes, Gortek, Titanosaur, the Drowned City's bosses, Linken's Boots of Iron), and their quests with
      who gives them (hover a quest).
    - the new raids: Barrow Deeps (9 bosses), Hyjal Summit (13) and Onyxia's Lair, with their full loot tables,
      tier tokens and the trash drops.
  The line under a dungeon's name tells how to get there when the entrance isn't mapped (hover it for all of it):
    the Drowned City's underwater way, Alcaz Prison's basement portal, Barrow Deeps' locked prison and the brooch
    that opens it, Onyxia's Drakefire Amulet.
  The new content's data is from WoW Forever's guides as of December 2026; tell me what's off in game.

2.53.1  -  bank pop-up removed
  The pop-up at the bank (Grab tracked / Deposit materials) is gone: Gilded Ledger no longer moves anything in or
    out of your bank. It still reads what's in the bank, so counts and "in your bank" notes stay.

2.54.0  -  buff players
  A window that buffs everyone around you (/gl buff, or Home > Tools > Buff players). It finds the players near you -
    you, your group, your target and anyone whose friendly nameplate shows - works out the best buff you have for
    each, and one big button casts it on the next one. Click again (or press its key: Key Bindings > AddOns > "Buff
    the next nearby player") and it moves on to the next. The game allows one spell per click or key press, so
    it's one press per buff, but you never pick a target or a spell yourself.
  Which buff:
    - Priest: Power Word: Fortitude on everyone, Divine Spirit on mana users.
    - Mage: Arcane Intellect on mana users.   Druid: Mark of the Wild on everyone.
    - Paladin: one blessing each - Might for warriors, rogues and feral druids, Wisdom for mana users; then Kings,
      Light or Sanctuary when another paladin already gave that one. "Kings first" if you'd rather.
    - the rank fits the player (a buff can't go on someone more than 10 levels below its rank), so low-level
      players get a rank they can take.
    - someone who already has it (or the group version: Prayer of Fortitude, Arcane Brilliance, Gift of the Wild,
      Greater Blessings) is skipped; yours is recast when it has under 2 minutes left (30 seconds for blessings).
  You come first, then your group, then everyone else. Click a player in the list to buff them next.
  PvP-flagged players are skipped unless you turn that off (buffing them flags you). Players outside your group only
    show with friendly nameplates on - the window has a button for that.

2.55.0  -  the buff icon
  Buffing is now a small icon that stays on screen instead of a window. It shows the next buff's picture, who gets
    it underneath and how many buffs are ready around you; it greys out when everyone is buffed.
    - click: cast it on them (then it moves to the next one). Or press its key: Key Bindings > AddOns > "Buff the
      next nearby player".
    - right-click: the list of everyone around and the settings (outside my group, skip PvP, Kings first).
    - Shift-drag: move it.
  It only shows for classes with buffs to give (priest, mage, druid, paladin). Turn it off or on with /gl buff, in
    Helpers, or on Home > Tools; /gl buff list opens the list.

2.56.0  -  Tools gets its own tab
  Tools is now a tab along the top (after Alts) instead of a sub-page of Home. Every option on it has a picture
    next to it, so they're quicker to find. A few labels got shorter to fit (hover any row for the full story):
    Keep list (never disenchant), Leftovers (quest items), Skipped (recipes), Node check (the minimap check),
    Pick marks (pickpocket marks).
  In the classic leather look the top tabs are a little narrower to fit the ninth, with a wrench for Tools.

2.57.0  -  Need / Greed with a suggestion
  Group loot rolls now come up in Gilded Ledger's own window instead of the game's. Each roll shows the item, how it
    binds, what it's worth (auction house, vendor, disenchanting if you're an enchanter) and what it means for you -
    and the button it suggests is lit:
    - Need: an upgrade you can wear now (the same scoring as the "Upgrade +12%" tooltip line - your spec's stat
      weights against what you wear in that slot, at least 2% better), or a recipe for one of your professions that
      you don't know yet.
    - Greed: everything else. It says why: worse than yours, an upgrade only once you're a higher level, not for your
      class, a recipe you know, or just what it sells for.
    - if the game doesn't let you Need it, it says so and suggests Greed.
  The suggestion only lights a button - you still click. Hover the icon for the item's tooltip; shift-click it to
    link it. Bind on Pickup items still get the game's usual "are you sure". Drag a roll to move where they appear.
  /gl rolls test shows a pretend roll (to place it), /gl rolls turns it off and on (also in Helpers and Tools).

2.58.0  -  HD background test: Subtlety
  The Subtlety rogue theme has a new HD background (2048 x 1024, was 1024 x 512): a painted moonlit rooftop city, a
    hooded rogue kneeling on a ridge against a huge moon, daggers catching the light, violet shadow curling off the
    cloak. It's the first of the HD backgrounds; the other specs follow once this one looks right in game.

2.59.0  -  HD backgrounds for every spec
  All 27 spec themes now have a painted HD background (2048 x 1024), done the same way as Subtlety: a real place
    with one light, the spec's idea staged in it.
    Warrior: a greatsword planted on a battlefield at sunset; war-axes before a burning village; a shield wall on
      castle battlements in the rain.
    Paladin: a cathedral nave under a stained-glass rose window; a fortress under a golden dome of light; a great
      hammer driven into the earth in a column of light.
    Hunter: a wolf howling at a huge moon; a bow and quiver on a ledge over snow peaks; a campfire in the woods.
    Rogue: a poisoner's den of green vials; a smugglers' hold with cutlasses and gold; rooftops at moonrise.
    Priest: a temple between day and night; great wings over a sea of clouds; an eye in a tear in the sky.
    Shaman: a totem under lightning on cooling lava; spirit wolves running through a storm; the healing tide.
    Mage: a rune circle over a city of spires; a phoenix rising from lava; aurora over a frozen lake.
    Warlock: a skull on an altar in a blighted wood; a demon rising from a summoning circle; fel meteors on a castle.
    Druid: an eclipse over a moonwell; a bear and a panther in the dusk forest; a glowing tree in a healing grove.
  The addon is bigger for it (about 36 MB of backgrounds).

2.60.0  -  map clicks
  Clicking or dragging the world map no longer opens the Dungeons page. Gilded Ledger's map icons (dungeon
    entrances and the rest) act only on a real left-click on the icon itself: not when a drag of the map starts or
    ends on one, not on the corner of its square, and the icons can no longer grow large over the map when it's
    zoomed out.

2.61.0  -  everyone's rolls on the Need / Greed window
  A roll's card now shows what everyone in the group chose, then the numbers they rolled and who won:
    "Won by Grok - Need 87", with each player's choice (Need / Greed / Disenchant / Pass) and roll in two columns,
    the winner first and marked.
  After you choose, the card stays up with "You chose Greed - waiting for the others" and fills in as the results
    come in; it closes itself 20 seconds after the winner is known (or click its x). With more than 10 players it
    shows the top 10 and "and N more".
  It reads the game's own loot messages, in your client's language.


2.62.0  -  clicking NPCs and quest objects
  The node glow, quest glow and lockbox runs turn on the game's nameplate for the object in front of you, and the
    buff helper's "Show friendly nameplates" button turns on nameplates for every friendly NPC. A nameplate takes
    the mouse click, so a quest crate or an NPC right under one could be hard to click. While any of those need
    the nameplates, friendly nameplates are now click-through; your own setting comes back when none of them do.
  The "Beacon check" button (Lockpicking page) now also shows whether friendly nameplates are on and click-through.

2.63.0  -  Need / Greed cards in the middle of the screen
  The roll cards now sit around the middle of the screen. They used to grow up from near the bottom, so a card
    showing everyone's rolls and the winner could run off the top of the screen. Several cards stack around the
    middle and always stay inside the screen. You can still drag them (that spot is kept); a spot saved by an older
    version is dropped once, so they start in the middle.

2.64.0  -  /gl mouse: what's taking your click
  For "I can't click that NPC / object": point the mouse at it, type /gl mouse and press Enter (typing doesn't
    move the mouse). A window lists the frames under the cursor and whose they are (Gilded Ledger, another addon or
    the game world), what your left and right buttons are bound to right now, whether a spell is waiting for a
    target or something is on the cursor, and the fishing keys. Ctrl+C copies it.

2.65.0  -  the vendor window
  Talking to a vendor opens Gilded Ledger's shop window in place of the game's:
    - every item in one list with a search box: icon, name, price, stock left, how many you have, "can't use" in red
    - 1x, 5x, or type an amount and press Buy (or Enter). "x" counts what the vendor sells at once: arrows come 200
      at a time, so 1x is 200. Big amounts are bought one stack at a time, a moment apart, and stop if you run out of
      money or bag room. Hover a button for the total cost. Right-click a row buys 1x; Shift-click links the item.
    - Buyback tab, a Repair button with the cost, and Sell junk.
  The game's window stays open behind it, out of sight, so right-click selling from your bags and everything else
    works as before. Hold Shift while talking to the vendor, or click "Game window", for the game's own; turn it
    off in Home > Tools ("Vendor window").

2.66.0  -  checked against the game's own code
  Compared with the interface code of WoW Forever itself (1.60.1, build 71619) and other open-source addons.
  Clicking NPCs and quest objects: after a group loot roll, the game's roll holder stayed on screen with nothing in
    it - an invisible button near the bottom middle that took the clicks meant for what stood behind it, until a
    /reload. It came with our Need / Greed window (2.57.0). The game now closes it itself when the roll ends.
  Vendors: things sold several at a time (arrows, vials) were bought wrong in 2.65.0: the game counts single
    items, so 1x of 200 arrows asked for 1 arrow. 1x is 200 again, for the window, restock and shopping lists.
    (Shopping lists were right before 2.65.0, whose "fix" broke them; automatic restock had it wrong all along.) Big orders no longer stop
    after the first stack when the vendor window is off. Buying for 150g or more asks for a second click, things
    that cost marks or tokens open the game's window (it asks first), and Sell junk works with automatic selling off.
  Loot rolls: in dungeons, everyone's choices and numbers on boss loot come from the game's loot history, which works
    where chat is hidden from addons.
  Buff icon: a key bound to it works. "Show friendly nameplates" uses Forever's setting for players (it did nothing).
  Game settings our glows changed go back at login if a session ended early. New: Home > Tools > "Reset click
    settings" puts the game's soft targeting back to its defaults.

2.67.0  -  clicking, continued
  Box runs, the node and quest glows and the fishing helper widen what the game picks out in front of you (its soft
    targeting: further away, all round you, with an icon over objects). Those settings could stay changed after the
    helper was off, and with the addon switched off too. They're put back to the game's defaults once, at your first
    login with this version, and from now on every time you log out. The game's Interact Key alone is left as it is.
  The minimap node check slides the minimap under the mouse for a moment. It's turned off once for everyone who had
    it on; turned on again (Home > Tools) it waits until the mouse has been still for 3 seconds and stops the moment
    it moves.
  The game world is no longer listened to for the fishing double-click unless that is switched on.
  New: /gl clicks (Home > Tools > "Click check") records your next clicks - what was under the mouse, whose it was,
    and whether anything opened. Type it again to see and copy the report.

2.68.0  -  show invisible boxes
  /gl boxes (Home > Tools > "Show invisible boxes") draws a red outline round every frame on screen that catches the
    mouse but shows nothing, with a number and whose it is: the game, Gilded Ledger or another addon. The window
    lists them to copy. /gl boxes free 1 lets clicks through number 1 until the next /reload. Gilded Ledger's own
    visible frames get a gold outline. /gl boxes again, or a minute, takes the outlines away.
  /gl mouse and /gl clicks now name the addon that made a frame, too.

2.69.0  -  loot rolls: full names, every number, closes after 5 seconds
  Each player has a line of their own: the whole name (with the realm for someone from another one), what they
    chose, and the number they rolled in its own column. The winner is first, in gold.
  The card closes 5 seconds after the final result, with a countdown in its corner (15 seconds if no result ever
    comes; its x closes it at once).
  Fixed: the numbers and the winner often didn't show. WoW Forever starts its roll messages with a link that holds a
    number of its own, which was read as the roll. Checked against Forever's own texts in 10 languages. It also
    works with "Detailed Loot Information" off (the game then only says who won, and with what).
  /gl rolls test: click a button on the test card to see a pretend result.

2.71.0  -  a pink and blue femboy furry theme: Cotton Candy
  Themes > Looks > Cotton Candy: a cozy bedroom at dusk with nobody in it. An ear hoodie on the wall, a gaming chair
    with ears, a neon paw, a fluffy paw rug, a headset with ears, fairy lights. The room is a 3D scene made for Gilded
    Ledger and rendered in Blender, not drawn. Pink leather with baby blue trim in the classic look, pink and blue paw
    prints drifting by (Themes > Theme effects turns them off), and a paw emblem.
  Tools: the right column ran past the bottom of the window. The rows for click trouble are now two: "Can't click?"
    (Boxes, Record) and "Put back" (Windows, Clicking).

2.72.0  -  buff icon: fresh buffs for everyone
  Once nobody around you is missing a buff, the same button goes round again and recasts the ones people already have, so
    everyone's time starts over. Still one press per player. The icon's border is green while someone is missing a buff
    and blue on the fresh round, and it goes grey when everyone is done. A buff counts as fresh for 3 minutes (blessings
    1 minute), then the button offers it again.
  - paladins renew the blessing they gave, never a different one
  - players with the group version (Prayer of Fortitude and the like) are left alone
  - if the game refuses (a stronger rank is on them, or they're out of sight), it moves on to the next player
  To turn it off: right-click the icon > "Fresh buffs for people who have one already".

2.73.0  -  a new settings window
  Settings and Helpers are one window now. Topics down the left (Auction house, Loot & vendors, Quests & NPCs, Tooltips
    ...) show how many of their switches are on. On the right every setting has a switch and a line saying what it does,
    with its choices, numbers and lists beside it. "Search all settings" finds any of them by a word.
  - some that only had a button elsewhere are here too: the vendor window, class quests, pick marks, the lockpicking
    run, the buff icon, holiday and class themes
  - the Rogue topic shows for rogues, Buff players for classes that can buff
  - "Louder splashes" while fishing can really be switched off here (its old tick box did nothing)
  /gl settings opens it, /gl helpers opens it at Loot & vendors. Everything you had set stays as it was.

2.73.1  -  nameplates off again
  The buff list's "Show friendly nameplates" button could only turn them on. It turns them off too now, and both
    friendly nameplate settings (players, NPCs) have a switch under Settings > Game windows, on every character.

2.74.0  -  a new layout
  - a painted banner across the top. Every look has its own (19 new landscapes); on the class and spec themes the
    window's painting runs up through it.
  - the tabs have pictures and use the whole width
  - each tab's pages are in a menu down the left, with their pictures, instead of a row of small buttons. Tabs with few
    pages list places to go next.
  - the search box is at the top of that menu; your portrait, level, gold and experience are at its foot
  - Gear > Best in slot: you, standing between your slots. Each slot shows what you wear, its quality around the edge
    and how much better your best option is. Click a slot for its list, hover for the details, drag to turn yourself.
    Your five stats are underneath.
  The window is 200 wider; Settings > Look and feel > Window size makes it smaller. Works in both window looks.

2.75.0  -  the Dungeons tab, and getting ready for a dungeon
  Dungeons has a tab of its own now (with Attunements and Group finder).
  - a list with each dungeon's picture, level, zone, key, and how many of its quests you've done; search it by name, zone
    or boss
  - click one to open it: bosses with their loot and drop chances, the other creatures, the map, and Get ready
  Get ready: every quest of yours for that dungeon, and what to do about each BEFORE you go in.
  - it starts with the quests that come before them, picks everything up, does whatever can be done outside, and hands in
    what's finished. The arrow goes to the nearest of all those.
  - when nothing is left outside it says so and points to the entrance; inside, the window lists what's left in there;
    afterwards the arrow goes to everyone you hand them in to
  - a small window keeps the list on screen (drag it, fold it with -). Click a quest to go to that one first, right-click
    to leave it out, hover for the whole chain. /gl prep shows or hides it.
  - quests for the other side or another class aren't listed; ones you're too low for wait until you're high enough
  - works without Questie: 837 quests with their givers and places are built in

2.75.1  -  only the dungeons of this game
  - with Questie installed the Dungeons list also showed dungeons of later expansions (Black Temple, Dragon Soul...), all
    with a skull instead of a picture. Now it lists WoW Forever's own, each once, and each has its picture. Their
    entrances are gone from the world map too, and so are the old raids that aren't open (Molten Core and the others).

2.76.0  -  every dungeon checked and filled in
  - Scarlet Monastery, Dire Maul, Stratholme and Blackrock Spire are listed by their wings with Questie too (it showed one
    entry with only the first wing's bosses from our list)
  - every dungeon and raid has a map now: Blackfathom Deeps, The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw
    Hold and Shaper's Terrace had none. For those five new ones the bosses' places aren't known yet; Blackfathom Deeps has
    the way and the bosses, without pictures of the rooms
  - WoW Forever's own bosses show their 3D model and creature type; bosses missing on the old dungeons' maps are added
  - Abilities: a row of icons on nearly every original dungeon boss, hover for the game's text (from Classic: WoW Forever
    may have changed some). Hyjal Summit, Barrow Deeps and Onyxia keep their WoW Forever ones
  - Hyjal Summit and Barrow Deeps have entrances for the arrow (Barrow Deeps both of them), and their quests can be tracked
  - the map's legend was hidden behind the map; Lordaeron Captain's loot; The Butcher is gone (an old name of The Baron)

2.77.0  -  the quickest way to a dungeon's quests
  - tracking a dungeon's quests now works out how to get there: on foot, by the flight paths you know, by ship, zeppelin or
    tram, or with your hearthstone, whichever is quickest (compared in seconds, with the real lengths and timetables)
  - the window and the Get ready page list the steps (flight master, fly to, then on foot) with the time; the arrow goes to
    the flight master, the dock or the spot, one after the other, and while you fly it shows what comes next
  - the quests are put in the order that makes the shortest round, ending at the entrance
  - the hearthstone is only used when it's ready and saves two minutes or more. It goes by the inn you're bound to.
  - open the flight map once on each continent so it knows your flight paths; until then they're marked (?)
  - Settings > Quests: "Flights and ships on the way" and "Hearthstone on the way" turn those off
  - fixed: a boss's ability icons stayed on the screen in the other views of a dungeon

2.78.0  -  a much faster auction scan and deal list
  - deals show up while the auction house is still being read, seconds after you press Scan, not after all of it
  - the best deals are checked in detail first; materials and busy items come after (the status line says when the deals
    are done, and you can stop the scan there)
  - "Unchecked": far below its usual price in your earlier scans, its other listings not looked at yet. Click it to look.
  - a lone cheap listing with a known usual price is a deal too now; it never was listed before
  - a changed price only works out that one item again, not the whole auction house (after every purchase, too)
  - the game is asked for details of possible deals and gear only, not every item; vendor prices are remembered
  - new prices don't move the rows while your mouse is on the list
  - stopping a scan halfway keeps the prices read so far; the price history takes a fifth of the memory

2.79.0  -  one look
  - the card look is the only one now. The classic ledger look (leather cover, stitched frame, wax seal) is gone, with its
    switch in Themes and /gl look. Every theme is still there.
  - 379 pictures only the old look used are gone too: 25 MB less
  - the theme picker shows a piece of each theme's own picture
  - updating: delete the old GildedLedger folder first, or the old pictures stay on your disk

2.80.0  -  smaller themes
  - the pictures take 12 MB instead of 57 MB. No theme is gone and every painting is still 2048 x 1024: they were saved again
    from the originals as high quality JPEG, and the small art as PNG
  - the Fire mage painting had a green tint it was never meant to have; fixed
  - the theme picker loads one small sheet instead of every painting at full size
  - updating: delete the old GildedLedger folder first, or the old pictures stay on your disk

2.81.0  -  flips you can finish, and truer prices
  - resale deals only show when the item sells for that price in your earlier scans (or in TSM), people buy it, the amount
    is at most about two days of sales, and nothing cheaper is left on the auction house afterwards. No more "buy 73"
  - "Sells in" replaces Confidence: now (vendor), hours, days or weeks
  - sales per day no longer count auctions that probably just ran out
  - the usual price weighs each price by how long it lasted, and price history now reaches further back
  - values in tooltips, crafting, your bags and disenchanting skip stray cheap listings and hold wild asking prices to a
    tenth over the usual price
  - disenchanting: lesser and greater essences price each other, gear that can't be disenchanted is left out, and a deal
    has to make at least 10% on average

2.82.0  -  the arrow takes the flight
  - lockpicking: the way to a stop is told step by step (flight master, flight, ship, zeppelin, hearthstone, then on foot),
    on the arrow, in the tracker and on the page. It says "on the way to" in the air and goes box to box when you arrive
  - the stop for you is the one you reach soonest, not the nearest as the crow flies, and the run moves on by itself when
    your skill outgrows a stop
  - the same for every other arrow: trainers, recipes, gathering, fishing, mounts, gear and class quests, when it saves a
    minute or more. Settings > "Flights and ships on the way" and "Hearthstone on the way" switch it off
  - at the flight master the step now changes to "Talk to ..." right away (dungeon quests too)

2.83.0  -  lockpicking, checked box by box
  - every box spot comes from spawn records now, with the skill its own lock needs: 340 spots instead of 188. Several were
    under the wrong skill, and the Zoram Strand has 15 boxes for 110, not one
  - each box says what it still gives at your skill: a point every time, most times, now and then, or none. The run skips the
    ones that give nothing
  - the stop for you is the one with the most points for your time: chance, number of boxes, how soon they're back, enemies
    over your level and the way there
  - boxes come back by their kind: seconds on the ship and at Alther's Mill, 3 to 10 minutes elsewhere (you can still set it)
  - boxes you pick where the guide knew none are remembered, and a kind that stops giving points early is dropped
  - lockboxes, doors and tips corrected (Blackrock Depths' doors: from 250, to about 265-270)

2.84.0  -  less lag
  - miners and herbalists: the nodes on your minimap were worked out from scratch ten times a second, slower with every node
    you had seen. Now once a second or when something changes
  - priests, mages, druids and paladins: the buff icon read every buff of everyone around each second. Now each player's are
    kept until the game says they changed, and new faces are read a dozen at a time
  - rogues and enchanters: every ability you used made the addon read all your bags twice. Now only after Pick Lock and
    Disenchant, never in combat, and items without a lock are read once
  - the hitch on an item's tooltip after a scan or a purchase is gone: the price list is made in the background
  - /gl cpu also names the minimap pins, the buff icon and the pickpocket marks

2.85.0  -  ore and herb tracking on the minimap removed
  - gone: the ore and herb nodes on the minimap, the list of nodes seen up, and the minimap check that slid the minimap
    under your mouse. Their switches are gone from Settings, Tools and Professions > Gathering
  - still here: the glow on the node ahead, skill on node tooltips, this session's points and gold, and the arrow to the
    nearest known ore or herb spot. The arrow only works anything out when you ask for it

2.86.0  -  nameplate switches removed
  - gone: the "Show / Hide friendly nameplates" button in the buff window and the nameplate switches in Settings. The addon
    no longer turns nameplates on or off; that's in the game's own Options. If they're on, chat says so once
  - players outside your group are only found while the game's friendly nameplates are on
  - still here: quest marks and the quest glow on mobs, and the pickpocket marks. Each has its own switch in Settings

2.87.0  -  Crafting and Professions are one tab
  - everything from the Crafting tab is now under Professions: Crafting profit, Shopping list, Cooldowns, Merchant's Favor.
    The menu on the left has Leveling first, then the crafting pages, then the gathering ones
  - the red number for cooldowns that are ready sits on Professions now
  - where these notes say "Crafting > ..." it's "Professions > ..." from here on

2.88.0  -  Ledger moved into Home
  - the Ledger and the Gold guide are in Home's menu on the left, under Home. The Ledger tab at the top is gone
  - the Home tab always opens Home itself; the other tabs still open the page you had last
  - messages that said "Home > Tools" say "Tools", which has been its own tab for a while

2.89.0  -  pre-raid and Tier 1 BiS lists for every class, and a wish list that lights up on rolls
  - Gear > BiS lists: the best item for every slot, Pre-raid or Tier 1, for all 9 classes and every spec (30 lists of each),
    with where it comes from and the next best ones. A few items say "Source not known yet": nobody has written it down
  - Gear > Wish list (/gl wish): what you want, sorted by dungeon, per character. Click the star next to an item in a
    dungeon's loot, on the BiS lists or in an item's page in Best in slot; "Wish for everything I'm missing" takes a whole list
  - when a wished item comes up for Need / Greed: a big gold banner and pulsing frame on the roll, gold light round the
    screen, a sound, and Need is suggested. With the game's own roll window you get a banner near the top instead
  - a wished Tier 1 piece also lights up when the token for it drops (Harbinger, Sentinel or Warden, the right one for you)
  - an item you already have doesn't alert. "Show me the alert" on the page tries it; glow and sound can be switched off
  - tooltips say when an item is on your wish list

2.90.0  -  timed crafts pop up when they're ready, a window at boat docks and zeppelin towers, Alts under Home
  - when a craft with a cooldown is ready again (Arcanite, Legionite, Mooncloth, Salt Shaker...) a pop-up says which one and
    on which of your characters, whoever you're playing. It waits until a fight is over, stays 45 seconds, drag it anywhere.
    Settings > Professions switches it off or shows one
  - cooldowns are noted the moment you make the craft, not only from an open profession window. The Salt Shaker counts too
  - transmutes that share one timer are one line, named after the one you made
  - each character has to log in with this version, and make the craft or open its profession window, before its timer is known
  - near a boat dock, zeppelin tower or airship landing a small window shows for each destination when the next one arrives
    and when it leaves. It goes when you walk off; its x hides it until your next dock. Settings > Map & travel switches it off
  - Alts is in Home's menu on the left; its tab at the top is gone

2.90.1  -  the craft pop-up: louder, brighter, shorter
  - a gold "CRAFT READY!" banner and pulsing frame, a bit bigger, in front of other windows
  - an alarm chime, heard even with the game's sound effects turned down (Settings > Professions > "With a sound")
  - it fades out by itself after 8 seconds. In a fight, or while you're away from the keyboard, it waits until you're back

2.91.0  -  tools on Home
  - the panel on the right of Home (Do next and the other cards) is smaller; more rows than fit: scroll in it
  - under it, twelve tools, one click each: wish list, BiS lists, boats, item tracker, assistant and so on. Which ones depends
    on your class and professions: lockboxes for rogues, disenchanting for enchanters, the buff icon for classes with buffs

2.92.0  -  the World tab, rebuilt
  - Zones (new): every zone with its level range on a bar, a line for your level, and how many of its quests you've done.
    "For my level" puts the ones with the most left first. Click one for its map, flight master, dungeons and boats
  - Library books: all 39 are built in now, Questie isn't needed. Where each one lies, who takes it, and the four reward
    steps (the 35 book one was missing). "Closest one I need" points you to the nearest
  - Undermine Reals: which bosses still give you one today, dungeon by dungeon, the four weekly quests, and what your class
    can buy. Counts them whether the game keeps them as an item or a currency
  - Boats: countdown bars, only your side's by default, and a map of the dock
  - Mounts: PvP mounts are level 40, not 60; missing vendors and places added; two names corrected; counts on every kind
  - Class quests: a progress bar for each chain
  - level ranges added for Shen'dralas and corrected for Mount Hyjal. /gl zones opens the new page

2.93.0  -  everything that was quietly broken
  - your Lockpicking skill, talent spec, reputation (Armory and alts), buff ranks and unspent talent points are read the way
    WoW Forever wants it. Before, the addon asked with calls this game doesn't have and got nothing back
  - gear scores and upgrade arrows go by the spec you really play
  - recipes: 216 had old amounts (the game lowered many in November and December). All corrected, 177 missing ones added
    (mostly enchants), trainer prices and the skill each recipe needs too
  - leveling uses the game's own numbers for when a recipe turns yellow, green and grey. The plan stays put when prices
    move a little: it only changes when the new one is at least 10% cheaper (/gl replan starts over). Parts you craft on the
    way (bolts, powder) count toward your points
  - the world map: our pins and buttons no longer cause "action blocked" errors in fights
  - moving Blizzard's windows works for talents and spellbook, professions, inspect, guild, collections and more
  - tooltips show TSM's or Auctionator's price when you haven't scanned the item
  - an alt no longer shows 0 gold after quitting (log in once on the ones that do), and keeps its list of materials
  - shift-clicking an item puts it in our search boxes again
  - flight times: closer (30 yards a second, from 331 timed flights)
  - disenchanting: big purples count as one crystal, green weapons of item level 21-30 give Greater Magic Essence
  - weapon trainers corrected; ready for patch 1.60.2

2.94.0  -  prices without scanning all the time
  - prices shared between players: everyone with Gilded Ledger on your ruleset swaps prices in the background through a hidden
    chat channel. Only prices are sent, never in a fight or a dungeon. A price far off from what you know needs a second
    player to say it too, and buying always asks the auction house first. Settings > Auction house switches it off
  - one price everywhere: tooltips, crafting, leveling and flips use the same one. Your scan while it's fresh, then the newest
    there is (other players, TSM, ForeverPrices, Forever Flip, Auctionator)
  - tooltips always say where the price is from and how old it is
  - "of the Bear" gear shows its own price, not the cheapest of any kind
  - Full scan (new button on Flips): every single auction, about a minute, once in 15 minutes. From the second one on it counts
    which auctions really went, so "sells about 12 a day" is much closer. It can run by itself (Settings, off by default)
  - your price history takes a fraction of the space in the saved file

2.95.0 - Dungeons, gear and vendors brought up to date
- Dungeons: about 840 drops and 28 bosses and events that were missing, and 237 more dungeon quests, many of them WoW Forever's own.
- Dungeon maps: boss spots for The Drowned City, Krol'dok Stronghold, Alcaz Prison, Blackmaw Hold and Shaper's Terrace, from where
  players really fought them (a few bosses without a known spot are left off).
- Drop chances of bosses with 20 kills or more on WoW Forever replace the Classic ones, with the number of kills beside them.
- Gear: 494 items had Classic numbers and now have WoW Forever's; 1,194 new items are in Best in slot and the gear planner.
- Vendors: 238 sellers of crafting materials added, 41 that don't sell them taken out. Levels of 23 pets widened to what was seen.
- Nothing is written on the game's own frames any more: a field of an addon there can get a click refused.
- Data comes in with one command now (tools/updatedata.py on the author's side), so a new patch is quicker to follow.

2.96.0 - Price watch, farming session, quest route and more
Auctions
- Price watch (Auctions > Price watch): items you want at your price. While the auction house is open they are looked up one by
  one, a few seconds apart and only when nothing else is searching; a window with "Look and buy" when one is listed at your price.
- Price over time: a graph for any item (right-click a flip, "Price history" when buying, or /gl price and an item link).
  Materials and watched items keep a price a day for two months.
- How sure is this price: Shaky, Fair or Solid, with the reasons. Deals whose usual price doesn't hold up aren't announced.
- Warnings: buying 40% or more over the usual price, selling far under it, and when a vendor got something the auction house pays
  a lot more for.
- Answers "?price Linen Cloth" in guild, group and whispers (Settings; off until you switch it on).
Out in the world
- Farming session (/gl farm): what you loot, what it's worth and what that makes an hour. Your last runs are kept.
- Quest route (/gl route): the arrow takes you round every quest in your log the quickest way, with flights and ships.
- Nearest repair, vendor, inn or bank by travel time (Tools, or /gl repair, vendor, inn, bank). Needs Questie.
- Rare monsters nearby: a sound and a window with the arrow to it.
- The arrow shows the way back to your body.
- Flight prices in the route planner, noted at the flight masters you talk to.
Dungeons and gear
- Dungeon run window: time, bosses down, loot and your best run. Your own place on the dungeon map, where the game tells it.
- Item tooltips name the boss with the best chance, and how many kills that chance is from.
- Weapon skills: how far each of yours is (Gear > Training).
- A window like this one after an update.

2.96.1 - Less work while you scan
- Auction pages are read over a few frames. Each one held a frame up for 12 to 18 ms.
- The deal list isn't worked out from scratch a second time when the pages are in: only what's no longer listed goes.
- Disenchant values are priced once for each kind and level of gear, not again for every item.
- The gear list waits longer while a scan brings thousands of items.
- Price history is written about 2.5 times as fast.
- Background work takes less of a frame that's already busy, and a page you're watching takes at most a third of one (was half).

2.97.0 - Disenchant buying, one click each
- The page fetches the listings of the next dozen deals ahead of time, so a click buys at once: no window, no waiting for a search and
  no second click. A piece of gear's buyout never changes while it's listed, so what the button says is what you pay. If somebody was
  faster nothing is spent.
- The buy box always shows the deal that makes the most per click; short of gold, the one that makes the most for each gold spent.
  Click it, roll the mouse wheel over it, or set a key under Key Bindings > AddOns.
- Quick scan: asks only for green, blue and purple weapons and armor, cheapest first, and ends where nothing can pay off. "Keep
  looking" does it again every 30 seconds once nothing is left to buy.
- Materials' prices older than half an hour are looked up again before you buy on them.
- The chance that one gives back its price; a least return of 10, 25 or 50%; a limit on what you spend; what to expect in materials and
  how many days of sales that is. Gear that brings more sold as gear isn't offered.
- Your own disenchants count: mixed with the known odds from the first one.
- Buying one item no longer works out every deal again.

2.97.1 - Buying that works, safer scans, better item data
- Disenchant page: one-click buying. The game sells only from the last item searched, so most of 2.97.0's clicks did nothing. The next
  deal is now fetched on its own, always one ahead. A row you click stays ready until you buy it.
- A price with copper in it could say "somebody else bought it" although it was yours. The addon now waits for the real answer, here
  and in the normal buy window. If another search came in between, it says so and looks again.
- 1,813 more items that can't be disenchanted are left out (five wands on sale looked like profit). Better odds for low level blues,
  item level 56+ greens and purples.
- Vendor prices come from the game's own tooltip line, which is right where the item data isn't.
- Scans no longer stop at a listing above 214,748 gold.
- The game drops an addon's whole saved file, without a word, once it holds too many different values. Old prices of your other
  auction houses are now cleared before that can happen; your ledger, lists and settings never are.
- Selling: recipes go up in whole silver (the game refuses copper on them), single items at 1 silver or more, and a sold stack shows
  its price for each one.
- Ledger: equal sales past the first 50 mails are counted.
- The auction house queue starts again by itself if the game stops answering.
- Gear: stats and item levels of 4,857 items corrected and 1,958 added; missing class set pieces added to the three raids.
- Fixed: Dungeons > Trash and Class quests > "Say the next step in chat" gave errors. Mounts: the first swift mount is free by quest.

2.97.2 - Bag clicks and an honest ledger
- Items in your bags: three things here could make the game refuse a click on a bag item (quest items too) with "blocked from an action":
  the vendor loss warning listened to the game's own "use item" function, our windows filled the game's own tooltip, and the hidden
  experience bar was hooked. The warning now reads the merchant's buyback list, our windows have a tooltip of their own, and the
  bar is left alone.
- Ledger: WoW Forever no longer says when the mailbox closes, so sales you left in the mail were booked again at every visit. They now
  count once. (Lines booked twice before stay: they can't be told from real equal sales.)
- The map pin waits until the world map is closed, the buff button no longer asks for a player's distance in a fight, and answering
  price questions in chat turns itself off if the game refuses it.

2.97.3 - Names and essences
- Names: WoW Forever writes players as "First Surname", but gives your own name as the first name only. The addon didn't see that they
  were the same person, so it could alert you about your own group or trade post, list you among your guild's attunements, and split one
  player over two lines on the loot roll card. Two players who share a first name are kept apart now too.
- Disenchant buying: when the game ignored a click, the button could stay stuck until the auction house was closed (2.97.1 and 2.97.2).
- Essences: a greater essence splits into three lesser and back for free. Crafting costs, the leveling plan and the shopping list now
  buy whichever size is cheaper (by 5% or more) and say "Convert", and disenchant values know it too.

2.98.0 - Shift-click to the auction house
- Shift-click an item in your bags, on your character, in a chat link or in the addon's lists and the auction house looks for it:
  on the game's Buy tab the name goes in the search box and the search starts by itself. With the addon's window open it goes there:
  the Sell page picks the item, and Flips, Disenchant, Crafting and Price watch filter to it. With a chat line open it's linked in
  chat, as always. Settings > "Shift-click searches the auction house" switches it off.
- Item descriptions: hovering an item anywhere in the addon shows the game's full description. New on crafts and their materials, the
  shopping list, the ledger, gathering, enchants, Favor crates, the leveling plan, trade posts, search results, "Gold right now" on
  the home page, the farming window and the pop-ups. Shift-click and ctrl-click (try it on) work on more lists too.
- Items the game hadn't loaded yet showed an almost empty box until you hovered them again; the description now fills in by itself.

2.98.1 - Checked against the game's own rules
- The whole addon was run against a simulated game built from Blizzard's own documentation of every function and event. What it found:
- Group invites: "accept invites from friends" read the inviter's id from the wrong place, so Battle.net friends weren't recognised.
- Leveling and crafting: owning the other size of an essence could break the plan (2.97.3 and 2.98.0), and so could a recipe that makes no
  item, such as an enchant.
- Gear too low to disenchant no longer causes an error in the tooltip, the Sell page or the loot roll card.
- A mount you just learned shows up as owned right away, and the minimap button bar takes buttons with a fixed layer properly.

2.98.2 - Buffing others, and a fuller disenchant list
- Buffing players outside your group: WoW Forever ignores a cast aimed at a nameplate, so the click did nothing. The button now targets
  them by name, casts, and gives you your own target back. If that doesn't work on somebody it says so and moves on to the next.
- Ranks shown in the spellbook that you haven't learned yet are no longer counted as yours; the button could aim one of those.
- Disenchant: the least profit set for flips no longer hides disenchant deals. Gear that pays but stays under the "Has to bring" limit is
  listed in grey and never bought by the buy box. New choice "Any".
- Disenchant: all material prices older than half an hour are looked up before a quick scan (it works without a full scan too). An old price
  that was too low hid deals and ended the scan early. A scan that gets interrupted keeps what it found.

2.98.3 - Lighter in dungeons
- Inside a dungeon, raid or battleground, background work (gear ranking, prices, deal lists) waits while you fight and keeps to 1 ms a frame
  between fights; no item data is asked for from the server either. With the window open it works as before.
- Quest glow and quest marks show nothing in a dungeon, but read the whole quest log again at every kill. They sleep until you leave.
- Other players' and mobs' casts are no longer looked at, nor their buffs while you fight, nor your group's quest progress in a dungeon.
- The dungeon run window prices a pull's loot once, after the fight, not at every item and coin.
- Swapping weapons in a dungeon no longer ranks all gear anew each time. Pickpocket marks are looked at less often in a fight.
- A new home for your hearthstone is noticed again after using it.

2.98.4 - Buff report
- "/gl buff report" shows what the game did with your last eight presses of the buff button, ready to copy (no player names in it).
  It's at the end of /gl cpu too.
- Ranking gear held one frame for 12.7 ms at its start; it pauses there now.

2.99.0 - Flips you can trust
- Resale deals go by a more careful price. An item that has been getting cheaper, or that somebody pushed up for a day or two, was still
  measured against its old price. In simulated auction houses with known buyers, far more of the suggested deals now sell at a profit.
- Items whose price is falling: the price is carried on to when yours would sell, fewer are suggested, and they're never "High".
- When half of what's listed is cheaper than the usual price, that is what it sells for now.
- What you buy to resell is remembered for two days, so the same item isn't suggested again and again until you sit on a pile.
- A new auction house says how many more scans resale deals need.
- Pages redraw less while you buy one thing after another, Home works out its list once instead of twice, and long craft lists are
  sorted a bit per frame.

2.100.0 - Macros
- New page Tools > Macros (/gl macros): 120 ready macros, ten or more for every class and ten for everyone. Each says what it does, which
  spells it uses and what you still have to learn.
- "Make macro" makes it and puts it on your mouse, ready to drop on an action bar. "Copy" selects the text for Ctrl+C.
- The text can be changed before you make it. Macros you already have are never changed; the same one is never made twice.
- For this character only, or for all of them.

2.100.1 - A better What's New window
- The window after an update has your theme's picture on top and a card for every change, with an icon and a short explanation. Click a
  card marked Open to go straight to that page. Escape closes it, and it can be switched off right there.

2.101.0 - Gear by level
- New page Gear > Gear by level (/gl levelgear): pick any class, spec and level from 1 to 60 and see the best piece for every slot, how to
  get it (quest giver, chain, boss, drop chance, vendor, reputation, recipe), the next best pieces, and an arrow to the place.
- World drops, trash drops and very rare drops are kept apart as tips; PvP gear and raids can be counted in.
- Where gear comes from was read again for WoW Forever: 10,300 pieces have a source now (8,400 before), old raid gear that isn't in the game
  is gone, and about 570 new pieces were added. The Best in slot page uses the same data.
- "Of the Monkey" style gear is ranked by its real rolls. A second weapon counts less than it did, as simulations of WoW Forever show.

2.101.1 - Buying with Merchant's Favor
- The shop window sells things for Merchant's Favor, Tarnished Undermine Reals, marks and other tokens itself: it shows the cost and what you
  have, and asks for a second click before spending them. No need to change to the game's window any more.
- "Game window" shows the game's shop again. The game could place it far off the screen while ours was open. A "Gilded Ledger window"
  button above it takes you back.

2.102.0 - Yours against this
- The Need / Greed window is new: what you wear on the left, what dropped on the right, how much better it is in the middle, and each stat as two bars.
- The suggested choice is the big button. Your party's choices show while you decide; once you've chosen, everyone's rolls take the place of the stats.
- Several rolls at once: one is open, the others wait as slim bars with their own buttons. Click a bar to open it.
- Something that isn't an upgrade shows what it's worth instead: auction house, disenchanted and vendor.
- With the addon Pawn installed, its upgrade percentage is used in the roll window, in tooltips and in the Armory, and the stat weights of your scale (your own scales too) on the gear pages for your own spec. Without Pawn nothing changes: Gilded Ledger's own weights.
- Trinkets still use Gilded Ledger's own score: Pawn doesn't rate them.
- Settings > Looting > "Judge gear with Pawn" turns it off.
- The test roll now picks a piece for your class and level, so there's something to compare.

2.102.1 - The game's own shop, whole again
- Switching from Gilded Ledger's shop to the game's own window left out the prices and stretched the "Merchant" tab across the screen. Both are right again.
- The game's window was made tiny while ours was open, and the game measured its words at that size. It now keeps its size and waits off the screen instead.
- Gear finder: opening a piece that comes from reputation or PvP gave an error instead of its details.

2.103.0 - Buff reminders
- A row of icons shows only what's missing or running out. Click one to cast, eat, drink or apply it. It goes away during fights and comes back after.
- You: your class's own buffs, armors, aspects, auras, blessings, shields and Shadowform, a missing or dead pet or demon, a healthstone, rogue poisons for each hand, shaman imbues, sharpening stones, weightstones, oils and imbue scrolls.
- Food and elixirs: the best you carry of each kind for your spec. Flasks only in dungeons and raids, or on a ready check.
- From your group: Fortitude, Intellect, Mark of the Wild or a blessing when someone there can give it. The click asks them in chat.
- On a ready check it also shows who in the group is missing those, and buff food in dungeons. The click tells the group.
- It remembers which poison, armor, aspect, imbue or demon you use and offers that one. Shift-click an icon for another.
- Right-click an icon: not now. Shift-right-click: never.
- Drag an icon, or the grip at the left end, to move the row. Right-click the grip to lock it. Settings has a "Move it" button, and /gl remind does the same.
- Settings > Buff reminders: what to watch, where, how early and how big. Buffs on your old reminder list are still watched. "Show one" shows an example.

2.103.1 - Lighter in the background
- The check for boats and zeppelins near you asks for your place once instead of once per dock.
- With Pawn installed, its scales are read at most every 15 seconds instead of every 2.
- /gl cpu now lists the buff reminders and the time Pawn takes.

2.103.2 - Diagnostics open every time
- Diagnostics now always opens its window to copy from. One thing that couldn't be read used to stop the whole report without a word; the report now names that part and goes on.
- The window comes up at once. At the auction house, the live search's answer is added when it arrives.
- It opens in front of every other window.

2.103.3 - Diagnostics, the cause
- What stopped the diagnostics report: it asked about a fishing lure and got no answer at all when none was on. Fixed.

2.104.0 - Quest glow, and only that
- The glow is for quest things only now: things to pick up or use, corpses that hold your quest item, and quest mobs. Herbs, ore, skinnable corpses, chests and fishing pools no longer glow.
- Eight new looks, drawn for this and animated: a bouncy arrow, a hopping quest mark, a glove that taps, a saucer with its beam, a party balloon, fireflies, a lock-on frame and a spotlight. They float above the thing instead of covering it.
- Seven colors, one of them a slow rainbow. The name and your progress sit in a small dark label; quest mobs show only the progress.
- One window for all of it (/gl glow): the On / Off switch at the top, the looks, color, size, reach and the rest. Tools, the home page and Settings each have one line that leads there.
- The arrow to the nearest ore, herb or node is gone, with its buttons, commands and key. "Where to farm" on the Leveling page stays; its Go button points to the middle of the farming zone.
- The light over lockboxes during a lockpicking run stays as it was.

2.105.0 - A calmer leveling page
- Profession leveling has one clear order now: the profession and your skill with a full-width bar, the views beside it (Steps, Shopping list, Missing recipes), then the steps and the step you're on.
- One line under the bar says what's left: how many steps to your goal and about what they cost.
- A recipe you don't know yet is a note on its step instead of a line of its own, so the list is about half as long. The button to go and learn it is on the step's card.
- Everything you set once is behind one Options button: cheapest or classic route, the skills to plan between, your bags, parts, smelting and vendoring.
- Gathering professions: the color is only on the skill-up column, and zones and nodes lost their filler lines.
- With the quest glow on, the game's own small icon no longer shows over every innkeeper, vendor and trainer you walk up to. If you use the game's Interact Key yourself, it stays.

2.106.0 - A shopping list you can keep on screen
- The shopping list has a window of its own. It opens when you add a craft or a whole leveling guide, and counts each material as it lands in your bags. What you have enough of sinks to the bottom.
- Click the line under its title to choose what it shows: everything, one leveling guide, or one craft. The x beside a guide or a craft takes just that one off the list.
- Clear empties whatever it's showing (two clicks). Click a material to find it at the auction house or get the arrow to a vendor; right-click for the arrow to where it's sold, gathered or dropped. At a vendor who sells some of it, a button buys it.
- Drag it anywhere, fold it with -, close it with x. Pop out on the Shopping list page or /gl shop brings it back. Settings > Professions turns it off.
- Adding a leveling guide twice no longer doubles the list: it replaces the one from before, and leaves out the steps you're past.
- The list counts down as you craft, so it doesn't ask again for materials you've just used.

2.107.0 - Leveling: what to make now
- The leveling page opens on the one thing to make now: how far into the step you are, what it needs with a bar that fills as you gather, what it costs, and the next three things after it. Click one of those to look ahead.
- Shop for this, or Shop for the whole guide, puts the materials on the shopping list window. If you don't know the recipe yet, the first button takes you to it.
- All steps has the whole route, the shopping list and the missing recipes, as before.
- Pick a profession by clicking its name at the top; each shows your skill.
- The game's own little icons (a bag, a hearthstone, a grey ?) over NPCs are gone whenever the quest glow is on. Last version left them on if the game's Interact Key setting was on, which box runs and fishing could leave behind. Settings > Hide the game's icons over NPCs brings them back.

2.108.0 - Quest glow finds more quest objects
- The quest glow now marks quest objects whose name doesn't give them away, like a pile of leaves with something hidden in it. It asks the game: the cursor it would show over the object, and your quest log.
- An object that gave you a quest item once is known from then on, with your progress, until you have all you need.
- Objects are picked out as you walk up, not only once you can reach them.
- If another addon switches off the game settings the glow needs, they're set again. If it keeps doing that, the glow window says so.
- The diagnostics report has a part on the quest glow: what was in front of you, and why it was or wasn't marked.

2.109.0 - No more health bars over every NPC
- With the quest glow on, NPCs you walk past no longer get a health bar (or the game's little icon). The glow needs the game to put a nameplate on what's in front of you; that's now switched on only while it's a quest object, and off again after. Friendly nameplates you turned on yourself aren't touched.
- In a fight the game doesn't let addons change this, so a quest object you walk up to mid-fight is marked when the fight ends.

2.110.0 - Quest glow on the Home page
- Home has a strip for the quest glow: a switch, and its eight looks. Click one to use it (that also turns the glow on). Options opens its window for color, size and reach.
- The shopping list window has a button under Tools on Home.

2.111.0 - What's New, with everything you missed
- The What's New window lists the updates before this one down its left side. The ones since you last played are marked New; click one to see what it changed.
- Click the line with the version at the bottom right of the window to open it any time, or type /gl news.
