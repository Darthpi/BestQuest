local ADDON_NAME, ns = ...

BestQuest = ns

ns.NAME = ADDON_NAME
ns.VERSION = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "0.2.1"

-- Forever reports WOW_PROJECT_CAMELOT (18). Older beta builds lied as MAINLINE (1).
ns.isForever = WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18)

local defaults = {
    profile = {
        enabled = true,
        autoAccept = true,
        autoTurnIn = true,
        requireSpokenData = true,
        debug = false,
    },
}

local FEATURES = {
    accept = { key = "autoAccept", label = "Auto Accept Quests" },
    autoaccept = { key = "autoAccept", label = "Auto Accept Quests" },
    turnin = { key = "autoTurnIn", label = "Auto Turn in Quests" },
    autoturnin = { key = "autoTurnIn", label = "Auto Turn in Quests" },
    spokendata = { key = "requireSpokenData", label = "Do not Automatically Accept/Complete quests if no Spoken data" },
    requirespokendata = { key = "requireSpokenData", label = "Do not Automatically Accept/Complete quests if no Spoken data" },
}

local function ParseEnableWord(word)
    if word == "enable" or word == "on" or word == "true" or word == "1" then
        return true
    end
    if word == "disable" or word == "off" or word == "false" or word == "0" then
        return false
    end
    return nil
end

local function DeepCopy(src)
    if type(src) ~= "table" then
        return src
    end
    local copy = {}
    for k, v in pairs(src) do
        copy[k] = DeepCopy(v)
    end
    return copy
end

local function MergeDefaults(target, source)
    for k, v in pairs(source) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then
                target[k] = DeepCopy(v)
            else
                MergeDefaults(target[k], v)
            end
        elseif target[k] == nil then
            target[k] = v
        end
    end
end

function ns:Print(...)
    print("|cff00ccffBestQuest|r:", ...)
end

function ns:Debug(...)
    if self.db and self.db.profile.debug then
        print("|cff888888BestQuest|r:", ...)
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")

eventFrame:SetScript("OnEvent", function(_, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then
            return
        end

        BestQuestDB = BestQuestDB or {}
        MergeDefaults(BestQuestDB, defaults)
        ns.db = BestQuestDB

        ns:Print(("v%s loaded"):format(ns.VERSION))
        if not ns.isForever then
            ns:Print("warning: expected Forever (project 18), got", tostring(WOW_PROJECT_ID))
        end
        ns:InitOptions()
        return
    end

    if event == "PLAYER_LOGIN" then
        ns:InitRewardPanel()
        ns:InitSpokenPauseLabel()
        ns:InitAutoQuest()
        ns:InitOptions()
    end
end)

SLASH_BESTQUEST1 = "/bestquest"
SLASH_BESTQUEST2 = "/bq"
SlashCmdList.BESTQUEST = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")

    if msg == "" or msg == "options" or msg == "config" then
        ns:OpenOptions()
        return
    end

    if msg == "toggle" then
        ns.db.profile.enabled = not ns.db.profile.enabled
        ns:Print("enabled =", tostring(ns.db.profile.enabled))
        ns:RefreshRewardPanel()
        ns:RefreshOptionsPanel()
        return
    end

    if msg == "debug" then
        ns.db.profile.debug = not ns.db.profile.debug
        ns:Print("debug =", tostring(ns.db.profile.debug))
        return
    end

    local featureName, action = msg:match("^(%S+)%s*(%S*)$")
    local feature = featureName and FEATURES[featureName]
    if feature then
        if action == "" then
            ns:Print(feature.label, "=", tostring(ns.db.profile[feature.key]))
            return
        end

        local enabled = ParseEnableWord(action)
        if enabled == nil then
            ns:Print("usage: /bq " .. featureName .. " enable|disable")
            return
        end

        ns.db.profile[feature.key] = enabled
        ns:Print(feature.label, "=", tostring(enabled))
        ns:RefreshOptionsPanel()
        return
    end

    ns:Print("/bq options | toggle | debug | accept enable|disable | turnin enable|disable | spokendata enable|disable")
end
