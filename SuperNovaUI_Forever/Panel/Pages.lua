local addonName, SN = ...

--[[
    The pages every SuperNovaUI addon has, in the "General" category: General (modules on/off, language), Profile
    (export and import) and Debug. They are modules of kind "core": they show in the tree but have no on/off switch.
]]

local W = SN.Widgets


-- General ----------------------------------------------------------------------------------------------------------

local General = {}

General.info = {
    category = "general",
    kind = "core",
    name = { enUS = "General", ptBR = "Geral" },
    desc = { enUS = "Modules and language.", ptBR = "Módulos e idioma." },
}

local function AddGeneralTitle(flow)
    local parent = flow.parent

    flow:Add(W.Text(parent, "GameFontNormalHuge", SN:T("general_name")), 28, 4)
    flow:Add(W.Text(parent, "GameFontHighlight", SN:T("general_version", SN.version), W.colors.muted), 16, 10)
    flow:Text(SN:T("general_desc"), W.colors.muted)
end

local function AddModuleSwitches(flow)
    local counts = W.Text(flow.parent, "GameFontHighlight", "")

    flow:Header(SN:T("general_modules"))
    flow:Add(counts, 16, 10, function()
        counts:SetText(SN:T("general_counts", SN:CountEnabledModules()))
    end)
    flow:Buttons({
        {
            text = SN:T("enable_all"),
            width = 170,
            onClick = function()
                SN:SetAllEnabled(true)
            end,
        },
        {
            text = SN:T("disable_all"),
            width = 170,
            onClick = function()
                SN:SetAllEnabled(false)
            end,
        },
    })
    flow:Buttons({
        {
            text = SN:T("ask_again"),
            width = 340,
            onClick = function()
                SN:AskFirstRunAgain()
            end,
        },
    })
end

local function AddLanguageChoice(flow)
    flow:Header(SN:T("language"))
    flow:Add(W.Choice(flow.parent, {
        { value = "auto", text = SN:T("language_auto") },
        { value = "enUS", text = SN:T("language_en") },
        { value = "ptBR", text = SN:T("language_pt") },
    }, function()
        return SN.db.language
    end, function(value)
        SN.db.language = value
        SN:UpdateLocale(value)
        SN:RebuildPanel()
    end), 24)
end

local function AddWindowButtons(flow)
    flow:Buttons({
        {
            text = SN:T("reset_position"),
            width = 240,
            onClick = function()
                SN:ResetPanelPosition()
            end,
        },
        {
            text = SN:T("reload_ui"),
            width = 220,
            onClick = function()
                ReloadUI()
            end,
        },
    })
end

function General.info.BuildPage(module, flow)
    AddGeneralTitle(flow)
    AddModuleSwitches(flow)
    AddLanguageChoice(flow)
    AddWindowButtons(flow)
end

SN:RegisterModule("general", General)

-- Profile ----------------------------------------------------------------------------------------------------------

local Profile = {}

Profile.info = {
    category = "general",
    kind = "core",
    name = { enUS = "Profile", ptBR = "Perfil" },
    desc = { enUS = "Export and import your module settings.", ptBR = "Exporte e importe as configurações dos módulos." },
}

-- A heading, its help and a box of 90 lines; returns the edit box.
local function AddProfileBox(flow, titleKey, helpKey)
    flow:Header(SN:T(titleKey))
    flow:Text(SN:T(helpKey), W.colors.muted)

    local box, edit = W.MultiLineBox(flow.parent, flow.width, 90)
    flow:Add(box, 90, 8)
    return edit
end

local function ExportProfile(exportEdit, say)
    exportEdit:SetText(SN:ExportProfile())
    exportEdit:SetFocus()
    exportEdit:HighlightText()
    say(SN:T("profile_exported"), W.colors.good)
end

-- Reads the text of the box and applies what it holds; says how it went.
local function ImportProfile(importEdit, say)
    local ok, data = SN:ReadProfile(importEdit:GetText())

    if not ok then
        say(SN:T(data), W.colors.bad)
        return
    end

    local plan, otherFlavor = SN:PlanProfileImport(data)

    if #plan == 0 then
        say(SN:T("profile_nothing"), W.colors.muted)
        return
    end

    SN:ApplyProfileImport(plan)
    local text = SN:T("profile_imported", #plan)

    if otherFlavor then
        text = text .. "\n" .. SN:T("profile_flavor_warning")
    end

    say(text, W.colors.good)
end

function Profile.info.BuildPage(module, flow)
    local message = W.Text(flow.parent, "GameFontHighlight", "")
    local function Say(text, color)
        message:SetText(text)
        message:SetTextColor(unpack(color or W.colors.text))
    end

    flow:Add(W.Text(flow.parent, "GameFontNormalHuge", SN:T("profile_name")), 28, 4)
    flow:Text(SN:T("profile_desc"), W.colors.muted)

    local exportEdit = AddProfileBox(flow, "profile_export", "profile_export_help")
    flow:Buttons({ {
        text = SN:T("profile_export"),
        width = 160,
        onClick = function()
            ExportProfile(exportEdit, Say)
        end,
    } })

    local importEdit = AddProfileBox(flow, "profile_import", "profile_import_help")
    flow:Buttons({ {
        text = SN:T("profile_import"),
        width = 160,
        onClick = function()
            ImportProfile(importEdit, Say)
        end,
    } })

    message:SetWidth(flow.width)
    message:SetWordWrap(true)
    flow:Add(message, 36, 10)
end

SN:RegisterModule("profile", Profile)

-- Debug ------------------------------------------------------------------------------------------------------------

local Debug = {}

Debug.info = {
    category = "general",
    kind = "core",
    name = { enUS = "Debug", ptBR = "Depuração" },
    desc = { enUS = "Extra messages in the chat.", ptBR = "Mensagens extras no chat." },
}

function Debug.info.BuildPage(module, flow)
    local parent = flow.parent

    flow:Add(W.Text(parent, "GameFontNormalHuge", SN:T("debug_name")), 28, 4)
    flow:Text(SN:T("debug_desc"), W.colors.muted)
    flow:Add(W.Check(parent, SN:T("debug_toggle"), function()
        return SN.db.debug == true
    end, function(value)
        SN.db.debug = value
    end), 22)
end

SN:RegisterModule("debug", Debug)
