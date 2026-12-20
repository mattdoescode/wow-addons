local _, addonTable = ...

local SILVER_ORE_ITEM_ID = 2775
local IRON_ORE_ITEM_ID = 2772
local FLINT_AND_TINDER_ITEM_ID = 4471
local SIMPLE_WOOD_ITEM_ID = 4470
local SMALL_FURRY_PAW_ITEM_ID = 5134
local TORN_BEAR_PELT_ITEM_ID = 11407
local SILKY_CIRCLET_PATTERN_ITEM_ID = 253978
local SWIM_SPEED_POTION_ITEM_ID = 6372
local ANTONIDAS_BOOK_ITEM_ID = 203754
local RUMI_BOOK_ITEM_ID = 208860
local SEALED_APPRENTICE_CRATE_ITEM_ID = 248765
local DEFIAS_TOWER_KEY_ITEM_ID = 7923
local KLAVEN_JOURNAL_ITEM_ID = 7908
local KLAVENS_TOWER_QUEST_ID = 2359
local SILVER_CONTACT_SPELL_ID = 3973
local BRONZE_TUBE_SPELL_ID = 3938
local SMELT_IRON_SPELL_ID = 3307
local EXPERT_SKILL_CAP = 225

local function skillAtLeast(skillName, rank) return { kind = "skillAtLeast", skillName = skillName, rank = rank } end
local function skillCapAtLeast(skillName, cap) return { kind = "skillCapAtLeast", skillName = skillName, cap = cap } end
local function spellKnown(spellId) return { kind = "spellKnown", spellId = spellId } end
local function spellRankAtLeast(spellName, rank) return { kind = "spellRankAtLeast", spellName = spellName, rank = rank } end
local function carryingAtLeast(itemId, count) return { kind = "carryingAtLeast", itemId = itemId, count = count } end
local function carryingNone(itemId) return { kind = "carryingNone", itemId = itemId } end
local function questGone(questId) return { kind = "questGone", questId = questId } end
local function actionSlotHolds(slot, spellName) return { kind = "actionSlotHolds", slot = slot, spellName = spellName } end
local function allOf(...) return { kind = "allOf", conditions = { ... } } end
local function anyOf(...) return { kind = "anyOf", conditions = { ... } } end
local function manual() return { kind = "manual" } end

addonTable.planTitle = "Plow's road to 30"
addonTable.planSteps = {
  { id = "vendor-junk", text = "Sell Small Furry Paws and Torn Bear Pelts to any vendor (about 7s)", doneWhen = allOf(carryingNone(SMALL_FURRY_PAW_ITEM_ID), carryingNone(TORN_BEAR_PELT_ITEM_ID)) },
  { id = "eng-90", text = "Craft Coarse Blasting Powder until Engineering 90", way = "Ironforge 67.5 42.9 Trixie Quikswitch", doneWhen = skillAtLeast("Engineering", 90) },
  { id = "eng-learn-contact", text = "Buy Silver Contact from Trixie (3s)", way = "Ironforge 67.5 42.9 Trixie Quikswitch", doneWhen = spellKnown(SILVER_CONTACT_SPELL_ID) },
  { id = "eng-105", text = "Craft Silver Contact until Engineering 105", doneWhen = skillAtLeast("Engineering", 105) },
  { id = "eng-learn-tube", text = "Buy Bronze Tube from Trixie (4s 50c)", way = "Ironforge 67.5 42.9 Trixie Quikswitch", doneWhen = spellKnown(BRONZE_TUBE_SPELL_ID) },
  { id = "eng-125", text = "Craft Bronze Tube at the anvil until Engineering 125", way = "Ironforge 52.5 41.7 Anvil", doneWhen = skillAtLeast("Engineering", 125) },
  { id = "eng-expert", text = "Train Expert Engineering from Springspindle (50s)", way = "Ironforge 68.5 43.5 Springspindle Fizzlegear", doneWhen = skillCapAtLeast("Engineering", EXPERT_SKILL_CAP) },
  { id = "ah-sell", text = "List Pattern: Filigreed Silky Circlet (about 12s) and Swim Speed Potion (about 5s) on the Auction House", way = "Ironforge 24.2 74.7 Auctioneer Redmuse", doneWhen = allOf(carryingNone(SILKY_CIRCLET_PATTERN_ITEM_ID), carryingNone(SWIM_SPEED_POTION_ITEM_ID)) },
  { id = "buy-flint", text = "Buy 1 Flint and Tinder at the Auction House", way = "Ironforge 24.2 74.7 Auctioneer Redmuse", doneWhen = carryingAtLeast(FLINT_AND_TINDER_ITEM_ID, 1) },
  { id = "buy-wood", text = "Buy 10 Simple Wood at the Auction House", way = "Ironforge 24.2 74.7 Auctioneer Redmuse", doneWhen = carryingAtLeast(SIMPLE_WOOD_ITEM_ID, 1) },
  { id = "buy-silver", text = "Buy 10 Silver Ore at the Auction House", way = "Ironforge 24.2 74.7 Auctioneer Redmuse", doneWhen = anyOf(skillAtLeast("Mining", 125), carryingAtLeast(SILVER_ORE_ITEM_ID, 30)) },
  { id = "mine-125", text = "Smelt Silver Ore at the forge until Mining 125", way = "Ironforge 51.0 36.7 Forge", doneWhen = skillAtLeast("Mining", 125) },
  { id = "mine-expert", text = "Train Expert Mining from Geofram (45s)", way = "Ironforge 50.0 26.3 Geofram Bouldertoe", doneWhen = skillCapAtLeast("Mining", EXPERT_SKILL_CAP) },
  { id = "mine-learn-iron", text = "Buy Smelt Iron from Geofram (4s 50c)", way = "Ironforge 50.0 26.3 Geofram Bouldertoe", doneWhen = spellKnown(SMELT_IRON_SPELL_ID) },
  { id = "rogue-expose", text = "Buy Expose Armor rank 2 (70s)", way = "Ironforge 52.0 14.8 Hulfdan Blackbeard", doneWhen = spellRankAtLeast("Expose Armor", 2) },
  { id = "mine-iron", text = "Smelt all your Iron Ore at the forge", way = "Ironforge 51.0 36.7 Forge", doneWhen = carryingNone(IRON_ORE_ITEM_ID) },
  { id = "bars", text = "Type /hotbar apply", doneWhen = actionSlotHolds(1, "Sinister Strike") },
  { id = "klaven-key", text = "Klaven's Tower: Pick Pocket a Malformed Defias Drone for the Defias Tower Key", way = "Westfall 69.5 74.0 Malformed Defias Drone", doneWhen = anyOf(carryingAtLeast(DEFIAS_TOWER_KEY_ITEM_ID, 1), carryingAtLeast(KLAVEN_JOURNAL_ITEM_ID, 1), questGone(KLAVENS_TOWER_QUEST_ID)) },
  { id = "klaven-chest", text = "Klaven's Tower: open the Duskwood Chest in the tower", way = "Westfall 70.4 73.9 Duskwood Chest", doneWhen = anyOf(carryingAtLeast(KLAVEN_JOURNAL_ITEM_ID, 1), questGone(KLAVENS_TOWER_QUEST_ID)) },
  { id = "klaven", text = "Klaven's Tower: turn in to Mathias Shaw", way = "Stormwind City 78.3 70.7 Master Mathias Shaw", doneWhen = questGone(KLAVENS_TOWER_QUEST_ID) },
  { id = "books", text = "Turn in both books (Antonidas, Rumi of Gnomeregan) to Garion Wendell, Librarian", way = "Stormwind City 48.9 86.5 Garion Wendell", doneWhen = allOf(carryingNone(ANTONIDAS_BOOK_ITEM_ID), carryingNone(RUMI_BOOK_ITEM_ID)) },
  { id = "stockade", text = "Quell the Uprising: kill 1 more Defias Convict in the Stockade, turn in to Warden Thelwater", way = "Stormwind City 51.5 69.4 Warden Thelwater", doneWhen = questGone(387) },
  { id = "alther", text = "Alther's Mill: open Lucius's Lockbox, return the Token of Thievery to Lucius", way = "Redridge Mountains 23.0 52.0 Lucius", doneWhen = questGone(2282) },
  { id = "sealed-crate", text = "Turn in the Sealed Apprentice Crate to Marcy Baker", way = "Redridge Mountains 9.7 70.9 Marcy Baker", doneWhen = carryingNone(SEALED_APPRENTICE_CRATE_ITEM_ID) },
  { id = "darkshire", text = "Turn in Messenger to Darkshire to Lord Ello Ebonlocke", way = "Duskwood 71.9 46.4 Lord Ello Ebonlocke", doneWhen = questGone(145) },
  { id = "darkshire-fp", text = "Get the Darkshire flight path (right-click when done)", way = "Duskwood 77.5 44.3 Felicia Maline", doneWhen = manual() },
  { id = "fleet", text = "The Third Fleet: Honeymead from the Menethil inn to First Mate Fitzsimmons", way = "Wetlands 10.9 59.6 First Mate Fitzsimmons", doneWhen = questGone(288) },
  { id = "croc", text = "Young Crocolisk Skins, turn in to James Halloran", way = "Wetlands 8.5 55.7 James Halloran", doneWhen = questGone(484) },
  { id = "reclaim", text = "Turn in Reclaiming Goods at the Damaged Crate", way = "Wetlands 13.5 41.4 Damaged Crate", doneWhen = questGone(281) },
  { id = "merrin", text = "Turn in In Search of the Excavation Team to Merrin Rockweaver", way = "Wetlands 38.9 52.3 Merrin Rockweaver", doneWhen = questGone(305) },
  { id = "thicket", text = "Lost in the Thicket Things: find Ardin Grassman (follow Questie)", doneWhen = questGone(95647) },
  { id = "paws", text = "Tramping Paws, turn in to Rethiel the Greenwarden", way = "Wetlands 56.4 40.4 Rethiel the Greenwarden", doneWhen = questGone(276) },
  { id = "hazards", text = "Alchemical Hazards, turn in to Caitlin Grassman", way = "Wetlands 11.9 58.8 Caitlin Grassman", doneWhen = questGone(98282) },
  { id = "spoils", text = "Spoils of War, turn in to Valstag Ironjaw", way = "Wetlands 10.1 56.9 Valstag Ironjaw", doneWhen = questGone(98197) },
  { id = "banners", text = "War Banners (level 28), turn in to Captain Stoutfist", way = "Wetlands 9.9 57.5 Captain Stoutfist", doneWhen = questGone(464) },
  { id = "raene", text = "Turn in Raene's Cleansing to Shael'dryn", way = "Ashenvale 53.5 46.2 Shael'dryn", doneWhen = questGone(1026) },
  { id = "ruuzel", text = "Turn in Ruuzel to Talen", way = "Ashenvale 14.8 31.3 Talen", doneWhen = questGone(1009) },
  { id = "bathran", text = "Turn in Bathran's Hair to Orendil Broadleaf", way = "Ashenvale 26.4 38.6 Orendil Broadleaf", doneWhen = questGone(1010) },
}
