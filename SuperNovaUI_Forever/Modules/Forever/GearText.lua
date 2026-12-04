local addonName, SN = ...

--[[
    Gear compare: the words and numbers the player reads, in the game's language.

    The lines of the tooltip: a stat a talent changes ("+7.7 Intellect (with your talents)") and what a change is worth to a build
    ("Primary: -3.5% (healing -5.3%)"). Nothing here decides anything: it only says what the other files worked out.
]]

local Text = {}
SN.GearText = Text

local GREEN, RED, GREY = "|cff40ff40", "|cffff6060", "|cffb0b0b0"
local ICON_SIZE = 14
local CLASS_ICONS, CLASS_ICONS_SIZE = "Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES", 256
local SLOT_NAMES = { { "Primary", "Principal" }, { "Secondary", "Secundário" } } -- the tabs of the talent window

Text.MINIMUM_CHANGE = 0.05 -- a smaller change than this is no change

function Text.L(enUS, ptBR)
    return SN:Loc({ enUS = enUS, ptBR = ptBR })
end

local L = Text.L

-- Numbers -----------------------------------------------------------------------------------------------------------------

-- A number for the player: whole when it is whole, one decimal otherwise, with the decimal mark of the game's language.
local function FormatNumber(number)
    local text = number == math.floor(number) and string.format("%d", number) or string.format("%.1f", number)

    if GetLocale() == "ptBR" then
        text = string.gsub(text, "%.", ",")
    end

    return text
end

local function Signed(number)
    return (number > 0 and "+" or "") .. FormatNumber(number)
end

local function Percent(number)
    return Signed(math.floor(number * 10 + 0.5) / 10) .. "%"
end

local function ColorOf(percent)
    return math.abs(percent) < Text.MINIMUM_CHANGE and GREY or (percent > 0 and GREEN or RED)
end

-- A stat a talent changes ------------------------------------------------------------------------------------------------

local function StatName(stat)
    return _G[stat] or stat
end

-- The value with the talent (the game already shows the plain one).
function Text.RowText(row)
    return string.format("%s%s %s|r %s(%s)|r", ColorOf(row.effective), Signed(row.effective), StatName(row.stat), GREY, L("with your talents", "com seus talentos"))
end

-- What a change is worth to a build ---------------------------------------------------------------------------------------

-- The icon in front of a line (see GearSpec.Of): a file of the game, or the class's icon cut from the sheet.
local function IconText(icon)
    if not icon then
        return ""
    end

    if icon.file then
        return string.format("|T%d:%d|t ", icon.file, ICON_SIZE)
    end

    local left, right, top, bottom = unpack(icon.coords)
    local size = CLASS_ICONS_SIZE

    return string.format("|T%s:%d:%d:0:0:%d:%d:%d:%d:%d:%d|t ", CLASS_ICONS, ICON_SIZE, ICON_SIZE, size, size, left * size, right * size, top * size, bottom * size)
end

local function WhatText(what)
    return ({
        effectiveHealth = L("effective health", "vida efetiva"), damagePerSecond = L("damage per second", "dano por segundo"),
        healingPower = L("healing", "cura"), damagePower = L("spell damage", "dano mágico"), mana = L("mana", "mana"),
    })[what]
end

-- The parts that changed, "name value" each, in grey and color (a part that does not change is not listed: it still counts in the mean).
local function ChangedParts(components)
    local parts = {}

    for _, component in ipairs(components) do
        if math.abs(component.percent) >= Text.MINIMUM_CHANGE then
            table.insert(parts, string.format("%s %s%s|r", WhatText(component.what), ColorOf(component.percent), Percent(component.percent)))
        end
    end

    return parts
end

-- The line of what the change is worth to the role of a build (see GearValue): the icon of its specialization, the name of its tab,
-- the combined change and each part.
function Text.VerdictText(verdict, slot, icon)
    local name = SLOT_NAMES[slot]
    local start = string.format("%s%s:", IconText(icon), L(name[1], name[2]))

    if #verdict.components == 1 then -- the combined figure would be the part again: say what it measures, once
        return string.format("%s %s%s|r %s%s|r", start, GREY, WhatText(verdict.components[1].what), ColorOf(verdict.percent), Percent(verdict.percent))
    end

    local text = string.format("%s %s%s|r", start, ColorOf(verdict.percent), Percent(verdict.percent))
    local parts = ChangedParts(verdict.components)

    return #parts > 0 and string.format("%s %s(%s)|r", text, GREY, table.concat(parts, ", ")) or text
end
