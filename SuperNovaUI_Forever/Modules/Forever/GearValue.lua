local addonName, SN = ...

--[[
    Gear compare: what a change of stats is worth to a build.

    The worth is measured in components, each a change in percent of one thing the role cares about (how much damage it takes before
    dying, damage per second, healing, mana...), starting from the character's own figures, then combined by weights. The weights are
    a judgement: survival counts double for a tank, and for a caster or a healer the spell power counts double against mana.
]]

local Items, Spec, Character = SN.GearItems, SN.GearSpec, SN.GearCharacter
local Stat, Role = Items.Stat, Spec.Role

local Value = {}
SN.GearValue = Value

local HEALING_POWER = { Stat.HEALING_DONE, Stat.SPELL_POWER }
local DAMAGE_POWER = { Stat.DAMAGE_DONE, Stat.SPELL_POWER }

-- The change of a stat as the build counts it (with its talents), 0 when the item does not change it.
local function EffectiveOf(rows, stat)
    return rows[stat] and rows[stat].effective or 0
end

local function Percent(change, base)
    return change / base * 100
end

-- Components. Each is { what, percent }, nil when its starting figure is not known (a divisor of zero). ------------------------

-- Attack power the stats give, with the attack power the item gives itself.
local function AttackPowerChange(rows, now)
    local change = EffectiveOf(rows, Stat.ATTACK_POWER)

    for _, primary in ipairs(Character.ATTACK_POWER_STATS) do
        local total = now[primary.now]
        change = change + Character.AttackPowerFrom(primary.index, total + EffectiveOf(rows, primary.stat)) - Character.AttackPowerFrom(primary.index, total)
    end

    return change
end

-- The damage per second of the character: the weapon's plus a fourteenth of the attack power. It changes with the weapon's damage per
-- second (when the item is one) and with the attack power the stats give.
local function DamagePerSecond(rows, now)
    local before = now.weaponSpeed + Character.DamagePerSecondFrom(now.attackPower)
    local change = EffectiveOf(rows, Stat.WEAPON_SPEED) + Character.DamagePerSecondFrom(AttackPowerChange(rows, now))

    return before > 0 and { what = "damagePerSecond", percent = Percent(change, before) } or nil
end

-- The damage the character can take before dying: its health over the share of damage that gets through.
local function EffectiveHealth(rows, now)
    local before = now.health / (1 - Character.DamageCut(now.armor, now.level))
    local after = (now.health + Character.HealthFrom(EffectiveOf(rows, Stat.STAMINA))) / (1 - Character.DamageCut(now.armor + EffectiveOf(rows, Stat.ARMOR), now.level))

    return { what = "effectiveHealth", percent = Percent(after - before, before) }
end

-- The change of a spell power (healing or damage) as a share of the character's own.
local function PowerOf(what, stats, rows, now)
    local change = 0

    for _, stat in ipairs(stats) do
        change = change + EffectiveOf(rows, stat)
    end

    return now[what] > 0 and { what = what, percent = Percent(change, now[what]) } or nil
end

local function Healing(rows, now)
    return PowerOf("healingPower", HEALING_POWER, rows, now)
end

local function SpellDamage(rows, now)
    return PowerOf("damagePower", DAMAGE_POWER, rows, now)
end

local function Mana(rows, now)
    return now.mana > 0 and { what = "mana", percent = Percent(Character.ManaFrom(EffectiveOf(rows, Stat.INTELLECT)), now.mana) } or nil
end

-- What each role cares about and how much.
local COMPONENTS_OF_ROLE = {
    [Role.TANK] = { { EffectiveHealth, 2 }, { DamagePerSecond, 1 } },
    [Role.DAMAGE] = { { DamagePerSecond, 1 } },
    [Role.CASTER] = { { SpellDamage, 2 }, { Mana, 1 } },
    [Role.HEALER] = { { Healing, 2 }, { Mana, 1 } },
}

-- The verdict -----------------------------------------------------------------------------------------------------------

local function ByStat(rows)
    local byStat = {}

    for _, row in ipairs(rows) do
        byStat[row.stat] = row
    end

    return byStat
end

-- What the change is worth to the role: { role, percent (the weighted mean), components = { { what, percent } } }; nil when nothing
-- could be measured. `rows` are the differences of stats (GearCompare.Rows), `now` the character (Character.Now).
function Value.Verdict(role, rows, now)
    local byStat = ByStat(rows)
    local verdict = { role = role, components = {}, percent = 0 }
    local weights = 0

    for _, entry in ipairs(COMPONENTS_OF_ROLE[role] or {}) do
        local component, weight = entry[1](byStat, now), entry[2]

        if component then
            table.insert(verdict.components, component)
            verdict.percent = verdict.percent + component.percent * weight
            weights = weights + weight
        end
    end

    if weights == 0 then
        return nil
    end

    verdict.percent = verdict.percent / weights
    return verdict
end

-- The specialization (role and icon) of a build and the character's current figures, or nil when its role is not known.
function Value.View(ranks)
    local spec = Spec.Of(ranks)
    return spec and { role = spec.role, icon = spec.icon, current = Character.Now() } or nil
end
