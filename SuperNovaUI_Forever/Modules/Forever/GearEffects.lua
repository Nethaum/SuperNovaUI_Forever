local addonName, SN = ...

--[[
    Gear compare: what the character's talents do to the value of stats.

    A few talents make a stat worth more (+10% Intellect) or attack power (+5%). Which ones, and by how much at each rank, comes from
    Data/StatEffects.lua, made from the game's own tables. Which talents the character has, and at what rank, is read from the game
    each time (C_Traits), so a respec or a patch is seen at once.

    The numbers are used as multipliers of the stats an item gives. Percentages from different talents multiply each other.
]]

local Stat = SN.GearItems.Stat

local Effects = {}
SN.GearEffects = Effects

local AURA_STAT_PERCENT, AURA_ATTACK_POWER_PERCENT = 137, 166

-- The stats an effect of the data applies to: one bit each in `misc`.
local STAT_OF_BIT = {
    [1] = Stat.STRENGTH, [2] = Stat.AGILITY, [4] = Stat.STAMINA, [8] = Stat.INTELLECT, [16] = Stat.SPIRIT,
}

-- Is this bit set in the number (its binary form)?
local function HasBit(number, bit)
    return math.floor(number / bit) % 2 == 1
end

function Effects.StatsOf(aura, misc)
    if aura == AURA_ATTACK_POWER_PERCENT then
        return { Stat.ATTACK_POWER }
    end

    local stats = {}

    for bit, stat in pairs(STAT_OF_BIT) do
        if aura == AURA_STAT_PERCENT and HasBit(misc, bit) then
            table.insert(stats, stat)
        end
    end

    table.sort(stats)
    return stats
end

-- The talents the character has: { [traitDefinitionID] = rank }, read from the game; nil when the game gives no talents.
local function ActiveRank(node)
    return node.activeRank or node.currentRank or 0
end

local function DefinitionOf(configID, node)
    local entryID = (node.activeEntry and node.activeEntry.entryID) or (node.entryIDs and node.entryIDs[1])
    local entry = entryID and C_Traits.GetEntryInfo(configID, entryID)
    return entry and entry.definitionID
end

local function RanksOfTree(configID, treeID, ranks)
    for _, nodeID in ipairs(C_Traits.GetTreeNodes(treeID) or {}) do
        local node = C_Traits.GetNodeInfo(configID, nodeID)
        local rank = node and ActiveRank(node) or 0
        local definition = rank > 0 and DefinitionOf(configID, node)

        if definition then
            ranks[definition] = rank
        end
    end
end

-- The talents of a build: the active one, or the one of `configID`.
function Effects.ReadRanks(configID)
    if not (C_ClassTalents and C_ClassTalents.GetActiveConfigID and C_Traits) then
        return nil
    end

    configID = configID or C_ClassTalents.GetActiveConfigID()
    local config = configID and C_Traits.GetConfigInfo(configID)

    if not config then
        return nil
    end

    local ranks = {}

    for _, treeID in ipairs(config.treeIDs or {}) do
        RanksOfTree(configID, treeID, ranks)
    end

    return ranks
end

-- The multipliers of the stats and how many talents could not be counted: { stats = { [stat] = multiplier }, unknown = n, counted = { ids }, ranks = the talents read }.
-- `data` is SN.StatEffects.talents; a talent the data has no value for at the rank the character has is counted as unknown.
function Effects.Multipliers(ranks, data)
    local result = { stats = {}, unknown = 0, counted = {}, ranks = ranks or {} }

    for definition, rank in pairs(ranks or {}) do
        for _, effect in ipairs(data[definition] or {}) do
            local aura, misc, values = effect[1], effect[2], effect[3]
            local percent = values[rank]

            if percent then
                for _, stat in ipairs(Effects.StatsOf(aura, misc)) do
                    result.stats[stat] = (result.stats[stat] or 1) * (1 + percent / 100)
                end

                table.insert(result.counted, definition)
            else
                result.unknown = result.unknown + 1
            end
        end
    end

    return result
end

function Effects.TalentData()
    return SN.StatEffects and SN.StatEffects.talents or {}
end

-- The multipliers of the active build.
function Effects.Active()
    return Effects.Multipliers(Effects.ReadRanks(), Effects.TalentData())
end

-- Are the data from another build of the game than the one running? Returns the data's build and the game's, or nil when they match.
function Effects.OtherBuild()
    local dataBuild = SN.StatEffects and SN.StatEffects.build
    local gameBuild = select(2, GetBuildInfo())
    local dataNumber = dataBuild and string.match(dataBuild, "(%d+)$") -- "1.60.1.71139" is build 71139

    if dataNumber and gameBuild and dataNumber ~= tostring(gameBuild) then
        return dataBuild, gameBuild
    end
end
