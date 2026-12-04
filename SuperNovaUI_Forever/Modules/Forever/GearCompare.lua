local addonName, SN = ...

--[[
    Gear compare: an item under the mouse against what the character wears.

    The game's own tooltip already lists, stat by stat, what changes if the item replaces what you wear. This adds only what the game
    does not know: the stats a talent makes worth more, with the value the talent gives, and, for each build (tab of the talent
    window), what the change is worth to its role. An item that no talent and no role say anything about gets nothing added. It only
    informs: it never equips anything, it does not know buffs.
]]

local Items, Builds, Value, Text = SN.GearItems, SN.GearBuilds, SN.GearValue, SN.GearText
local Stat = Items.Stat

local Compare = {}
SN.GearCompare = Compare

Compare.MODULE = "gear"

local NEUTRAL_MULTIPLIER = 1

-- The order the stats are listed in: the game's own order in its comparison (armor, strength, spirit, stamina as seen in the game;
-- where the game's place for agility and intellect was not seen, they stand beside strength), then the others by name.
local FIRST = { Stat.ARMOR, Stat.STRENGTH, Stat.AGILITY, Stat.INTELLECT, Stat.SPIRIT, Stat.STAMINA }

local function PositionOf(stat)
    for position, first in ipairs(FIRST) do
        if first == stat then
            return position
        end
    end

    return #FIRST + 1
end

local function InOrder(first, second)
    local one, two = PositionOf(first.stat), PositionOf(second.stat)

    if one ~= two then
        return one < two
    end

    return first.stat < second.stat
end

-- The stats of the worn items it would replace, added up: { [stat] = value }.
local function SumOfReplaced(replaced)
    local sum = {}

    for _, worn in ipairs(replaced) do
        for stat, value in pairs(worn.stats) do
            sum[stat] = (sum[stat] or 0) + value
        end
    end

    return sum
end

-- Every stat that differs: { { stat, change, effective } } in listing order. `effective` is the change with the talents' multiplier.
function Compare.Rows(newStats, replaced, multipliers)
    local old, rows, seen = SumOfReplaced(replaced), {}, {}

    for _, source in ipairs({ newStats, old }) do
        for stat in pairs(source) do
            local change = (newStats[stat] or 0) - (old[stat] or 0)

            if not seen[stat] and math.abs(change) >= Text.MINIMUM_CHANGE then
                table.insert(rows, { stat = stat, change = change, effective = change * (multipliers[stat] or NEUTRAL_MULTIPLIER) })
            end

            seen[stat] = true
        end
    end

    table.sort(rows, InOrder)
    return rows
end

-- The lines of the stats that the talents of a build change.
local function TalentLines(rows, multipliers)
    local lines = {}

    for _, row in ipairs(rows) do
        if (multipliers.stats[row.stat] or NEUTRAL_MULTIPLIER) ~= NEUTRAL_MULTIPLIER then
            table.insert(lines, Text.RowText(row))
        end
    end

    return lines
end

-- The lines to add to the tooltip of an item: the stats a talent of the active build changes, then one line for each build that has
-- a role. `item` = { link, equipLocation }; `builds` from GearBuilds, each with a `view` (GearValue.View), nil when its role is not
-- known.
function Compare.Lines(item, builds)
    local replaced = Items.Replaced(item.equipLocation)

    if not replaced then
        return {}
    end

    local stats = Items.StatsOf(item.link)
    local lines, verdicts = {}, {}

    for _, build in ipairs(builds) do
        local rows = Compare.Rows(stats, replaced, build.multipliers.stats)
        local verdict = build.view and Value.Verdict(build.view.role, rows, build.view.current)

        if build.active then
            lines = TalentLines(rows, build.multipliers)
        end

        if verdict then
            table.insert(verdicts, Text.VerdictText(verdict, build.slot, build.view.icon))
        end
    end

    for _, text in ipairs(verdicts) do
        table.insert(lines, text)
    end

    if #lines > 0 then
        table.insert(lines, 1, " ")
    end

    return lines
end

-- The tooltip ---------------------------------------------------------------------------------------------------------

local function ItemOf(link)
    local equipLocation = select(9, Items.InfoOf(link))
    return { link = link, equipLocation = equipLocation or "" }
end

local function IsOneOfOurTooltips(tooltip)
    return tooltip == GameTooltip or tooltip == ItemRefTooltip
end

-- The builds with the specialization of each.
local function ViewedBuilds()
    local builds = Builds.List()

    for _, build in ipairs(builds) do
        build.view = Value.View(build.multipliers.ranks)
    end

    return builds
end

function Compare.OnTooltip(tooltip)
    if not (SN:IsModuleEnabled(Compare.MODULE) and IsOneOfOurTooltips(tooltip)) then
        return
    end

    local _, link = tooltip:GetItem()

    if not link or Items.IsWorn(link) then
        return
    end

    local lines = Compare.Lines(ItemOf(link), ViewedBuilds())

    for _, line in ipairs(lines) do
        tooltip:AddLine(line)
    end

    if #lines > 0 then
        tooltip:Show()
    end
end

function Compare.Hook()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, Compare.OnTooltip)
    end
end
