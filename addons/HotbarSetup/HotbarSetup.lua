local NORMAL_BAR_FIRST_SLOT = 1
local STEALTH_BAR_FIRST_SLOT = 73
local LOWER_BAR_FIRST_SLOT = 61
local SLOTS_PER_BAR = 12
local MAIN_HAND_INVENTORY_SLOT = 16
local WEAPON_ITEM_CLASS_ID = 2
local DAGGER_ITEM_SUBCLASS_ID = 15
local HEARTHSTONE_ITEM_ID = 6948
local BANDAGE_ITEM_IDS = { 14530, 14529, 8545, 8544, 6451, 6450, 3531, 3530, 2581, 1251 }
local HEALING_POTION_ITEM_IDS = { 13446, 3928, 1710, 929, 858, 118 }
local KEYS_IN_BAR_ORDER = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
local CHAT_PREFIX = "|cff33ff99Hotbar Setup|r "

local function spell(spellName) return { spellName = spellName } end
local function firstKnown(spellNames) return { knownSpellNames = spellNames, label = table.concat(spellNames, " or ") } end
local function byMainHand(daggerSpellName, otherSpellName)
  return { daggerSpellName = daggerSpellName, otherSpellName = otherSpellName, label = daggerSpellName .. " (dagger) or " .. otherSpellName }
end
local function item(itemId, label) return { itemId = itemId, label = label } end
local function firstCarried(itemIds, label) return { carriedItemIds = itemIds, label = label } end

local ROGUE_LAYOUT = {
  {
    name = "Bar 1 (keys 1 to =)",
    firstSlot = NORMAL_BAR_FIRST_SLOT,
    entries = {
      spell("Sinister Strike"), spell("Eviscerate"), spell("Slice and Dice"), spell("Kick"), byMainHand("Backstab", "Shank"), byMainHand("Shank", "Kidney Shot"),
      spell("Evasion"), spell("Sprint"), firstKnown({ "Riposte", "Throw" }), firstKnown({ "Blade Flurry", "Feint" }), spell("Expose Armor"), spell("Stealth"),
    },
  },
  {
    name = "Bar 1 in Stealth (keys 1 to =)",
    firstSlot = STEALTH_BAR_FIRST_SLOT,
    entries = {
      spell("Cheap Shot"), byMainHand("Ambush", "Garrote"), spell("Sap"), spell("Pick Pocket"), spell("Distract"), spell("Sinister Strike"),
      spell("Evasion"), spell("Sprint"), spell("Throw"), spell("Garrote"), false, spell("Stealth"),
    },
  },
  {
    name = "Bar 2, bottom left (Shift + 1 to =)",
    firstSlot = LOWER_BAR_FIRST_SLOT,
    bindingPrefix = "MULTIACTIONBAR1BUTTON",
    entries = {
      spell("Vanish"), spell("Stoneform"), firstCarried(BANDAGE_ITEM_IDS, "Bandage"), firstCarried(HEALING_POTION_ITEM_IDS, "Healing Potion"),
      spell("Gouge"), byMainHand("Kidney Shot", "Rupture"), spell("Find Minerals"), item(HEARTHSTONE_ITEM_ID, "Hearthstone"),
      false, false, false, false,
    },
  },
}

local function printMessage(text)
  DEFAULT_CHAT_FRAME:AddMessage(CHAT_PREFIX .. text)
end

local function countCarried(itemId)
  local readCount = (C_Item and C_Item.GetItemCount) or GetItemCount
  return readCount and readCount(itemId) or 0
end

local function findCarriedItemId(itemIds)
  for _, itemId in ipairs(itemIds) do
    if countCarried(itemId) > 0 then return itemId end
  end
  return nil
end

local function hasDaggerInMainHand()
  local itemId = GetInventoryItemID("player", MAIN_HAND_INVENTORY_SLOT)
  if not itemId then return false end
  local readItemInfo = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local _, _, _, _, _, itemClassId, itemSubclassId = readItemInfo(itemId)
  return itemClassId == WEAPON_ITEM_CLASS_ID and itemSubclassId == DAGGER_ITEM_SUBCLASS_ID
end

local function pickUpSpell(spellName)
  local pickup = (C_Spell and C_Spell.PickupSpell) or PickupSpell
  pcall(pickup, spellName)
end

local function pickUpItem(itemId)
  local pickup = (C_Item and C_Item.PickupItem) or PickupItem
  pcall(pickup, itemId)
end

local function pickUpEntry(entry)
  if entry.spellName then
    pickUpSpell(entry.spellName)
    return entry.spellName
  end
  if entry.daggerSpellName then
    local spellName = hasDaggerInMainHand() and entry.daggerSpellName or entry.otherSpellName
    pickUpSpell(spellName)
    return spellName
  end
  if entry.knownSpellNames then
    for _, spellName in ipairs(entry.knownSpellNames) do
      pickUpSpell(spellName)
      if GetCursorInfo() then break end
    end
    return entry.label
  end
  local itemId = entry.itemId or findCarriedItemId(entry.carriedItemIds)
  if itemId and countCarried(itemId) > 0 then pickUpItem(itemId) end
  return entry.label
end

local function placeEntry(entry, slot, missingNames)
  ClearCursor()
  local entryName = pickUpEntry(entry)
  if not GetCursorInfo() then
    table.insert(missingNames, entryName)
    return false
  end
  PlaceAction(slot)
  ClearCursor()
  return true
end

local function bindLowerBarKeys(bindingPrefix)
  for buttonIndex, key in ipairs(KEYS_IN_BAR_ORDER) do
    SetBinding("SHIFT-" .. key, bindingPrefix .. buttonIndex)
  end
  SaveBindings(GetCurrentBindingSet())
end

local function applyLayout()
  if InCombatLockdown() then
    printMessage("leave combat first.")
    return
  end
  local _, classFile = UnitClass("player")
  if classFile ~= "ROGUE" then
    printMessage("only a rogue layout exists so far.")
    return
  end
  local placedCount, missingNames = 0, {}
  for _, bar in ipairs(ROGUE_LAYOUT) do
    for entryIndex = 1, SLOTS_PER_BAR do
      local entry = bar.entries[entryIndex]
      if entry and placeEntry(entry, bar.firstSlot + entryIndex - 1, missingNames) then placedCount = placedCount + 1 end
    end
    if bar.bindingPrefix then bindLowerBarKeys(bar.bindingPrefix) end
  end
  printMessage(string.format("placed %d abilities and items. Shift + 1 to = now press the bottom left bar.", placedCount))
  if #missingNames > 0 then
    printMessage("not learned or not in your bags yet, slot left as it was: " .. table.concat(missingNames, ", "))
  end
  printMessage("If the bottom left bar is hidden, turn on Action Bar 2 in Options, Action Bars.")
end

local function printLayout()
  for _, bar in ipairs(ROGUE_LAYOUT) do
    local names = {}
    for entryIndex = 1, SLOTS_PER_BAR do
      local entry = bar.entries[entryIndex]
      table.insert(names, KEYS_IN_BAR_ORDER[entryIndex] .. " " .. (entry and (entry.spellName or entry.label) or "empty"))
    end
    printMessage(bar.name .. ": " .. table.concat(names, ", "))
  end
end

local ACTION_BUTTON_FRAME_PREFIXES = {
  "MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button",
  "MultiBarBottomRightButton", "MultiBarBottomLeftButton",
}
local BUTTONS_PER_BAR = 12

local function readButtonActionSlot(actionButton)
  local actionSlot = actionButton.action or (actionButton.GetAttribute and actionButton:GetAttribute("action"))
  return tonumber(actionSlot)
end

local function isOnRightSideOfScreen(actionButton)
  local centerX = actionButton:GetCenter()
  return centerX ~= nil and centerX > UIParent:GetWidth() / 2
end

local function findEmptyRightBarSlot()
  for _, framePrefix in ipairs(ACTION_BUTTON_FRAME_PREFIXES) do
    for buttonIndex = 1, BUTTONS_PER_BAR do
      local actionButton = _G[framePrefix .. buttonIndex]
      local actionSlot = actionButton and actionButton:IsVisible() and isOnRightSideOfScreen(actionButton) and readButtonActionSlot(actionButton)
      if actionSlot and not GetActionInfo(actionSlot) then return actionSlot end
    end
  end
  return nil
end

local function addToRightBar(spellName)
  if InCombatLockdown() then
    printMessage("leave combat first.")
    return
  end
  local emptySlot = findEmptyRightBarSlot()
  if not emptySlot then
    printMessage("no empty slot on a bar showing on the right side of your screen. Turn on Right Action Bar 1 in Options > Action Bars.")
    return
  end
  ClearCursor()
  pickUpSpell(spellName)
  if not GetCursorInfo() then
    printMessage("you don't know " .. spellName .. ".")
    return
  end
  PlaceAction(emptySlot)
  ClearCursor()
  printMessage(spellName .. " is on your right-side bar.")
end

SLASH_HOTBARSETUP1 = "/hotbar"
SlashCmdList.HOTBARSETUP = function(input)
  local trimmedInput = strtrim(input or "")
  local command = trimmedInput:lower()
  local spellToAdd = trimmedInput:match("^[Aa][Dd][Dd]%s+(.+)$")
  if spellToAdd then
    addToRightBar(spellToAdd)
    return
  end
  if command == "apply" then
    applyLayout()
    return
  end
  if command == "show" then
    printLayout()
    return
  end
  printMessage("/hotbar show: list the layout without changing anything")
  printMessage("/hotbar apply: put it on your bars (replaces those slots, binds Shift + 1 to = to the bottom left bar)")
  printMessage("/hotbar add <spell name>: put one spell (exact name, e.g. Pick Lock) in the first empty slot of your right-side bars")
end
