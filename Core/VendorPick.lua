local _, ns = ...

local pendingItemIDs = {}
local retryCallback = nil

local function GetChoiceCount()
    return GetNumQuestChoices() or 0
end

local function GetChoiceItemID(index)
    local name, _, _, _, _, itemID = GetQuestItemInfo("choice", index)
    if itemID then
        return itemID, name
    end

    local link = GetQuestItemLink("choice", index)
    if link then
        local id = tonumber(link:match("item:(%d+)"))
        return id, name
    end

    return nil, name
end

local function GetSellValue(itemID, quantity)
    if not itemID then
        return nil, false
    end

    local getInfo = C_Item and C_Item.GetItemInfo
    if not getInfo then
        return nil, false
    end

    local name, _, _, _, _, _, _, _, _, _, sellPrice = getInfo(itemID)
    if not name then
        if C_Item.RequestLoadItemDataByID then
            C_Item.RequestLoadItemDataByID(itemID)
        end
        pendingItemIDs[itemID] = true
        return nil, true
    end

    quantity = quantity or 1
    if quantity < 1 then
        quantity = 1
    end

    return (sellPrice or 0) * quantity, false
end

function ns:FindBestVendorChoice()
    local numChoices = GetChoiceCount()
    if numChoices < 1 then
        return nil
    end

    wipe(pendingItemIDs)

    local bestIndex = nil
    local bestValue = -1
    local waiting = false

    for index = 1, numChoices do
        local _, _, count = GetQuestItemInfo("choice", index)
        local itemID = GetChoiceItemID(index)
        local value, pending = GetSellValue(itemID, count)

        if pending then
            waiting = true
        elseif value ~= nil then
            self:Debug(("choice %d item %s value %d"):format(index, tostring(itemID), value))
            if value > bestValue then
                bestValue = value
                bestIndex = index
            end
        end
    end

    -- Wait until every choice has sell data so we never pick a loaded item
    -- over a still-pending higher-value one.
    if waiting then
        return nil, true
    end

    return bestIndex, false
end

function ns:CompleteBestVendorReward()
    if not self.db or not self.db.profile.enabled then
        return
    end

    local bestIndex, waiting = self:FindBestVendorChoice()
    if waiting then
        self:Debug("item data pending; will retry")
        retryCallback = function()
            local index, stillWaiting = self:FindBestVendorChoice()
            if stillWaiting then
                return
            end
            retryCallback = nil
            if index then
                self:Debug("retry turn-in with choice", index)
                GetQuestReward(index)
            else
                self:Print("no quest reward choices to vendor-pick")
            end
        end
        return
    end

    if bestIndex then
        self:Debug("turning in with choice", bestIndex)
        GetQuestReward(bestIndex)
        return
    end

    self:Print("no quest reward choices to vendor-pick")
end

function ns:OnVendorItemInfoReceived(itemID)
    if not itemID or not pendingItemIDs[itemID] then
        return
    end

    pendingItemIDs[itemID] = nil

    local stillWaiting = false
    for _ in pairs(pendingItemIDs) do
        stillWaiting = true
        break
    end

    if stillWaiting then
        return
    end

    if retryCallback then
        retryCallback()
    end

    if self.RefreshRewardPanel then
        self:RefreshRewardPanel()
    end
end

local infoFrame = CreateFrame("Frame")
infoFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
infoFrame:SetScript("OnEvent", function(_, _, itemID, success)
    if success == false then
        return
    end
    ns:OnVendorItemInfoReceived(itemID)
end)
