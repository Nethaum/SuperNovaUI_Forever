local addonName, SN = ...

--[[
    Gear compare: the items.

    What the game says about a piece of gear and where it goes: its stats, the slots its kind of item can take, and the item that would be
    replaced. Only ids and the game's own constants are used (equipment location); no name is compared.
]]

local Items = {}
SN.GearItems = Items

-- The names the game gives the stats of an item (the keys of GetItemStats), used by the whole of Gear compare.
Items.Stat = {
    STRENGTH = "ITEM_MOD_STRENGTH_SHORT", AGILITY = "ITEM_MOD_AGILITY_SHORT", STAMINA = "ITEM_MOD_STAMINA_SHORT",
    INTELLECT = "ITEM_MOD_INTELLECT_SHORT", SPIRIT = "ITEM_MOD_SPIRIT_SHORT",
    ARMOR = "RESISTANCE0_NAME", ATTACK_POWER = "ITEM_MOD_ATTACK_POWER_SHORT", WEAPON_SPEED = "ITEM_MOD_DAMAGE_PER_SECOND_SHORT",
    -- the "Equip: increases healing / damage done" effects are listed among the stats
    HEALING_DONE = "ITEM_MOD_SPELL_HEALING_DONE_SHORT", DAMAGE_DONE = "ITEM_MOD_SPELL_DAMAGE_DONE_SHORT", SPELL_POWER = "ITEM_MOD_SPELL_POWER_SHORT",
}

-- The inventory slots an equipment location can go in.
local SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 }, INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 },
    INVTYPE_WAIST = { 6 }, INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 }, INVTYPE_HAND = { 10 },
    INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 }, INVTYPE_CLOAK = { 15 },
    INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 }, INVTYPE_2HWEAPON = { 16, 17 },
    INVTYPE_SHIELD = { 17 }, INVTYPE_WEAPONOFFHAND = { 17 }, INVTYPE_HOLDABLE = { 17 },
    INVTYPE_RANGED = { 18 }, INVTYPE_RANGEDRIGHT = { 18 }, INVTYPE_THROWN = { 18 }, INVTYPE_RELIC = { 18 },
}

-- Of these, the item takes the place of just one of the slots (the weakest); the others take the place of all of them.
local TAKES_ONE_OF_SLOTS = { INVTYPE_FINGER = true, INVTYPE_TRINKET = true }

function Items.SlotsFor(equipLocation)
    return SLOTS[equipLocation]
end

-- What the game says about an item (name, link, quality, levels, equipment location, class...): the same values as GetItemInfo,
-- from whichever of the two functions this client has.
function Items.InfoOf(link)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo

    if get then
        return get(link)
    end
end

-- The stats of an item as the game gives them: { ITEM_MOD_STRENGTH_SHORT = 8, ... } (nothing for an item without any).
function Items.StatsOf(link)
    local read = (C_Item and C_Item.GetItemStats) or GetItemStats
    return link and read and read(link) or {}
end

local function Total(stats)
    local sum = 0

    for _, value in pairs(stats) do
        sum = sum + value
    end

    return sum
end

local function WornLink(slot)
    return GetInventoryItemLink and GetInventoryItemLink("player", slot)
end

-- The worn items an item would replace: { { slot, link, stats } }; an empty slot has no link and no stats.
function Items.Replaced(equipLocation)
    local slots = SLOTS[equipLocation]

    if not slots then
        return nil
    end

    local worn = {}

    for _, slot in ipairs(slots) do
        local link = WornLink(slot)
        table.insert(worn, { slot = slot, link = link, stats = Items.StatsOf(link) })
    end

    if not TAKES_ONE_OF_SLOTS[equipLocation] then
        return worn
    end

    table.sort(worn, function(first, second)
        return Total(first.stats) < Total(second.stats)
    end)

    return { worn[1] }
end

local LAST_SLOT = 19

-- Is this item one the character wears? The game's own question when this client has it, else the worn links are compared.
function Items.IsWorn(link)
    local ask = (C_Item and C_Item.IsEquippedItem) or IsEquippedItem

    if ask then
        return ask(link) and true or false
    end

    for slot = 1, LAST_SLOT do
        if WornLink(slot) == link then
            return true
        end
    end

    return false
end
