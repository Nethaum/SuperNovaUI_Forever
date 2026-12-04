local addonName, SN = ...

--[[
    What the panel knows about modules.

    A module describes itself with `module.info` before it registers:

        info = {
            category = "pets",                 -- one of SN.categories
            kind = "fix",                      -- "fix", "compat", "feature" or "core" (a page that cannot be turned off)
            requiresAddon = "Rematch",         -- optional: the module only does something when this addon is installed
            conflictsWith = { "OtherAddon" },  -- optional: installed addons that already do what the module does
            isUseful = function(module) end,   -- optional: return false when the module has nothing to do for this player
            name = { enUS = "...", ptBR = "..." },
            desc = { enUS = "...", ptBR = "..." },
            options = { ... },                 -- optional, see Panel/Options.lua
            BuildPage = function(page) end,    -- optional: draws the whole right side by hand
            GetStatus = function(module) return "active" | "warning", text end,   -- optional
            help = { "/snui x - what x does" },  -- optional: lines for /snui help
        }

    Optional module hooks: Initialize(), SetEnabled(on) (start or stop on the fly), OnToggled(on) (called on every change of
    the switch, also when a reload is needed), OnOptionChanged(key, value), HandleCommand(arg).

    A module is on by default, except when it would be useless or would duplicate an addon the player already runs
    (no addon it needs, a conflicting addon, or isUseful returning false): then it starts off. That is only a default:
    SN:ResolveDefaultEnabled recomputes it on every load until the player touches the switch, and from that moment
    (settings.chosen) the choice is kept. SN:SetModuleEnabled saves the choice and, when the module cannot
    start or stop on the fly (no module:SetEnabled), remembers that a reload is needed.
]]

SN.categories = {
    { id = "general", name = "cat_general" },
    { id = "compat", name = "cat_compat" },
    { id = "groups", name = "cat_groups" },
    { id = "pets", name = "cat_pets" },
    { id = "interface", name = "cat_interface" },
    { id = "tools", name = "cat_tools" },
}

SN.pendingReload = SN.pendingReload or {}

local KIND_STRINGS = {
    core = "kind_core",
    fix = "kind_fix",
    compat = "kind_compat",
    feature = "kind_feature",
}

function SN:GetKindText(kind)
    return self:T(KIND_STRINGS[kind] or "kind_feature")
end

function SN:IsAddonInstalled(addon)
    if not addon then
        return true
    end

    if C_AddOns and C_AddOns.DoesAddOnExist then
        return C_AddOns.DoesAddOnExist(addon) and true or false
    end

    if GetAddOnInfo then
        local foundName, _, _, _, reason = GetAddOnInfo(addon)
        return foundName ~= nil and reason ~= "MISSING"
    end

    return false
end

-- Installed and not disabled in the character's AddOns list (when the game cannot say, installed is enough).
function SN:IsAddonRunning(addon)
    if not self:IsAddonInstalled(addon) then
        return false
    end

    local player = UnitName and UnitName("player")

    if C_AddOns and C_AddOns.GetAddOnEnableState then
        local ok, state = pcall(C_AddOns.GetAddOnEnableState, addon, player)

        if ok and type(state) == "number" then
            return state > 0
        end
    elseif GetAddOnEnableState then
        local ok, state = pcall(GetAddOnEnableState, player, addon)

        if ok and type(state) == "number" then
            return state > 0
        end
    end

    return true
end

function SN:GetInfo(moduleName)
    local module = self.modules[moduleName]
    return module and module.info or nil
end

function SN:GetModuleDisplayName(moduleName)
    local info = self:GetInfo(moduleName)
    return self:Loc(info and info.name or moduleName)
end

-- Core pages are never switched; every other module can be.
function SN:IsToggleable(moduleName)
    local info = self:GetInfo(moduleName)
    return info ~= nil and info.kind ~= "core"
end

function SN:IsModuleEnabled(moduleName)
    if not self:IsToggleable(moduleName) then
        return true
    end

    local settings = self:GetModuleSettings(moduleName)
    return settings == nil or settings.enabled ~= false
end

-- The addon a module works on is installed (or the module needs none).
function SN:IsModuleAvailable(moduleName)
    local info = self:GetInfo(moduleName)
    return info == nil or self:IsAddonInstalled(info.requiresAddon)
end

-- Addons the player runs that already do what the module does (info.conflictsWith).
function SN:GetModuleConflicts(moduleName)
    local info = self:GetInfo(moduleName)
    local found = {}

    for _, addon in ipairs(info and info.conflictsWith or {}) do
        if self:IsAddonRunning(addon) then
            table.insert(found, addon)
        end
    end

    return found
end

-- Should the module start on for this player: it has what it needs, nothing else covers it, and it has work to do.
function SN:IsModuleRecommended(moduleName)
    if not self:IsToggleable(moduleName) then
        return true
    end

    local info = self:GetInfo(moduleName)

    if not self:IsModuleAvailable(moduleName) or #self:GetModuleConflicts(moduleName) > 0 then
        return false
    end

    if info.isUseful then
        local ok, useful = pcall(info.isUseful, self.modules[moduleName])

        if ok and useful == false then
            return false
        end
    end

    return true
end

-- A module the player never switched follows the recommendation; one they switched keeps their choice.
function SN:ResolveDefaultEnabled()
    for _, moduleName in ipairs(self:GetToggleableModules()) do
        local settings = self:GetModuleSettings(moduleName)

        if settings and not settings.chosen then
            settings.enabled = self:IsModuleRecommended(moduleName)
        end
    end
end

function SN:GetRecommendedModules()
    local list = {}

    for _, moduleName in ipairs(self:GetToggleableModules()) do
        if self:IsModuleRecommended(moduleName) then
            table.insert(list, moduleName)
        end
    end

    return list
end

function SN:IsModuleRunnable(moduleName)
    return self:IsModuleEnabled(moduleName) and self:IsModuleAvailable(moduleName)
end

function SN:IsModuleActive(moduleName)
    return self.activeModules[moduleName] == true
end

-- "active", "disabled", "missing", "pending" or "warning", plus an optional detail text.
function SN:GetModuleStatus(moduleName)
    local module = self.modules[moduleName]
    local info = self:GetInfo(moduleName)

    if not module or not info then
        return "disabled"
    end

    if not self:IsToggleable(moduleName) then
        return "active"
    end

    if self.pendingReload[moduleName] then
        return "pending"
    end

    if not self:IsModuleAvailable(moduleName) then
        return "missing"
    end

    if not self:IsModuleEnabled(moduleName) then
        return "disabled"
    end

    local conflicts = self:GetModuleConflicts(moduleName)

    if #conflicts > 0 then
        return "warning", self:T("status_conflict", table.concat(conflicts, ", "))
    end

    if info.GetStatus then
        local ok, status, text = pcall(info.GetStatus, module)

        if ok and status then
            return status, text
        end
    end

    return "active"
end

function SN:GetStatusText(status)
    return self:T("status_" .. tostring(status))
end

-- Starts or stops a module on the fly; false when it cannot (no module:SetEnabled), then a reload is needed.
local function ApplyOnTheFly(moduleName, module, shouldRun)
    if not module.SetEnabled then
        return false
    end

    module:SetEnabled(shouldRun)

    if shouldRun then
        SN:ActivateModule(moduleName)
    else
        SN.activeModules[moduleName] = nil
    end

    return true
end

-- Turns a module on or off. Returns true when it took effect right away, false when a reload is needed.
-- A change the player makes is remembered as their choice; `asDefault` is for the addon's own recommendation.
function SN:SetModuleEnabled(moduleName, enabled, asDefault)
    local settings = self:GetModuleSettings(moduleName)
    local module = self.modules[moduleName]

    if not self:IsToggleable(moduleName) or not settings or not module then
        return true
    end

    enabled = enabled and true or false
    settings.enabled = enabled
    if not asDefault then
        settings.chosen = true
    end

    if module.OnToggled then
        module:OnToggled(enabled)
    end

    local shouldRun = enabled and self:IsModuleAvailable(moduleName)
    local tookEffect = shouldRun == self:IsModuleActive(moduleName) or ApplyOnTheFly(moduleName, module, shouldRun)

    self.pendingReload[moduleName] = (not tookEffect) or nil
    self:NotifyChange()
    return tookEffect
end

-- Every module the user can switch (core pages are not in this list).
function SN:GetToggleableModules()
    local list = {}

    for _, moduleName in ipairs(self.moduleOrder) do
        if self:IsToggleable(moduleName) then
            table.insert(list, moduleName)
        end
    end

    return list
end

function SN:SetAllEnabled(enabled)
    for _, moduleName in ipairs(self:GetToggleableModules()) do
        self:SetModuleEnabled(moduleName, enabled)
    end
end

function SN:CountEnabledModules()
    local total, enabled = 0, 0

    for _, moduleName in ipairs(self:GetToggleableModules()) do
        total = total + 1

        if self:IsModuleEnabled(moduleName) then
            enabled = enabled + 1
        end
    end

    return enabled, total
end

function SN:HasPendingReload()
    return next(self.pendingReload) ~= nil
end

-- The letters of the languages the addon speaks, with the accent taken off, so that "Depuração" sorts among the d's.
local PLAIN_LETTER = {
    ["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a", ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
    ["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i", ["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
    ["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ç"] = "c", ["ñ"] = "n",
    ["Á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ã"] = "a", ["Ä"] = "a", ["É"] = "e", ["È"] = "e", ["Ê"] = "e", ["Ë"] = "e",
    ["Í"] = "i", ["Ì"] = "i", ["Î"] = "i", ["Ï"] = "i", ["Ó"] = "o", ["Ò"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ö"] = "o",
    ["Ú"] = "u", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u", ["Ç"] = "c", ["Ñ"] = "n",
}

-- What a name is sorted by: lower case and without accents (the game's string.lower only knows plain letters).
local function SortKey(name)
    local plain = string.gsub(name, "[\195][\128-\191]", function(letter)
        return PLAIN_LETTER[letter]
    end)

    return string.lower(plain)
end

local FIRST_CATEGORY, FIRST_MODULE = "general", "general"

-- Alphabetical by the name in the player's language; `first` (when the list has it) always stands at the top.
local function SortedAlphabetically(items, nameOf, first, idOf)
    table.sort(items, function(one, other)
        local oneIsFirst, otherIsFirst = idOf(one) == first, idOf(other) == first

        if oneIsFirst ~= otherIsFirst then
            return oneIsFirst
        end

        return SortKey(nameOf(one)) < SortKey(nameOf(other))
    end)
end

local function CategoriesAlphabetically(self)
    local categories = {}

    for _, category in ipairs(self.categories) do
        table.insert(categories, category)
    end

    SortedAlphabetically(categories, function(category)
        return self:T(category.name)
    end, FIRST_CATEGORY, function(category)
        return category.id
    end)

    return categories
end

-- The tree the panel shows: categories and, inside each, modules, both alphabetical in the player's language (the General
-- page and category first). A filter keeps only the modules whose name or description contain it; categories left empty are dropped.
function SN:GetModuleTree(filter)
    local needle = filter and string.lower(filter) or ""
    local tree = {}

    for _, category in ipairs(CategoriesAlphabetically(self)) do
        local members = {}

        for _, moduleName in ipairs(self.moduleOrder) do
            local info = self:GetInfo(moduleName)

            if info and (info.category or "tools") == category.id then
                local matches = needle == ""
                    or string.find(string.lower(self:Loc(info.name)), needle, 1, true)
                    or string.find(string.lower(self:Loc(info.desc)), needle, 1, true)

                if matches then
                    table.insert(members, moduleName)
                end
            end
        end

        SortedAlphabetically(members, function(moduleName)
            return self:GetModuleDisplayName(moduleName)
        end, FIRST_MODULE, function(moduleName)
            return moduleName
        end)

        if #members > 0 then
            table.insert(tree, { id = category.id, name = self:T(category.name), modules = members })
        end
    end

    return tree
end

-- Called after any change that the panel should show.
function SN:NotifyChange()
    if self.RefreshPanel then
        self:RefreshPanel()
    end
end
