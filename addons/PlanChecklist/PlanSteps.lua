local _, addonTable = ...

local SMALL_EGG_ITEM_ID = 6889
local HOLIDAY_SPICES_ITEM_ID = 17194
local GINGERBREAD_COOKIE_ITEM_ID = 17197
local ICE_COLD_MILK_ITEM_ID = 1179
local SEALED_APPRENTICE_CRATE_ITEM_ID = 248765
local FABRICS_CRATE_ITEM_ID = 248705
local KLAVEN_JOURNAL_ITEM_ID = 7908
local ARCANE_MOTE_ITEM_ID = 251961

local GREATFATHER_TREATS_QUEST_ID = 7025
local YOURE_HIRED_QUEST_ID = 100360
local KLAVENS_TOWER_QUEST_ID = 2359
local POWER_OVERWHELMING_QUEST_ID = 92489
local ALARMING_REQUEST_QUEST_ID = 92432
local STARVING_ARCANE_QUEST_ID = 92457
local HEART_OF_DISRUPTION_QUEST_ID = 92458

local BLADE_FLURRY_SLOT = 10

local function skillAtLeast(skillName, rank) return { kind = "skillAtLeast", skillName = skillName, rank = rank } end
local function spellRankAtLeast(spellName, rank) return { kind = "spellRankAtLeast", spellName = spellName, rank = rank } end
local function carryingAtLeast(itemId, count) return { kind = "carryingAtLeast", itemId = itemId, count = count } end
local function carryingNone(itemId) return { kind = "carryingNone", itemId = itemId } end
local function questGone(questId) return { kind = "questGone", questId = questId } end
local function questTurnedIn(questId) return { kind = "questTurnedIn", questId = questId } end
local function actionSlotHolds(slot, spellName) return { kind = "actionSlotHolds", slot = slot, spellName = spellName } end
local function allOf(...) return { kind = "allOf", conditions = { ... } } end
local function anyOf(...) return { kind = "anyOf", conditions = { ... } } end
local function manual() return { kind = "manual" } end
local function questTaken(questId) return anyOf({ kind = "onQuest", questId = questId }, questTurnedIn(questId)) end

local hasStartedBaking = anyOf(carryingAtLeast(GINGERBREAD_COOKIE_ITEM_ID, 1), questGone(GREATFATHER_TREATS_QUEST_ID))

addonTable.planTitle = "Plow's next steps"
addonTable.planSteps = {
  { id = "l31-lockpick", text = "Pick Practice Lockboxes at Alther's Mill until Lockpicking 80", way = "Redridge Mountains 46.9 45.3 Practice Lockbox", doneWhen = skillAtLeast("Lockpicking", 80) },
  { id = "l31-alther", text = "Alther's Mill: open Lucius's Lockbox beside them, return the Token of Thievery to Lucius", way = "Redridge Mountains 23.0 52.0 Lucius", doneWhen = questGone(2282) },
  { id = "l31-bars", text = "Type /hotbar apply (puts Blade Flurry on 0)", doneWhen = actionSlotHolds(BLADE_FLURRY_SLOT, "Blade Flurry") },
  { id = "l31-dextren", text = "Crime and Punishment: turn in to Councilman Millstipe", way = "Duskwood 72.0 47.8 Councilman Millstipe", doneWhen = questGone(377) },
  { id = "l31-klaven-chest", text = "Klaven's Tower: Sap Klaven, open the Duskwood Chest", way = "Westfall 70.4 73.9 Duskwood Chest", doneWhen = anyOf(carryingAtLeast(KLAVEN_JOURNAL_ITEM_ID, 1), questGone(KLAVENS_TOWER_QUEST_ID)) },
  { id = "l31-klaven", text = "Klaven's Tower: turn in to Mathias Shaw to learn Poisons", way = "Stormwind City 78.3 70.7 Master Mathias Shaw", doneWhen = questGone(KLAVENS_TOWER_QUEST_ID) },
  { id = "l31-poisons", text = "Train Instant Poison II, Deadly and Crippling Poison, about 1g 92s (right-click when done)", way = "Stormwind City 77.4 65.3 Osborne the Night Man", doneWhen = manual() },
  { id = "l31-fabrics", text = "Fill your Fabrics crate: 6 Bolts of Woolen Cloth or 2 Cured Medium Hides", way = "Stormwind City 61.2 71.3 Auctioneer Fitch", doneWhen = anyOf(carryingNone(FABRICS_CRATE_ITEM_ID), questGone(YOURE_HIRED_QUEST_ID)) },
  { id = "l31-crate2", text = "Buy and fill 1 more Journeyman crate, Ingots or Herbs (right-click when done)", way = "Stormwind City 61.2 71.3 Auctioneer Fitch", doneWhen = questGone(YOURE_HIRED_QUEST_ID) },
  { id = "l31-eggs", text = "Buy 5 Small Eggs at the Auction House", way = "Stormwind City 61.2 71.3 Auctioneer Fitch", doneWhen = anyOf(carryingAtLeast(SMALL_EGG_ITEM_ID, 5), hasStartedBaking) },
  { id = "l31-power-take", text = "Take Power Overwhelming from High Sorcerer Andromath", way = "Stormwind City 48.8 87.6 High Sorcerer Andromath", doneWhen = questTaken(POWER_OVERWHELMING_QUEST_ID) },
  { id = "l31-crate", text = "You're Hired!: give all 3 crates to Marcy Baker at Three Corners", way = "Redridge Mountains 9.7 70.9 Marcy Baker", doneWhen = allOf(carryingNone(SEALED_APPRENTICE_CRATE_ITEM_ID), questGone(YOURE_HIRED_QUEST_ID)) },
  { id = "l31-presents", text = "Ironforge: open the Winter's Veil presents by Jan 2 (right-click when done)", way = "Ironforge 33.1 65.4 Greatfather Winter", doneWhen = manual() },
  { id = "l31-spices", text = "Buy and learn the Gingerbread Cookie recipe, buy 5 Holiday Spices", way = "Ironforge 33.7 67.3 Wulmort Jinglepocket", doneWhen = anyOf(carryingAtLeast(HOLIDAY_SPICES_ITEM_ID, 5), hasStartedBaking) },
  { id = "l31-cookies", text = "Cook 5 Gingerbread Cookies (use a Basic Campfire Kit)", doneWhen = anyOf(carryingAtLeast(GINGERBREAD_COOKIE_ITEM_ID, 5), questGone(GREATFATHER_TREATS_QUEST_ID)) },
  { id = "l31-milk", text = "Buy 1 Ice Cold Milk at the Ironforge inn", way = "Ironforge 18.2 51.5 Innkeeper Firebrew", doneWhen = anyOf(carryingAtLeast(ICE_COLD_MILK_ITEM_ID, 1), questGone(GREATFATHER_TREATS_QUEST_ID)) },
  { id = "l31-treats", text = "Treats for Greatfather Winter: turn in by Jan 2", way = "Ironforge 33.1 65.4 Greatfather Winter", doneWhen = questGone(GREATFATHER_TREATS_QUEST_ID) },
  { id = "l31-greench", text = "Optional, needs a group: Stolen Winter Veil Treats from Wulmort (right-click to skip)", way = "Ironforge 33.7 67.3 Wulmort Jinglepocket", doneWhen = manual() },
  { id = "l31-jacques", text = "Southshore: take An Alarming Request from Emissary Jacques", way = "Hillsbrad Foothills 48.4 60.2 Emissary Jacques", doneWhen = questTaken(ALARMING_REQUEST_QUEST_ID) },
  { id = "l31-ravenholdt", text = "The Manor, Ravenholdt: walk past the trapped chest in the cave, see Fahrad", way = "Alterac Mountains 84.5 80.3 Fahrad", doneWhen = questGone(6681) },
  { id = "l31-modera", text = "Take Starving Arcane and Heart of Disruption (gives the Sewer Key) from Archmage Modera", way = "Alterac Mountains 7.7 58.8 Image of Archmage Modera", doneWhen = allOf(questTaken(STARVING_ARCANE_QUEST_ID), questTaken(HEART_OF_DISRUPTION_QUEST_ID)) },
  { id = "l31-mote", text = "City of Dalaran: loot the Arcane Mote from the Shade of the Archmage, kill Arcanic Enigma", way = "Alterac Mountains 8.5 59.3 City of Dalaran", doneWhen = anyOf(carryingAtLeast(ARCANE_MOTE_ITEM_ID, 1), questTurnedIn(HEART_OF_DISRUPTION_QUEST_ID)) },
  { id = "l31-heart", text = "Heart of Disruption: turn in to Archmage Modera", way = "Alterac Mountains 7.7 58.8 Image of Archmage Modera", doneWhen = questTurnedIn(HEART_OF_DISRUPTION_QUEST_ID) },
  { id = "l31-starving", text = "Starving Arcane: 8 of each remnant and echo (may take 2 runs), turn in to Modera", way = "Alterac Mountains 7.7 58.8 Image of Archmage Modera", doneWhen = questTurnedIn(STARVING_ARCANE_QUEST_ID) },
  { id = "l31-power", text = "Power Overwhelming: turn in to High Sorcerer Andromath", way = "Stormwind City 48.8 87.6 High Sorcerer Andromath", doneWhen = questTurnedIn(POWER_OVERWHELMING_QUEST_ID) },
  { id = "l32-train", text = "Level 32: train Eviscerate and Gouge (1g 17s each)", way = "Stormwind City 77.4 65.3 Osborne the Night Man", doneWhen = allOf(spellRankAtLeast("Eviscerate", 5), spellRankAtLeast("Gouge", 3)) },
  { id = "later-ormer", text = "Later: turn in Ormer's Revenge in Wetlands (follow Questie)", doneWhen = questGone(294) },
  { id = "later-nordel", text = "Later: Bloom of the Heavens, take Nord'el to Thundris Windweaver (boat from Menethil)", way = "Darkshore 37.4 40.1 Thundris Windweaver", doneWhen = questGone(98209) },
  { id = "later-bathran", text = "Later: turn in Bathran's Hair to Orendil Broadleaf", way = "Ashenvale 26.4 38.6 Orendil Broadleaf", doneWhen = questGone(1010) },
  { id = "later-raene", text = "Later: turn in Raene's Cleansing to Shael'dryn", way = "Ashenvale 53.5 46.2 Shael'dryn", doneWhen = questGone(1026) },
  { id = "later-ruuzel", text = "Later: turn in Ruuzel to Talen", way = "Ashenvale 14.8 31.3 Talen", doneWhen = questGone(1009) },
}
