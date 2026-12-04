local addonName, SN = ...

--[[
    Gear compare: the specialization of a build.

    The specialization is the talent tree with the most points (which tree a talent belongs to comes from Data/StatEffects.lua). The
    game gives no role for a tree, so the role of each of the 27 trees is a table here. Trees that tie give a role when they share
    one (Arms and Fury), and none when they do not (Arms and Protection): that is not guessed.
]]

local Spec = {}
SN.GearSpec = Spec

local DAMAGE, TANK, CASTER, HEALER = "damage", "tank", "caster", "healer"
Spec.Role = { DAMAGE = DAMAGE, TANK = TANK, CASTER = CASTER, HEALER = HEALER }

-- The role of each talent tree (the game's talent tab ids). A Feral druid is counted as damage (it is also the tank of the class:
-- one tree, two roles).
local ROLE_OF_TAB = {
    [161] = DAMAGE, [164] = DAMAGE, [163] = TANK, -- Warrior: Arms, Fury, Protection
    [381] = DAMAGE, [382] = HEALER, [383] = TANK, -- Paladin: Retribution, Holy, Protection
    [361] = DAMAGE, [362] = DAMAGE, [363] = DAMAGE, -- Hunter: Beast Mastery, Survival, Marksmanship
    [181] = DAMAGE, [182] = DAMAGE, [183] = DAMAGE, -- Rogue: Combat, Assassination, Subtlety
    [201] = HEALER, [202] = HEALER, [203] = CASTER, -- Priest: Discipline, Holy, Shadow
    [261] = CASTER, [262] = HEALER, [263] = DAMAGE, -- Shaman: Elemental, Restoration, Enhancement
    [41] = CASTER, [61] = CASTER, [81] = CASTER, -- Mage: Fire, Frost, Arcane
    [301] = CASTER, [302] = CASTER, [303] = CASTER, -- Warlock: Destruction, Affliction, Demonology
    [281] = DAMAGE, [282] = HEALER, [283] = CASTER, -- Druid: Feral, Restoration, Balance
}

function Spec.ClassToken()
    return select(2, UnitClass("player"))
end

local function PointsByTab(ranks, tabs)
    local points = {}

    for definition, rank in pairs(ranks or {}) do
        local tab = tabs[definition]

        if tab then
            points[tab] = (points[tab] or 0) + rank
        end
    end

    return points
end

local function TabsWithMostPoints(points)
    local leaders, bestPoints = {}, 0

    for tab, sum in pairs(points) do
        if sum > bestPoints then
            leaders, bestPoints = { tab }, sum
        elseif sum == bestPoints then
            table.insert(leaders, tab)
        end
    end

    return leaders
end

-- The talent trees with the most points: a list of tab ids (more than one when trees tie); empty when no talent is known.
function Spec.LeadersOf(ranks, tabs)
    return TabsWithMostPoints(PointsByTab(ranks, tabs or (SN.StatEffects and SN.StatEffects.tabs) or {}))
end

-- The role the leading trees all have; nil when they differ or there is none.
local function RoleOfLeaders(leaders)
    local role = ROLE_OF_TAB[leaders[1]]

    for _, tab in ipairs(leaders) do
        if ROLE_OF_TAB[tab] ~= role then
            return nil
        end
    end

    return role
end

function Spec.RoleOf(ranks)
    return RoleOfLeaders(Spec.LeadersOf(ranks))
end

-- The icon of a build: the one of its talent tree when one tree leads ({ file = id }), else the class's own ({ coords = { left, right,
-- top, bottom } } in the sheet of class icons); nil when the client has none.
local function IconOf(leaders)
    local icons = SN.StatEffects and SN.StatEffects.icons or {}

    if #leaders == 1 and icons[leaders[1]] then
        return { file = icons[leaders[1]] }
    end

    local coords = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[Spec.ClassToken()]
    return coords and { coords = coords } or nil
end

-- The specialization of a build: { role, icon }; nil when its role is not known (no talent points, or trees of different roles tie).
function Spec.Of(ranks)
    local leaders = Spec.LeadersOf(ranks)
    local role = RoleOfLeaders(leaders)

    return role and { role = role, icon = IconOf(leaders) } or nil
end
