local ADDON_NAME, addonTable = ...

local VISIBLE_STEP_COUNT = 6
local ROW_HEIGHT = 30
local FRAME_WIDTH = 360
local CHAT_PREFIX = "|cff33ff99Plan|r "
local REFRESH_DELAY_SECONDS = 0.5

local frame
local rowButtons = {}
local isRefreshPending = false
local completedStepIds = {}

local function printMessage(text)
  DEFAULT_CHAT_FRAME:AddMessage(CHAT_PREFIX .. text)
end

local function findSkill(skillName)
  if not (C_SkillInfo and C_SkillInfo.GetNumSkillLines) then return nil end
  for skillIndex = 1, C_SkillInfo.GetNumSkillLines() do
    local skillLine = C_SkillInfo.GetSkillLineInfo(skillIndex)
    if skillLine and skillLine.name == skillName and not skillLine.isHeader then return skillLine end
  end
  return nil
end

local function isSpellKnown(spellId)
  if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(spellId) then return true end
  return IsPlayerSpell and IsPlayerSpell(spellId) or false
end

local function readKnownSpellRank(spellName)
  local highestRank = 0
  for skillLineIndex = 1, C_SpellBook.GetNumSpellBookSkillLines() do
    local skillLine = C_SpellBook.GetSpellBookSkillLineInfo(skillLineIndex)
    local slotOffset = skillLine and skillLine.itemIndexOffset or 0
    for slotIndex = slotOffset + 1, slotOffset + (skillLine and skillLine.numSpellBookItems or 0) do
      local itemInfo = C_SpellBook.GetSpellBookItemInfo(slotIndex, Enum.SpellBookSpellBank.Player)
      local isKnownMatch = itemInfo and itemInfo.name == spellName and itemInfo.itemType == Enum.SpellBookItemType.Spell
      local rankNumber = isKnownMatch and tonumber((itemInfo.subName or ""):match("(%d+)")) or 0
      if rankNumber > highestRank then highestRank = rankNumber end
    end
  end
  return highestRank
end

local function countCarried(itemId)
  local readCount = (C_Item and C_Item.GetItemCount) or GetItemCount
  return readCount(itemId) or 0
end

local function readActionSpellName(slot)
  local actionType, actionId = GetActionInfo(slot)
  if actionType ~= "spell" then return nil end
  if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(actionId) end
  return (GetSpellInfo(actionId))
end

local isConditionMet

local CONDITION_CHECKS = {
  skillAtLeast = function(condition)
    local skillLine = findSkill(condition.skillName)
    return skillLine ~= nil and (skillLine.rank or 0) >= condition.rank
  end,
  levelAtLeast = function(condition) return (UnitLevel("player") or 0) >= condition.level end,
  skillCapAtLeast = function(condition)
    local skillLine = findSkill(condition.skillName)
    return skillLine ~= nil and (skillLine.maxRank or 0) >= condition.cap
  end,
  spellKnown = function(condition) return isSpellKnown(condition.spellId) end,
  spellRankAtLeast = function(condition) return readKnownSpellRank(condition.spellName) >= condition.rank end,
  carryingAtLeast = function(condition) return countCarried(condition.itemId) >= condition.count end,
  carryingNone = function(condition) return countCarried(condition.itemId) == 0 end,
  questGone = function(condition) return not C_QuestLog.IsOnQuest(condition.questId) end,
  onQuest = function(condition) return C_QuestLog.IsOnQuest(condition.questId) end,
  questTurnedIn = function(condition) return C_QuestLog.IsQuestFlaggedCompleted(condition.questId) end,
  questReady = function(condition)
    if C_QuestLog.IsQuestFlaggedCompleted(condition.questId) then return true end
    return C_QuestLog.IsOnQuest(condition.questId) and C_QuestLog.IsComplete(condition.questId)
  end,
  hearthSetIn = function(condition) return PlanChecklistDB.hearthZones[condition.zoneName] == true end,
  flightKnownIn = function(condition) return PlanChecklistDB.flightZones[condition.zoneName] == true end,
  moneyAtLeast = function(condition) return (GetMoney() or 0) >= condition.copper end,
  actionSlotHolds = function(condition) return readActionSpellName(condition.slot) == condition.spellName end,
  allOf = function(condition)
    for _, innerCondition in ipairs(condition.conditions) do
      if not isConditionMet(innerCondition) then return false end
    end
    return true
  end,
  anyOf = function(condition)
    for _, innerCondition in ipairs(condition.conditions) do
      if isConditionMet(innerCondition) then return true end
    end
    return false
  end,
  manual = function() return false end,
}

isConditionMet = function(condition)
  local check = CONDITION_CHECKS[condition.kind]
  if not check then return false end
  local didSucceed, isMet = pcall(check, condition)
  return didSucceed and isMet == true
end

local function isStepDone(step)
  if PlanChecklistDB.manuallyDoneStepIds[step.id] then return true end
  return isConditionMet(step.doneWhen)
end

local function listOpenSteps()
  local openSteps = {}
  for _, step in ipairs(addonTable.planSteps) do
    if not isStepDone(step) then table.insert(openSteps, step) end
  end
  return openSteps
end

local function setWaypoint(step)
  if not step.way then return end
  local wayHandler = SlashCmdList.SHORTESTPATHFOREVERWAY or SlashCmdList.TOMTOM_WAY
  if not wayHandler then
    printMessage("/way " .. step.way)
    return
  end
  wayHandler(step.way)
end

local function announceNewlyCompleted(openSteps)
  local openStepIds = {}
  for _, step in ipairs(openSteps) do openStepIds[step.id] = true end
  local hasNewlyCompletedStep = false
  for _, step in ipairs(addonTable.planSteps) do
    local isDoneNow = not openStepIds[step.id]
    if isDoneNow and completedStepIds[step.id] == false then
      printMessage("done: " .. step.text)
      hasNewlyCompletedStep = true
    end
    completedStepIds[step.id] = isDoneNow
  end
  if hasNewlyCompletedStep and openSteps[1] then printMessage("next: " .. openSteps[1].text) end
end

local function describeRow(step, isNextStep)
  local marker = isNextStep and "|cffffd100>|r " or "  "
  local hint = step.way and "  |cff999999(click: waypoint)|r" or ""
  if step.run then hint = "  |cff999999(click: run it)|r" end
  return marker .. step.text .. hint
end

local function refreshRows()
  isRefreshPending = false
  if not frame then return end
  local openSteps = listOpenSteps()
  announceNewlyCompleted(openSteps)
  for rowIndex, rowButton in ipairs(rowButtons) do
    local step = openSteps[rowIndex]
    rowButton.step = step
    rowButton:SetShown(step ~= nil)
    if step then rowButton.label:SetText(describeRow(step, rowIndex == 1)) end
  end
  frame.title:SetText(string.format("%s  |cff999999%d left|r", addonTable.planTitle, #openSteps))
  if #openSteps == 0 then frame.title:SetText(addonTable.planTitle .. "  |cff40ff40all done|r") end
end

local function scheduleRefresh()
  if isRefreshPending then return end
  isRefreshPending = true
  C_Timer.After(REFRESH_DELAY_SECONDS, refreshRows)
end

local function runStepCommand(step)
  local commandText = step.run:gsub("^/run ", "")
  local compiledCommand = loadstring(commandText)
  if compiledCommand then pcall(compiledCommand) end
  scheduleRefresh()
end

local function onRowClick(rowButton, mouseButton)
  local step = rowButton.step
  if not step then return end
  if mouseButton == "RightButton" then
    PlanChecklistDB.manuallyDoneStepIds[step.id] = true
    scheduleRefresh()
    return
  end
  if step.run then
    runStepCommand(step)
    return
  end
  setWaypoint(step)
end

local function showNote(rowButton)
  local step = rowButton.step
  if not (step and step.note) then return end
  GameTooltip:SetOwner(rowButton, "ANCHOR_LEFT")
  GameTooltip:AddLine(step.text, 1, 0.82, 0, true)
  for noteLine in step.note:gmatch("[^\n]+") do GameTooltip:AddLine(noteLine, 1, 1, 1, true) end
  GameTooltip:Show()
end

local function createRow(rowIndex)
  local rowButton = CreateFrame("Button", nil, frame)
  rowButton:SetSize(FRAME_WIDTH - 16, ROW_HEIGHT)
  rowButton:SetPoint("TOPLEFT", 8, -24 - (rowIndex - 1) * ROW_HEIGHT)
  rowButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  rowButton:SetScript("OnClick", onRowClick)
  rowButton:SetScript("OnEnter", showNote)
  rowButton:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rowButton:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  rowButton.label = rowButton:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  rowButton.label:SetAllPoints()
  rowButton.label:SetJustifyH("LEFT")
  rowButton.label:SetWordWrap(true)
  return rowButton
end

local function savePosition()
  local point, _, relativePoint, offsetX, offsetY = frame:GetPoint()
  PlanChecklistDB.position = { point = point, relativePoint = relativePoint, offsetX = offsetX, offsetY = offsetY }
end

local function createFrame()
  frame = CreateFrame("Frame", "PlanChecklistFrame", UIParent, "BackdropTemplate")
  frame:SetSize(FRAME_WIDTH, 32 + VISIBLE_STEP_COUNT * ROW_HEIGHT)
  local position = PlanChecklistDB.position
  frame:SetPoint(position and position.point or "RIGHT", UIParent, position and position.relativePoint or "RIGHT", position and position.offsetX or -40, position and position.offsetY or 80)
  frame:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  frame:SetBackdropColor(0, 0, 0, 0.75)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    savePosition()
  end)
  frame.title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  frame.title:SetPoint("TOPLEFT", 10, -8)
  for rowIndex = 1, VISIBLE_STEP_COUNT do rowButtons[rowIndex] = createRow(rowIndex) end
  frame:SetShown(not PlanChecklistDB.isHidden)
end

local function initialize()
  PlanChecklistDB = type(PlanChecklistDB) == "table" and PlanChecklistDB or {}
  PlanChecklistDB.manuallyDoneStepIds = PlanChecklistDB.manuallyDoneStepIds or {}
  PlanChecklistDB.hearthZones = PlanChecklistDB.hearthZones or {}
  PlanChecklistDB.flightZones = PlanChecklistDB.flightZones or {}
  createFrame()
  for _, step in ipairs(addonTable.planSteps) do completedStepIds[step.id] = isStepDone(step) end
  refreshRows()
end

local REFRESH_EVENTS = {
  "SKILL_LINES_CHANGED", "BAG_UPDATE_DELAYED", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "QUEST_LOG_UPDATE",
  "ACTIONBAR_SLOT_CHANGED", "TRADE_SKILL_LIST_UPDATE", "CHAT_MSG_SKILL", "PLAYER_LEVEL_UP", "PLAYER_MONEY", "HEARTHSTONE_BOUND", "TAXIMAP_OPENED", "UI_INFO_MESSAGE",
}

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_LOGIN")
for _, eventName in ipairs(REFRESH_EVENTS) do pcall(eventFrame.RegisterEvent, eventFrame, eventName) end
eventFrame:SetScript("OnEvent", function(_, eventName, _, message)
  if eventName == "PLAYER_LOGIN" then
    initialize()
    return
  end
  if eventName == "UI_INFO_MESSAGE" and message ~= ERR_NEWTAXIPATH then return end
  local isFlightEvent = eventName == "TAXIMAP_OPENED" or eventName == "UI_INFO_MESSAGE"
  if isFlightEvent and PlanChecklistDB and PlanChecklistDB.flightZones then
    PlanChecklistDB.flightZones[GetRealZoneText() or ""] = true
  end
  if eventName == "HEARTHSTONE_BOUND" and PlanChecklistDB then
    PlanChecklistDB.hearthZones[GetRealZoneText() or ""] = true
  end
  scheduleRefresh()
end)

SLASH_PLANCHECKLIST1 = "/plan"
SlashCmdList.PLANCHECKLIST = function(input)
  local command = strtrim(input or ""):lower()
  if command == "reset" then
    PlanChecklistDB.manuallyDoneStepIds = {}
    PlanChecklistDB.hearthZones = {}
    PlanChecklistDB.flightZones = {}
    PlanChecklistDB.position = nil
    frame:ClearAllPoints()
    frame:SetPoint("RIGHT", UIParent, "RIGHT", -40, 80)
    scheduleRefresh()
    return
  end
  PlanChecklistDB.isHidden = frame:IsShown()
  frame:SetShown(not PlanChecklistDB.isHidden)
end
