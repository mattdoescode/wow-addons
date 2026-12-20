local ADDON_NAME = ...

local EQUIPMENT_SLOT_NAMES = {
  [0] = "Ammo", "Head", "Neck", "Shoulder", "Shirt", "Chest", "Waist", "Legs", "Feet", "Wrist",
  "Hands", "Finger 1", "Finger 2", "Trinket 1", "Trinket 2", "Back", "Main Hand", "Off Hand", "Ranged", "Tabard",
}
local RESISTANCE_NAMES = { "Holy", "Fire", "Nature", "Frost", "Shadow", "Arcane" }
local PRIMARY_STAT_NAMES = { "strength", "agility", "stamina", "intellect", "spirit" }
local FIRST_BAG_INDEX = 0
local INVENTORY_CONSTANTS = Constants and Constants.InventoryConstants or {}
local LAST_BAG_INDEX = (NUM_BAG_SLOTS or 4) + (INVENTORY_CONSTANTS.NumReagentBagSlots or 0)
local BANK_CONTAINER_INDEX = BANK_CONTAINER or -1
local BANK_BAG_COUNT = INVENTORY_CONSTANTS.NumCharacterBankSlots or NUM_BANKBAGSLOTS or 6
local SNAPSHOT_DELAY_SECONDS = 1

local isBankOpen = false
local isRequestingTimePlayed = false
local timePlayed
local isWaitingForItemData = false

local function readItemInfo(itemReference)
  local getItemInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not getItemInfo then return nil end
  return getItemInfo(itemReference)
end

local function requestItemData(itemId)
  if not (C_Item and C_Item.RequestLoadItemDataByID) then return end
  pcall(C_Item.RequestLoadItemDataByID, itemId)
end

local function marketValueOf(itemId)
  if not (TSM_API and TSM_API.GetCustomPriceValue) then return nil end
  local didSucceed, priceInCopper = pcall(TSM_API.GetCustomPriceValue, "dbmarket", "i:" .. itemId)
  if not didSucceed or not priceInCopper or priceInCopper <= 0 then return nil end
  return priceInCopper
end

local function verdictFor(itemId, vendorPrice, isBound, stackCount)
  if not (SellOrList and SellOrList.JudgeItem) then return nil end
  local didSucceed, judgement = pcall(SellOrList.JudgeItem, itemId, vendorPrice, isBound, stackCount)
  if not didSucceed or not judgement then return nil end
  return judgement.verdict
end

local function describeItem(itemLink, stackCount, isBound)
  local itemId = tonumber(itemLink:match("item:(%d+)"))
  local itemName, _, itemQuality, itemLevel, requiredLevel, itemType, itemSubType, _, _, iconFileId, vendorPrice = readItemInfo(itemLink)
  if not itemName then
    isWaitingForItemData = true
    requestItemData(itemId)
  end
  return {
    id = itemId,
    name = itemName or itemLink:match("%[(.-)%]"),
    link = itemLink,
    count = stackCount or 1,
    quality = itemQuality,
    itemLevel = itemLevel,
    requiredLevel = requiredLevel,
    type = itemType,
    subType = itemSubType,
    icon = iconFileId,
    isBound = isBound and true or false,
    vendorPriceInCopper = vendorPrice or 0,
    marketValueInCopper = itemId and marketValueOf(itemId) or nil,
    verdict = itemId and verdictFor(itemId, vendorPrice or 0, isBound, stackCount or 1) or nil,
  }
end

local function containerSlotCount(bagIndex)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bagIndex) or 0 end
  if GetContainerNumSlots then return GetContainerNumSlots(bagIndex) or 0 end
  return 0
end

local function readContainerSlot(bagIndex, slotIndex)
  local containerInfo = C_Container and C_Container.GetContainerItemInfo and C_Container.GetContainerItemInfo(bagIndex, slotIndex)
  if type(containerInfo) == "table" then
    return containerInfo.hyperlink, containerInfo.stackCount, containerInfo.isBound
  end
  local readItemLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
  local itemLink = readItemLink and readItemLink(bagIndex, slotIndex)
  if not itemLink then return nil end
  local readSlotInfo = GetContainerItemInfo or (C_Container and C_Container.GetContainerItemInfo)
  local _, stackCount = readSlotInfo(bagIndex, slotIndex)
  return itemLink, tonumber(stackCount) or 1, false
end

local function describeEquippedBag(bagIndex, container)
  if bagIndex <= 0 then return end
  local containerToInventorySlot = (C_Container and C_Container.ContainerIDToInventoryID) or ContainerIDToInventoryID
  if not containerToInventorySlot then return end
  local bagLink = GetInventoryItemLink("player", containerToInventorySlot(bagIndex))
  if not bagLink then return end
  local bagName, _, bagQuality = readItemInfo(bagLink)
  container.id = tonumber(bagLink:match("item:(%d+)"))
  container.name = bagName or bagLink:match("%[(.-)%]")
  container.quality = bagQuality
end

local scanningTooltip

local function readTooltipLines(bagIndex, slotIndex)
  scanningTooltip = scanningTooltip or CreateFrame("GameTooltip", "InventoryReporterScanTooltip", nil, "GameTooltipTemplate")
  scanningTooltip:SetOwner(WorldFrame, "ANCHOR_NONE")
  scanningTooltip:ClearLines()
  local didSucceed = pcall(scanningTooltip.SetBagItem, scanningTooltip, bagIndex, slotIndex)
  if not didSucceed then
    scanningTooltip:Hide()
    return nil
  end
  local lines = {}
  for lineIndex = 2, scanningTooltip:NumLines() do
    local leftLine = _G["InventoryReporterScanTooltipTextLeft" .. lineIndex]
    local leftText = leftLine and leftLine:GetText()
    if leftText and leftText ~= "" then table.insert(lines, leftText) end
  end
  scanningTooltip:Hide()
  return lines
end

local function collectContainer(bagIndex)
  local slotCount = containerSlotCount(bagIndex)
  if slotCount == 0 then return nil end
  local container = { index = bagIndex, slots = slotCount, items = {} }
  pcall(describeEquippedBag, bagIndex, container)
  for slotIndex = 1, slotCount do
    local itemLink, stackCount, isBound = readContainerSlot(bagIndex, slotIndex)
    if itemLink then
      local item = describeItem(itemLink, stackCount, isBound)
      item.slot = slotIndex
      item.tooltipLines = readTooltipLines(bagIndex, slotIndex)
      table.insert(container.items, item)
    end
  end
  container.freeSlots = slotCount - #container.items
  return container
end

local function collectContainers(bagIndexes)
  local containers = {}
  for _, bagIndex in ipairs(bagIndexes) do
    local container = collectContainer(bagIndex)
    if container then table.insert(containers, container) end
  end
  return containers
end

local function bagIndexes()
  local indexes = {}
  for bagIndex = FIRST_BAG_INDEX, LAST_BAG_INDEX do table.insert(indexes, bagIndex) end
  return indexes
end

local function bankIndexes()
  local indexes = { BANK_CONTAINER_INDEX }
  for bankBagOffset = 1, BANK_BAG_COUNT do table.insert(indexes, LAST_BAG_INDEX + bankBagOffset) end
  return indexes
end

local function readPlayerNames()
  local firstName, surname = UnitName("player")
  firstName = firstName or "Unknown"
  if type(surname) ~= "string" or surname == "" then return firstName, firstName end
  return firstName .. " " .. surname, firstName
end

local function collectIdentity()
  local fullName, firstName = readPlayerNames()
  local guildName, guildRank = GetGuildInfo("player")
  local localizedClass, classFile = UnitClass("player")
  local realmName = GetRealmName()
  return {
    name = fullName,
    firstName = firstName,
    realm = (realmName and realmName ~= "") and realmName or "Forever",
    race = UnitRace("player"),
    class = localizedClass,
    classFile = classFile,
    faction = UnitFactionGroup("player"),
    sex = ({ "Unknown", "Male", "Female" })[UnitSex("player") or 1],
    guild = guildName,
    guildRank = guildRank,
    level = UnitLevel("player"),
    xp = UnitXP("player"),
    xpMax = UnitXPMax("player"),
    restedXp = GetXPExhaustion and GetXPExhaustion() or 0,
  }
end

local function collectStats()
  local _, powerType = UnitPowerType("player")
  local stats = {
    health = UnitHealth("player"),
    healthMax = UnitHealthMax("player"),
    powerType = powerType,
    power = UnitPower("player"),
    powerMax = UnitPowerMax("player"),
    resistances = {},
  }
  for statIndex, statName in ipairs(PRIMARY_STAT_NAMES) do
    local _, effectiveValue = UnitStat("player", statIndex)
    stats[statName] = effectiveValue
  end
  local _, effectiveArmor = UnitArmor("player")
  stats.armor = effectiveArmor
  local baseAttackPower, attackPowerBonus, attackPowerPenalty = UnitAttackPower("player")
  stats.attackPower = (baseAttackPower or 0) + (attackPowerBonus or 0) + (attackPowerPenalty or 0)
  if UnitRangedAttackPower then
    local baseRangedPower, rangedBonus, rangedPenalty = UnitRangedAttackPower("player")
    stats.rangedAttackPower = (baseRangedPower or 0) + (rangedBonus or 0) + (rangedPenalty or 0)
  end
  stats.critChance = GetCritChance and GetCritChance() or nil
  stats.rangedCritChance = GetRangedCritChance and GetRangedCritChance() or nil
  stats.spellCritChance = GetSpellCritChance and GetSpellCritChance(2) or nil
  stats.dodgeChance = GetDodgeChance and GetDodgeChance() or nil
  stats.parryChance = GetParryChance and GetParryChance() or nil
  stats.blockChance = GetBlockChance and GetBlockChance() or nil
  for resistanceIndex, resistanceName in ipairs(RESISTANCE_NAMES) do
    local _, totalResistance = UnitResistance("player", resistanceIndex)
    stats.resistances[resistanceName] = totalResistance
  end
  return stats
end

local function readTalentTab(tabIndex)
  local tabInfo = { GetTalentTabInfo(tabIndex) }
  local hasLeadingId = type(tabInfo[1]) == "number"
  local talentTab = {
    name = hasLeadingId and tabInfo[2] or tabInfo[1],
    pointsSpent = hasLeadingId and tabInfo[5] or tabInfo[3],
    talents = {},
  }
  for talentIndex = 1, GetNumTalents(tabIndex) do
    local talentName, _, tier, column, rank, maxRank = GetTalentInfo(tabIndex, talentIndex)
    if talentName then
      table.insert(talentTab.talents, { name = talentName, rank = rank, maxRank = maxRank, tier = tier, column = column })
    end
  end
  return talentTab
end

local function requireGlobalApis(sectionLabel, apiNames)
  local missingApiNames = {}
  for _, apiName in ipairs(apiNames) do
    if not _G[apiName] then table.insert(missingApiNames, apiName) end
  end
  if #missingApiNames > 0 then error(sectionLabel .. " API missing: " .. table.concat(missingApiNames, ", "), 0) end
end

local function listTalentRelatedGlobals()
  local talentGlobalNames = {}
  for globalName, globalValue in pairs(_G) do
    local isApi = type(globalValue) == "function" or (type(globalValue) == "table" and globalName:match("^C_"))
    if isApi and (globalName:find("Talent") or globalName:find("Trait")) then
      table.insert(talentGlobalNames, globalName)
    end
  end
  table.sort(talentGlobalNames)
  return table.concat(talentGlobalNames, ", ", 1, math.min(#talentGlobalNames, 40))
end

local function spellNameFor(spellId)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellId) end
  if GetSpellInfo then return (GetSpellInfo(spellId)) end
  return nil
end

local function readPurchasedTrait(configId, treeNodeId)
  local nodeInfo = C_Traits.GetNodeInfo(configId, treeNodeId)
  local activeEntry = nodeInfo and nodeInfo.activeEntry
  if not activeEntry or (activeEntry.rank or 0) <= 0 then return nil end
  local entryInfo = C_Traits.GetEntryInfo(configId, activeEntry.entryID)
  local definitionInfo = entryInfo and C_Traits.GetDefinitionInfo(entryInfo.definitionID)
  if not definitionInfo then return nil end
  local spellId = definitionInfo.overriddenSpellID or definitionInfo.spellID
  return {
    name = definitionInfo.overrideName or (spellId and spellNameFor(spellId)) or ("Talent " .. tostring(treeNodeId)),
    spellId = spellId,
    rank = activeEntry.rank,
    maxRank = nodeInfo.maxRanks or activeEntry.rank,
  }
end

local function collectTraitTalents()
  local configId = C_ClassTalents.GetActiveConfigID()
  if not configId then error("no active talent config yet", 0) end
  local configInfo = C_Traits.GetConfigInfo(configId)
  local talentTabs = {}
  for _, treeId in ipairs(configInfo and configInfo.treeIDs or {}) do
    local talentTab = { name = configInfo.name or "Talents", pointsSpent = 0, talents = {} }
    for _, treeNodeId in ipairs(C_Traits.GetTreeNodes(treeId) or {}) do
      local purchasedTrait = readPurchasedTrait(configId, treeNodeId)
      if purchasedTrait then
        table.insert(talentTab.talents, purchasedTrait)
        talentTab.pointsSpent = talentTab.pointsSpent + purchasedTrait.rank
      end
    end
    table.insert(talentTabs, talentTab)
  end
  return talentTabs
end

local function collectTalents()
  if C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits and C_Traits.GetConfigInfo then return collectTraitTalents() end
  if not GetNumTalentTabs then error("talent API missing; available: " .. listTalentRelatedGlobals(), 0) end
  requireGlobalApis("talent", { "GetNumTalentTabs", "GetTalentTabInfo", "GetNumTalents", "GetTalentInfo" })
  local talentTabs = {}
  for tabIndex = 1, GetNumTalentTabs() do table.insert(talentTabs, readTalentTab(tabIndex)) end
  return talentTabs
end

local function readModernSpellbookItem(slotIndex, spellbookTabName)
  local itemInfo = C_SpellBook.GetSpellBookItemInfo(slotIndex, Enum.SpellBookSpellBank.Player)
  if not itemInfo or not itemInfo.name then return nil end
  local spellItemTypes = Enum.SpellBookItemType or {}
  local isSpell = itemInfo.itemType == spellItemTypes.Spell
  local isFutureSpell = itemInfo.itemType == spellItemTypes.FutureSpell
  if not isSpell and not isFutureSpell then return nil end
  return {
    name = itemInfo.name,
    rank = itemInfo.subName ~= "" and itemInfo.subName or nil,
    spellId = itemInfo.spellID or itemInfo.actionID,
    isPassive = itemInfo.isPassive and true or false,
    isKnown = isSpell,
    tab = spellbookTabName,
  }
end

local function collectModernSpellbook()
  local spells = {}
  for skillLineIndex = 1, C_SpellBook.GetNumSpellBookSkillLines() do
    local skillLine = C_SpellBook.GetSpellBookSkillLineInfo(skillLineIndex)
    local firstSlot = (skillLine and skillLine.itemIndexOffset or 0) + 1
    local lastSlot = (skillLine and skillLine.itemIndexOffset or 0) + (skillLine and skillLine.numSpellBookItems or 0)
    for slotIndex = firstSlot, lastSlot do
      local spell = readModernSpellbookItem(slotIndex, skillLine.name)
      if spell then table.insert(spells, spell) end
    end
  end
  return spells
end

local function collectLegacySpellbook()
  requireGlobalApis("spellbook", { "GetNumSpellTabs", "GetSpellTabInfo", "GetSpellBookItemName", "GetSpellBookItemInfo" })
  local spells = {}
  for tabIndex = 1, GetNumSpellTabs() do
    local tabName, _, slotOffset, slotCount = GetSpellTabInfo(tabIndex)
    for slotIndex = slotOffset + 1, slotOffset + slotCount do
      local spellName, rankText = GetSpellBookItemName(slotIndex, "spell")
      local slotType, spellId = GetSpellBookItemInfo(slotIndex, "spell")
      if spellName and (slotType == "SPELL" or slotType == "FUTURESPELL") then
        table.insert(spells, { name = spellName, rank = rankText ~= "" and rankText or nil, spellId = spellId, isKnown = slotType == "SPELL", tab = tabName })
      end
    end
  end
  return spells
end

local function collectSpellbook()
  if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookItemInfo and Enum and Enum.SpellBookSpellBank then
    return collectModernSpellbook()
  end
  return collectLegacySpellbook()
end

local lastTrainerVisit

local function collectTrainerServices()
  requireGlobalApis("trainer", { "GetNumTrainerServices", "GetTrainerServiceInfo" })
  local services = {}
  for serviceIndex = 1, GetNumTrainerServices() do
    local serviceName, secondValue, thirdValue = GetTrainerServiceInfo(serviceIndex)
    local isStatusSecond = type(thirdValue) ~= "string"
    local status = isStatusSecond and secondValue or thirdValue
    local rankText = isStatusSecond and nil or secondValue
    if serviceName and status ~= "header" then
      local requiredSkillName, requiredSkillRank = nil, nil
      if GetTrainerServiceSkillReq then requiredSkillName, requiredSkillRank = GetTrainerServiceSkillReq(serviceIndex) end
      table.insert(services, {
        name = serviceName,
        rank = type(rankText) == "string" and rankText ~= "" and rankText or nil,
        status = status,
        levelRequired = GetTrainerServiceLevelReq and GetTrainerServiceLevelReq(serviceIndex) or nil,
        requiredSkillName = requiredSkillName,
        requiredSkillRank = requiredSkillRank,
        costInCopper = GetTrainerServiceCost and (GetTrainerServiceCost(serviceIndex)) or nil,
      })
    end
  end
  return {
    trainerName = UnitName("npc"),
    savedAt = date("%Y-%m-%d %H:%M:%S"),
    services = services,
  }
end

local function rememberTrainerVisit()
  local didSucceed, trainerVisit = pcall(collectTrainerServices)
  if didSucceed then lastTrainerVisit = trainerVisit end
end

local RECIPE_DIFFICULTY_NAMES = { [0] = "orange", [1] = "yellow", [2] = "green", [3] = "gray" }
local recipesByProfession = {}

local function collectOpenProfession()
  local professionInfo = C_TradeSkillUI.GetBaseProfessionInfo()
  local professionName = professionInfo and professionInfo.professionName
  if not professionName or professionName == "" then return nil end
  local recipeIds = C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetAllRecipeIDs() or C_TradeSkillUI.GetFilteredRecipeIDs()
  local recipes = {}
  for _, recipeId in ipairs(recipeIds or {}) do
    local recipeInfo = C_TradeSkillUI.GetRecipeInfo(recipeId)
    if recipeInfo and recipeInfo.name then
      table.insert(recipes, {
        name = recipeInfo.name,
        recipeId = recipeId,
        isLearned = recipeInfo.learned ~= false,
        difficulty = RECIPE_DIFFICULTY_NAMES[recipeInfo.relativeDifficulty],
        craftableCount = recipeInfo.numAvailable,
      })
    end
  end
  if #recipes == 0 then return nil end
  table.sort(recipes, function(first, second) return first.name < second.name end)
  return {
    professionName = professionName,
    parentProfessionName = professionInfo.parentProfessionName,
    skillLevel = professionInfo.skillLevel,
    maxSkillLevel = professionInfo.maxSkillLevel,
    savedAt = date("%Y-%m-%d %H:%M:%S"),
    recipes = recipes,
  }
end

local function rememberOpenProfession()
  if not (C_TradeSkillUI and C_TradeSkillUI.GetBaseProfessionInfo and C_TradeSkillUI.GetRecipeInfo) then return end
  local didSucceed, profession = pcall(collectOpenProfession)
  if not didSucceed or not profession then return end
  recipesByProfession[profession.professionName] = profession
end

local function mergeProfessionRecipes(previousRecipesByProfession)
  local merged = {}
  for professionName, profession in pairs(type(previousRecipesByProfession) == "table" and previousRecipesByProfession or {}) do
    merged[professionName] = profession
  end
  for professionName, profession in pairs(recipesByProfession) do
    merged[professionName] = profession
  end
  return merged
end

local TRACKED_PROFESSION_SPELL_IDS = {
  basicCampfire = 818, basicCampfireForever = 279981, findMinerals = 2580, findHerbs = 2383,
  smeltCopper = 2657, smeltTin = 3304, smeltBronze = 2659, smeltSilver = 2658, smeltIron = 3307,
  coarseBlastingPowder = 3929, coarseDynamite = 3931, silverContact = 3973, bronzeTube = 3938, smallBronzeBomb = 3941, flyingTigerGoggles = 3934,
  heavyLinenBandage = 3276, woolBandage = 3277, heavyWoolBandage = 3278,
}

local function isSpellKnownById(spellId)
  if C_SpellBook and C_SpellBook.IsSpellKnown then return C_SpellBook.IsSpellKnown(spellId) end
  return IsPlayerSpell(spellId)
end

local function readSpellName(spellId)
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellId) end
  return (GetSpellInfo(spellId))
end

local function collectProfessionSpells()
  local professionSpells = {}
  for _, spellId in pairs(TRACKED_PROFESSION_SPELL_IDS) do
    table.insert(professionSpells, { spellId = spellId, name = readSpellName(spellId), isKnown = isSpellKnownById(spellId) == true })
  end
  table.sort(professionSpells, function(first, second) return first.spellId < second.spellId end)
  return professionSpells
end

local ACTION_SLOT_COUNT = 120

local function describeAction(actionType, actionId)
  if actionType == "spell" then return readSpellName(actionId) end
  if actionType == "item" then return C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(actionId) or nil end
  if actionType == "macro" then return GetMacroInfo and (GetMacroInfo(actionId)) or nil end
  return nil
end

local function collectActionBars()
  local actions = {}
  for actionSlot = 1, ACTION_SLOT_COUNT do
    local actionType, actionId = GetActionInfo(actionSlot)
    if actionType then
      table.insert(actions, { slot = actionSlot, actionType = actionType, actionId = actionId, name = describeAction(actionType, actionId) })
    end
  end
  return actions
end

local function collectLoadedAddons()
  local readAddonInfo = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
  local isAddonLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  local countAddons = (C_AddOns and C_AddOns.GetNumAddOns) or GetNumAddOns
  local addons = {}
  for addonIndex = 1, countAddons() do
    local addonName = readAddonInfo(addonIndex)
    table.insert(addons, { name = addonName, isLoaded = isAddonLoaded(addonIndex) == true })
  end
  return addons
end

local function collectModernSkills()
  local skills = {}
  for skillIndex = 1, C_SkillInfo.GetNumSkillLines() do
    local skillLine = C_SkillInfo.GetSkillLineInfo(skillIndex)
    if skillLine and skillLine.name then
      local skill = {}
      for fieldName, fieldValue in pairs(skillLine) do
        if type(fieldValue) ~= "table" then skill[fieldName] = fieldValue end
      end
      skill.isHeader = skill.isHeader and true or false
      table.insert(skills, skill)
    end
  end
  return skills
end

local function collectSkills()
  if C_SkillInfo and C_SkillInfo.GetNumSkillLines and C_SkillInfo.GetSkillLineInfo then return collectModernSkills() end
  requireGlobalApis("skill", { "GetNumSkillLines", "GetSkillLineInfo" })
  local skills = {}
  for skillIndex = 1, GetNumSkillLines() do
    local skillName, isHeader, _, skillRank, _, skillModifier, skillMaxRank = GetSkillLineInfo(skillIndex)
    if skillName then
      table.insert(skills, { name = skillName, isHeader = isHeader and true or false, rank = (skillRank or 0) + (skillModifier or 0), maxRank = skillMaxRank })
    end
  end
  return skills
end

local function standingLabelFor(standingId)
  return _G["FACTION_STANDING_LABEL" .. tostring(standingId)] or tostring(standingId)
end

local function collectModernReputations()
  local reputations = {}
  for factionIndex = 1, C_Reputation.GetNumFactions() do
    local factionData = C_Reputation.GetFactionDataByIndex(factionIndex)
    if factionData and factionData.name then
      table.insert(reputations, {
        name = factionData.name,
        isHeader = factionData.isHeader and true or false,
        standingLabel = standingLabelFor(factionData.reaction),
        value = factionData.currentStanding,
        min = factionData.currentReactionThreshold,
        max = factionData.nextReactionThreshold,
      })
    end
  end
  return reputations
end

local function collectReputations()
  if C_Reputation and C_Reputation.GetNumFactions and C_Reputation.GetFactionDataByIndex then return collectModernReputations() end
  local reputations = {}
  if not (GetNumFactions and GetFactionInfo) then return reputations end
  for factionIndex = 1, GetNumFactions() do
    local factionName, _, standingId, barMin, barMax, barValue, _, _, isHeader = GetFactionInfo(factionIndex)
    if factionName then
      table.insert(reputations, {
        name = factionName,
        isHeader = isHeader and true or false,
        standingLabel = standingLabelFor(standingId),
        value = barValue,
        min = barMin,
        max = barMax,
      })
    end
  end
  return reputations
end

local function modernQuestObjectivesFor(questId)
  local objectives = {}
  for _, objective in ipairs(C_QuestLog.GetQuestObjectives(questId) or {}) do
    table.insert(objectives, { text = objective.text, isFinished = objective.finished and true or false })
  end
  return objectives
end

local function questObjectivesFor(questIndex, questId)
  if questId and C_QuestLog and C_QuestLog.GetQuestObjectives then return modernQuestObjectivesFor(questId) end
  if not (GetNumQuestLeaderBoards and GetQuestLogLeaderBoard) then return {} end
  local objectives = {}
  for objectiveIndex = 1, GetNumQuestLeaderBoards(questIndex) or 0 do
    local objectiveText, _, isFinished = GetQuestLogLeaderBoard(objectiveIndex, questIndex)
    if objectiveText then table.insert(objectives, { text = objectiveText, isFinished = isFinished and true or false }) end
  end
  return objectives
end

local function appendQuestUnderZone(quests, quest, currentZone)
  table.insert(quests, quest)
  if quest.isHeader then return quest.title end
  quest.zone = currentZone
  return currentZone
end

local function collectModernQuests()
  local quests = {}
  local currentZone = nil
  for questIndex = 1, C_QuestLog.GetNumQuestLogEntries() do
    local questInfo = C_QuestLog.GetInfo(questIndex)
    if questInfo and questInfo.title then
      local isComplete = questInfo.questID and C_QuestLog.IsComplete and C_QuestLog.IsComplete(questInfo.questID)
      local quest = { id = questInfo.questID, title = questInfo.title, level = questInfo.level, isHeader = questInfo.isHeader and true or false, isComplete = isComplete and true or false, objectives = questObjectivesFor(questIndex, questInfo.questID) }
      currentZone = appendQuestUnderZone(quests, quest, currentZone)
    end
  end
  return quests
end

local function collectQuests()
  if GetNumQuestLogEntries and GetQuestLogTitle then
    local quests = {}
    local currentZone = nil
    for questIndex = 1, GetNumQuestLogEntries() do
      local questTitle, questLevel, _, isHeader, _, isComplete, _, questId = GetQuestLogTitle(questIndex)
      if questTitle then
        local quest = { id = questId, title = questTitle, level = questLevel, isHeader = isHeader and true or false, isComplete = isComplete == 1 or isComplete == true, objectives = questObjectivesFor(questIndex, questId) }
        currentZone = appendQuestUnderZone(quests, quest, currentZone)
      end
    end
    return quests
  end
  if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then return collectModernQuests() end
  return {}
end

local function readCompletedQuestIds()
  if GetQuestsCompleted then
    local questIds = {}
    for questId in pairs(GetQuestsCompleted()) do table.insert(questIds, questId) end
    return questIds
  end
  if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then return C_QuestLog.GetAllCompletedQuestIDs() or {} end
  error("completed quest API missing: GetQuestsCompleted, C_QuestLog.GetAllCompletedQuestIDs", 0)
end

local function questTitleFor(questId)
  if not (C_QuestLog and C_QuestLog.GetTitleForQuestID) then return nil end
  return C_QuestLog.GetTitleForQuestID(questId)
end

local function collectCompletedQuests()
  local questIds = readCompletedQuestIds()
  table.sort(questIds)
  local completedQuests = {}
  for _, questId in ipairs(questIds) do
    table.insert(completedQuests, { id = questId, title = questTitleFor(questId) })
  end
  return completedQuests
end

local function collectEquipment()
  local equipment = {}
  for slotId = 0, 19 do
    local itemLink = GetInventoryItemLink("player", slotId)
    if itemLink then
      local item = describeItem(itemLink, GetInventoryItemCount("player", slotId), true)
      item.slot = EQUIPMENT_SLOT_NAMES[slotId]
      local currentDurability, maxDurability = GetInventoryItemDurability(slotId)
      item.durability = currentDurability
      item.durabilityMax = maxDurability
      table.insert(equipment, item)
    end
  end
  return equipment
end

local function collectLocation()
  return { zone = GetZoneText(), subZone = GetSubZoneText and GetSubZoneText() or nil }
end

local function characterKeyFor(identity)
  return identity.realm .. "-" .. (identity.name or "Unknown")
end

local function runSection(snapshot, sectionName, collector)
  local didSucceed, sectionValue = pcall(collector)
  if didSucceed then
    snapshot[sectionName] = sectionValue
    return
  end
  snapshot.sectionErrors[sectionName] = tostring(sectionValue)
end

local function takeSnapshot()
  InventoryReporterDB = type(InventoryReporterDB) == "table" and InventoryReporterDB or {}
  InventoryReporterDB.characters = InventoryReporterDB.characters or {}
  local snapshot = { sectionErrors = {} }
  isWaitingForItemData = false
  runSection(snapshot, "identity", collectIdentity)
  if not snapshot.identity or not snapshot.identity.name then return end

  local characterKey = characterKeyFor(snapshot.identity)
  local firstNameKey = snapshot.identity.realm .. "-" .. (snapshot.identity.firstName or "Unknown")
  local isMigratingFromFirstName = not InventoryReporterDB.characters[characterKey] and firstNameKey ~= characterKey
  local previousSnapshot = InventoryReporterDB.characters[characterKey] or (isMigratingFromFirstName and InventoryReporterDB.characters[firstNameKey]) or {}
  snapshot.money = GetMoney()
  snapshot.savedAt = date("%Y-%m-%d %H:%M:%S")
  snapshot.savedAtEpoch = time()
  snapshot.played = timePlayed or previousSnapshot.played
  runSection(snapshot, "location", collectLocation)
  runSection(snapshot, "stats", collectStats)
  runSection(snapshot, "talents", collectTalents)
  runSection(snapshot, "spellbook", collectSpellbook)
  snapshot.lastTrainerVisit = lastTrainerVisit or previousSnapshot.lastTrainerVisit
  snapshot.professionRecipes = mergeProfessionRecipes(previousSnapshot.professionRecipes)
  runSection(snapshot, "professionSpells", collectProfessionSpells)
  runSection(snapshot, "addons", collectLoadedAddons)
  runSection(snapshot, "actionBars", collectActionBars)
  runSection(snapshot, "skills", collectSkills)
  runSection(snapshot, "reputations", collectReputations)
  runSection(snapshot, "quests", collectQuests)
  runSection(snapshot, "completedQuests", collectCompletedQuests)
  runSection(snapshot, "equipment", collectEquipment)
  runSection(snapshot, "bags", function() return collectContainers(bagIndexes()) end)
  if type(snapshot.bags) ~= "table" or #snapshot.bags == 0 then return end
  snapshot.bank = previousSnapshot.bank
  if isBankOpen then
    runSection(snapshot, "bank", function() return { savedAt = snapshot.savedAt, bags = collectContainers(bankIndexes()) } end)
  end
  if isMigratingFromFirstName then InventoryReporterDB.characters[firstNameKey] = nil end
  InventoryReporterDB.characters[characterKey] = snapshot
end

local isSnapshotPending = false

local function scheduleSnapshot()
  if isSnapshotPending then return end
  isSnapshotPending = true
  C_Timer.After(SNAPSHOT_DELAY_SECONDS, function()
    isSnapshotPending = false
    takeSnapshot()
  end)
end

local function requestTimePlayedQuietly()
  if not RequestTimePlayed then return end
  isRequestingTimePlayed = true
  RequestTimePlayed()
end

local function hideOurTimePlayedMessage()
  if type(ChatFrame_DisplayTimePlayed) ~= "function" then return end
  local originalDisplayTimePlayed = ChatFrame_DisplayTimePlayed
  ChatFrame_DisplayTimePlayed = function(...)
    if isRequestingTimePlayed then return end
    return originalDisplayTimePlayed(...)
  end
end

local UPDATE_SITE_MACRO_NAME = "Update Site"
local QUESTION_MARK_ICON_FILE_ID = 134400

local function createUpdateSiteMacro()
  if not (CreateMacro and GetMacroIndexByName) then return end
  if GetMacroIndexByName(UPDATE_SITE_MACRO_NAME) > 0 then return end
  local didCreateMacro, newMacroIndex = pcall(CreateMacro, UPDATE_SITE_MACRO_NAME, QUESTION_MARK_ICON_FILE_ID, "/invreport", nil)
  if not didCreateMacro or not newMacroIndex then return end
  DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Inventory Reporter|r made an \"Update Site\" macro. Open /macro and drag it to your bars.")
end

local function saveTrainerVisit()
  rememberTrainerVisit()
  scheduleSnapshot()
end

local function announceLearnableServices()
  saveTrainerVisit()
  if not lastTrainerVisit then return end
  local learnableNames, totalCostInCopper = {}, 0
  for _, service in ipairs(lastTrainerVisit.services) do
    if service.status == "available" then
      table.insert(learnableNames, service.rank and (service.name .. " (" .. service.rank .. ")") or service.name)
      totalCostInCopper = totalCostInCopper + (service.costInCopper or 0)
    end
  end
  local chatPrefix = "|cff33ff99Inventory Reporter|r "
  if #learnableNames == 0 then
    DEFAULT_CHAT_FRAME:AddMessage(chatPrefix .. "nothing new to learn here; you already know everything your level and skill allow.")
    return
  end
  DEFAULT_CHAT_FRAME:AddMessage(chatPrefix .. string.format("you can learn %d now for %s: %s", #learnableNames, (GetCoinTextureString and GetCoinTextureString(totalCostInCopper) or (totalCostInCopper .. "c")), table.concat(learnableNames, ", ")))
end

local function saveOpenProfession()
  rememberOpenProfession()
  scheduleSnapshot()
end

local EVENT_HANDLERS = {
  ADDON_LOADED = function(loadedAddonName)
    if loadedAddonName ~= ADDON_NAME then return end
    hideOurTimePlayedMessage()
  end,
  PLAYER_LOGIN = function()
    createUpdateSiteMacro()
    C_Timer.After(5, requestTimePlayedQuietly)
    scheduleSnapshot()
  end,
  TIME_PLAYED_MSG = function(totalSeconds, levelSeconds)
    timePlayed = { totalSeconds = totalSeconds, levelSeconds = levelSeconds }
    C_Timer.After(1, function() isRequestingTimePlayed = false end)
    scheduleSnapshot()
  end,
  BANKFRAME_OPENED = function()
    isBankOpen = true
    scheduleSnapshot()
  end,
  BANKFRAME_CLOSED = function()
    takeSnapshot()
    isBankOpen = false
  end,
  GET_ITEM_INFO_RECEIVED = function()
    if not isWaitingForItemData then return end
    scheduleSnapshot()
  end,
  TRAINER_SHOW = announceLearnableServices,
  TRAINER_UPDATE = saveTrainerVisit,
  TRADE_SKILL_SHOW = saveOpenProfession,
  TRADE_SKILL_LIST_UPDATE = saveOpenProfession,
  TRADE_SKILL_DATA_SOURCE_CHANGED = saveOpenProfession,
  PLAYER_LOGOUT = takeSnapshot,
}

local SNAPSHOT_EVENTS = {
  "PLAYER_ENTERING_WORLD", "BAG_UPDATE_DELAYED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_MONEY", "SKILL_LINES_CHANGED",
  "UPDATE_INVENTORY_DURABILITY", "ZONE_CHANGED_NEW_AREA", "PLAYER_LEVEL_UP", "ACTIONBAR_SLOT_CHANGED", "PLAYER_XP_UPDATE", "UPDATE_FACTION",
  "QUEST_LOG_UPDATE", "CHARACTER_POINTS_CHANGED", "PLAYERBANKSLOTS_CHANGED", "PLAYER_GUILD_UPDATE",
  "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB",
}
for _, eventName in ipairs(SNAPSHOT_EVENTS) do
  EVENT_HANDLERS[eventName] = EVENT_HANDLERS[eventName] or scheduleSnapshot
end

local eventFrame = CreateFrame("Frame")
for eventName in pairs(EVENT_HANDLERS) do
  pcall(eventFrame.RegisterEvent, eventFrame, eventName)
end

local hasReportedError = false
eventFrame:SetScript("OnEvent", function(_, eventName, ...)
  local didSucceed, errorMessage = pcall(EVENT_HANDLERS[eventName], ...)
  if didSucceed or hasReportedError then return end
  hasReportedError = true
  DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Inventory Reporter|r |cffff4040error (shown once):|r " .. tostring(errorMessage))
end)

SLASH_INVENTORYREPORTER1 = "/invreport"
local HELP_LINES = {
  "/invreport: save a snapshot and reload the UI so your character site updates now.",
  "Saves bags (with bag names), bank (open it once), gear, stats, talents, spellbook, what your last trainer offered, every recipe in each profession window you open, key profession spells (campfire, smelting, engineering, bandages), which addons loaded, what is on your action bars, skills, reputation, quests, gold and time played for every character you log in.",
  "WoW writes the file on logout, /reload or exit. The \"Update Site\" macro runs /invreport for you.",
}

SlashCmdList.INVENTORYREPORTER = function(input)
  if strtrim(input or ""):lower() == "help" then
    for _, helpLine in ipairs(HELP_LINES) do
      DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Inventory Reporter|r " .. helpLine)
    end
    return
  end
  takeSnapshot()
  ReloadUI()
end
