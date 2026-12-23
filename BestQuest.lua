local ADDON_NAME, ns = ...

BestQuest = ns

ns.NAME = ADDON_NAME
ns.VERSION = C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "0.1.0"

-- Forever reports WOW_PROJECT_CAMELOT (18). Older beta builds lied as MAINLINE (1).
ns.isForever = WOW_PROJECT_ID == (WOW_PROJECT_CAMELOT or 18)

local defaults = {
    profile = {
        enabled = true,
        debug = false,
    },
}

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
        return
    end

    if event == "PLAYER_LOGIN" then
        ns:InitRewardPanel()
    end
end)

SLASH_BESTQUEST1 = "/bestquest"
SLASH_BESTQUEST2 = "/bq"
SlashCmdList.BESTQUEST = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")

    if msg == "toggle" then
        ns.db.profile.enabled = not ns.db.profile.enabled
        ns:Print("enabled =", tostring(ns.db.profile.enabled))
        ns:RefreshRewardPanel()
        return
    end

    if msg == "debug" then
        ns.db.profile.debug = not ns.db.profile.debug
        ns:Print("debug =", tostring(ns.db.profile.debug))
        return
    end

    ns:Print("/bq toggle | debug")
end
