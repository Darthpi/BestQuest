local _, ns = ...

local LABEL_TEXT = "BestQuest paused: no Spoken line"
local LABEL_PAD_X = 10
local BOTTOM_INSET = 8
local BUTTON_GAP = 6

local function FrameVisible(frame)
    if not frame then
        return false
    end
    if frame.IsVisible then
        return frame:IsVisible() and true or false
    end
    return frame.IsShown and frame:IsShown() and true or false
end

local function FooterButton(host)
    if host == GossipFrame or host == (GossipFrame and GossipFrame.GreetingPanel) then
        return GossipFrame.GreetingPanel and GossipFrame.GreetingPanel.GoodbyeButton
    end
    if FrameVisible(QuestFrameGreetingPanel) then
        return QuestFrameGreetingGoodbyeButton
    end
    if FrameVisible(QuestFrameRewardPanel) then
        return QuestFrameCompleteQuestButton or QuestFrameCancelButton
    end
    if FrameVisible(QuestFrameProgressPanel) then
        return QuestFrameCompleteButton
    end
    if FrameVisible(QuestFrameDetailPanel) then
        return QuestFrameAcceptButton or QuestFrameDeclineButton
    end
    return nil
end

local function HostFrame()
    -- QuestFrame/GossipFrame can be wider than the visible parchment, which
    -- pushed the old full-width bar past the right border.
    if FrameVisible(GossipFrame) then
        if GossipFrame.GreetingPanel and FrameVisible(GossipFrame.GreetingPanel) then
            return GossipFrame.GreetingPanel
        end
        return GossipFrame
    end
    if FrameVisible(QuestFrameRewardPanel) then
        return QuestFrameRewardPanel
    end
    if FrameVisible(QuestFrameProgressPanel) then
        return QuestFrameProgressPanel
    end
    if FrameVisible(QuestFrameDetailPanel) then
        return QuestFrameDetailPanel
    end
    if FrameVisible(QuestFrameGreetingPanel) then
        return QuestFrameGreetingPanel
    end
    if FrameVisible(QuestFrame) then
        return QuestFrame
    end
    return nil
end

local function EnsureLabel()
    if ns.spokenPauseLabel then
        return ns.spokenPauseLabel
    end

    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local label = CreateFrame("Frame", "BestQuestSpokenPauseLabel", UIParent, template)
    label:SetHeight(20)
    label:EnableMouse(true)

    if label.SetBackdrop then
        label:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        -- Dark plate so the line stays readable on the peach quest parchment.
        label:SetBackdropColor(0.08, 0.05, 0.03, 0.88)
        label:SetBackdropBorderColor(0.42, 0.32, 0.18, 0.95)
    end

    local text = label:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("CENTER")
    text:SetText(LABEL_TEXT)
    text:SetTextColor(1, 0.96, 0.86)
    label.text = text

    label:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("BestQuest")
        GameTooltip:AddLine("Auto accept/complete is waiting because Spoken has no voice line for this page.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    label:SetScript("OnLeave", GameTooltip_Hide)
    label:Hide()

    ns.spokenPauseLabel = label
    return label
end

local function AnchorLabel(label, host)
    local textWidth = label.text and label.text.GetStringWidth and label.text:GetStringWidth() or 180
    local width = textWidth + (LABEL_PAD_X * 2)
    local maxWidth = host.GetWidth and host:GetWidth() or width
    if maxWidth and maxWidth > 24 and width > maxWidth - 16 then
        width = maxWidth - 16
    end

    label:ClearAllPoints()
    label:SetParent(host)
    label:SetFrameLevel((host.GetFrameLevel and host:GetFrameLevel() or 1) + 10)
    label:SetSize(width, 20)

    -- Sit on the parchment just above the footer buttons. Centering on those
    -- buttons put the bar on top of Goodbye.
    local bottom = BOTTOM_INSET
    local button = FooterButton(host)
    if FrameVisible(button) and button.GetTop and host.GetBottom then
        local buttonTop = button:GetTop()
        local hostBottom = host:GetBottom()
        if type(buttonTop) == "number" and type(hostBottom) == "number" then
            bottom = (buttonTop - hostBottom) + BUTTON_GAP
        end
    end
    if bottom < BOTTOM_INSET then
        bottom = BOTTOM_INSET
    end

    label:SetPoint("BOTTOM", host, "BOTTOM", 0, bottom)
end

function ns:HideSpokenPauseLabel()
    if self.spokenPauseLabel then
        self.spokenPauseLabel:Hide()
    end
end

function ns:ShowSpokenPauseLabel()
    local host = HostFrame()
    if not host then
        self:HideSpokenPauseLabel()
        return
    end

    local label = EnsureLabel()
    AnchorLabel(label, host)
    label:Show()
end

function ns:InitSpokenPauseLabel()
    if self.spokenPauseReady then
        return
    end
    self.spokenPauseReady = true

    EnsureLabel()

    local frame = CreateFrame("Frame")
    frame:RegisterEvent("QUEST_FINISHED")
    frame:RegisterEvent("GOSSIP_CLOSED")
    frame:SetScript("OnEvent", function()
        ns:HideSpokenPauseLabel()
    end)
end
