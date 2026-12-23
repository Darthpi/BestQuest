local _, ns = ...

local HIGHLIGHT_COLOR = { r = 0.15, g = 0.85, b = 0.25, a = 0.95 }
local overlays = {}

local function GetRewardParent()
    if QuestFrameRewardPanel and QuestFrameRewardPanel:IsShown() then
        return QuestFrameRewardPanel
    end
    if QuestInfoFrame and QuestInfoFrame:IsShown() then
        return QuestInfoFrame
    end
    return QuestFrameRewardPanel or QuestInfoRewardsFrame or QuestFrame
end

local function IterChoiceButtons()
    local buttons = {}

    local rewardsFrame = QuestInfoRewardsFrame or (QuestInfoFrame and QuestInfoFrame.rewardsFrame)
    if rewardsFrame and rewardsFrame.RewardButtons then
        for _, button in ipairs(rewardsFrame.RewardButtons) do
            if button and button:IsShown() and button.type == "choice" then
                buttons[#buttons + 1] = button
            end
        end
        if #buttons > 0 then
            return buttons
        end
    end

    -- Forever / older layout fallback: QuestInfoItem1..N
    for index = 1, 20 do
        local button = _G["QuestInfoItem" .. index]
        if button and button:IsShown() and button.type == "choice" then
            buttons[#buttons + 1] = button
        end
    end

    return buttons
end

local function EnsureOverlay(button)
    local overlay = overlays[button]
    if overlay then
        return overlay
    end

    overlay = CreateFrame("Frame", nil, button, "BackdropTemplate")
    overlay:SetAllPoints(button)
    overlay:SetFrameLevel(button:GetFrameLevel() + 5)
    overlay:SetBackdrop({
        edgeFile = "Interface\\Buttons\\WHITE8x8",
        edgeSize = 2,
        insets = { left = 0, right = 0, top = 0, bottom = 0 },
    })
    overlay:SetBackdropBorderColor(HIGHLIGHT_COLOR.r, HIGHLIGHT_COLOR.g, HIGHLIGHT_COLOR.b, HIGHLIGHT_COLOR.a)
    overlay:SetBackdropColor(0, 0, 0, 0)
    overlay:Hide()
    overlays[button] = overlay
    return overlay
end

local function ClearHighlights()
    for _, overlay in pairs(overlays) do
        overlay:Hide()
    end
end

local function ChoiceLink(button)
    local index = button:GetID()
    if not index or index < 1 then
        return nil
    end
    return GetQuestItemLink("choice", index)
end

local function EnsureChoiceDataLoaded(button)
    local index = button:GetID()
    if not index or index < 1 then
        return
    end

    local _, _, _, _, _, itemID = GetQuestItemInfo("choice", index)
    if not itemID then
        local link = GetQuestItemLink("choice", index)
        if link then
            itemID = tonumber(link:match("item:(%d+)"))
        end
    end

    if itemID and C_Item and C_Item.RequestLoadItemDataByID then
        local name = C_Item.GetItemInfo(itemID)
        if not name then
            C_Item.RequestLoadItemDataByID(itemID)
        end
    end
end

function ns:UpdateMainStatHighlights()
    ClearHighlights()

    if not self.db or not self.db.profile.enabled then
        return
    end

    local numChoices = GetNumQuestChoices() or 0
    if numChoices < 1 then
        return
    end

    for _, button in ipairs(IterChoiceButtons()) do
        local index = button:GetID()
        if index and index >= 1 then
            local _, _, _, _, isUsable = GetQuestItemInfo("choice", index)
            EnsureChoiceDataLoaded(button)
            local link = ChoiceLink(button)
            if isUsable and self:ItemHasMainStat(link) then
                local overlay = EnsureOverlay(button)
                overlay:Show()
                self:Debug("main-stat highlight on choice", index)
            end
        end
    end
end

local function EnsureMoneyBagButton()
    if ns.moneyBagButton then
        return ns.moneyBagButton
    end

    local parent = GetRewardParent()
    local button = CreateFrame("Button", "BestQuestVendorPickButton", parent)
    button:SetSize(24, 24)
    button:SetFrameStrata("HIGH")
    button:SetFrameLevel((parent and parent.GetFrameLevel and parent:GetFrameLevel() or 0) + 20)

    button:SetNormalTexture("Interface\\Icons\\INV_Misc_Bag_10")
    button:SetPushedTexture("Interface\\Icons\\INV_Misc_Bag_10")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

    local normal = button:GetNormalTexture()
    if normal then
        normal:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end
    local pushed = button:GetPushedTexture()
    if pushed then
        pushed:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    end

    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("BestQuest")
        GameTooltip:AddLine("Turn in with the highest vendor-value reward.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    button:SetScript("OnClick", function()
        ns:CompleteBestVendorReward()
    end)

    button:Hide()
    ns.moneyBagButton = button
    return button
end

local function AnchorMoneyBagButton(button)
    button:ClearAllPoints()
    button:SetSize(24, 24)

    -- Sit in the bottom gray footer, on the right (just left of Cancel).
    local cancel = QuestFrameCancelButton
    if cancel and cancel:IsShown() then
        button:SetParent(cancel:GetParent() or QuestFrame)
        button:SetPoint("RIGHT", cancel, "LEFT", -6, 0)
        return
    end

    -- Fallback: footer strip of the quest window itself.
    local parent = QuestFrame or QuestFrameRewardPanel
    button:SetParent(parent)
    button:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -40, 6)
end

function ns:UpdateMoneyBagButton()
    local button = EnsureMoneyBagButton()

    if not self.db or not self.db.profile.enabled then
        button:Hide()
        return
    end

    local numChoices = GetNumQuestChoices() or 0
    local panelShown = (QuestFrameRewardPanel and QuestFrameRewardPanel:IsShown())
        or (QuestFrame and QuestFrame:IsShown() and numChoices > 0)

    if numChoices > 0 and panelShown then
        AnchorMoneyBagButton(button)
        button:Show()
    else
        button:Hide()
    end
end

function ns:RefreshRewardPanel()
    self:UpdateMoneyBagButton()
    self:UpdateMainStatHighlights()
end

function ns:InitRewardPanel()
    if self.rewardPanelReady then
        return
    end
    self.rewardPanelReady = true

    EnsureMoneyBagButton()

    if type(QuestInfo_ShowRewards) == "function" then
        hooksecurefunc("QuestInfo_ShowRewards", function()
            ns:RefreshRewardPanel()
        end)
    end

    local frame = CreateFrame("Frame")
    frame:RegisterEvent("QUEST_COMPLETE")
    frame:RegisterEvent("QUEST_FINISHED")
    frame:RegisterEvent("QUEST_DETAIL")
    frame:SetScript("OnEvent", function(_, event)
        if event == "QUEST_FINISHED" then
            ClearHighlights()
            if ns.moneyBagButton then
                ns.moneyBagButton:Hide()
            end
            return
        end

        -- Defer one frame so Blizzard finishes laying out reward buttons.
        C_Timer.After(0, function()
            ns:RefreshRewardPanel()
        end)
    end)

    if QuestFrameRewardPanel then
        QuestFrameRewardPanel:HookScript("OnShow", function()
            ns:RefreshRewardPanel()
        end)
        QuestFrameRewardPanel:HookScript("OnHide", function()
            ClearHighlights()
            if ns.moneyBagButton then
                ns.moneyBagButton:Hide()
            end
        end)
    end

    self:Debug("reward panel hooks ready")
end
