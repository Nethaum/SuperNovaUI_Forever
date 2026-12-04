local addonName, SN = ...

--[[
    Profession goal: the recipes of the open window as data for the plan.

    Where the addon has no recipe data of its own (Retail), the plan is made from what the game says about the recipes the
    character has learned in the open profession window: the skill at which a recipe turns grey (`maxTrivialLevel`), how many
    points a craft gives now (`numSkillUps`) and the basic reagents (`GetRecipeSchematic`). Every number comes from the game,
    in any language, and only item ids are used.

    A recipe is taken as giving the same points per craft until it turns grey; the game only tells what it gives now, so
    this is an estimate and the plan says so.
]]

local Goals = SN.ProfessionGoal

local BASIC_REAGENT = 1 -- Enum.CraftingReagentType.Basic

local function BasicReagentType()
    return Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or BASIC_REAGENT
end

local function ItemIds(slot)
    local ids = {}

    for _, reagent in ipairs(slot.reagents or {}) do
        if type(reagent.itemID) == "number" then
            table.insert(ids, reagent.itemID)
        end
    end

    return ids
end

-- One row { count, itemID, itemID, ... } for a slot (the items are the qualities that can fill it); nil when an item cannot be
-- named, so that a recipe is never planned with a reagent left out.
local function SlotRow(slot)
    local ids = ItemIds(slot)

    if #ids == 0 then
        return nil
    end

    local row = { tonumber(slot.quantityRequired) or 1 }

    for _, itemID in ipairs(ids) do
        table.insert(row, itemID)
    end

    return row
end

-- The basic reagents of a recipe as rows; nil when the game does not say or a slot cannot be named.
local function ReagentRows(recipeID)
    if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic) then
        return nil
    end

    local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, recipeID, false)

    if not (ok and type(schematic) == "table") then
        return nil
    end

    local rows = {}

    for _, slot in ipairs(schematic.reagentSlotSchematics or {}) do
        if slot.reagentType == BasicReagentType() then
            local row = SlotRow(slot)

            if not row then
                return nil
            end

            table.insert(rows, row)
        end
    end

    return #rows > 0 and rows or nil
end

local function CanBePlanned(info)
    return type(info) == "table" and info.learned ~= false and info.craftable ~= false and not info.disabled
        and info.canSkillUp ~= false and type(info.name) == "string"
end

-- The plan row of a recipe: it gives its points until it turns grey. nil when the game gives no grey level or no reagents.
local function LiveRow(recipeID, info)
    local grey = tonumber(info.maxTrivialLevel)
    local mats = grey and ReagentRows(recipeID)

    if not mats then
        return nil
    end

    return { recipeID, info.name, min = 0, yellow = grey, grey = grey, ups = math.max(1, tonumber(info.numSkillUps) or 1), mats = mats }
end

-- The profession of the plan made from the open window: { recipes = { rows } }; nil when the window lists nothing to plan with.
function Goals:ReadLiveEntry()
    if not (C_TradeSkillUI and C_TradeSkillUI.GetAllRecipeIDs and C_TradeSkillUI.GetRecipeInfo) then
        return nil
    end

    local ok, ids = pcall(C_TradeSkillUI.GetAllRecipeIDs)
    local recipes = {}

    for _, recipeID in ipairs(ok and type(ids) == "table" and ids or {}) do
        local okInfo, info = pcall(C_TradeSkillUI.GetRecipeInfo, recipeID)
        local row = okInfo and CanBePlanned(info) and LiveRow(recipeID, info)

        if row then
            table.insert(recipes, row)
        end
    end

    return #recipes > 0 and { recipes = recipes } or nil
end
