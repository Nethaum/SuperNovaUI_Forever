local addonName, SN = ...

--[[
    What a module's page shows when it does not draw its own (info.BuildPage): name, kind and status, description, the
    addon it needs, the on/off switch, its options and a reset button.
]]

local W = SN.Widgets

local function Hex(color)
    return string.format("|cff%02x%02x%02x", color[1] * 255, color[2] * 255, color[3] * 255)
end

local STATUS_COLORS = {
    active = W.colors.good,
    disabled = W.colors.muted,
    missing = W.colors.muted,
    pending = W.colors.warn,
    warning = W.colors.warn,
}

function SN:ColoredStatus(status)
    return Hex(STATUS_COLORS[status] or W.colors.muted) .. self:GetStatusText(status) .. "|r"
end

local function OptionGetter(moduleName, option)
    return function()
        return SN:GetOption(moduleName, option.key)
    end
end

local function OptionSetter(moduleName, option)
    return function(value)
        SN:SetOption(moduleName, option.key, value)
    end
end

-- How each type of option is drawn: function(flow, moduleName, option, text).
local RENDER = {}

function RENDER.header(flow, _, _, text)
    flow:Header(text)
end

function RENDER.text(flow, _, _, text)
    flow:Text(text, W.colors.muted)
end

function RENDER.toggle(flow, moduleName, option, text)
    local check = W.Check(flow.parent, text, function()
        return SN:GetOption(moduleName, option.key) == true
    end, OptionSetter(moduleName, option))

    if option.desc then
        check.tooltip = function()
            return text, { SN:Loc(option.desc) }
        end
    end

    flow:Add(check, 22, option.desc and 2 or 10)

    if option.desc then
        flow:Text(SN:Loc(option.desc), W.colors.muted, "GameFontDisableSmall", 26)
    end
end

function RENDER.choice(flow, moduleName, option, text)
    flow:Text(text)
    local values = {}

    for _, entry in ipairs(option.values) do
        table.insert(values, { value = entry.value, text = SN:Loc(entry.text) })
    end

    flow:Add(W.Choice(flow.parent, values, OptionGetter(moduleName, option), OptionSetter(moduleName, option)), 24)
end

function RENDER.slider(flow, moduleName, option, text)
    flow:Text(text)
    flow:Add(W.Slider(flow.parent, option, OptionGetter(moduleName, option), OptionSetter(moduleName, option)), 22)
end

function RENDER.button(flow, moduleName, option, text)
    flow:Buttons({ {
        text = text,
        width = option.width or 220,
        onClick = function()
            option.onClick(SN.modules[moduleName])
        end,
    } })
end

local function RenderOption(flow, moduleName, option)
    local render = RENDER[option.type]

    if render then
        render(flow, moduleName, option, SN:Loc(option.text))
    end
end

-- The line under the name: kind and status, with the detail the status gives.
local function AddMeta(flow, moduleName, info)
    local meta = W.Text(flow.parent, "GameFontHighlight", "")

    flow:Add(meta, 16, 10, function()
        local status, detail = SN:GetModuleStatus(moduleName)
        local text = Hex(W.colors.accent) .. SN:GetKindText(info.kind) .. "|r   -   " .. SN:ColoredStatus(status)

        if detail then
            text = text .. "   " .. Hex(W.colors.muted) .. "(" .. SN:Loc(detail) .. ")|r"
        end

        meta:SetText(text)
    end)
end

-- The addon the module needs and whether it is installed.
local function AddRequirement(flow, info)
    local requirement = W.Text(flow.parent, "GameFontHighlight", "")

    flow:Add(requirement, 16, 10, function()
        local installed = SN:IsAddonInstalled(info.requiresAddon)
        local state = SN:T(installed and "required_addon_ok" or "required_addon_missing")
        requirement:SetText(SN:T("required_addon", info.requiresAddon .. " (" .. state .. ")"))
    end)
end

local function AddSwitch(flow, moduleName, info)
    local check = W.Check(flow.parent, SN:T("enable_module"), function()
        return SN:IsModuleEnabled(moduleName)
    end, function(value)
        SN:SetModuleEnabled(moduleName, value)
    end)

    check.tooltip = function()
        return SN:T("enable_module"), { SN:Loc(info.desc) }
    end
    flow:Add(check, 22, 14)
end

function SN:BuildDefaultPage(moduleName, flow)
    local info = self:GetInfo(moduleName)
    local toggleable = self:IsToggleable(moduleName)

    flow:Add(W.Text(flow.parent, "GameFontNormalHuge", self:GetModuleDisplayName(moduleName)), 28, 4)
    AddMeta(flow, moduleName, info)
    flow:Text(self:Loc(info.desc), W.colors.muted)

    if info.requiresAddon then
        AddRequirement(flow, info)
    end

    if toggleable then
        AddSwitch(flow, moduleName, info)
    end

    for _, option in ipairs(info.options or {}) do
        RenderOption(flow, moduleName, option)
    end

    if toggleable and info.options and #info.options > 0 then
        flow:Buttons({ {
            text = self:T("reset_module"),
            width = 180,
            onClick = function()
                self:ResetModule(moduleName)
            end,
        } })
    end
end
