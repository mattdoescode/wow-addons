local ADDON_NAME = ...

local AUCTION_HOUSE_CUT = 0.05
local SCAN_ROWS_PER_FRAME = 400
local STALE_PRICE_AGE_SECONDS = 3 * 24 * 60 * 60
local FIRST_BAG_INDEX = 0
local LAST_BAG_INDEX = NUM_BAG_SLOTS or 4
local COLOR_AUCTION = "|cff33ff99"
local COLOR_VENDOR = "|cffffd100"
local COLOR_MUTED = "|cff999999"
local COLOR_RESET = "|r"
local DROP_SUGGESTION_COUNT = 3
local BAGS_FULL_REMINDER_COOLDOWN_SECONDS = 30
local QUEST_ITEM_CLASS_ID = (Enum and Enum.ItemClass and Enum.ItemClass.Questitem) or 12

local DEFAULT_SETTINGS = {
  minProfitCopper = 1000,
  minProfitPercent = 20,
  depositPercent = 15,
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

local function vendorPriceAndClassOf(itemLink)
  local _, _, _, _, _, _, _, _, _, _, sellPriceInCopper, itemClassId = readItemInfoFor(itemLink)
  return sellPriceInCopper or 0, itemClassId
end

local function vendorPriceAndMaxStackOf(itemLink)
  local _, _, _, _, _, _, _, maxStackSize, _, _, sellPriceInCopper = readItemInfoFor(itemLink)
  return sellPriceInCopper or 0, maxStackSize or 1
end

local function priceFromTradeSkillMaster(itemId)
  if not (TSM_API and TSM_API.GetCustomPriceValue) then return nil end
  local didSucceed, priceInCopper = pcall(TSM_API.GetCustomPriceValue, "dbmarket", "i:" .. itemId)
  if not didSucceed or not priceInCopper or priceInCopper <= 0 then return nil end
  return { unitPrice = priceInCopper, source = "TSM" }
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

  return {
    verdict = isWorthListing and "auction" or "vendor",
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

  if judgement.verdict == "auction" then
    tooltip:AddDoubleLine("Sell or List", COLOR_AUCTION .. "List on AH, +" .. formatMoney(judgement.extraProfit) .. " each" .. staleWarning .. COLOR_RESET)
    tooltip:AddDoubleLine(COLOR_MUTED .. "Vendor " .. formatMoney(judgement.vendorPrice) .. COLOR_RESET, COLOR_MUTED .. priceDetail .. COLOR_RESET)
    return
  end
  tooltip:AddDoubleLine("Sell or List", COLOR_VENDOR .. "Vendor it" .. staleWarning .. COLOR_RESET)
  tooltip:AddDoubleLine(COLOR_MUTED .. "Vendor " .. formatMoney(judgement.vendorPrice) .. COLOR_RESET, COLOR_MUTED .. priceDetail .. COLOR_RESET)
end

local function annotateItemTooltip(tooltip)
  if not database then return end
  local _, itemLink = tooltip:GetItem()
  local itemId = itemIdFromLink(itemLink)
  if not itemId then return end
  local vendorPrice, maxStackSize = vendorPriceAndMaxStackOf(itemLink)
  local isBound = tooltipShowsBound(tooltip)
  if vendorPrice == 0 and isBound then return end

  addVerdictLines(tooltip, judgeItem(itemId, vendorPrice, isBound, maxStackSize))
  tooltip:Show()
end

local function annotateTooltipSafely(tooltip)
  runSafely(annotateItemTooltip, tooltip)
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
    local _, _, stackCount, _, _, _, _, _, _, buyoutPrice, _, _, _, _, _, _, itemId = C_AuctionHouse.GetReplicateItemInfo(rowIndex)
    return itemId, stackCount, buyoutPrice
  end
  local _, _, stackCount, _, _, _, _, _, _, buyoutPrice, _, _, _, _, _, _, itemId = GetAuctionItemInfo("list", rowIndex)
  return itemId, stackCount, buyoutPrice
end

local function processFullScan(firstRowIndex, lastRowIndex, lowestPriceByItemId)
  local chunkStart = firstRowIndex
  local function processNextChunk()
    local chunkEnd = math.min(chunkStart + SCAN_ROWS_PER_FRAME - 1, lastRowIndex)
    for rowIndex = chunkStart, chunkEnd do
      recordLowestUnitPrice(lowestPriceByItemId, readListedAuction(rowIndex))
    end
    chunkStart = chunkEnd + 1
    if chunkStart <= lastRowIndex then
      C_Timer.After(0, processNextChunk)
      return
    end
    fullScanState = "idle"
    printMessage(string.format("scan done, prices saved for %d items.", saveLowestPrices(lowestPriceByItemId)))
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

local function judgeBagSlot(bagIndex, slotIndex, verdictsSoFar)
  local itemLink, stackCount, isBound = readBagItem(bagIndex, slotIndex)
  local itemId = itemIdFromLink(itemLink)
  if not itemId then return end
  local vendorPrice, itemClassId = vendorPriceAndClassOf(itemLink)
  if vendorPrice == 0 and isBound then return end
  local judgement = judgeItem(itemId, vendorPrice, isBound, stackCount or 1)
  judgement.itemLink = itemLink
  judgement.stackCount = stackCount or 1
  judgement.isQuestItem = itemClassId == QUEST_ITEM_CLASS_ID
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

local function stackValueOf(judgement)
  return math.max(judgement.vendorPrice, judgement.auctionProceeds or 0) * judgement.stackCount
end

local function isDropCandidate(judgement)
  if judgement.isQuestItem then return false end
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
  printMessage("least valuable stacks to drop:")
  for rank, judgement in ipairs(leastValuable) do
    printMessage(string.format("%d. %s x%d: worth %s (%s)", rank, judgement.itemLink, judgement.stackCount,
      formatMoney(stackValueOf(judgement)), describeValueSource(judgement)))
  end
end

local function isBagsFullError(...)
  for argumentIndex = 1, select("#", ...) do
    if ERR_INV_FULL and select(argumentIndex, ...) == ERR_INV_FULL then return true end
  end
  return false
end

local function remindWhenBagsFull(...)
  if not isBagsFullError(...) then return end
  if time() - lastBagsFullReminderAt < BAGS_FULL_REMINDER_COOLDOWN_SECONDS then return end
  lastBagsFullReminderAt = time()
  reportDropSuggestions()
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
end

local function printHelp()
  printMessage("/sol scan: scan the whole auction house (AH must be open)")
  printMessage("/sol bags: list what in your bags to sell where")
  printMessage("/sol drop: your 3 least valuable stacks, to make bag space")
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

local SLASH_COMMANDS = {
  scan = startFullScan,
  bags = reportBags,
  drop = reportDropSuggestions,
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
