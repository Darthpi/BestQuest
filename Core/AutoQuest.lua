local _, ns = ...

local skipVisit = false
local actionGeneration = 0

-- Spoken waits 0.4s of stable quest text before it reads a page, and polls every 0.1s.
-- Advancing on the next frame closes the dialog before that watcher can start.
local SETTLE_DELAY = 0.6

-- Lua locals are invisible until declared. ScheduleAuto's timer runs later, so
-- BeginVisit must already be in scope here or the delayed action errors out.
local BeginVisit

local function ScheduleAuto(callback)
    actionGeneration = actionGeneration + 1
    local generation = actionGeneration
    C_Timer.After(SETTLE_DELAY, function()
        if generation ~= actionGeneration then
            return
        end
        -- Shift may still be held, or may have been pressed during the wait.
        BeginVisit()
        callback()
    end)
end

local function FrameVisible(frame)
    if not frame then
        return false
    end
    -- IsShown can stay true on a hidden parent; IsVisible is the live check.
    if frame.IsVisible then
        return frame:IsVisible() and true or false
    end
    return frame.IsShown and frame:IsShown() and true or false
end

local function FrameShown(frame)
    return FrameVisible(frame)
end

local function QuestDialogOpen()
    local questID = GetQuestID and GetQuestID()
    return questID and questID ~= 0
end

local function StartedFromItem(questStartItemID)
    return type(questStartItemID) == "number" and questStartItemID > 0
end

local function IsTrivialQuest(questID)
    if not questID or questID == 0 then
        return false
    end
    if C_QuestLog and C_QuestLog.IsQuestTrivial then
        return C_QuestLog.IsQuestTrivial(questID) and true or false
    end
    return false
end

local function ShiftHeld()
    if IsShiftKeyDown and IsShiftKeyDown() then
        return true
    end
    if IsLeftShiftKeyDown and IsLeftShiftKeyDown() then
        return true
    end
    if IsRightShiftKeyDown and IsRightShiftKeyDown() then
        return true
    end
    return false
end

local function VisitStillOpen()
    -- Only top-level windows. Child quest panels can report IsShown after close,
    -- which left Shift-skip latched and blocked later turn-ins.
    return FrameVisible(GossipFrame) or FrameVisible(QuestFrame)
end

BeginVisit = function()
    if ShiftHeld() then
        skipVisit = true
    end
end

local function ShouldSkip()
    if ShiftHeld() then
        skipVisit = true
        return true
    end
    return skipVisit
end

local function ClearVisitIfIdle()
    if VisitStillOpen() then
        return
    end
    skipVisit = false
end

-- Click the same Blizzard control a player would, so OnClick hooks still run.
-- Fall back to the quest API if the button is missing; that still fires the
-- normal QUEST_* / GOSSIP_* events for every addon.
local function ClickButton(button)
    if not button or not button.Click then
        return false
    end
    if button.IsShown and not button:IsShown() then
        return false
    end
    if button.IsEnabled and not button:IsEnabled() then
        return false
    end

    local ok = pcall(button.Click, button)
    return ok and true or false
end

local function CollectGossipButtons()
    local buttons = {}
    local scrollBox = GossipFrame and GossipFrame.GreetingPanel and GossipFrame.GreetingPanel.ScrollBox

    if scrollBox then
        if scrollBox.EnumerateFrames then
            for _, frame in scrollBox:EnumerateFrames() do
                buttons[#buttons + 1] = frame
            end
        elseif scrollBox.GetFrames then
            for _, frame in ipairs(scrollBox:GetFrames() or {}) do
                buttons[#buttons + 1] = frame
            end
        end
    end

    for index = 1, 32 do
        local button = _G["GossipTitleButton" .. index]
        if button then
            buttons[#buttons + 1] = button
        end
    end

    return buttons
end

local function ClickGossipQuest(questID)
    if not questID then
        return false
    end

    for _, button in ipairs(CollectGossipButtons()) do
        if button and button.GetID and button:GetID() == questID then
            if ClickButton(button) then
                return true
            end
        end
    end

    return false
end

local function ClickGreetingQuest(isActive, index)
    local numActive = GetNumActiveQuests() or 0
    local buttonIndex = index
    if not isActive then
        buttonIndex = numActive + index
    end
    return ClickButton(_G["QuestTitleButton" .. buttonIndex])
end

local function SelectGossipTurnIn()
    if not C_GossipInfo or not C_GossipInfo.GetActiveQuests then
        return false
    end

    local active = C_GossipInfo.GetActiveQuests() or {}
    for _, quest in ipairs(active) do
        if quest.isComplete and quest.questID then
            ns:Debug("auto turn-in gossip quest", quest.questID, quest.title)
            if not ClickGossipQuest(quest.questID) then
                C_GossipInfo.SelectActiveQuest(quest.questID)
            end
            return true
        end
    end

    return false
end

local function SelectGossipAccept()
    if not C_GossipInfo or not C_GossipInfo.GetAvailableQuests then
        return false
    end

    local available = C_GossipInfo.GetAvailableQuests() or {}
    for _, quest in ipairs(available) do
        if quest.questID and not quest.isTrivial and not quest.isIgnored then
            ns:Debug("auto accept gossip quest", quest.questID, quest.title)
            if not ClickGossipQuest(quest.questID) then
                C_GossipInfo.SelectAvailableQuest(quest.questID)
            end
            return true
        end
    end

    return false
end

local function SelectGreetingTurnIn()
    local numActive = GetNumActiveQuests() or 0
    for index = 1, numActive do
        local _, isComplete = GetActiveTitle(index)
        if isComplete then
            ns:Debug("auto turn-in greeting quest", index)
            if not ClickGreetingQuest(true, index) then
                SelectActiveQuest(index)
            end
            return true
        end
    end

    return false
end

local function GreetingQuestIsTrivial(index)
    if type(GetAvailableQuestInfo) == "function" then
        local isTrivial = GetAvailableQuestInfo(index)
        if isTrivial then
            return true
        end
        return false
    end

    if type(IsAvailableQuestTrivial) == "function" then
        return IsAvailableQuestTrivial(index) and true or false
    end

    return false
end

local function SelectGreetingAccept()
    local numAvailable = GetNumAvailableQuests() or 0
    for index = 1, numAvailable do
        if not GreetingQuestIsTrivial(index) then
            ns:Debug("auto accept greeting quest", index)
            if not ClickGreetingQuest(false, index) then
                SelectAvailableQuest(index)
            end
            return true
        end
    end

    return false
end

local function HandleQuestList()
    if ShouldSkip() then
        ns:Debug("auto quest skipped (Shift)")
        return
    end

    local profile = ns.db and ns.db.profile
    if not profile then
        return
    end

    if FrameShown(GossipFrame) then
        if profile.autoTurnIn and SelectGossipTurnIn() then
            return
        end
        if profile.autoAccept then
            SelectGossipAccept()
        end
        return
    end

    if FrameShown(QuestFrameGreetingPanel) then
        if profile.autoTurnIn and SelectGreetingTurnIn() then
            return
        end
        if profile.autoAccept then
            SelectGreetingAccept()
        end
    end
end

local function HandleQuestDetail(questStartItemID)
    if ShouldSkip() then
        return
    end

    -- Single-quest NPCs skip the greeting list and open Accept/Decline directly.
    -- GetQuestID is the reliable signal if another addon hides Blizzard's QuestFrame.
    if not QuestDialogOpen() and not FrameShown(QuestFrameDetailPanel) and not FrameShown(QuestFrame) then
        return
    end

    local profile = ns.db and ns.db.profile
    if not profile or not profile.autoAccept then
        return
    end

    -- Item-started quests are not a quest-giver conversation. 0 means no item.
    if StartedFromItem(questStartItemID) then
        return
    end

    if QuestGetAutoAccept and QuestGetAutoAccept() then
        ns:Debug("acknowledge auto-accept quest", GetQuestID())
        AcknowledgeAutoAcceptQuest()
        return
    end

    if QuestIsFromAreaTrigger and QuestIsFromAreaTrigger() then
        ns:Debug("accept area-trigger quest", GetQuestID())
        AcceptQuest()
        return
    end

    local questID = GetQuestID()
    if IsTrivialQuest(questID) then
        ns:Debug("skip trivial quest accept", questID)
        return
    end

    ns:Debug("auto accept quest", questID)
    -- Clicking Accept keeps PvP confirm popups and other addons' button hooks.
    ClickButton(QuestFrameAcceptButton)
    if QuestDialogOpen() then
        AcceptQuest()
    end
end

local function ProgressCanContinue()
    if IsQuestCompletable and IsQuestCompletable() then
        return true
    end

    local button = QuestFrameCompleteButton
    if button and button.IsEnabled and button:IsEnabled() then
        return true
    end

    return false
end

local function HandleQuestProgress()
    if ShouldSkip() then
        return
    end

    if not QuestDialogOpen() and not FrameShown(QuestFrameProgressPanel) and not FrameShown(QuestFrame) then
        return
    end

    local profile = ns.db and ns.db.profile
    if not profile or not profile.autoTurnIn then
        return
    end

    if not ProgressCanContinue() then
        return
    end

    ns:Debug("auto continue turn-in", GetQuestID())
    ClickButton(QuestFrameCompleteButton)
    if ProgressCanContinue() then
        CompleteQuest()
    end
end

local function HandleQuestComplete()
    if ShouldSkip() then
        return
    end

    if not QuestDialogOpen() and not FrameShown(QuestFrameRewardPanel) and not FrameShown(QuestFrame) then
        return
    end

    local profile = ns.db and ns.db.profile
    if not profile or not profile.autoTurnIn then
        return
    end

    local numChoices = GetNumQuestChoices() or 0
    if numChoices > 0 then
        ns:Debug("leave reward choices for the player", numChoices)
        return
    end

    ns:Debug("auto turn in quest", GetQuestID())
    ClickButton(QuestFrameCompleteQuestButton)
    if FrameVisible(QuestFrameRewardPanel) and (GetNumQuestChoices() or 0) == 0 then
        GetQuestReward()
    end
end

function ns:InitAutoQuest()
    if self.autoQuestReady then
        return
    end
    self.autoQuestReady = true

    -- Register only. Never replace Blizzard handlers or swallow these events,
    -- so other addons still receive GOSSIP_SHOW / QUEST_DETAIL / QUEST_PROGRESS /
    -- QUEST_COMPLETE / QUEST_ACCEPTED / QUEST_TURNED_IN as usual.
    local frame = CreateFrame("Frame")
    frame:RegisterEvent("GOSSIP_SHOW")
    frame:RegisterEvent("GOSSIP_CLOSED")
    frame:RegisterEvent("QUEST_GREETING")
    frame:RegisterEvent("QUEST_DETAIL")
    frame:RegisterEvent("QUEST_PROGRESS")
    frame:RegisterEvent("QUEST_COMPLETE")
    frame:RegisterEvent("QUEST_FINISHED")
    frame:RegisterEvent("MODIFIER_STATE_CHANGED")

    frame:SetScript("OnEvent", function(_, event, arg1)
        if event == "MODIFIER_STATE_CHANGED" then
            if VisitStillOpen() then
                BeginVisit()
            end
            return
        end

        if event == "GOSSIP_SHOW" or event == "QUEST_GREETING" then
            BeginVisit()
            -- Keep the page open long enough for other addons to read it.
            ScheduleAuto(HandleQuestList)
            return
        end

        if event == "QUEST_DETAIL" then
            BeginVisit()
            ScheduleAuto(function()
                HandleQuestDetail(arg1)
            end)
            return
        end

        if event == "QUEST_PROGRESS" then
            BeginVisit()
            ScheduleAuto(HandleQuestProgress)
            return
        end

        if event == "QUEST_COMPLETE" then
            BeginVisit()
            ScheduleAuto(HandleQuestComplete)
            return
        end

        if event == "GOSSIP_CLOSED" then
            -- Gossip often closes because the Accept/Decline page is opening.
            -- Wait a moment so QuestFrame/GetQuestID can appear before deciding
            -- the visit is over; otherwise Shift-skip is cleared too early.
            C_Timer.After(0.2, ClearVisitIfIdle)
            return
        end

        if event == "QUEST_FINISHED" then
            -- QUEST_FINISHED also fires when the quest frame changes pages
            -- (greeting -> progress, progress -> reward). Do not cancel the
            -- delayed Continue/turn-in scheduled by QUEST_PROGRESS/QUEST_COMPLETE.
            C_Timer.After(0.2, ClearVisitIfIdle)
        end
    end)

    self:Debug("auto quest hooks ready")
end
