local _, ns = ...

local SETTINGS = {
    {
        key = "enabled",
        variable = "BESTQUEST_ENABLED",
        name = "Reward helper",
        tooltip = "Highlights main-stat rewards and shows the money-bag vendor button.",
        default = true,
    },
    {
        key = "autoAccept",
        variable = "BESTQUEST_AUTO_ACCEPT",
        name = "Auto Accept Quests",
        tooltip = "Automatically open and accept available quests that are not low level. Hold Shift when talking to skip.",
        default = true,
    },
    {
        key = "autoTurnIn",
        variable = "BESTQUEST_AUTO_TURN_IN",
        name = "Auto Turn in Quests",
        tooltip = "Automatically continue and turn in completed quests when there are no reward choices. Hold Shift when talking to skip.",
        default = true,
    },
    {
        key = "requireSpokenData",
        variable = "BESTQUEST_REQUIRE_SPOKEN_DATA",
        name = "Do not Automatically Accept/Complete quests if no Spoken data",
        tooltip = "When Spoken is loaded, leave the quest dialog open if Spoken has no voice line for that page, so you can read it yourself.",
        default = true,
    },
}

local function BooleanType()
    if Settings.VarType and Settings.VarType.Boolean then
        return Settings.VarType.Boolean
    end
    return "boolean"
end

function ns:RefreshOptionsPanel()
    if not self.db or not self.db.profile or not self.optionSettings then
        return
    end

    for key, setting in pairs(self.optionSettings) do
        local value = self.db.profile[key] and true or false
        if setting.GetValue and setting.SetValue and setting:GetValue() ~= value then
            setting:SetValue(value)
        end
    end
end

function ns:InitOptions()
    if self.optionsReady then
        return
    end

    if not Settings or not Settings.RegisterVerticalLayoutCategory or not Settings.RegisterAddOnSetting or not Settings.CreateCheckbox or not Settings.RegisterAddOnCategory then
        return
    end

    if not self.db or not self.db.profile then
        return
    end

    self.optionsReady = true
    self.optionSettings = {}

    local category = Settings.RegisterVerticalLayoutCategory("BestQuest")
    for _, info in ipairs(SETTINGS) do
        local setting = Settings.RegisterAddOnSetting(
            category,
            info.variable,
            info.key,
            self.db.profile,
            BooleanType(),
            info.name,
            info.default
        )

        setting:SetValueChangedCallback(function(_, value)
            ns.db.profile[info.key] = value and true or false
            if info.key == "enabled" and ns.RefreshRewardPanel then
                ns:RefreshRewardPanel()
            end
        end)

        Settings.CreateCheckbox(category, setting, info.tooltip)
        self.optionSettings[info.key] = setting
    end

    Settings.RegisterAddOnCategory(category)
    self.settingsCategory = category
    self.settingsCategoryID = category.GetID and category:GetID() or "BestQuest"
    self:RefreshOptionsPanel()
end

function ns:OpenOptions()
    if not self.optionsReady then
        self:InitOptions()
    end

    if self.settingsCategoryID and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(self.settingsCategoryID)
        return
    end

    self:Print("settings panel unavailable; use /bestquest accept|turnin|spokendata enable|disable")
end
