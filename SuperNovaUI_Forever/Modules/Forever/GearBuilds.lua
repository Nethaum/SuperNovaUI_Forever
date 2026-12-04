local addonName, SN = ...

--[[
    Gear compare: the builds of the character, one for each tab of the talent window (Principal and Secundário).

    The game gives the talents of the active tab only, and the talents of a tab cannot change while it is not active. So the talents of
    each tab are remembered (per character) whenever it is the active one, and the remembered ones stand for it after. A tab that was
    never active with this addon has no talents.
]]

local Effects = SN.GearEffects

local Builds = {}
SN.GearBuilds = Builds

-- A call that the game may refuse with an error (some clients throw on talent group functions they do not use): its result or nil.
local function Safe(call, ...)
    local ok, result = pcall(call, ...)
    return ok and result or nil
end

-- How many talent groups (tabs) the character has, nil when the game does not say.
local function GroupCount()
    local count = GetNumSpecGroups or GetNumTalentGroups
    return count and Safe(count)
end

local function ActiveGroup()
    local active = (C_SpecializationInfo and C_SpecializationInfo.GetActiveSpecGroup) or GetActiveSpecGroup or GetActiveTalentGroup
    return active and Safe(active) or 1
end

local function Remember(slot, ranks)
    SN.charDB.gearTabs = SN.charDB.gearTabs or {}
    SN.charDB.gearTabs[slot] = ranks
end

local function Remembered(slot)
    return SN.charDB.gearTabs and SN.charDB.gearTabs[slot]
end

-- The talents of a tab: read from the game when it is the active one (and remembered), else the remembered ones.
local function RanksOf(slot, active)
    local ranks = active and Effects.ReadRanks() or Remembered(slot)

    if active and ranks then
        Remember(slot, ranks)
    end

    return ranks
end

-- The builds, in the order of the tabs: { { slot, active, multipliers } } (multipliers from GearEffects).
function Builds.List()
    local data, activeSlot = Effects.TalentData(), ActiveGroup()
    local builds = {}

    for slot = 1, GroupCount() or 1 do
        local active = slot == activeSlot
        table.insert(builds, { slot = slot, active = active, multipliers = Effects.Multipliers(RanksOf(slot, active), data) })
    end

    return builds
end
