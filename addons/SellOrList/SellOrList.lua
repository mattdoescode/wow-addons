local ADDON_NAME = ...

local AUCTION_HOUSE_CUT = 0.05
local SCAN_ROWS_PER_FRAME = 400
local STALE_PRICE_AGE_SECONDS = 3 * 24 * 60 * 60
local FIRST_BAG_INDEX = 0
local INVENTORY_CONSTANTS = Constants and Constants.InventoryConstants or {}
local LAST_BAG_INDEX = (NUM_BAG_SLOTS or 4) + (INVENTORY_CONSTANTS.NumReagentBagSlots or 0)
local COLOR_AUCTION = "|cff33ff99"
local COLOR_VENDOR = "|cffffd100"
local COLOR_MUTED = "|cff999999"
local COLOR_KEEP = "|cff4da6ff"
local COLOR_EQUIP = "|cffcc66ff"
local COLOR_QUEST = "|cffff8c1a"
local COLOR_DROP = "|cffff4040"
local COLOR_USE = "|cff40e0d0"
local COLOR_RESET = "|r"
local DROP_SUGGESTION_COUNT = 3
local LOW_BAG_SPACE_SLOTS = 2
local BAGS_FULL_REMINDER_COOLDOWN_SECONDS = 30
local QUEST_ITEM_CLASS_ID = (Enum and Enum.ItemClass and Enum.ItemClass.Questitem) or 12
local CONSUMABLE_CLASS_ID = 0
local REAGENT_CLASS_ID = 5
local WEAPON_CLASS_ID = 2
local ARMOR_CLASS_ID = 4
local KEY_CLASS_ID = 13
local UPGRADE_LOOKAHEAD_LEVELS = 3
local POOR_QUALITY = 0
local MAX_CONTAINER_FRAMES = NUM_CONTAINER_FRAMES or 13

local TOOL_ITEM_IDS = {
  [6948] = true, [2901] = true, [5956] = true, [6256] = true, [7005] = true, [6219] = true,
  [5060] = true, [10498] = true, [6365] = true, [6366] = true, [6367] = true, [12225] = true,
}

local CLOTH_ARMOR_SUBCLASS_ID = 1
local PLATE_ARMOR_SUBCLASS_ID = 4
local HEAVIEST_ARMOR_RANK_BY_CLASS = {
  MAGE = 1, PRIEST = 1, WARLOCK = 1, ROGUE = 2, DRUID = 2, HUNTER = 2, SHAMAN = 2, WARRIOR = 3, PALADIN = 3,
}
local MAIL_FROM_LEVEL_FORTY_CLASSES = { HUNTER = true, SHAMAN = true }
local PLATE_FROM_LEVEL_FORTY_CLASSES = { WARRIOR = true, PALADIN = true }

local EQUIP_SLOTS_BY_INVENTORY_TYPE = {
  INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16 }, INVTYPE_WEAPONOFFHAND = { 17 },
  INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 },
}
local ONE_HAND_SLOTS_DUAL_WIELD = { 16, 17 }
local ONE_HAND_SLOTS_SINGLE = { 16 }

-- Subclass IDs follow Enum.ItemWeaponSubclass and Enum.ItemArmorSubclass (warcraft.wiki.gg/wiki/ItemType).
local WEAPON_SUBCLASSES_BY_CLASS = {
  ROGUE = { [2] = true, [3] = true, [4] = true, [7] = true, [13] = true, [15] = true, [16] = true, [18] = true },
  WARRIOR = { [0] = true, [1] = true, [2] = true, [3] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true, [10] = true, [13] = true, [15] = true, [16] = true, [18] = true },
  PALADIN = { [0] = true, [1] = true, [4] = true, [5] = true, [6] = true, [7] = true, [8] = true },
  HUNTER = { [0] = true, [1] = true, [2] = true, [3] = true, [6] = true, [7] = true, [8] = true, [10] = true, [13] = true, [15] = true, [16] = true, [18] = true },
  SHAMAN = { [0] = true, [1] = true, [4] = true, [5] = true, [10] = true, [13] = true, [15] = true },
  DRUID = { [4] = true, [5] = true, [6] = true, [10] = true, [13] = true, [15] = true },
  MAGE = { [7] = true, [10] = true, [15] = true, [19] = true },
  PRIEST = { [4] = true, [10] = true, [15] = true, [19] = true },
  WARLOCK = { [7] = true, [10] = true, [15] = true, [19] = true },
}

local TAG_STYLES = {
  equip = { label = "EQUIP", red = 0.80, green = 0.40, blue = 1.00 },
  quest = { label = "QUEST", red = 1.00, green = 0.55, blue = 0.10 },
  drop = { label = "DROP", red = 1.00, green = 0.25, blue = 0.25 },
  use = { label = "USE", red = 0.25, green = 0.88, blue = 0.82 },
  keep = { label = "KEEP", red = 0.30, green = 0.65, blue = 1.00 },
  auction = { label = "AH", red = 0.20, green = 1.00, blue = 0.60 },
  vendor = { label = "SELL", red = 1.00, green = 0.82, blue = 0.00 },
  junk = { label = "JUNK", red = 0.60, green = 0.60, blue = 0.60 },
}

local DEFAULT_SETTINGS = {
  minProfitCopper = 1000,
  minProfitPercent = 20,
  depositPercent = 15,
  showBagTags = false,
  minFlipProfitCopper = 100,
}

local database
local isAuctionHouseOpen = false
local lastBagsFullReminderAt = 0
local fullScanState = "idle"

local function printMessage(text)
  DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Sell or List:|r " .. text)
end

local hasReportedError = false

local function runSafely(handler, ...)
  local didSucceed, errorMessage = pcall(handler, ...)
  if didSucceed or hasReportedError then return end
  hasReportedError = true
  printMessage("|cffff4040error (shown once):|r " .. tostring(errorMessage))
end

local function formatMoney(copper)
  local roundedCopper = math.floor((copper or 0) + 0.5)
  if GetCoinTextureString then return GetCoinTextureString(roundedCopper) end
  return string.format("%.2fg", roundedCopper / 10000)
end

local function formatAge(ageSeconds)
  if not ageSeconds then return "" end
  if ageSeconds < 3600 then return string.format("%dm old", math.floor(ageSeconds / 60)) end
  if ageSeconds < 86400 then return string.format("%dh old", math.floor(ageSeconds / 3600)) end
  return string.format("%dd old", math.floor(ageSeconds / 86400))
end

local function loadDatabase()
  SellOrListDB = SellOrListDB or {}
  database = SellOrListDB
  database.prices = database.prices or {}
  database.settings = database.settings or {}
  database.overrides = database.overrides or {}
  for settingName, defaultValue in pairs(DEFAULT_SETTINGS) do
    if database.settings[settingName] == nil then database.settings[settingName] = defaultValue end
  end
end

local function itemIdFromLink(itemLink)
  if not itemLink then return nil end
  return tonumber(itemLink:match("item:(%d+)"))
end

local function readItemInfoFor(itemLink)
  local readItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not readItemInfo then error("this client has no GetItemInfo or C_Item.GetItemInfo") end
  return readItemInfo(itemLink)
end

local function readSellInfoOf(itemLink)
  local _, _, _, _, _, _, _, maxStackSize, _, _, sellPriceInCopper, itemClassId = readItemInfoFor(itemLink)
  return sellPriceInCopper or 0, maxStackSize or 1, itemClassId
end

local function readTradeSkillMasterValue(priceSource, itemId)
  local didSucceed, value = pcall(TSM_API.GetCustomPriceValue, priceSource, "i:" .. itemId)
  if not didSucceed or not value or value <= 0 then return nil end
  return value
end

local function lowestOf(...)
  local lowestValue
  for argumentIndex = 1, select("#", ...) do
    local value = select(argumentIndex, ...)
    if value and value < (lowestValue or math.huge) then lowestValue = value end
  end
  return lowestValue
end

local function priceFromTradeSkillMaster(itemId)
  if not (TSM_API and TSM_API.GetCustomPriceValue) then return nil end
  local marketPrice = readTradeSkillMasterValue("dbmarket", itemId)
  local lowestListing = readTradeSkillMasterValue("dbminbuyout", itemId)
  local recentPrice = readTradeSkillMasterValue("dbrecent", itemId)
  local vendorBuyPrice = readTradeSkillMasterValue("vendorbuy", itemId)
  local unitPrice = lowestOf(marketPrice, lowestListing, recentPrice, vendorBuyPrice)
  if not unitPrice then return nil end
  return {
    unitPrice = unitPrice,
    source = "TSM",
    isCappedByVendor = vendorBuyPrice ~= nil and unitPrice == vendorBuyPrice,
    expiresSinceLastSale = readTradeSkillMasterValue("numexpires", itemId) or 0,
  }
end

local function priceFromAuctionator(itemId)
  local auctionatorApi = Auctionator and Auctionator.API and Auctionator.API.v1
  if not (auctionatorApi and auctionatorApi.GetAuctionPriceByItemID) then return nil end
  local didSucceed, priceInCopper = pcall(auctionatorApi.GetAuctionPriceByItemID, ADDON_NAME, itemId)
  if not didSucceed or not priceInCopper or priceInCopper <= 0 then return nil end
  local ageInDays
  if auctionatorApi.GetAuctionAgeByItemID then
    local didReadAge, auctionAgeInDays = pcall(auctionatorApi.GetAuctionAgeByItemID, ADDON_NAME, itemId)
    ageInDays = didReadAge and auctionAgeInDays or nil
  end
  return { unitPrice = priceInCopper, source = "Auctionator", ageSeconds = ageInDays and ageInDays * 86400 or nil }
end

local function priceFromOwnScans(itemId)
  local savedPrice = database.prices[itemId]
  if not savedPrice then return nil end
  return { unitPrice = savedPrice.unitPrice, source = "scan", ageSeconds = time() - savedPrice.scannedAt }
end

local function findAuctionPrice(itemId)
  return priceFromTradeSkillMaster(itemId) or priceFromAuctionator(itemId) or priceFromOwnScans(itemId)
end

local MAX_EXPIRES_BEFORE_VENDORING = 2

local function judgeItem(itemId, vendorPrice, isBound, listingCount)
  if isBound then return { verdict = "vendor", vendorPrice = vendorPrice, reason = "bound" } end
  local auctionPrice = findAuctionPrice(itemId)
  if not auctionPrice then return { verdict = "unknown", vendorPrice = vendorPrice } end

  local settings = database.settings
  local depositCost = vendorPrice * settings.depositPercent / 100
  local auctionProceeds = auctionPrice.unitPrice * (1 - AUCTION_HOUSE_CUT) - depositCost
  local extraProfit = auctionProceeds - vendorPrice
  local profitPercentOverVendor = vendorPrice > 0 and (extraProfit / vendorPrice * 100) or math.huge
  local isWorthListing = extraProfit * (listingCount or 1) >= settings.minProfitCopper and profitPercentOverVendor >= settings.minProfitPercent

  local hasStoppedSelling = (auctionPrice.expiresSinceLastSale or 0) >= MAX_EXPIRES_BEFORE_VENDORING

  return {
    verdict = (isWorthListing and not hasStoppedSelling) and "auction" or "vendor",
    reason = hasStoppedSelling and "expired" or nil,
    vendorPrice = vendorPrice,
    auctionPrice = auctionPrice,
    auctionProceeds = auctionProceeds,
    extraProfit = extraProfit,
  }
end

SellOrList = SellOrList or {}
SellOrList.JudgeItem = function(itemId, vendorPrice, isBound, listingCount)
  if not database then return nil end
  return judgeItem(itemId, vendorPrice or 0, isBound, listingCount)
end

local function canWearArmorSubclass(armorSubclassId)
  local isBodyArmor = armorSubclassId and armorSubclassId >= CLOTH_ARMOR_SUBCLASS_ID and armorSubclassId <= PLATE_ARMOR_SUBCLASS_ID
  if not isBodyArmor then return true end
  local _, playerClass = UnitClass("player")
  local heaviestRank = HEAVIEST_ARMOR_RANK_BY_CLASS[playerClass] or 1
  local isLevelForty = UnitLevel("player") >= 40
  if isLevelForty and MAIL_FROM_LEVEL_FORTY_CLASSES[playerClass] then heaviestRank = 3 end
  if isLevelForty and PLATE_FROM_LEVEL_FORTY_CLASSES[playerClass] then heaviestRank = 4 end
  return armorSubclassId <= heaviestRank
end

local function lowestEquippedItemLevel(equipSlots)
  local lowestItemLevel
  for _, equipSlot in ipairs(equipSlots) do
    local equippedLink = GetInventoryItemLink("player", equipSlot)
    if not equippedLink then return 0 end
    local _, _, _, equippedItemLevel = readItemInfoFor(equippedLink)
    lowestItemLevel = math.min(lowestItemLevel or math.huge, equippedItemLevel or 0)
  end
  return lowestItemLevel or 0
end

local function canUseWeaponSubclass(weaponSubclassId)
  local _, playerClass = UnitClass("player")
  local usableSubclasses = WEAPON_SUBCLASSES_BY_CLASS[playerClass]
  if not usableSubclasses then return true end
  return usableSubclasses[weaponSubclassId] == true
end

local function equipSlotsFor(itemInfo)
  local equipLocation = itemInfo.equipLocation or ""
  if equipLocation ~= "INVTYPE_WEAPON" then return EQUIP_SLOTS_BY_INVENTORY_TYPE[equipLocation] end
  if CanDualWield and CanDualWield() then return ONE_HAND_SLOTS_DUAL_WIELD end
  return ONE_HAND_SLOTS_SINGLE
end

local MINIMUM_UPGRADE_RATIO = 1.05
local SLOWEST_OFF_HAND_ONLY_SPEED = 2.0
local MAIN_HAND_SLOT = 16
local OFF_HAND_SLOT = 17
local RANGED_SLOT = 18
local WEAPON_SLOT_NAMES = { [MAIN_HAND_SLOT] = "main hand", [OFF_HAND_SLOT] = "off hand" }

local STAT_WEIGHTS_BY_CLASS = {
  ROGUE = {
    agility = 1.9, strength = 1, attackPower = 1, stamina = 0.4, spirit = 0.05, armor = 0.01,
    expertiseRating = 2.44, hitRating = 1.67, hasteRating = 1.59, critRating = 1.35,
    hitPercentAtSixty = 47, critPercentAtSixty = 27,
    damagePerSecondBySlot = { [MAIN_HAND_SLOT] = 14, [OFF_HAND_SLOT] = 7, [RANGED_SLOT] = 0.5 },
  },
}

local STAT_BY_TOOLTIP_NAME = {
  agility = "agility", strength = "strength", stamina = "stamina", spirit = "spirit", armor = "armor",
  ["attack power"] = "attackPower", ["hit rating"] = "hitRating", hit = "hitRating", ["haste rating"] = "hasteRating",
  haste = "hasteRating", ["expertise rating"] = "expertiseRating", expertise = "expertiseRating",
  ["critical strike rating"] = "critRating", ["critical strike"] = "critRating", ["crit rating"] = "critRating", crit = "critRating",
}

local STAT_BY_API_NAME = {
  ITEM_MOD_AGILITY_SHORT = "agility", ITEM_MOD_STRENGTH_SHORT = "strength", ITEM_MOD_STAMINA_SHORT = "stamina",
  ITEM_MOD_SPIRIT_SHORT = "spirit", RESISTANCE0_NAME = "armor", ITEM_MOD_ATTACK_POWER_SHORT = "attackPower",
  ITEM_MOD_HIT_RATING_SHORT = "hitRating", ITEM_MOD_CRIT_RATING_SHORT = "critRating",
  ITEM_MOD_HASTE_RATING_SHORT = "hasteRating", ITEM_MOD_EXPERTISE_RATING_SHORT = "expertiseRating",
  ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "damagePerSecond",
}

local PERCENT_STAT_BY_RATING = { hitRating = "hitPercent", critRating = "critPercent" }
local EQUIP_EFFECT_KEYWORDS = {
  { text = "critical strike", stat = "critRating" }, { text = "attack power", stat = "attackPower" },
  { text = "expertise", stat = "expertiseRating" }, { text = "haste", stat = "hasteRating" },
  { text = "chance to hit", stat = "hitRating" }, { text = "hit rating", stat = "hitRating" },
}
local CONDITIONAL_EFFECT_WORDS = { "fighting", "against", " form", "ranged", "chance on hit", "for %d+ sec" }

local function cleanTooltipText(text)
  if not text or (issecretvalue and issecretvalue(text)) then return "" end
  return (text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", ""):gsub("(%d),(%d)", "%1%2"))
end

local function readTooltipLines(itemLink)
  local tooltipInfo = C_TooltipInfo and C_TooltipInfo.GetHyperlink and C_TooltipInfo.GetHyperlink(itemLink)
  local tooltipLines = {}
  for _, line in ipairs(tooltipInfo and tooltipInfo.lines or {}) do
    table.insert(tooltipLines, cleanTooltipText(line.leftText))
    table.insert(tooltipLines, cleanTooltipText(line.rightText))
  end
  return tooltipLines
end

local function addStat(stats, statName, amount, isPercent)
  local storedName = isPercent and PERCENT_STAT_BY_RATING[statName] or statName
  if isPercent and storedName == statName then return end
  stats[storedName] = (stats[storedName] or 0) + amount
end

local function isConditionalEffect(effectText)
  for _, conditionalWord in ipairs(CONDITIONAL_EFFECT_WORDS) do
    if effectText:find(conditionalWord) then return true end
  end
  return false
end

local function addPlainStatLine(stats, lineText)
  local amount, percentSign, tooltipName = lineText:match("^%+?([%d%.]+)(%%?) ([%a ]+)%.?$")
  local statName = tooltipName and STAT_BY_TOOLTIP_NAME[strtrim(tooltipName)]
  if not statName then return false end
  addStat(stats, statName, tonumber(amount) or 0, percentSign == "%")
  return true
end

local function addEquipEffect(stats, effectText)
  if isConditionalEffect(effectText) or addPlainStatLine(stats, effectText) then return end
  local amount, percentSign = effectText:match("by ([%d%.]*%d)(%%?)")
  if not amount then return end
  for _, keyword in ipairs(EQUIP_EFFECT_KEYWORDS) do
    if effectText:find(keyword.text, 1, true) then
      addStat(stats, keyword.stat, tonumber(amount) or 0, percentSign == "%")
      return
    end
  end
end

local function readStatsFromTooltip(itemLink)
  local stats = {}
  for _, tooltipLine in ipairs(readTooltipLines(itemLink)) do
    local lineText = tooltipLine:lower()
    local equipEffect = lineText:match("^equip: (.+)$")
    if equipEffect then addEquipEffect(stats, equipEffect) end
    if not equipEffect then addPlainStatLine(stats, lineText) end
    stats.damagePerSecond = stats.damagePerSecond or tonumber(lineText:match("([%d%.]+) damage per second"))
    stats.weaponSpeed = stats.weaponSpeed or tonumber(lineText:match("^speed ([%d%.]+)"))
  end
  return stats
end

local function readStatsFromApi(itemLink)
  local readItemStats = (C_Item and C_Item.GetItemStats) or GetItemStats
  local stats = {}
  for apiName, amount in pairs(readItemStats and readItemStats(itemLink) or {}) do
    local statName = STAT_BY_API_NAME[apiName]
    if statName then stats[statName] = amount end
  end
  return stats
end

local function scoreStats(stats, statWeights, equipSlot)
  local levelScale = math.max(math.floor(UnitLevel("player") / 5) * 5, 5) / 60
  local score = (stats.hitPercent or 0) * statWeights.hitPercentAtSixty * levelScale
    + (stats.critPercent or 0) * statWeights.critPercentAtSixty * levelScale
    + (stats.damagePerSecond or 0) * (statWeights.damagePerSecondBySlot[equipSlot] or 0)
  for statName, amount in pairs(stats) do
    local weight = statWeights[statName]
    if weight then score = score + amount * weight end
  end
  return score
end

local function scoreItemForSlot(itemLink, statWeights, equipSlot)
  local tooltipStats = readStatsFromTooltip(itemLink)
  local score = math.max(scoreStats(tooltipStats, statWeights, equipSlot), scoreStats(readStatsFromApi(itemLink), statWeights, equipSlot))
  return score, tooltipStats.weaponSpeed
end

local function compareWithWornGear(itemInfo, equipSlots, statWeights)
  local bestComparison
  for _, equipSlot in ipairs(equipSlots) do
    local score, weaponSpeed = scoreItemForSlot(itemInfo.link, statWeights, equipSlot)
    local wornLink = GetInventoryItemLink("player", equipSlot)
    local wornScore = wornLink and scoreItemForSlot(wornLink, statWeights, equipSlot) or 0
    local isTooFastForMainHand = equipSlot == MAIN_HAND_SLOT and (weaponSpeed or math.huge) < SLOWEST_OFF_HAND_ONLY_SPEED
    local gain = score - wornScore
    if not isTooFastForMainHand and score > 0 and (not bestComparison or gain > bestComparison.gain) then
      bestComparison = { score = score, wornScore = wornScore, gain = gain, equipSlot = equipSlot }
    end
  end
  return bestComparison
end

local function describeComparison(comparison)
  local slotName = WEAPON_SLOT_NAMES[comparison.equipSlot]
  return string.format("%s score %.0f, worn%s %.0f", (UnitClass("player")), comparison.score, slotName and (" " .. slotName) or "", comparison.wornScore)
end

local function canEverEquip(itemInfo)
  if itemInfo.classId == ARMOR_CLASS_ID then return canWearArmorSubclass(itemInfo.subclassId) end
  if itemInfo.classId == WEAPON_CLASS_ID then return canUseWeaponSubclass(itemInfo.subclassId) end
  return false
end

local function findGearComparison(itemInfo)
  local _, playerClass = UnitClass("player")
  local statWeights = STAT_WEIGHTS_BY_CLASS[playerClass]
  local equipSlots = equipSlotsFor(itemInfo)
  if not statWeights or not equipSlots or not canEverEquip(itemInfo) then return nil end
  local isItemEquipped = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem
  if isItemEquipped and isItemEquipped(itemInfo.link) then return nil end
  return compareWithWornGear(itemInfo, equipSlots, statWeights)
end

local function isBetterThanWorn(itemInfo, equipSlots)
  local _, playerClass = UnitClass("player")
  if not STAT_WEIGHTS_BY_CLASS[playerClass] then return (itemInfo.itemLevel or 0) > lowestEquippedItemLevel(equipSlots) end
  local comparison = findGearComparison(itemInfo)
  return comparison ~= nil and comparison.score > comparison.wornScore * MINIMUM_UPGRADE_RATIO
end

local function findUpgradeVerdict(itemInfo)
  local equipSlots = equipSlotsFor(itemInfo)
  if not equipSlots or not canEverEquip(itemInfo) then return nil end
  if IsEquippedItem and IsEquippedItem(itemInfo.name) then return nil end
  local requiredLevel = itemInfo.requiredLevel or 0
  local playerLevel = UnitLevel("player")
  if requiredLevel > playerLevel + UPGRADE_LOOKAHEAD_LEVELS then return nil end
  if not isBetterThanWorn(itemInfo, equipSlots) then return nil end
  if requiredLevel > playerLevel then return { tag = "keep", reason = "upgrade, equip at level " .. requiredLevel } end
  return { tag = "equip", reason = "upgrade, equip it now" }
end

local activeQuestItemNames = {}
local activeQuestTexts = {}

local function questObjectiveItemName(objectiveText)
  return objectiveText:match("^(.-):%s*%d+%s*/%s*%d+") or objectiveText:match("^%d+%s*/%s*%d+%s+(.+)$")
end

local function countQuestLogEntries()
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries then return C_QuestLog.GetNumQuestLogEntries() end
  if GetNumQuestLogEntries then return GetNumQuestLogEntries() end
  return 0
end

local function questIdAt(questLogIndex)
  if C_QuestLog and C_QuestLog.GetInfo then
    local questInfo = C_QuestLog.GetInfo(questLogIndex)
    return questInfo and not questInfo.isHeader and questInfo.questID or nil
  end
  return GetQuestLogTitle and select(8, GetQuestLogTitle(questLogIndex)) or nil
end

local function readQuestObjectives(questLogIndex)
  local questId = C_QuestLog and C_QuestLog.GetQuestObjectives and questIdAt(questLogIndex)
  if questId and questId > 0 then return C_QuestLog.GetQuestObjectives(questId) or {} end
  if not (GetNumQuestLeaderBoards and GetQuestLogLeaderBoard) then return {} end
  local objectives = {}
  for objectiveIndex = 1, GetNumQuestLeaderBoards(questLogIndex) or 0 do
    local objectiveText, objectiveType = GetQuestLogLeaderBoard(objectiveIndex, questLogIndex)
    table.insert(objectives, { text = objectiveText, type = objectiveType })
  end
  return objectives
end

local function rebuildActiveQuestItemNames()
  local itemNames, questTexts = {}, {}
  for questLogIndex = 1, countQuestLogEntries() do
    for _, objective in ipairs(readQuestObjectives(questLogIndex)) do
      local itemName = objective.type == "item" and objective.text and questObjectiveItemName(objective.text)
      if itemName then itemNames[strtrim(itemName)] = true end
      if objective.text and not itemName then table.insert(questTexts, objective.text) end
    end
  end
  activeQuestItemNames = itemNames
  activeQuestTexts = questTexts
end

local function readFullItemInfo(itemLink)
  local itemName, _, quality, itemLevel, requiredLevel, _, _, maxStackSize, equipLocation, _, sellPriceInCopper, classId, subclassId = readItemInfoFor(itemLink)
  if not quality then return nil end
  return {
    link = itemLink, name = itemName, quality = quality, itemLevel = itemLevel, requiredLevel = requiredLevel, maxStackSize = maxStackSize or 1,
    equipLocation = equipLocation, vendorPrice = sellPriceInCopper or 0, classId = classId, subclassId = subclassId,
  }
end

local function isNamedInQuestText(itemName)
  if not itemName then return false end
  for _, questText in ipairs(activeQuestTexts) do
    if questText:find(itemName, 1, true) then return true end
  end
  return false
end

local function findQuestReason(itemInfo)
  if activeQuestItemNames[itemInfo.name or ""] then return "needed for an active quest" end
  if isNamedInQuestText(itemInfo.name) then return "an active quest mentions it" end
  if itemInfo.classId == QUEST_ITEM_CLASS_ID then return "quest item" end
  return nil
end

local function findKeepReason(itemId, itemInfo)
  if TOOL_ITEM_IDS[itemId] then return "tool" end
  if itemInfo.classId == KEY_CLASS_ID then return "key" end
  if itemInfo.classId == REAGENT_CLASS_ID then return "reagent" end
  return nil
end

local CONSUMABLE_SUBCLASS = { explosive = 0, foodAndDrink = 5, itemEnhancement = 6, bandage = 7 }
local CLASSES_WITHOUT_MANA = { ROGUE = true, WARRIOR = true }
local CASTER_CLASSES = { MAGE = true, PRIEST = true, WARLOCK = true }
local BUFF_WORDS_FOR_EVERYONE = { "stamina", "armor" }
local BUFF_WORDS_FOR_FIGHTERS = { "agility", "strength", "attack power", "critical strike" }
local BUFF_WORDS_FOR_MANA_USERS = { "intellect", "spirit", "spell" }

local bestConsumableByKind = {}

local function containsAnyWord(text, words)
  for _, word in ipairs(words) do
    if text:find(word, 1, true) then return true end
  end
  return false
end

local function readUseText(itemLink)
  local useTexts = {}
  for _, tooltipLine in ipairs(readTooltipLines(itemLink)) do
    local useText = tooltipLine:lower():match("^use: (.+)$")
    if useText then table.insert(useTexts, useText) end
  end
  return table.concat(useTexts, " ")
end

local function isUsefulBuff(useText, playerClass)
  if containsAnyWord(useText, BUFF_WORDS_FOR_EVERYONE) then return true end
  if not CASTER_CLASSES[playerClass] and containsAnyWord(useText, BUFF_WORDS_FOR_FIGHTERS) then return true end
  return not CLASSES_WITHOUT_MANA[playerClass] and containsAnyWord(useText, BUFF_WORDS_FOR_MANA_USERS)
end

local function findConsumableKind(itemInfo, useText, playerClass)
  if itemInfo.subclassId == CONSUMABLE_SUBCLASS.bandage then return "bandage" end
  local isFoodOrDrink = itemInfo.subclassId == CONSUMABLE_SUBCLASS.foodAndDrink
  if useText:find("restores[^%.]*health") then return isFoodOrDrink and "food" or "healing item" end
  if CLASSES_WITHOUT_MANA[playerClass] or not useText:find("restores[^%.]*mana") then return nil end
  return isFoodOrDrink and "drink" or "mana item"
end

local function isBestOfKind(itemInfo, consumableKind)
  local best = bestConsumableByKind[consumableKind]
  return not best or (itemInfo.itemLevel or 0) >= best.itemLevel
end

local function findConsumableVerdict(itemInfo)
  if itemInfo.classId ~= CONSUMABLE_CLASS_ID then return nil end
  local _, playerClass = UnitClass("player")
  local useText = readUseText(itemInfo.link)
  local consumableKind = findConsumableKind(itemInfo, useText, playerClass)
  local requiredLevel = itemInfo.requiredLevel or 0
  if requiredLevel > UnitLevel("player") + UPGRADE_LOOKAHEAD_LEVELS then return nil end
  if consumableKind and isBestOfKind(itemInfo, consumableKind) then return { tag = "keep", reason = "best " .. consumableKind .. " you carry" } end
  if consumableKind then return nil end
  if itemInfo.vendorPrice == 0 then return { tag = "keep", reason = "special item, vendors pay nothing" } end
  if #readTooltipLines(itemInfo.link) == 0 then return { tag = "keep", reason = "consumable, details not loaded" } end
  if itemInfo.subclassId == CONSUMABLE_SUBCLASS.explosive then return { tag = "keep", reason = "explosive or device" } end
  if itemInfo.subclassId == CONSUMABLE_SUBCLASS.foodAndDrink then return nil end
  if itemInfo.subclassId == CONSUMABLE_SUBCLASS.itemEnhancement then return { tag = "use", reason = "weapon or armor boost" } end
  if useText:find("poison", 1, true) and playerClass == "ROGUE" then return { tag = "use", reason = "poison" } end
  if isUsefulBuff(useText, playerClass) then return { tag = "use", reason = "buff that helps your class" } end
  return nil
end

local function findKeepOrEquipVerdict(itemId, itemInfo)
  local questReason = findQuestReason(itemInfo)
  if questReason then return { tag = "quest", reason = questReason } end
  local override = database.overrides[itemId]
  if override == "keep" then return { tag = "keep", reason = "you marked it" } end
  if override == "sell" then return nil end
  local keepReason = findKeepReason(itemId, itemInfo)
  if keepReason then return { tag = "keep", reason = keepReason } end
  return findConsumableVerdict(itemInfo) or findUpgradeVerdict(itemInfo)
end

local function classifyItem(itemLink, isBound, stackCount)
  local itemId = itemIdFromLink(itemLink)
  if not itemId then return nil end
  local itemInfo = readFullItemInfo(itemLink)
  if not itemInfo then return nil end
  local keepOrEquipVerdict = findKeepOrEquipVerdict(itemId, itemInfo)
  if keepOrEquipVerdict then return keepOrEquipVerdict end
  if itemInfo.quality == POOR_QUALITY then return { tag = "junk", reason = "gray item" } end
  if itemInfo.vendorPrice == 0 and isBound then return nil end
  local judgement = judgeItem(itemId, itemInfo.vendorPrice, isBound, stackCount or itemInfo.maxStackSize)
  if judgement.verdict == "unknown" then return nil end
  return { tag = judgement.verdict, judgement = judgement }
end

local BOUND_TOOLTIP_TEXTS = {}
for _, globalName in ipairs({ "ITEM_SOULBOUND", "ITEM_BIND_ON_PICKUP", "ITEM_BIND_QUEST", "ITEM_ACCOUNTBOUND", "ITEM_BNETACCOUNTBOUND" }) do
  if _G[globalName] then BOUND_TOOLTIP_TEXTS[_G[globalName]] = true end
end

local function tooltipShowsBound(tooltip)
  local tooltipName = tooltip:GetName()
  if not tooltipName then return false end
  for lineIndex = 2, math.min(tooltip:NumLines(), 6) do
    local leftLine = _G[tooltipName .. "TextLeft" .. lineIndex]
    if leftLine and BOUND_TOOLTIP_TEXTS[leftLine:GetText() or ""] then return true end
  end
  return false
end

local function addVerdictLines(tooltip, judgement)
  if judgement.verdict == "unknown" then
    tooltip:AddDoubleLine("Sell or List", COLOR_MUTED .. "no AH price yet" .. COLOR_RESET)
    return
  end
  if judgement.reason == "bound" then
    tooltip:AddDoubleLine("Sell or List", COLOR_VENDOR .. "Vendor (bound)" .. COLOR_RESET)
    return
  end

  local auctionPrice = judgement.auctionPrice
  local priceDetail = string.format("AH %s each (%s%s)", formatMoney(auctionPrice.unitPrice), auctionPrice.source,
    auctionPrice.ageSeconds and (", " .. formatAge(auctionPrice.ageSeconds)) or "")
  local staleWarning = (auctionPrice.ageSeconds or 0) > STALE_PRICE_AGE_SECONDS and " (old price)" or ""
  if judgement.reason == "expired" then
    tooltip:AddDoubleLine("Sell or List", COLOR_VENDOR .. "Vendor it (expired " .. auctionPrice.expiresSinceLastSale .. "x on the AH)" .. COLOR_RESET)
    tooltip:AddDoubleLine(COLOR_MUTED .. "Vendor " .. formatMoney(judgement.vendorPrice) .. COLOR_RESET, COLOR_MUTED .. priceDetail .. COLOR_RESET)
    return
  end
  if auctionPrice.isCappedByVendor then priceDetail = priceDetail .. ", vendors sell it for this" end

  if judgement.verdict == "auction" then
    tooltip:AddDoubleLine("Sell or List", COLOR_AUCTION .. "List on AH, +" .. formatMoney(judgement.extraProfit) .. " each" .. staleWarning .. COLOR_RESET)
    tooltip:AddDoubleLine(COLOR_MUTED .. "Vendor " .. formatMoney(judgement.vendorPrice) .. COLOR_RESET, COLOR_MUTED .. priceDetail .. COLOR_RESET)
    return
  end
  tooltip:AddDoubleLine("Sell or List", COLOR_VENDOR .. "Vendor it" .. staleWarning .. COLOR_RESET)
  tooltip:AddDoubleLine(COLOR_MUTED .. "Vendor " .. formatMoney(judgement.vendorPrice) .. COLOR_RESET, COLOR_MUTED .. priceDetail .. COLOR_RESET)
end

local function findTooltipItemLink(tooltip, tooltipData)
  if tooltip.GetItem then
    local _, itemLink = tooltip:GetItem()
    if itemLink then return itemLink end
  end
  if not tooltipData then return nil end
  if tooltipData.hyperlink then return tooltipData.hyperlink end
  if not tooltipData.id then return nil end
  local _, itemLink = readItemInfoFor(tooltipData.id)
  return itemLink
end

local KEEP_VERDICT_PREFIXES = {
  quest = COLOR_QUEST .. "Quest: ",
  equip = COLOR_EQUIP .. "Equip: ",
  keep = COLOR_KEEP .. "Keep: ",
  use = COLOR_USE .. "Use: ",
}

local function annotateItemTooltip(tooltip, tooltipData)
  if not database or not tooltip.AddDoubleLine then return end
  local itemLink = findTooltipItemLink(tooltip, tooltipData)
  local itemId = itemIdFromLink(itemLink)
  if not itemId then return end
  local itemInfo = readFullItemInfo(itemLink)
  local keepOrEquipVerdict = itemInfo and findKeepOrEquipVerdict(itemId, itemInfo)
  local isQuestVerdict = keepOrEquipVerdict and keepOrEquipVerdict.tag == "quest"
  local gearComparison = itemInfo and not isQuestVerdict and findGearComparison(itemInfo)
  if gearComparison then
    tooltip:AddLine(COLOR_MUTED .. describeComparison(gearComparison) .. COLOR_RESET)
    tooltip:Show()
  end
  if keepOrEquipVerdict then
    local verdictPrefix = KEEP_VERDICT_PREFIXES[keepOrEquipVerdict.tag]
    tooltip:AddDoubleLine("Sell or List", verdictPrefix .. keepOrEquipVerdict.reason .. COLOR_RESET)
    tooltip:Show()
    return
  end
  local vendorPrice, maxStackSize = readSellInfoOf(itemLink)
  local isBound = tooltipShowsBound(tooltip)
  if vendorPrice == 0 and isBound then return end

  addVerdictLines(tooltip, judgeItem(itemId, vendorPrice, isBound, maxStackSize))
  tooltip:Show()
end

local function annotateTooltipSafely(tooltip, tooltipData)
  runSafely(annotateItemTooltip, tooltip, tooltipData)
end

local function annotateTooltipOnce(tooltip)
  if tooltip.sellOrListAnnotated then return end
  tooltip.sellOrListAnnotated = true
  annotateTooltipSafely(tooltip)
end

local function hookTooltips()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, annotateTooltipSafely)
    return
  end
  for _, tooltip in ipairs({ GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
    tooltip:HookScript("OnTooltipSetItem", annotateTooltipOnce)
    tooltip:HookScript("OnTooltipCleared", function(clearedTooltip) clearedTooltip.sellOrListAnnotated = nil end)
  end
end

local function recordLowestUnitPrice(lowestPriceByItemId, itemId, stackCount, buyoutPrice)
  if not itemId or not buyoutPrice or buyoutPrice <= 0 then return end
  local unitPrice = buyoutPrice / math.max(stackCount or 1, 1)
  local currentLowest = lowestPriceByItemId[itemId]
  if currentLowest and currentLowest <= unitPrice then return end
  lowestPriceByItemId[itemId] = unitPrice
end

local function saveLowestPrices(lowestPriceByItemId)
  local scannedAt = time()
  local savedItemCount = 0
  for itemId, unitPrice in pairs(lowestPriceByItemId) do
    database.prices[itemId] = { unitPrice = unitPrice, scannedAt = scannedAt }
    savedItemCount = savedItemCount + 1
  end
  return savedItemCount
end

local function readListedAuction(rowIndex)
  if C_AuctionHouse and C_AuctionHouse.GetReplicateItemInfo then
    local _, _, stackCount, _, _, _, _, _, _, buyoutPrice, _, _, _, sellerName, _, _, itemId = C_AuctionHouse.GetReplicateItemInfo(rowIndex)
    return itemId, stackCount, buyoutPrice, sellerName
  end
  local _, _, stackCount, _, _, _, _, _, _, buyoutPrice, _, _, _, sellerName, _, _, itemId = GetAuctionItemInfo("list", rowIndex)
  return itemId, stackCount, buyoutPrice, sellerName
end

local function rememberListingForFlips(listingsByItemId, itemId, stackCount, buyoutPrice, sellerName)
  if not itemId or not buyoutPrice or buyoutPrice <= 0 then return end
  if sellerName and sellerName == UnitName("player") then return end
  local listings = listingsByItemId[itemId] or {}
  listingsByItemId[itemId] = listings
  table.insert(listings, { stackCount = math.max(stackCount or 1, 1), buyoutPrice = buyoutPrice })
end

local function readVendorSellPrice(itemId)
  local readItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local itemName, itemLink, _, _, _, _, _, _, _, _, sellPriceInCopper = readItemInfo(itemId)
  if not itemName then return nil end
  return sellPriceInCopper or 0, itemLink
end

local function requestItemData(itemId)
  if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemId) end
end

local function findFlipsForItem(itemId, listings, vendorSellPrice, itemLink, flips)
  if vendorSellPrice <= 0 then return end
  local minimumProfit = database.settings.minFlipProfitCopper
  for _, listing in ipairs(listings) do
    local profit = vendorSellPrice * listing.stackCount - listing.buyoutPrice
    if profit >= minimumProfit then
      table.insert(flips, { itemId = itemId, itemLink = itemLink, stackCount = listing.stackCount, buyoutPrice = listing.buyoutPrice, profit = profit })
    end
  end
end

local FLIP_ITEM_DATA_RETRIES = 5
local FLIP_ITEM_DATA_RETRY_SECONDS = 1
local FLIPS_SHOWN_IN_CHAT = 15

local function summarizeFlips(flips)
  local totalCost, totalProfit = 0, 0
  for _, flip in ipairs(flips) do
    totalCost = totalCost + flip.buyoutPrice
    totalProfit = totalProfit + flip.profit
  end
  return totalCost, totalProfit
end

local function reportFlips()
  local savedFlips = database.flips
  if not savedFlips or #savedFlips.list == 0 then
    printMessage("no vendor flips found. Open the AH and type /sol scan to look again.")
    return
  end
  local totalCost, totalProfit = summarizeFlips(savedFlips.list)
  printMessage(string.format("%d auctions you can buy and sell to a vendor for at least %s each (scanned %s ago). Buying all costs %s and makes %s:",
    #savedFlips.list, formatMoney(savedFlips.minProfitCopper), formatAge(time() - savedFlips.scannedAt), formatMoney(totalCost), formatMoney(totalProfit)))
  for flipIndex = 1, math.min(FLIPS_SHOWN_IN_CHAT, #savedFlips.list) do
    local flip = savedFlips.list[flipIndex]
    printMessage(string.format("%s x%d: buy %s, vendor %s, +%s", flip.itemLink or ("item " .. flip.itemId), flip.stackCount,
      formatMoney(flip.buyoutPrice), formatMoney(flip.buyoutPrice + flip.profit), formatMoney(flip.profit)))
  end
  if #savedFlips.list > FLIPS_SHOWN_IN_CHAT then
    printMessage(string.format("...and %d smaller ones.", #savedFlips.list - FLIPS_SHOWN_IN_CHAT))
  end
end

local function saveFlips(flips, unknownItemCount)
  table.sort(flips, function(first, second) return first.profit > second.profit end)
  database.flips = { scannedAt = time(), minProfitCopper = database.settings.minFlipProfitCopper, list = flips }
  local unknownNote = unknownItemCount > 0 and string.format(" (%d items skipped, the game never sent their vendor price)", unknownItemCount) or ""
  if #flips == 0 then
    printMessage("no auctions sell to a vendor for at least " .. formatMoney(database.settings.minFlipProfitCopper) .. " profit" .. unknownNote .. ".")
    return
  end
  local _, totalProfit = summarizeFlips(flips)
  printMessage(string.format("found %d vendor flips worth %s in total%s. Type /sol flips to see them.", #flips, formatMoney(totalProfit), unknownNote))
end

local function findVendorFlips(listingsByItemId)
  local flips = {}
  local attemptsLeft = FLIP_ITEM_DATA_RETRIES
  local function evaluateLoadedItems()
    local waitingCount = 0
    for itemId, listings in pairs(listingsByItemId) do
      local vendorSellPrice, itemLink = readVendorSellPrice(itemId)
      if vendorSellPrice then
        findFlipsForItem(itemId, listings, vendorSellPrice, itemLink, flips)
        listingsByItemId[itemId] = nil
      end
      if not vendorSellPrice then
        waitingCount = waitingCount + 1
        requestItemData(itemId)
      end
    end
    attemptsLeft = attemptsLeft - 1
    if waitingCount > 0 and attemptsLeft > 0 then
      C_Timer.After(FLIP_ITEM_DATA_RETRY_SECONDS, function() runSafely(evaluateLoadedItems) end)
      return
    end
    saveFlips(flips, waitingCount)
  end
  evaluateLoadedItems()
end

local function processFullScan(firstRowIndex, lastRowIndex, lowestPriceByItemId)
  local listingsByItemId = {}
  local chunkStart = firstRowIndex
  local function processNextChunk()
    local chunkEnd = math.min(chunkStart + SCAN_ROWS_PER_FRAME - 1, lastRowIndex)
    for rowIndex = chunkStart, chunkEnd do
      local itemId, stackCount, buyoutPrice, sellerName = readListedAuction(rowIndex)
      recordLowestUnitPrice(lowestPriceByItemId, itemId, stackCount, buyoutPrice)
      rememberListingForFlips(listingsByItemId, itemId, stackCount, buyoutPrice, sellerName)
    end
    chunkStart = chunkEnd + 1
    if chunkStart <= lastRowIndex then
      C_Timer.After(0, function() runSafely(processNextChunk) end)
      return
    end
    fullScanState = "idle"
    printMessage(string.format("scan done, prices saved for %d items. Checking vendor flips...", saveLowestPrices(lowestPriceByItemId)))
    findVendorFlips(listingsByItemId)
  end
  processNextChunk()
end

local function handleReplicateListReady()
  if fullScanState ~= "waiting" then return end
  fullScanState = "processing"
  local rowCount = C_AuctionHouse.GetNumReplicateItems()
  processFullScan(0, rowCount - 1, {})
end

local function handleAuctionListUpdate()
  if not GetNumAuctionItems then return end
  local rowsOnPage, totalRows = GetNumAuctionItems("list")
  if fullScanState == "processing" then return end
  if fullScanState == "waiting" then
    if rowsOnPage < totalRows then return end
    fullScanState = "processing"
    processFullScan(1, rowsOnPage, {})
    return
  end
  local lowestPriceByItemId = {}
  for rowIndex = 1, rowsOnPage do
    recordLowestUnitPrice(lowestPriceByItemId, readListedAuction(rowIndex))
  end
  saveLowestPrices(lowestPriceByItemId)
end

local function startFullScan()
  if not isAuctionHouseOpen then
    printMessage("open the auction house first.")
    return
  end
  if fullScanState ~= "idle" then
    printMessage("a scan is already running.")
    return
  end
  if C_AuctionHouse and C_AuctionHouse.ReplicateItems then
    fullScanState = "waiting"
    C_AuctionHouse.ReplicateItems()
    printMessage("scanning the whole auction house, this can take a minute...")
    return
  end
  local _, canQueryAll = CanSendAuctionQuery()
  if not canQueryAll then
    printMessage("the server allows a full scan only every 15 minutes. Prices from pages you browse are still saved.")
    return
  end
  fullScanState = "waiting"
  QueryAuctionItems("", nil, nil, 0, nil, nil, true)
  printMessage("scanning the whole auction house, the game may freeze for a few seconds...")
end

local function isBagItemBound(bagIndex, slotIndex)
  if not (ItemLocation and C_Item and C_Item.IsBound) then return false end
  local didSucceed, isBound = pcall(C_Item.IsBound, ItemLocation:CreateFromBagAndSlot(bagIndex, slotIndex))
  return didSucceed and isBound or false
end

local function readBagItem(bagIndex, slotIndex)
  local containerInfo = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bagIndex, slotIndex)
  if type(containerInfo) == "table" then
    return containerInfo.hyperlink, containerInfo.stackCount, containerInfo.isBound
  end
  local readItemLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
  local itemLink = readItemLink and readItemLink(bagIndex, slotIndex)
  if not itemLink then return nil end
  local readItemInfo = GetContainerItemInfo or (C_Container and C_Container.GetContainerItemInfo)
  local _, stackCount = readItemInfo(bagIndex, slotIndex)
  return itemLink, tonumber(stackCount) or 1, isBagItemBound(bagIndex, slotIndex)
end

local function bagSlotCount(bagIndex)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bagIndex) or 0 end
  return GetContainerNumSlots(bagIndex) or 0
end

local function rememberBestConsumable(itemLink, bestSoFar)
  local itemInfo = itemLink and readFullItemInfo(itemLink)
  if not itemInfo or itemInfo.classId ~= CONSUMABLE_CLASS_ID then return end
  if (itemInfo.requiredLevel or 0) > UnitLevel("player") then return end
  local _, playerClass = UnitClass("player")
  local consumableKind = findConsumableKind(itemInfo, readUseText(itemLink), playerClass)
  if not consumableKind then return end
  local best = bestSoFar[consumableKind]
  if best and best.itemLevel >= (itemInfo.itemLevel or 0) then return end
  bestSoFar[consumableKind] = { itemLevel = itemInfo.itemLevel or 0 }
end

local function rebuildBestConsumables()
  local bestSoFar = {}
  for bagIndex = FIRST_BAG_INDEX, LAST_BAG_INDEX do
    for slotIndex = 1, bagSlotCount(bagIndex) do
      local itemLink = readBagItem(bagIndex, slotIndex)
      rememberBestConsumable(itemLink, bestSoFar)
    end
  end
  bestConsumableByKind = bestSoFar
end

local function judgeBagSlot(bagIndex, slotIndex, verdictsSoFar)
  local itemLink, stackCount, isBound = readBagItem(bagIndex, slotIndex)
  local itemId = itemIdFromLink(itemLink)
  if not itemId then return end
  local itemInfo = readFullItemInfo(itemLink)
  if itemInfo and findQuestReason(itemInfo) then return end
  local vendorPrice = readSellInfoOf(itemLink)
  if vendorPrice == 0 and isBound then return end
  local judgement = judgeItem(itemId, vendorPrice, isBound, stackCount or 1)
  judgement.itemLink = itemLink
  judgement.stackCount = stackCount or 1
  judgement.bagIndex = bagIndex
  judgement.slotIndex = slotIndex
  judgement.isKept = itemInfo ~= nil and findKeepOrEquipVerdict(itemId, itemInfo) ~= nil
  table.insert(verdictsSoFar[judgement.verdict], judgement)
end

local function judgeAllBagSlots()
  local verdictsByKind = { auction = {}, vendor = {}, unknown = {} }
  for bagIndex = FIRST_BAG_INDEX, LAST_BAG_INDEX do
    for slotIndex = 1, bagSlotCount(bagIndex) do
      judgeBagSlot(bagIndex, slotIndex, verdictsByKind)
    end
  end
  return verdictsByKind
end

local function stackValueOf(judgement)
  return math.max(judgement.vendorPrice, judgement.auctionProceeds or 0) * judgement.stackCount
end

local function isDropCandidate(judgement)
  if judgement.isKept then return false end
  return judgement.verdict ~= "unknown" or judgement.vendorPrice > 0
end

local function findLeastValuableStacks()
  local candidates = {}
  for _, judgements in pairs(judgeAllBagSlots()) do
    for _, judgement in ipairs(judgements) do
      if isDropCandidate(judgement) then table.insert(candidates, judgement) end
    end
  end
  table.sort(candidates, function(first, second) return stackValueOf(first) < stackValueOf(second) end)
  local leastValuable = {}
  for rank = 1, math.min(DROP_SUGGESTION_COUNT, #candidates) do leastValuable[rank] = candidates[rank] end
  return leastValuable
end

local function countFreeBagSlots()
  local freeSlotCount = 0
  for bagIndex = FIRST_BAG_INDEX, LAST_BAG_INDEX do
    local readFreeSlots = (C_Container and C_Container.GetContainerNumFreeSlots) or GetContainerNumFreeSlots
    local freeSlots, bagType = readFreeSlots(bagIndex)
    if (bagType or 0) == 0 then freeSlotCount = freeSlotCount + (freeSlots or 0) end
  end
  return freeSlotCount
end

local function slotKey(bagIndex, slotIndex)
  return bagIndex .. ":" .. slotIndex
end

local function findDropRankBySlot()
  local dropRankBySlot = {}
  if countFreeBagSlots() > LOW_BAG_SPACE_SLOTS then return dropRankBySlot end
  for rank, judgement in ipairs(findLeastValuableStacks()) do
    dropRankBySlot[slotKey(judgement.bagIndex, judgement.slotIndex)] = rank
  end
  return dropRankBySlot
end

local bagTagToggles = {}
local dropRankBySlot = {}
local isBagTagRefreshQueued = false

local function ensureSlotTag(itemButton)
  if itemButton.sellOrListTag then return itemButton.sellOrListTag end
  local border = itemButton:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  border:SetBlendMode("ADD")
  border:SetPoint("CENTER")
  local glowSize = (itemButton:GetWidth() or 37) * 1.8
  border:SetSize(glowSize, glowSize)
  local label = itemButton:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  label:SetPoint("TOPLEFT", 2, -2)
  itemButton.sellOrListTag = { border = border, label = label }
  return itemButton.sellOrListTag
end

local function hideSlotTag(itemButton)
  local slotTag = itemButton.sellOrListTag
  if not slotTag then return end
  slotTag.border:Hide()
  slotTag.label:Hide()
end

local function showSlotTag(itemButton, tagName, labelSuffix)
  local style = TAG_STYLES[tagName]
  local slotTag = ensureSlotTag(itemButton)
  slotTag.border:SetVertexColor(style.red, style.green, style.blue, 0.9)
  slotTag.label:SetText(style.label .. (labelSuffix or ""))
  slotTag.label:SetTextColor(style.red, style.green, style.blue)
  slotTag.border:Show()
  slotTag.label:Show()
end

local function bagAndSlotOf(itemButton)
  if itemButton.GetBagID then return itemButton:GetBagID(), itemButton:GetID() end
  return itemButton:GetParent():GetID(), itemButton:GetID()
end

local function refreshItemButton(itemButton)
  local bagIndex, slotIndex = bagAndSlotOf(itemButton)
  local dropRank = dropRankBySlot[slotKey(bagIndex, slotIndex)]
  if dropRank then
    showSlotTag(itemButton, "drop", " " .. dropRank)
    return
  end
  if not database.settings.showBagTags then
    hideSlotTag(itemButton)
    return
  end
  local itemLink, stackCount, isBound = readBagItem(bagIndex, slotIndex)
  local classification = itemLink and classifyItem(itemLink, isBound, stackCount)
  if not classification then
    hideSlotTag(itemButton)
    return
  end
  showSlotTag(itemButton, classification.tag)
end

local function forEachItemButton(containerFrame, visit)
  if containerFrame.EnumerateValidItems then
    for _, itemButton in containerFrame:EnumerateValidItems() do visit(itemButton) end
    return
  end
  local frameName = containerFrame:GetName()
  for slotNumber = 1, containerFrame.size or MAX_CONTAINER_ITEMS or 36 do
    local itemButton = _G[frameName .. "Item" .. slotNumber]
    if itemButton and itemButton:IsShown() then visit(itemButton) end
  end
end

local function listContainerFrames()
  local containerFrames = {}
  for frameNumber = 1, MAX_CONTAINER_FRAMES do
    local containerFrame = _G["ContainerFrame" .. frameNumber]
    if containerFrame then table.insert(containerFrames, containerFrame) end
  end
  if ContainerFrameCombinedBags then table.insert(containerFrames, ContainerFrameCombinedBags) end
  return containerFrames
end

local function refreshBagTags()
  if not database then return end
  rebuildBestConsumables()
  dropRankBySlot = findDropRankBySlot()
  for _, containerFrame in ipairs(listContainerFrames()) do
    if containerFrame:IsShown() then forEachItemButton(containerFrame, refreshItemButton) end
  end
end

local function queueBagTagRefresh()
  if isBagTagRefreshQueued then return end
  isBagTagRefreshQueued = true
  C_Timer.After(0.1, function()
    isBagTagRefreshQueued = false
    runSafely(refreshBagTags)
  end)
end

local function printBagTagLegend()
  printMessage(string.format("bag tags on: %sQUEST%s needed for a quest. %sEQUIP%s upgrade you can wear now. %sUSE%s buffs worth using. %sKEEP%s tools, your best food, bandage and potion, upgrades for a later level. %sAH%s list it. %sSELL%s vendor it. %sJUNK%s gray. %sDROP 1-3%s cheapest stacks to destroy when your bags are nearly full. No tag: no price yet.",
    COLOR_QUEST, COLOR_RESET, COLOR_EQUIP, COLOR_RESET, COLOR_USE, COLOR_RESET, COLOR_KEEP, COLOR_RESET, COLOR_AUCTION, COLOR_RESET, COLOR_VENDOR, COLOR_RESET, COLOR_MUTED, COLOR_RESET, COLOR_DROP, COLOR_RESET))
end

local function setBagTagsShown(shouldShow)
  database.settings.showBagTags = shouldShow
  for _, toggle in ipairs(bagTagToggles) do toggle:SetChecked(shouldShow) end
  queueBagTagRefresh()
  if shouldShow then printBagTagLegend() end
end

local function createBagTagToggle(parentFrame)
  local toggle = CreateFrame("CheckButton", nil, parentFrame, "UICheckButtonTemplate")
  toggle:SetSize(26, 26)
  toggle:SetPoint("BOTTOMRIGHT", parentFrame, "BOTTOMLEFT", 2, 4)
  local label = toggle.Text or toggle.text or toggle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:ClearAllPoints()
  label:SetPoint("RIGHT", toggle, "LEFT", 0, 1)
  label:SetText("Sell tags")
  toggle:SetChecked(database.settings.showBagTags)
  toggle:SetScript("OnClick", function(clickedToggle) setBagTagsShown(clickedToggle:GetChecked() and true or false) end)
  table.insert(bagTagToggles, toggle)
end

local function installBagTags()
  for _, toggleParent in ipairs({ ContainerFrame1, ContainerFrameCombinedBags }) do
    createBagTagToggle(toggleParent)
  end
  for _, containerFrame in ipairs(listContainerFrames()) do
    containerFrame:HookScript("OnShow", queueBagTagRefresh)
  end
  if ContainerFrame_Update then hooksecurefunc("ContainerFrame_Update", queueBagTagRefresh) end
end

local function reportBags()
  local verdictsByKind = judgeAllBagSlots()

  table.sort(verdictsByKind.auction, function(first, second)
    return first.extraProfit * first.stackCount > second.extraProfit * second.stackCount
  end)
  local auctionTotal = 0
  for _, judgement in ipairs(verdictsByKind.auction) do
    local stackProceeds = judgement.auctionProceeds * judgement.stackCount
    auctionTotal = auctionTotal + stackProceeds
    printMessage(string.format("%sList%s %s x%d: about %s on the AH vs %s at a vendor", COLOR_AUCTION, COLOR_RESET,
      judgement.itemLink, judgement.stackCount, formatMoney(stackProceeds), formatMoney(judgement.vendorPrice * judgement.stackCount)))
  end
  local vendorTotal = 0
  for _, judgement in ipairs(verdictsByKind.vendor) do
    vendorTotal = vendorTotal + judgement.vendorPrice * judgement.stackCount
  end
  printMessage(string.format("%d stacks to list (about %s after the AH cut), %d to vendor (%s), %d with no AH price.",
    #verdictsByKind.auction, formatMoney(auctionTotal), #verdictsByKind.vendor, formatMoney(vendorTotal), #verdictsByKind.unknown))
end

local function countBagItemsWorthListing()
  return #judgeAllBagSlots().auction
end

local function describeValueSource(judgement)
  if (judgement.auctionProceeds or 0) > judgement.vendorPrice then return "AH" end
  return "vendor"
end

local function reportDropSuggestions()
  local leastValuable = findLeastValuableStacks()
  if #leastValuable == 0 then
    printMessage("nothing in your bags has a known price to compare.")
    return
  end
  printMessage(string.format("%d bag slots free. Cheapest stacks to destroy (tagged %sDROP 1-3%s in your bags):", countFreeBagSlots(), COLOR_DROP, COLOR_RESET))
  for rank, judgement in ipairs(leastValuable) do
    printMessage(string.format("%d. %s x%d: worth %s (%s)", rank, judgement.itemLink, judgement.stackCount,
      formatMoney(stackValueOf(judgement)), describeValueSource(judgement)))
  end
end

local function isBagsFullError(...)
  local errorMessage = select(select("#", ...), ...)
  return ERR_INV_FULL ~= nil and errorMessage == ERR_INV_FULL
end

local function remindAboutBagSpace()
  if time() - lastBagsFullReminderAt < BAGS_FULL_REMINDER_COOLDOWN_SECONDS then return end
  lastBagsFullReminderAt = time()
  reportDropSuggestions()
end

local function remindWhenBagsFull(...)
  if not isBagsFullError(...) then return end
  remindAboutBagSpace()
end

local wereBagsLow = false

local function remindWhenBagsLow()
  local areBagsLow = countFreeBagSlots() <= LOW_BAG_SPACE_SLOTS
  local didJustGetLow = areBagsLow and not wereBagsLow
  wereBagsLow = areBagsLow
  if didJustGetLow then remindAboutBagSpace() end
end

local function printStatus()
  local settings = database.settings
  local savedPriceCount = 0
  for _ in pairs(database.prices) do savedPriceCount = savedPriceCount + 1 end
  local priceSources = {}
  if TSM_API then table.insert(priceSources, "TSM") end
  if Auctionator and Auctionator.API then table.insert(priceSources, "Auctionator") end
  table.insert(priceSources, string.format("own scans (%d items)", savedPriceCount))
  printMessage(string.format("list on the AH when it beats the vendor by at least %s and %d%%. Deposit assumed %d%% of vendor price. Prices from: %s.",
    formatMoney(settings.minProfitCopper), settings.minProfitPercent, settings.depositPercent, table.concat(priceSources, ", ")))
  printMessage("vendor flips need at least " .. formatMoney(settings.minFlipProfitCopper) .. " profit per auction.")
end

local function printHelp()
  printMessage("/sol scan: scan the whole auction house (AH must be open)")
  printMessage("/sol flips: auctions you can buy and sell straight to a vendor at a profit (found by /sol scan)")
  printMessage("/sol flipmin <silver>: minimum vendor-flip profit per auction (now " .. formatMoney(database.settings.minFlipProfitCopper) .. ")")
  printMessage("/sol bags: list what in your bags to sell where")
  printMessage("/sol drop: your 3 cheapest stacks to destroy for bag space (never quest items, tools, useful consumables or upgrades); shown automatically when bags are nearly full")
  printMessage("/sol keep, /sol sell or /sol auto, then shift-click an item: always keep it, never keep it, or let the addon decide")
  printMessage("/sol tags: tag every bag slot QUEST, EQUIP, USE, KEEP, AH, SELL or JUNK (same as the Sell tags box by your backpack)")
  printMessage("/sol min <gold>: minimum extra profit per stack to bother listing (now " .. formatMoney(database.settings.minProfitCopper) .. ")")
  printMessage("/sol percent <number>: minimum % over vendor price (now " .. database.settings.minProfitPercent .. "%)")
  printMessage("/sol deposit <number>: AH deposit as % of vendor price (now " .. database.settings.depositPercent .. "%)")
  printMessage("/sol status: show settings and price sources")
end

local function updateNumberSetting(settingName, rawValue, multiplier)
  local parsedNumber = tonumber(rawValue)
  if not parsedNumber or parsedNumber < 0 then
    printMessage("that needs a number, like /sol min 0.5")
    return
  end
  database.settings[settingName] = parsedNumber * multiplier
  printStatus()
end

local function setItemOverride(itemLink, override)
  local itemId = itemIdFromLink(itemLink)
  if not itemId then
    printMessage("shift-click an item after the command, like /sol sell [item]")
    return
  end
  database.overrides[itemId] = override
  queueBagTagRefresh()
  printMessage(itemLink .. ": " .. (override and ("always " .. override) or "addon decides"))
end

local SLASH_COMMANDS = {
  keep = function(itemLink) setItemOverride(itemLink, "keep") end,
  sell = function(itemLink) setItemOverride(itemLink, "sell") end,
  auto = function(itemLink) setItemOverride(itemLink, nil) end,
  scan = startFullScan,
  flips = reportFlips,
  flipmin = function(rawValue) updateNumberSetting("minFlipProfitCopper", rawValue, 100) end,
  bags = reportBags,
  drop = reportDropSuggestions,
  tags = function() setBagTagsShown(not database.settings.showBagTags) end,
  status = printStatus,
  min = function(rawValue) updateNumberSetting("minProfitCopper", rawValue, 10000) end,
  percent = function(rawValue) updateNumberSetting("minProfitPercent", rawValue, 1) end,
  deposit = function(rawValue) updateNumberSetting("depositPercent", rawValue, 1) end,
}

SLASH_SELLORLIST1 = "/sol"
SLASH_SELLORLIST2 = "/sellorlist"
SlashCmdList.SELLORLIST = function(input)
  local commandName, argument = strtrim(input or ""):match("^(%S*)%s*(.-)$")
  local command = SLASH_COMMANDS[(commandName or ""):lower()]
  if not command then
    printHelp()
    return
  end
  hasReportedError = false
  runSafely(command, argument)
end

local EVENT_HANDLERS = {
  ADDON_LOADED = function(loadedAddonName)
    if loadedAddonName ~= ADDON_NAME then return end
    loadDatabase()
    hookTooltips()
    installBagTags()
  end,
  BAG_UPDATE_DELAYED = function()
    queueBagTagRefresh()
    remindWhenBagsLow()
  end,
  GET_ITEM_INFO_RECEIVED = queueBagTagRefresh,
  PLAYER_EQUIPMENT_CHANGED = queueBagTagRefresh,
  PLAYER_LEVEL_UP = queueBagTagRefresh,
  QUEST_LOG_UPDATE = function()
    rebuildActiveQuestItemNames()
    queueBagTagRefresh()
  end,
  AUCTION_HOUSE_SHOW = function() isAuctionHouseOpen = true end,
  AUCTION_HOUSE_CLOSED = function()
    isAuctionHouseOpen = false
    fullScanState = "idle"
  end,
  AUCTION_ITEM_LIST_UPDATE = handleAuctionListUpdate,
  REPLICATE_ITEM_LIST_UPDATE = handleReplicateListReady,
  MERCHANT_SHOW = function()
    local itemsWorthListing = countBagItemsWorthListing()
    if itemsWorthListing == 0 then return end
    printMessage(string.format("%d stacks in your bags are worth more on the AH. Type /sol bags to see them.", itemsWorthListing))
  end,
  UI_ERROR_MESSAGE = remindWhenBagsFull,
}

local eventFrame = CreateFrame("Frame")
for eventName in pairs(EVENT_HANDLERS) do
  pcall(eventFrame.RegisterEvent, eventFrame, eventName)
end
eventFrame:SetScript("OnEvent", function(_, eventName, ...) runSafely(EVENT_HANDLERS[eventName], ...) end)
