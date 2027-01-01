-- Part of Gilded Ledger (GPL-3.0-or-later). Food, elixirs, flasks, scrolls, poisons and weapon stones of WoW Forever, from wowsims/forever
-- (MIT, Copyright 2022 wowsims team). Made by tools/buffitems.py; don't edit. See CREDITS.txt.
-- [item] = { kind, level, the buff's spell, what it doesn't stack with, { stats } }
local _, GL = ...
GL.BUFF_ITEMS = {
[724]={"food",5,1248384,"food",{str=3}}, -- Goretusk Liver Pie
[787]={"food",10,1249503,"food",{ap=6,rap=6}}, -- Slitherskin Mackerel
[954]={"scroll",10,8118,"scroll 29/0",{str=5}}, -- Scroll of Strength
[955]={"scroll",5,8096,"scroll 29/3",{int=4}}, -- Scroll of Intellect
[1017]={"food",15,1248387,"food",{agi=5}}, -- Seasoned Wolf Kabob
[1082]={"food",5,1248383,"food",{int=3}}, -- Redridge Goulash
[1180]={"scroll",5,8099,"scroll 29/2",{sta=4}}, -- Scroll of Stamina
[1181]={"scroll",10,8112,"scroll 29/4",{spi=3}}, -- Scroll of Spirit
[1254]={"lock",28,758,"1254"}, -- Lesser Firestone
[1477]={"scroll",25,8116,"scroll 29/1",{agi=9}}, -- Scroll of Agility II
[1478]={"scroll",15,8094,"scroll 674/1",{armor=120}}, -- Scroll of Protection II
[1711]={"scroll",20,8100,"scroll 29/2",{sta=8}}, -- Scroll of Stamina II
[1712]={"scroll",15,8113,"scroll 29/4",{spi=7}}, -- Scroll of Spirit II
[2289]={"scroll",25,8119,"scroll 29/0",{str=9}}, -- Scroll of Strength II
[2290]={"scroll",20,8097,"scroll 29/3",{int=8}}, -- Scroll of Intellect II
[2454]={"elixir",5,2367,"29/0",{str=4}}, -- Elixir of Minor Strength
[2457]={"elixir",2,2374,"29/1",{agi=4}}, -- Elixir of Minor Agility
[2458]={"elixir",2,2378,"34/0",{hp=27}}, -- Elixir of Minor Fortitude
[2680]={"food",10,1248378,"food",{agi=1}}, -- Spiced Wolf Meat
[2681]={"food",10,1248380,"food",{str=1}}, -- Roasted Boar Meat
[2682]={"food",10,1248379,"food",{int=1}}, -- Cooked Crab Claw
[2683]={"food",5,1248383,"food",{int=3}}, -- Crab Cake
[2684]={"food",5,1248382,"food",{agi=3}}, -- Coyote Steak
[2685]={"food",15,1248389,"food",{str=5}}, -- Succulent Pork Ribs
[2687]={"food",5,1248384,"food",{str=3}}, -- Dry Pork Ribs
[2862]={"blade",5,2828,"2862"}, -- Rough Sharpening Stone
[2863]={"blade",5,2829,"2863"}, -- Coarse Sharpening Stone
[2871]={"blade",15,2830,"2871"}, -- Heavy Sharpening Stone
[2888]={"food",10,1248380,"food",{str=1}}, -- Beer Basted Boar Ribs
[2892]={"poison",30,2823,"2892"}, -- Deadly Poison
[2893]={"poison",38,2824,"2893"}, -- Deadly Poison II
[3012]={"scroll",10,8115,"scroll 29/1",{agi=5}}, -- Scroll of Agility
[3013]={"scroll",10,8091,"scroll 674/1",{armor=60}}, -- Scroll of Protection
[3220]={"food",5,1248384,"food",{str=3}}, -- Blood Sausage
[3239]={"blunt",5,3112,"3239"}, -- Rough Weightstone
[3240]={"blunt",5,3113,"3240"}, -- Coarse Weightstone
[3241]={"blunt",15,3114,"3241"}, -- Heavy Weightstone
[3382]={"elixir",8,3219,"161/0",{hp5=2}}, -- Minor Troll's Blood Elixir
[3383]={"elixir",10,3166,"29/3",{int=3}}, -- Elixir of Wisdom
[3388]={"elixir",15,3222,"161/0",{hp5=6}}, -- Lesser Troll's Blood Elixir
[3389]={"elixir",16,3220,"674/1",{armor=150}}, -- Elixir of Lesser Defense
[3390]={"elixir",18,3160,"29/1",{agi=8}}, -- Elixir of Lesser Agility
[3391]={"elixir",20,3164,"29/0",{str=8}}, -- Elixir of Ogre Strength
[3662]={"food",5,1248382,"food",{agi=3}}, -- Crocolisk Steak
[3663]={"food",10,1248381,"food",{sta=3}}, -- Murloc Fin Soup
[3664]={"food",15,1248387,"food",{agi=5}}, -- Crocolisk Gumbo
[3665]={"food",15,1248386,"food",{sta=5}}, -- Curiously Tasty Omelet
[3666]={"food",15,1248386,"food",{sta=5}}, -- Gooey Spider Cake
[3726]={"food",5,1248384,"food",{str=3}}, -- Big Bear Steak
[3727]={"food",15,1248387,"food",{agi=5}}, -- Hot Lion Chops
[3728]={"food",25,1248391,"food",{agi=10}}, -- Tasty Lion Steak
[3729]={"food",15,1248386,"food",{sta=5}}, -- Soothing Turtle Bisque
[3825]={"elixir",25,3593,"34/0",{hp=120}}, -- Elixir of Lesser Fortitude
[3826]={"elixir",26,3223,"161/0",{hp5=12}}, -- Troll's Blood Elixir
[4419]={"scroll",35,8098,"scroll 29/3",{int=12}}, -- Scroll of Intellect III
[4421]={"scroll",30,8095,"scroll 674/1",{armor=180}}, -- Scroll of Protection III
[4422]={"scroll",35,8101,"scroll 29/2",{sta=12}}, -- Scroll of Stamina III
[4424]={"scroll",30,8114,"scroll 29/4",{spi=11}}, -- Scroll of Spirit III
[4425]={"scroll",40,8117,"scroll 29/1",{agi=13}}, -- Scroll of Agility III
[4426]={"scroll",40,8120,"scroll 29/0",{str=13}}, -- Scroll of Strength III
[4457]={"food",25,1248392,"food",{int=10}}, -- Barbecued Buzzard Wing
[4592]={"food",5,1249506,"food",{ap=10,rap=10}}, -- Longjaw Mud Snapper
[5095]={"food",5,1249501,"food",{sp=1}}, -- Rainbow Fin Albacore
[5472]={"food",10,1248377,"food",{sta=1}}, -- Kaldorei Spider Kabob
[5474]={"food",10,1248377,"food",{sta=1}}, -- Roasted Kodo Meat
[5477]={"food",10,1248379,"food",{int=1}}, -- Strider Stew
[5479]={"food",5,1248381,"food",{sta=3}}, -- Crispy Lizard Tail
[5480]={"food",15,1248389,"food",{str=5}}, -- Lean Venison
[5522]={"lock",36,1237152,"5522"}, -- Spellstone
[5525]={"food",10,1248377,"food",{sta=1}}, -- Boiled Clams
[5526]={"food",5,1248381,"food",{sta=3}}, -- Clam Chowder
[5527]={"food",15,1248386,"food",{sta=5}}, -- Goblin Deviled Clams
[5997]={"elixir",5,673,"674/1",{armor=50}}, -- Elixir of Minor Defense
[6038]={"food",25,1248390,"food",{sta=10}}, -- Giant Clam Scorcho
[6290]={"food",10,1249500,"food",{ap=2,rap=2}}, -- Brilliant Smallfish
[6373]={"elixir",18,7844,"13/4",{fire=10}}, -- Elixir of Fire Power
[6662]={"elixir",8,8212,"29/0",{str=8}}, -- Elixir of Giant Growth
[6887]={"food",35,1249513,"food",{sp=22}}, -- Spotted Yellowtail
[6888]={"food",10,1248377,"food",{sta=1}}, -- Herb Baked Egg
[6890]={"food",10,1248380,"food",{str=1}}, -- Smoked Bear Meat
[6947]={"poison",20,8679,"6947"}, -- Instant Poison
[6949]={"poison",28,8686,"6949"}, -- Instant Poison II
[6950]={"poison",36,8688,"6950"}, -- Instant Poison III
[7806]={"food",5,5004,"food",{sta=2,spi=2}}, -- Lollipop
[7807]={"food",5,5004,"food",{sta=2,spi=2}}, -- Candy Bar
[7808]={"food",5,5004,"food",{sta=2,spi=2}}, -- Chocolate Square
[7964]={"blade",25,9900,"7964"}, -- Solid Sharpening Stone
[7965]={"blunt",25,9903,"7965"}, -- Solid Weightstone
[8364]={"food",25,1249509,"food",{ap=20,rap=20}}, -- Mithril Head Trout
[8410]={"elixir",1,10667,"Zanza",{str=25}}, -- R.O.I.D.S.
[8411]={"elixir",1,10668,"Zanza",{sta=25}}, -- Lung Juice Cocktail
[8412]={"elixir",1,10669,"Zanza",{agi=25}}, -- Ground Scorpok Assay
[8423]={"elixir",1,10692,"Zanza",{int=25}}, -- Cerebral Cortex Compound
[8424]={"elixir",1,10693,"Zanza",{spi=25}}, -- Gizzard Gum
[8926]={"poison",44,11338,"8926"}, -- Instant Poison IV
[8927]={"poison",52,11339,"8927"}, -- Instant Poison V
[8928]={"poison",60,11340,"8928"}, -- Instant Poison VI
[8949]={"elixir",27,11328,"29/1",{agi=15}}, -- Elixir of Agility
[8951]={"elixir",29,11349,"674/1",{armor=250}}, -- Elixir of Defense
[8984]={"poison",46,11355,"8984"}, -- Deadly Poison III
[8985]={"poison",54,11356,"8985"}, -- Deadly Poison IV
[9155]={"elixir",37,11390,"13/126",{sp=20}}, -- Arcane Elixir
[9179]={"elixir",37,11396,"29/3",{int=25}}, -- Elixir of Greater Intellect
[9187]={"elixir",38,11334,"29/1",{agi=25}}, -- Elixir of Greater Agility
[9206]={"elixir",48,11405,"29/0",{str=25}}, -- Elixir of Greater Strength
[9264]={"elixir",40,11474,"13/32",{shadow=40}}, -- Elixir of Shadow Power
[10305]={"scroll",45,12175,"scroll 674/1",{armor=240}}, -- Scroll of Protection IV
[10306]={"scroll",45,12177,"scroll 29/4",{spi=15}}, -- Scroll of Spirit IV
[10307]={"scroll",50,12178,"scroll 29/2",{sta=16}}, -- Scroll of Stamina IV
[10308]={"scroll",50,12176,"scroll 29/3",{int=16}}, -- Scroll of Intellect IV
[10309]={"scroll",55,12174,"scroll 29/1",{agi=17}}, -- Scroll of Agility IV
[10310]={"scroll",55,12179,"scroll 29/0",{str=17}}, -- Scroll of Strength IV
[11584]={"food",5,5004,"food",{sta=2,spi=2}}, -- Cactus Apple Surprise
[12209]={"food",15,1248387,"food",{agi=5}}, -- Lean Wolf Steak
[12210]={"food",15,1248388,"food",{int=5}}, -- Roast Raptor
[12212]={"food",35,1248395,"food",{agi=15}}, -- Jungle Stew
[12213]={"food",5,1248381,"food",{sta=3}}, -- Carrion Surprise
[12214]={"food",15,1248386,"food",{sta=5}}, -- Mystery Stew
[12215]={"food",25,1248390,"food",{sta=10}}, -- Heavy Kodo Stew
[12216]={"food",25,1248392,"food",{int=10}}, -- Spiced Chili Crab
[12218]={"food",35,1248394,"food",{sta=15}}, -- Monster Omelet
[12224]={"food",10,1248379,"food",{int=1}}, -- Crispy Bat Wing
[12404]={"blade",35,16138,"12404"}, -- Dense Sharpening Stone
[12451]={"elixir",60,16323,"12451",{str=30}}, -- Juju Power
[12460]={"elixir",60,16329,"12460",{ap=40,rap=40}}, -- Juju Might
[12643]={"blunt",35,16622,"12643"}, -- Dense Weightstone
[12820]={"elixir",45,17038,"99/0",{ap=35}}, -- Winterfall Firewater
[13445]={"elixir",43,11348,"674/1",{armor=450}}, -- Elixir of Greater Defense
[13447]={"elixir",38,17535,"29/3",{int=18,spi=18}}, -- Elixir of the Sages
[13452]={"elixir",46,17538,"290/0",{agi=25}}, -- Elixir of the Mongoose
[13453]={"elixir",45,17537,"29/0",{str=18,sta=18}}, -- Elixir of Brute Force
[13454]={"elixir",47,17539,"13/126",{sp=35}}, -- Greater Arcane Elixir
[13510]={"flask",50,17626,"flask",{hp=1200}}, -- Flask of the Titans
[13511]={"flask",50,17627,"flask",{mana=2000}}, -- Flask of Distilled Wisdom
[13512]={"flask",50,17628,"flask",{sp=150}}, -- Flask of Supreme Power
[13602]={"lock",48,1237156,"13602"}, -- Greater Spellstone
[13603]={"lock",60,1237159,"13603"}, -- Major Spellstone
[13699]={"lock",36,17945,"13699"}, -- Firestone
[13700]={"lock",46,17947,"13700"}, -- Greater Firestone
[13701]={"lock",56,17949,"13701"}, -- Major Firestone
[13851]={"food",25,1248391,"food",{agi=10}}, -- Hot Wolf Ribs
[13927]={"food",35,1249512,"food",{ap=30,rap=30}}, -- Cooked Glossy Mightfish
[13928]={"food",35,1249522,"food",{critp=1}}, -- Grilled Squid
[13929]={"food",35,1249522,"food",{critp=1}}, -- Hot Smoked Bass
[13931]={"food",35,1249513,"food",{sp=22}}, -- Nightfin Soup
[13932]={"food",35,1249515,"food",{ap=40,rap=40}}, -- Poached Sunscale Salmon
[13933]={"food",45,1249516,"food",{sp=28}}, -- Lobster Stew
[13934]={"food",45,1249515,"food",{ap=40,rap=40}}, -- Mightfish Steak
[13935]={"food",45,1249516,"food",{sp=28}}, -- Baked Salmon
[16766]={"food",35,1248394,"food",{sta=15}}, -- Undermine Clam Chowder
[16971]={"food",40,10256,"food",{sta=12,spi=12}}, -- Clamlette Surprise
[17048]={"elixir",1,20875,"Rum",{sta=10}}, -- Rumsey Rum
[17197]={"food",10,5004,"food",{sta=2,spi=2}}, -- Gingerbread Cookie
[17198]={"food",10,21149,"food",{sta=2,spi=2}}, -- Egg Nog
[17222]={"food",35,1248394,"food",{sta=15}}, -- Spider Sausage
[17708]={"elixir",28,21920,"13/16",{frost=15}}, -- Elixir of Frost Power
[18045]={"food",35,1248395,"food",{agi=15}}, -- Tender Wolf Steak
[18254]={"food",35,1248396,"food",{int=15}}, -- Runn Tum Tuber Surprise
[18262]={"melee",50,22756,"18262"}, -- Elemental Sharpening Stone
[18269]={"elixir",1,22789,"Rum",{sta=10}}, -- Gordok Green Grog
[18284]={"elixir",1,22790,"Rum",{int=0,spi=25}}, -- Kreeg's Stout Beatdown
[20074]={"food",25,1248391,"food",{agi=10}}, -- Heavy Crocolisk Stew
[20452]={"food",45,1248401,"food",{str=20}}, -- Smoked Desert Dumplings
[20709]={"elixir",1,25037,"Rum",{sta=5}}, -- Rumsey Rum Light
[20744]={"wizard",5,25117,"20744"}, -- Minor Wizard Oil
[20745]={"manaoil",20,25118,"20745"}, -- Minor Mana Oil
[20746]={"wizard",30,25119,"20746"}, -- Lesser Wizard Oil
[20747]={"manaoil",40,25120,"20747"}, -- Lesser Mana Oil
[20750]={"wizard",40,25121,"20750"}, -- Wizard Oil
[20844]={"poison",60,25351,"20844"}, -- Deadly Poison V
[21023]={"food",45,25660,"food",{sta=25}}, -- Dirge's Kickin' Chimaerok Chops
[21072]={"food",10,1249504,"food",{sp=4}}, -- Smoked Sagefish
[21114]={"elixir",1,25722,"Rum",{sta=10}}, -- Rumsey Rum Dark
[21151]={"elixir",1,25804,"Rum",{sta=15}}, -- Rumsey Rum Black Label
[21217]={"food",30,1249507,"food",{sp=7}}, -- Sagefish Delight
[21546]={"elixir",40,1310077,"13/2",{holy=40}}, -- Elixir of Holy Power
[246948]={"elixir",45,17038,"99/0",{ap=35}}, -- Distilled Firewater
[247754]={"elixir",5,1245244,"13/126",{sp=5}}, -- Minor Arcane Elixir
[247755]={"elixir",5,1245249,"13/1",{wd=1}}, -- Elixir of Minor Force
[249865]={"food",5,1249920,"food",{heal=2}}, -- Peace Tea
[249866]={"food",5,1249921,"food",{heal=7}}, -- Royal Tea
[249867]={"food",15,1249922,"food",{heal=11}}, -- Root Tea
[249868]={"food",25,1249923,"food",{heal=22}}, -- Triage Tea
[249869]={"food",35,1249924,"food",{heal=33}}, -- Sunny Tea
[249870]={"food",45,1249925,"food",{heal=44}}, -- Sage's Tea
[249871]={"food",5,1249914,"food",{spi=1}}, -- Venomous Smoothie
[249872]={"food",5,1249915,"food",{spi=3}}, -- Slimy Smoothie
[249873]={"food",15,1249916,"food",{spi=5}}, -- Mrrggl Smrrthle
[249874]={"food",25,1249917,"food",{spi=10}}, -- Calcified Smoothie
[249875]={"food",35,1249918,"food",{spi=15}}, -- Spicy Smoothie
[249876]={"food",45,1249919,"food",{spi=20}}, -- Wicked Smoothie
[250065]={"food",35,1248397,"food",{str=15}}, -- Savory Stag Sliders
[250066]={"food",45,1248400,"food",{int=20}}, -- Soaring Pamplona
[250067]={"food",45,1248400,"food",{int=20}}, -- Bat Hachee
[250068]={"food",45,1248398,"food",{sta=20}}, -- Savory Turtle Stew
[250069]={"food",45,1248399,"food",{agi=20}}, -- Flank au Poivre
[250070]={"food",45,1248401,"food",{str=20}}, -- Bear Bruscitti
[250071]={"food",45,1248401,"food",{str=20}}, -- Steaming Stag Steak
[250072]={"food",45,1248399,"food",{agi=20}}, -- Swiftstrike Steak
[250073]={"food",25,1248392,"food",{int=10}}, -- Raging Raptor Ribs
[250074]={"food",25,1248393,"food",{str=10}}, -- Bear Brisket
[250075]={"food",45,1248400,"food",{int=20}}, -- Prehistoric Pulled Raptor
[250076]={"food",35,1248396,"food",{int=15}}, -- Raptor Rouladen
[250077]={"food",5,1248383,"food",{int=3}}, -- Twice-Spiced Raptor Slice
[250078]={"food",25,1248390,"food",{sta=10}}, -- Giant Scrambled Eggs
[250079]={"food",10,1248379,"food",{int=1}}, -- Tasty Raptor Bites
[250080]={"food",5,1248381,"food",{sta=3}}, -- Breakfast Omelette
[250081]={"food",45,1248398,"food",{sta=20}}, -- Clam Linguine
[250328]={"elixir",55,1250918,"29/1",{agi=25,int=25}}, -- Elixir of Cunning
[250329]={"elixir",55,1250920,"34/0",{hp=400,armor=500}}, -- Elixir of the Phalanx
[250330]={"elixir",5,1250922,"135/126",{heal=10}}, -- Minor Cleric's Elixir
[250331]={"elixir",25,1250924,"135/126",{heal=20}}, -- Lesser Cleric's Elixir
[250332]={"elixir",45,1250925,"135/126",{heal=30}}, -- Cleric's Elixir
[250333]={"elixir",55,1250926,"135/126",{heal=40}}, -- Greater Cleric's Elixir
[250334]={"elixir",45,1250928,"34/0",{hp=200}}, -- Elixir of Fortitude
[250335]={"elixir",55,1250931,"34/0",{hp=400}}, -- Elixir of Greater Fortitude
[250336]={"elixir",55,1250932,"161/0",{mp5=10,hp5=9}}, -- Elixir of Wicked Regeneration
[250337]={"elixir",55,1250940,"290/0",{int=25}}, -- Elixir of the Owl
[250338]={"elixir",55,1250941,"290/0",{spi=25}}, -- Elixir of Sages
[250339]={"elixir",5,1250942,"85/0",{mp5=3}}, -- Minor Mageblood Elixir
[250340]={"elixir",25,1250944,"85/0",{mp5=6}}, -- Lesser Mageblood Elixir
[250341]={"elixir",55,1250948,"85/0",{mp5=20}}, -- Greater Mageblood Elixir
[250342]={"elixir",25,1250971,"13/126",{sp=15}}, -- Lesser Arcane Elixir
[250343]={"elixir",55,1250972,"13/8",{nature=40}}, -- Elixir of Nature Power
[250344]={"elixir",5,1250974,"29/4",{spi=3}}, -- Elixir of Minor Spirit
[250345]={"elixir",25,1250976,"29/4",{spi=6}}, -- Elixir of Lesser Spirit
[250346]={"elixir",45,1250978,"29/4",{spi=10}}, -- Elixir of Spirit
[250347]={"elixir",55,1250979,"29/4",{spi=18}}, -- Elixir of Greater Spirit
[250348]={"elixir",55,1250981,"290/0",{spi=25}}, -- Elixir of the Whale
[250349]={"elixir",45,1250984,"29/0",{str=10}}, -- Elixir of Strength
[250350]={"elixir",55,1250985,"29/0",{str=18,agi=18}}, -- Elixir of Ferocity
[250351]={"elixir",55,1250986,"290/0",{str=25}}, -- Elixir of the Grizzly
[250353]={"elixir",25,1250988,"29/3",{int=6}}, -- Elixir of Lesser Intellect
[250354]={"elixir",45,1250989,"29/3",{int=10}}, -- Elixir of Intellect
[263509]={"food",5,1248377,"food",{sta=1}}, -- Skywall Souffle
[263512]={"food",5,1248379,"food",{int=1}}, -- Pincer Bites
[268912]={"food",5,1248381,"food",{sta=3}}, -- Expiring Crab Cake
[268913]={"food",5,1248381,"food",{sta=3}}, -- Expiring Crocolisk Steak
[274273]={"flask",55,1293740,"flask",{sta=30}}, -- Flask of Natural Accuracy
[274274]={"flask",55,1293741,"flask",{sta=30}}, -- Flask of Natural Aggression
[274275]={"flask",55,1293742,"flask",{sta=30}}, -- Flask of Natural Precision
[274276]={"flask",55,1293743,"flask",{sta=30}}, -- Flask of Natural Swiftness
[274947]={"imbue",5,1295720,"274947"}, -- Scroll of Imbue Lesser Flame
[274971]={"food",25,1249510,"food",{sp=14}}, -- Briny Seafood Stew
[274976]={"food",25,1248393,"food",{str=10}}, -- Plain Ol' Paletusk
[277485]={"imbue",16,1302283,"277485"}, -- Scroll of Imbue Frost
[277487]={"imbue",16,1302219,"277487"}, -- Scroll of Imbue Baleflame
[277489]={"imbue",16,1302227,"277489"}, -- Scroll of Imbue Spark
[277493]={"scroll",25,1302303,"Familiar",{int=12}}, -- Scroll of Cat Familiar
[277494]={"imbue",25,1302306,"277494"}, -- Scroll of Imbue Accuracy
[277496]={"imbue",25,1302305,"277496"}, -- Scroll of Imbue Balefrost
[277497]={"imbue",25,1302304,"277497"}, -- Scroll of Imbue Flame
[277498]={"imbue",25,1302308,"277498"}, -- Scroll of Imbue Manablade
[277500]={"imbue",46,1302311,"277500"}, -- Scroll of Imbue Greater Flame
[277501]={"imbue",46,1302312,"277501"}, -- Scroll of Imbue Greater Frost
[277502]={"imbue",46,1302310,"277502"}, -- Scroll of Imbue Precision
[277503]={"imbue",46,1295720,"277503"}, -- Scroll of Imbue Spellbreak
[286152]={"food",35,1319311,"food",{armor=150}}, -- Plated Armorfish
}
