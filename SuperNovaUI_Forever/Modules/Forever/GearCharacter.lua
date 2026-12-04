local addonName, SN = ...

--[[
    Gear compare: the character as the game says it now, and the rates that turn a stat into something the character feels.

    The figures are read each time. The rates come from the game's own functions when this client has them; otherwise they are
    estimates for the Classic rules (marked as such in `Character.Sources`).
]]

local Items, Spec = SN.GearItems, SN.GearSpec
local Stat = Items.Stat

local Character = {}
SN.GearCharacter = Character

local MANA, MAIN_HAND, RANGED = 0, 16, 18
local SPELL_SCHOOL_MAGIC = 2 -- the school the game's panel uses for spell damage

-- The stats that give attack power, with the index the game numbers them by and the field of `Character.Now` holding the character's own.
Character.ATTACK_POWER_STATS = {
    { stat = Stat.STRENGTH, index = 1, now = "strength" },
    { stat = Stat.AGILITY, index = 2, now = "agility" },
}

-- Estimates for the Classic rules, for when the game gives no function for the rate.
local HEALTH_PER_STAMINA, MANA_PER_INTELLECT, ATTACK_POWER_PER_DAMAGE_PER_SECOND = 10, 15, 14
local ATTACK_POWER_PER_STAT = { -- per point of { strength, agility }
    WARRIOR = { 2, 0 }, PALADIN = { 2, 0 }, SHAMAN = { 2, 0 }, DRUID = { 2, 1 }, ROGUE = { 1, 1 }, HUNTER = { 0, 2 },
}
local ARMOR_CONSTANT, ARMOR_PER_LEVEL, MAXIMUM_REDUCTION = 400, 85, 75

-- The character now ------------------------------------------------------------------------------------------------------

local function IsHunter()
    return Spec.ClassToken() == "HUNTER"
end

local function PrimaryStat(index)
    return select(2, UnitStat("player", index))
end

-- Attack power the character has: the ranged one for a hunter.
local function AttackPower()
    local base, positive, negative = (IsHunter() and UnitRangedAttackPower or UnitAttackPower)("player")
    return base + positive + negative
end

-- The damage per second of the weapon the character uses (the ranged one for a hunter); 0 without one.
local function WeaponSpeed()
    local link = GetInventoryItemLink and GetInventoryItemLink("player", IsHunter() and RANGED or MAIN_HAND)
    return link and Items.StatsOf(link)[Stat.WEAPON_SPEED] or 0
end

local function DamagePower()
    return GetSpellBonusDamage and GetSpellBonusDamage(SPELL_SCHOOL_MAGIC) or 0
end

local function HealingPower()
    return GetSpellBonusHealing and GetSpellBonusHealing() or 0
end

function Character.Now()
    return {
        health = UnitHealthMax("player"),
        mana = UnitPowerMax("player", MANA),
        armor = select(2, UnitArmor("player")),
        level = UnitLevel("player"),
        attackPower = AttackPower(),
        weaponSpeed = WeaponSpeed(),
        damagePower = DamagePower(),
        healingPower = HealingPower(),
        strength = PrimaryStat(1),
        agility = PrimaryStat(2),
    }
end

-- The rates -------------------------------------------------------------------------------------------------------------

-- Attack power from a total of one stat: the game's function when it exists and answers. It answers for the form the character is in
-- (a druid in caster form gets none from agility), so when it says nothing for a stat that has a value the estimate of the class is
-- used: the build being compared may be one the character is not in.
function Character.AttackPowerFrom(index, total)
    local fromGame = GetAttackPowerForStat and GetAttackPowerForStat(index, total)

    if fromGame and fromGame > 0 then
        return fromGame
    end

    local rates = ATTACK_POWER_PER_STAT[Spec.ClassToken()] or { 0, 0 }
    return total * rates[index]
end

-- The share of damage cut by an armor value, from 0 to 1.
function Character.DamageCut(armor, level)
    if PaperDollFrame_GetArmorReduction then
        return PaperDollFrame_GetArmorReduction(armor, level) / 100
    end

    return math.min(armor / (armor + ARMOR_CONSTANT + ARMOR_PER_LEVEL * level), MAXIMUM_REDUCTION / 100)
end

function Character.HealthFrom(stamina)
    return stamina * HEALTH_PER_STAMINA
end

function Character.ManaFrom(intellect)
    return intellect * MANA_PER_INTELLECT
end

function Character.DamagePerSecondFrom(attackPower)
    return attackPower / ATTACK_POWER_PER_DAMAGE_PER_SECOND
end

-- Where the rates come from, for the report: { attackPower = bool, armor = bool } (true: from the game).
function Character.Sources()
    return { attackPower = GetAttackPowerForStat ~= nil, armor = PaperDollFrame_GetArmorReduction ~= nil }
end
