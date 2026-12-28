local _, addonTable = ...

local HOLIDAY_SPICES_ITEM_ID = 17194
local GINGERBREAD_COOKIE_ITEM_ID = 17197
local ICE_COLD_MILK_ITEM_ID = 1179

local function skillAtLeast(skillName, rank) return { kind = "skillAtLeast", skillName = skillName, rank = rank } end
local function spellRankAtLeast(spellName, rank) return { kind = "spellRankAtLeast", spellName = spellName, rank = rank } end
local function levelAtLeast(level) return { kind = "levelAtLeast", level = level } end
local function carryingAtLeast(itemId, count) return { kind = "carryingAtLeast", itemId = itemId, count = count } end
local function carryingNone(itemId) return { kind = "carryingNone", itemId = itemId } end
local function questGone(questId) return { kind = "questGone", questId = questId } end
local function questReady(questId) return { kind = "questReady", questId = questId } end
local function spellKnown(spellId) return { kind = "spellKnown", spellId = spellId } end
local function questTurnedIn(questId) return { kind = "questTurnedIn", questId = questId } end
local function allOf(...) return { kind = "allOf", conditions = { ... } } end
local function anyOf(...) return { kind = "anyOf", conditions = { ... } } end
local function manual() return { kind = "manual" } end
local function questTaken(questId) return anyOf({ kind = "onQuest", questId = questId }, questTurnedIn(questId)) end

local hasStartedBaking = anyOf(carryingAtLeast(GINGERBREAD_COOKIE_ITEM_ID, 1), questGone(7025))

addonTable.planTitle = "Plow's plan to level 40"
addonTable.planSteps = {
  -- Ironforge: Winter's Veil by January 2, and Poisons
  { id = "l31-presents", text = "Open the Winter's Veil presents under the tree by Jan 2 (right-click: done)", way = "Ironforge 33.1 65.4 Greatfather Winter", doneWhen = manual() },
  { id = "l31-spices", text = "Buy and learn the Gingerbread Cookie recipe, buy 5 Holiday Spices", way = "Ironforge 33.7 67.3 Wulmort Jinglepocket", doneWhen = anyOf(carryingAtLeast(HOLIDAY_SPICES_ITEM_ID, 5), hasStartedBaking) },
  { id = "l31-cookies", text = "Cook 5 Gingerbread Cookies (use a Basic Campfire Kit)", doneWhen = anyOf(carryingAtLeast(GINGERBREAD_COOKIE_ITEM_ID, 5), questGone(7025)) },
  { id = "l31-milk", text = "Buy 1 Ice Cold Milk at the Ironforge inn", way = "Ironforge 18.2 51.5 Innkeeper Firebrew", doneWhen = anyOf(carryingAtLeast(ICE_COLD_MILK_ITEM_ID, 1), questGone(7025)) },
  { id = "l31-treats", text = "Treats for Greatfather Winter: turn in by Jan 2", way = "Ironforge 33.1 65.4 Greatfather Winter", doneWhen = questGone(7025) },
  { id = "l31-greench", text = "Optional, group: Stolen Winter Veil Treats, ends Jan 2 (right-click: skip)", way = "Ironforge 33.7 67.3 Wulmort Jinglepocket", doneWhen = manual() },
  { id = "p-myth", text = "Take Mythology of the Titans from Librarian Mae Paledust", way = "Ironforge 75.0 12.5 Librarian Mae Paledust", doneWhen = questTaken(1050) },
  { id = "l31-poison-skill", text = "Buy 135 Dust of Decay and 135 Empty Vials, craft Instant Poison until Poisons 130", way = "Ironforge 52.9 13.7 Tynnus Venomsprout", doneWhen = skillAtLeast("Poisons", 130) },
  { id = "l31-poisons", text = "Train Instant Poison II (72s) and Deadly Poison (81s) (right-click: done)", way = "Ironforge 51.5 15.3 Fenthwick", doneWhen = manual() },
  -- Stormwind: quests and a new ring
  { id = "p-zanzil", text = "Turn in The Touch of Zanzil to Doc Mixilpixil", way = "Stormwind City 80.1 69.9 Doc Mixilpixil", doneWhen = questGone(2607) },
  { id = "l31-power-take", text = "Take Power Overwhelming from High Sorcerer Andromath", way = "Stormwind City 48.8 87.6 High Sorcerer Andromath", doneWhen = questTaken(92489) },
  { id = "p-diplomat", text = "The Missing Diplomat: Bishop DeLavey, then Jorgen, then Elling Trias", way = "Stormwind City 80.2 44.1 Bishop DeLavey", doneWhen = questTaken(1243) },
  { id = "p-tyrion", text = "Tyrion in Stormwind: bring 3 Silk Cloth and 2 of Clara's Fresh Apples, take The Attack!", way = "Stormwind City 73.2 35.6 Tyrion", doneWhen = questTaken(434) },
  { id = "p-king", text = "Beat Lescovar and Marzon, then Trias, Shaw, Alexston and Lady Prestor", way = "Stormwind City 66.0 74.1 Elling Trias", doneWhen = questTurnedIn(396) },
  -- Three Corners: turn in every crate at once
  { id = "l31-crate", text = "You're Hired!: give all 3 crates to Marcy Baker at Three Corners", way = "Redridge Mountains 9.7 70.9 Marcy Baker", doneWhen = allOf(carryingNone(248765), carryingNone(248766), carryingNone(248771), questGone(100360)) },
  -- Duskwood
  { id = "p-dusk", text = "Darkshire: see Watcher Backus, Madame Eva, Clerk Daltry and Calor", way = "Duskwood 74.8 44.2 Watcher Backus", doneWhen = allOf(questTaken(1244), questTaken(67), questTaken(173)) },
  { id = "p-worgen", text = "Worgen in the Woods: all four parts for Calor", way = "Duskwood 75.8 47.6 Calor", doneWhen = questTurnedIn(223) },
  { id = "p-docket", text = "Southwest Duskwood: loot the Defias Docket from the Defias Strongbox", way = "Duskwood 23.7 72.1 Defias Strongbox", doneWhen = questReady(1244) },
  { id = "p-ravenhill", text = "Raven Hill: read the Memory of Valor, then the Weathered Grave", way = "Duskwood 17.7 29.1 A Weathered Grave", doneWhen = allOf(questReady(96139), questTaken(225)) },
  { id = "p-moonbrook", text = "Moonbrook schoolhouse: search the Old Footlocker", way = "Westfall 41.5 66.7 Old Footlocker", doneWhen = questTaken(68) },
  { id = "p-darkshire2", text = "Darkshire: Watcher Backus, Clerk Daltry, Sirra Von'Indi, Commander Ebonlocke", way = "Duskwood 72.5 46.9 Clerk Daltry", doneWhen = allOf(questTaken(1245), questTaken(69), questTurnedIn(96139), questTurnedIn(227)) },
  -- Stormwind and Elwynn
  { id = "p-dashel", text = "Elling Trias, then beat Dashel Stonefist, then Elling Trias again", way = "Stormwind City 66.0 74.1 Elling Trias", doneWhen = questTaken(1248) },
  { id = "p-magequarter", text = "Take Malin's Request from Archmage Malin and James Hyal from Connor Rivers", way = "Stormwind City 50.5 87.5 Archmage Malin", doneWhen = allOf(questTaken(690), questTaken(1301)) },
  { id = "p-goldshire", text = "Goldshire inn: Innkeeper Farley, then get the letter from the chest", way = "Elwynn Forest 43.8 65.8 Innkeeper Farley", doneWhen = questReady(70) },
  { id = "p-folsom", text = "Stormwind: Caretaker Folsom, then search the Sealed Crate beside him", way = "Stormwind City 42.5 72.4 Caretaker Folsom", doneWhen = questTaken(74) },
  { id = "l32-train", text = "Level 32: train Eviscerate and Gouge (1g 17s each)", way = "Stormwind City 77.4 65.3 Osborne the Night Man", doneWhen = allOf(spellRankAtLeast("Eviscerate", 5), spellRankAtLeast("Gouge", 3)) },
  { id = "p-haggard", text = "Eastvale: Marshal Haggard, then the chest upstairs, then Haggard again", way = "Elwynn Forest 84.6 69.4 Marshal Haggard", doneWhen = questTaken(78) },
  { id = "p-stalvan", text = "Darkshire: Smitts, Ebonlocke, Daltry, Ebonlocke, then kill Stalvan and see Madame Eva", way = "Duskwood 73.8 44.5 Tavernkeep Smitts", doneWhen = questTurnedIn(98) },
  -- Wetlands
  { id = "p-menethil-inn", text = "Menethil inn: Mikhail, beat Slim Jahn, Mikhail again, then Vincent Hyal", way = "Wetlands 10.6 60.8 Mikhail", doneWhen = allOf(questTaken(1264), questTurnedIn(1301), questTaken(1302)) },
  { id = "p-dig", text = "Whelgar dig: all of Ormer's Revenge, then find Flagongut's Fossil", way = "Wetlands 38.2 50.9 Ormer Ironbraid", doneWhen = allOf(questTurnedIn(296), questReady(943)) },
  { id = "p-ashes", text = "Angerfang: destroy 4 Attack Plans, then collect 8 Pristine Crimson Scales", way = "Wetlands 47.5 47.0 Angerfang Encampment", doneWhen = allOf(questReady(98221), questReady(98072)) },
  { id = "p-menethil2", text = "Menethil: Captain Stoutfist, James Halloran and Archaeologist Flagongut", way = "Wetlands 9.9 57.5 Captain Stoutfist", doneWhen = allOf(questTaken(465), questTaken(98240), questTurnedIn(943)) },
  { id = "p-catapults", text = "Angerfang: destroy the catapults, then pick up the Tattered Spellbook", way = "Wetlands 47.5 47.0 Dragonmaw Catapult", doneWhen = allOf(questTaken(474), questTaken(98223)) },
  { id = "p-nekrosh", text = "Optional, group: Defeat Nek'rosh, level 32 elite (right-click: skip)", way = "Wetlands 53.5 54.7 Chieftain Nek'rosh", doneWhen = questReady(474) },
  { id = "p-howin", text = "Give the Crimson Crate to Howin Kindfeather", way = "Wetlands 49.4 42.1 Howin Kindfeather", doneWhen = questTurnedIn(98240) },
  { id = "p-dunmodr", text = "Optional, group: all four Dun Modr quests in your log (right-click: skip)", way = "Wetlands 49.8 18.3 Longbraid the Grim", doneWhen = allOf(questTurnedIn(303), questTurnedIn(304), questTurnedIn(88756), questTaken(634)) },
  { id = "p-wetgroup", text = "Optional, group: Carnage, Death to the Dragonmaw and Gleaning Our Future (right-click: skip)", way = "Wetlands 49.4 42.1 Howin Kindfeather", doneWhen = allOf(questTurnedIn(98283), questTurnedIn(98291), questTurnedIn(98310)) },
  -- Arathi Highlands, first visit
  { id = "p-refuge", text = "Refuge Pointe: get the flight path, see Skuerto, take Northfold Manor", way = "Arathi Highlands 45.7 46.1 Cedrik Prose", doneWhen = allOf(questTurnedIn(690), questTaken(681)) },
  { id = "p-plea", text = "Optional: Give Plea to the Alliance to Captain Nials, if you did Dun Modr (right-click: skip)", way = "Arathi Highlands 45.8 47.6 Captain Nials", doneWhen = questTurnedIn(634) },
  { id = "p-northfold", text = "Northfold Manor: 10 Highwaymen and 6 Mercenaries for Captain Nials", way = "Arathi Highlands 45.8 47.6 Captain Nials", doneWhen = questTurnedIn(681) },
  -- Southshore and Alterac
  { id = "l31-jacques", text = "Southshore: get the flight path, take An Alarming Request from Emissary Jacques", way = "Hillsbrad Foothills 48.4 60.2 Emissary Jacques", doneWhen = questTaken(92432) },
  { id = "p-southshore", text = "Southshore: quests from Maleb, Redpath, Orinelle, Malvew and Odelic", way = "Hillsbrad Foothills 48.1 59.1 Magistrate Henry Maleb", doneWhen = allOf(questTaken(505), questTaken(500), questTaken(536), questTaken(564), questTaken(659)) },
  { id = "p-coast", text = "Lieutenant Orinelle: Down the Coast, Farren's Proof, Stormwind Ho!, take Reassignment", way = "Hillsbrad Foothills 51.5 58.4 Lieutenant Farren Orinelle", doneWhen = questTaken(563) },
  { id = "p-syndicate", text = "Alterac: kill the Syndicate, loot both Syndicate Documents quests, mountain lions", way = "Hillsbrad Foothills 48.1 59.1 Magistrate Henry Maleb", doneWhen = allOf(questTurnedIn(505), questTaken(512), questTaken(514), questTurnedIn(564)) },
  { id = "l31-ravenholdt", text = "The Manor, Ravenholdt: walk past the trapped chest in the cave, see Fahrad", way = "Alterac Mountains 84.5 80.3 Fahrad", doneWhen = questGone(6681) },
  { id = "l31-modera", text = "Take Starving Arcane and Heart of Disruption (gives the Sewer Key) from Modera", way = "Alterac Mountains 7.7 58.8 Image of Archmage Modera", doneWhen = allOf(questTaken(92457), questTaken(92458)) },
  { id = "p-olvek", text = "Take Past Due from Magus Olvek, near Dalaran", way = "Alterac Mountains 9.5 62.3 Magus Olvek", doneWhen = questTaken(96800) },
  { id = "l31-mote", text = "Group: City of Dalaran: loot the Arcane Mote from the Shade, kill Arcanic Enigma", way = "Alterac Mountains 8.5 59.3 City of Dalaran", doneWhen = allOf(questReady(92458), questReady(92489)) },
  { id = "l31-heart", text = "Heart of Disruption: turn in to Archmage Modera", way = "Alterac Mountains 7.7 58.8 Image of Archmage Modera", doneWhen = questTurnedIn(92458) },
  { id = "l31-starving", text = "Group: Starving Arcane: 8 of each remnant and echo, turn in to Modera", way = "Alterac Mountains 7.7 58.8 Image of Archmage Modera", doneWhen = questTurnedIn(92457) },
  -- Arathi Highlands, second visit
  { id = "p-quae", text = "Hints of a New Plague?: find the Forsaken Courier, then escort Kinelory", way = "Arathi Highlands 60.2 53.9 Quae", doneWhen = questTaken(661) },
  { id = "p-trolls", text = "Worth Its Weight in Gold: Witherbark trolls, for Apprentice Kryten", way = "Arathi Highlands 46.2 47.8 Apprentice Kryten", doneWhen = questTurnedIn(691) },
  { id = "p-odelic", text = "Southshore: finish Hints of a New Plague? with Phin Odelic", way = "Hillsbrad Foothills 50.4 59.0 Phin Odelic", doneWhen = questTurnedIn(661) },
  { id = "p-ogres", text = "Crushridge Bounty and Noble Deaths in Alterac, turn in at Southshore", way = "Hillsbrad Foothills 49.5 58.7 Marshal Redpath", doneWhen = allOf(questTurnedIn(500), questTurnedIn(512)) },
  -- City turn-ins
  { id = "p-ifturn", text = "Ironforge: give the Encrypted Letter to Prospector Stormpike", way = "Ironforge 74.6 11.7 Prospector Stormpike", doneWhen = questTurnedIn(514) },
  { id = "p-samuelson", text = "Stormwind Keep: give Reassignment to Major Samuelson", way = "Stormwind City 75.8 36.7 Major Samuelson", doneWhen = questTurnedIn(563) },
  { id = "l31-power", text = "Group: Power Overwhelming: turn in to High Sorcerer Andromath", way = "Stormwind City 48.8 87.6 High Sorcerer Andromath", doneWhen = questTurnedIn(92489) },
  { id = "p-train34", text = "Level 34: train Ambush, Sprint and Blind (1g 26s each)", way = "Stormwind City 77.4 65.3 Osborne the Night Man", doneWhen = allOf(spellRankAtLeast("Ambush", 3), spellRankAtLeast("Sprint", 2), spellKnown(2094)) },
  -- Stranglethorn Vale
  { id = "p-rebel", text = "Rebel Camp: quests from Sergeant Yohwa and Corporal Kaleb", way = "Stranglethorn Vale 38.0 3.3 Sergeant Yohwa", doneWhen = allOf(questTaken(203), questTaken(204), questTaken(210)) },
  { id = "p-nesingwary", text = "Nesingwary's camp: Barnil Stonepot, then all three hunters", way = "Stranglethorn Vale 35.7 10.5 Barnil Stonepot", doneWhen = allOf(questTaken(185), questTaken(190), questTaken(194)) },
  { id = "p-hunt1", text = "Tiger, Panther and Raptor Mastery: first two tigers and panthers, first raptors", way = "Stranglethorn Vale 35.6 10.6 Ajeck Rouack", doneWhen = allOf(questTaken(187), questTaken(192), questTaken(195)) },
  { id = "p-kurzen", text = "The Second Rebellion and Bad Medicine, then meet Private Thorsen on the road", way = "Stranglethorn Vale 40.3 8.4 Private Thorsen", doneWhen = allOf(questTaken(574), questTaken(200)) },
  { id = "p-herod", text = "Bookie Herod's records and strongbox, then Doren, Sethman and Doren again", way = "Stranglethorn Vale 43.7 9.4 Bookie Herod's Records", doneWhen = questTurnedIn(331) },
  { id = "p-special", text = "Special Forces and The Cook in the Cage, then take Kurzen's Mystery", way = "Stranglethorn Vale 44.3 7.9 Wendel Mathers", doneWhen = allOf(questTaken(97048), questTurnedIn(574), questTaken(207)) },
  { id = "p-zulkunda", text = "Zul'Kunda: 8 Stolen Shipments, four troll tablets, then escort Zimmix out", way = "Stranglethorn Vale 23.5 12.8 Zimmix Sputterspark", doneWhen = allOf(questReady(97328), questReady(207), questReady(97331)) },
  { id = "p-bootybay", text = "Booty Bay: get the flight path, turn in 4 quests, take 3 more", way = "Stranglethorn Vale 27.5 77.8 Gyll", doneWhen = allOf(questTurnedIn(97328), questTurnedIn(97331), questTurnedIn(97048), questTurnedIn(210), questTaken(189), questTaken(213), questTaken(605)) },
  { id = "p-hunt2", text = "Nesingwary: elder tigers, Sin'Dall, Shadowmaw panthers, Lashtail raptors", way = "Stranglethorn Vale 35.6 10.6 Ajeck Rouack", doneWhen = allOf(questTurnedIn(188), questTurnedIn(192), questTurnedIn(195)) },
  { id = "p-nimetz", text = "Rebel Camp: give Kurzen's Mystery to Brother Nimetz", way = "Stranglethorn Vale 37.8 3.6 Brother Nimetz", doneWhen = questTurnedIn(207) },
  { id = "p-bootybay2", text = "Booty Bay: 15 Bloodscalp Ears, 8 Tumbled Crystals, 10 Singing Crystal Shards", way = "Stranglethorn Vale 27.0 77.1 Kebok", doneWhen = allOf(questTurnedIn(189), questTurnedIn(213), questTurnedIn(605)) },
  { id = "p-train36", text = "Level 36: train Backstab and Rupture (1g 35s each)", way = "Stormwind City 77.4 65.3 Osborne the Night Man", doneWhen = allOf(spellRankAtLeast("Backstab", 5), spellRankAtLeast("Rupture", 3)) },
  -- Theramore and Dustwallow Marsh
  { id = "p-nekhead", text = "Optional: Give Nek'rosh's Head to Captain Stoutfist, if you killed him (right-click: skip)", way = "Wetlands 9.9 57.5 Captain Stoutfist", doneWhen = questTurnedIn(474) },
  { id = "p-stoutfist", text = "Menethil: give the Tattered Spellbook to Captain Stoutfist", way = "Wetlands 9.9 57.5 Captain Stoutfist", doneWhen = questTurnedIn(98223) },
  { id = "p-theramore", text = "Theramore: flight path, Clerk Lendry, Commander Samaul, search Sentry Point, Tervosh", way = "Dustwallow Marsh 68.0 48.7 Commander Samaul", doneWhen = allOf(questTurnedIn(1302), questTaken(1266)) },
  { id = "p-loosedirt", text = "Swamplight Manor: search the Loose Dirt", way = "Dustwallow Marsh 55.4 25.9 Loose Dirt", doneWhen = questTaken(1219) },
  { id = "p-hendel", text = "Beat Private Hendel", way = "Dustwallow Marsh 45.2 24.6 Private Hendel", doneWhen = questReady(1324) },
  { id = "p-shadyrest", text = "Shady Rest Inn: the Black Shield, the Hoofprints and the Theramore Guard Badge", way = "Dustwallow Marsh 29.6 48.6 Black Shield", doneWhen = allOf(questTaken(1253), questTaken(1284), questTaken(1252)) },
  { id = "p-jaina", text = "Theramore: Archmage Tervosh, then Lady Jaina, to finish The Missing Diplomat", way = "Dustwallow Marsh 66.4 49.3 Archmage Tervosh", doneWhen = questTurnedIn(1267) },
  { id = "p-vimes", text = "Theramore: Lieutenant, Captain Vimes, Caz Twosprocket and Adjutant Tesoran", way = "Dustwallow Marsh 68.2 48.6 Captain Garran Vimes", doneWhen = allOf(questTurnedIn(1220), questTurnedIn(1320), questTurnedIn(1284), questTaken(1286)) },
  { id = "p-deserters", text = "The Deserters: beat Balos Jacken, then return to Captain Vimes", way = "Dustwallow Marsh 36.1 54.3 Balos Jacken", doneWhen = questTurnedIn(1287) },
  { id = "p-mudrock", text = "Morgan Stern: 8 Forked Mudrock Tongues", way = "Dustwallow Marsh 66.3 45.5 Morgan Stern", doneWhen = questTurnedIn(1204) },
  -- Riverglades, from level 36
  { id = "p-level36", text = "Reach level 36 before you go to the Riverglades", doneWhen = levelAtLeast(36) },
  { id = "p-farholde", text = "Farholde Keep: get the flight path, take every quest", way = "Riverglades 60.6 81.5 Gretchen Mayberry", doneWhen = allOf(questTaken(94877), questTaken(94879), questTaken(94881), questTaken(94613), questTaken(95156), questTaken(95330), questTaken(95603), questTaken(95943)) },
  { id = "p-keepquests", text = "Farholde Keep: belfry bats, 5 Holy Candles, then the memorials", way = "Riverglades 61.8 83.1 Sister Rowland", doneWhen = questTurnedIn(95615) },
  { id = "p-wheeler", text = "Wheeler's Grange: 3 Bundles of Hay, then every Benjy Wheeler quest", way = "Riverglades 54.9 73.0 Benjy Wheeler", doneWhen = allOf(questReady(95156), questTurnedIn(94614), questTurnedIn(94617), questTurnedIn(94992)) },
  { id = "p-foreman", text = "Loot the Foreman's Crate", way = "Riverglades 51.2 57.2 Foreman's Crate", doneWhen = questReady(95943) },
  { id = "p-keep2", text = "Farholde Keep: hay to Ember, the crate to Bertrand, take High Stakes", way = "Riverglades 66.2 79.6 Ember Bladewhisper", doneWhen = allOf(questTurnedIn(95156), questTaken(96009)) },
  { id = "p-turner", text = "Turner's Logging Camp: plant food, saplings, 10 Wood Bundles, take Stolen Saws", way = "Riverglades 41.2 62.9 Halligan Turner", doneWhen = allOf(questTurnedIn(95330), questTurnedIn(94843), questTaken(94931), questReady(96009)) },
  { id = "p-curly", text = "Find Curly, then go with Hurley to save Curly", way = "Riverglades 46.1 71.0 Curly", doneWhen = questTurnedIn(94861) },
  { id = "p-holmsby", text = "The Holmsbys: Hats Off, and take Eleanor's package to Watcher Fredericks", way = "Riverglades 43.4 82.4 Eleanor Holmsby", doneWhen = allOf(questTurnedIn(94999), questTurnedIn(94923)) },
  { id = "p-gnolls", text = "Southern Watch: gnolls for Cedric Dalton, 8 Saw Blades for Turner", way = "Riverglades 39.6 74.7 Cedric Dalton", doneWhen = allOf(questTurnedIn(94678), questTurnedIn(94931)) },
  { id = "p-snargl", text = "Optional, group: Snargl's Snout for Cedric Dalton (right-click: skip)", way = "Riverglades 39.6 74.7 Cedric Dalton", doneWhen = questTurnedIn(94679) },
  { id = "p-terral", text = "Terral's Watch: poachers, lion hides, trainees, supplies and tallstriders", way = "Riverglades 59.5 64.0 Watcher Cornelius", doneWhen = allOf(questTaken(94928), questTaken(95066), questTurnedIn(95984)) },
  { id = "p-claire", text = "Sunnyglade caves: both quests for Apprentice Claire, and Fuzzle's bones", way = "Riverglades 47.7 47.3 Apprentice Claire", doneWhen = allOf(questTurnedIn(95642), questTurnedIn(95643), questTurnedIn(94963)) },
  { id = "p-elbrim", text = "Farmer Elbrim: What We Lost, then All That's Left", way = "Riverglades 52.8 42.4 Farmer Elbrim", doneWhen = questTurnedIn(94858) },
  { id = "p-sunnyglade", text = "Farholde Keep: turn in Sunnyglade kills, 5 pages, 25 charms and the wood", way = "Riverglades 66.7 81.0 Demar Brant", doneWhen = allOf(questTurnedIn(94879), questTurnedIn(94881), questTurnedIn(95066), questTurnedIn(96009), questTaken(95561)) },
  { id = "p-tessa", text = "Tessa Dawnbright: 6 apples, then 3 coyote pelts", way = "Riverglades 63.8 82.2 Tessa Dawnbright", doneWhen = questTaken(95961) },
  { id = "p-powderfuse", text = "Powderfuse Port: Friz, Gray, Innkeeper Zizplink and Fimbo", way = "Riverglades 78.8 54.0 Innkeeper Zizplink", doneWhen = allOf(questTurnedIn(94928), questTurnedIn(95957), questTurnedIn(95121)) },
  { id = "p-sleebo", text = "Sleebo Fizzlespout: 8 Marsh Gas Vials, then test the creation", way = "Riverglades 68.2 48.6 Sleebo Fizzlespout", doneWhen = questTurnedIn(96067) },
  -- Level 40
  { id = "p-level40", text = "Reach level 40", doneWhen = levelAtLeast(40) },
  { id = "p-train40", text = "Level 40: train Sinister Strike, Eviscerate and Stealth, about 4g 86s", way = "Stormwind City 77.4 65.3 Osborne the Night Man", doneWhen = allOf(spellRankAtLeast("Sinister Strike", 6), spellRankAtLeast("Eviscerate", 6), spellRankAtLeast("Stealth", 3)) },
  { id = "p-mount", text = "Amberstill Ranch, Dun Morogh: learn riding and get your ram, about 90g", way = "Dun Morogh 63.7 50.1 Ultham Ironhorn", doneWhen = anyOf(skillAtLeast("Riding", 1), skillAtLeast("Ram Riding", 1)) },
  -- Any time: leftovers and group runs
  { id = "p-morladim", text = "Optional, group: Mor'Ladim at Raven Hill, for Commander Ebonlocke (right-click: skip)", way = "Duskwood 73.5 46.8 Commander Althea Ebonlocke", doneWhen = questTurnedIn(228) },
  { id = "p-trelane", text = "Optional, group: Skuerto's chain in Arathi, up to Malin's Request (right-click: skip)", way = "Arathi Highlands 46.6 47.0 Skuerto", doneWhen = questTurnedIn(697) },
  { id = "p-stromgarde", text = "Optional, group: Stromgarde: badges and Marez Cowl for Captain Nials (right-click: skip)", way = "Arathi Highlands 45.8 47.6 Captain Nials", doneWhen = allOf(questTurnedIn(682), questTurnedIn(684)) },
  { id = "p-library", text = "Optional, group: Scarlet Monastery Library, two quests (right-click: skip)", doneWhen = allOf(questTurnedIn(1050), questTurnedIn(96800)) },
  { id = "later-nordel", text = "Optional: Bloom of the Heavens: take Nord'el to Thundris Windweaver (right-click: skip)", way = "Darkshore 37.4 40.1 Thundris Windweaver", doneWhen = questGone(98209) },
  { id = "p-necklace", text = "Optional: Ashenvale: take the Gleaming Crescent Pendant to Maliynn in Astranaar (right-click: skip)", way = "Ashenvale 63.0 71.6 Gleaming Crescent Pendant", doneWhen = questTurnedIn(98027) },
  { id = "later-bathran", text = "Optional: Turn in Bathran's Hair to Orendil Broadleaf (right-click: skip)", way = "Ashenvale 26.4 38.6 Orendil Broadleaf", doneWhen = questGone(1010) },
  { id = "later-raene", text = "Optional: Turn in Raene's Cleansing to Shael'dryn (right-click: skip)", way = "Ashenvale 53.5 46.2 Shael'dryn", doneWhen = questGone(1026) },
  { id = "later-ruuzel", text = "Optional: Turn in Ruuzel to Talen (right-click: skip)", way = "Ashenvale 14.8 31.3 Talen", doneWhen = questGone(1009) },
}
