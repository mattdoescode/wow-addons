local CHAT_PREFIX = "|cff33ff99Quest Cleanup|r "

local LOW_VALUE_QUESTS = {
  { questId = 2238, reason = "level 10, about 85 XP" },
  { questId = 2746, reason = "630 XP, apples in Elwynn" },
  { questId = 970, reason = "gem in a Darkshore tower, then back to Ashenvale" },
  { questId = 1070, reason = "deep in Stonetalon" },
  { questId = 1134, reason = "12 venom sacs in Stonetalon" },
  { questId = 79008, reason = "ends in The Barrens" },
}

local function printMessage(text)
  DEFAULT_CHAT_FRAME:AddMessage(CHAT_PREFIX .. text)
end

local function isOnQuest(questId)
  if C_QuestLog and C_QuestLog.IsOnQuest then return C_QuestLog.IsOnQuest(questId) end
  return C_QuestLog and C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(questId) ~= nil
end

local function questTitleFor(questId)
  local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(questId)
  return title or ("quest " .. questId)
end

local function abandonWithModernApi(questId)
  C_QuestLog.SetSelectedQuest(questId)
  C_QuestLog.SetAbandonQuest()
  C_QuestLog.AbandonQuest()
end

local function abandonWithLegacyApi(questId)
  local questLogIndex = C_QuestLog.GetLogIndexForQuestID(questId)
  if not questLogIndex then return end
  SelectQuestLogEntry(questLogIndex)
  SetAbandonQuest()
  AbandonQuest()
end

local function abandonQuest(questId)
  if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest then
    abandonWithModernApi(questId)
    return
  end
  abandonWithLegacyApi(questId)
end

local function listQuestsInLog()
  local questsInLog = {}
  for _, quest in ipairs(LOW_VALUE_QUESTS) do
    if isOnQuest(quest.questId) then table.insert(questsInLog, quest) end
  end
  return questsInLog
end

local function showList()
  local questsInLog = listQuestsInLog()
  if #questsInLog == 0 then
    printMessage("none of the low-value quests are in your log.")
    return
  end
  for _, quest in ipairs(questsInLog) do
    printMessage(questTitleFor(quest.questId) .. ": " .. quest.reason)
  end
  printMessage(string.format("type /questdrop apply to abandon these %d.", #questsInLog))
end

local function abandonAll()
  local questsInLog = listQuestsInLog()
  for _, quest in ipairs(questsInLog) do
    local title = questTitleFor(quest.questId)
    local didSucceed, errorMessage = pcall(abandonQuest, quest.questId)
    printMessage((didSucceed and "abandoned " or "could not abandon ") .. title .. (didSucceed and "" or (": " .. tostring(errorMessage))))
  end
  if #questsInLog == 0 then printMessage("nothing to abandon.") end
end

SLASH_QUESTCLEANUP1 = "/questdrop"
SlashCmdList.QUESTCLEANUP = function(input)
  if strtrim(input or ""):lower() == "apply" then
    abandonAll()
    return
  end
  showList()
end
