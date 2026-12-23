local _, ns = ...

-- Primary main-stat map for Forever (secondary specs deferred).
local CLASS_MAIN_STAT = {
    WARRIOR = "ITEM_MOD_STRENGTH_SHORT",
    PALADIN = "ITEM_MOD_STRENGTH_SHORT",
    HUNTER = "ITEM_MOD_AGILITY_SHORT",
    ROGUE = "ITEM_MOD_AGILITY_SHORT",
    PRIEST = "ITEM_MOD_INTELLECT_SHORT",
    SHAMAN = "ITEM_MOD_INTELLECT_SHORT",
    MAGE = "ITEM_MOD_INTELLECT_SHORT",
    WARLOCK = "ITEM_MOD_INTELLECT_SHORT",
    DRUID = "ITEM_MOD_AGILITY_SHORT",
}

function ns:GetPlayerMainStatKey()
    local classFile = UnitClassBase("player")
    if not classFile then
        return nil
    end
    return CLASS_MAIN_STAT[classFile]
end

function ns:ItemHasMainStat(itemLink)
    if not itemLink then
        return false
    end

    local mainStat = self:GetPlayerMainStatKey()
    if not mainStat then
        return false
    end

    local stats = C_Item.GetItemStats(itemLink)
    if not stats then
        return false
    end

    local value = stats[mainStat]
    return type(value) == "number" and value > 0
end
