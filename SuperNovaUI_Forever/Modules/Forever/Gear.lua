local addonName, SN = ...

--[[
    Gear compare: the module (registration, the /snui gear report, the page of the panel). The work is in the other Gear files.
]]

local Effects, Builds, Spec, Character, Compare, Text = SN.GearEffects, SN.GearBuilds, SN.GearSpec, SN.GearCharacter, SN.GearCompare, SN.GearText
local L = Text.L

local Gear = { name = Compare.MODULE }

-- Remembering the talents ---------------------------------------------------------------------------------------------------

-- The events after which the talents of the active tab are remembered (listing the builds does it); an event this client does not
-- have is skipped.
local TALENT_EVENTS = { "PLAYER_ENTERING_WORLD", "ACTIVE_TALENT_GROUP_CHANGED", "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE" }

local function RememberOnTalentEvents()
    local frame = CreateFrame("Frame")

    for _, event in ipairs(TALENT_EVENTS) do
        pcall(frame.RegisterEvent, frame, event)
    end

    frame:SetScript("OnEvent", function()
        Builds.List()
    end)
end

function Gear:Initialize()
    Compare.Hook()
    RememberOnTalentEvents()
end

-- The report (/snui gear) --------------------------------------------------------------------------------------------------

local function CountOf(set)
    local count = 0

    for _ in pairs(set) do
        count = count + 1
    end

    return count
end

local function FromTheGame(isFromTheGame)
    return isFromTheGame and L("from the game", "do jogo") or L("estimate", "estimativa")
end

local function PrintTalents()
    local multipliers = Effects.Active()

    SN:Print(string.format(L("Gear compare: %d talent(s) change the value of %d stat(s); %d could not be counted.",
        "Comparar equipamento: %d talento(s) mudam o valor de %d atributo(s); %d não puderam ser contados."),
        #multipliers.counted, CountOf(multipliers.stats), multipliers.unknown))
end

local function PrintRates()
    local sources = Character.Sources()

    SN:Print(string.format(L("Attack power rate: %s. Armor rate: %s. Health per stamina: estimate.",
        "Taxa de poder de ataque: %s. Taxa de armadura: %s. Vida por vigor: estimativa."),
        FromTheGame(sources.attackPower), FromTheGame(sources.armor)))
end

local function PrintBuilds()
    for _, build in ipairs(Builds.List()) do
        local role = Spec.RoleOf(build.multipliers.ranks)

        SN:Print(string.format(L("Talent tab %d%s: %s.", "Aba de talentos %d%s: %s."), build.slot,
            build.active and L(" (active)", " (ativa)") or "",
            role and string.format(L("role %s", "papel %s"), role) or L("not known yet (activate it once)", "ainda desconhecida (ative-a uma vez)")))
    end
end

local function PrintOtherBuildWarning()
    local dataBuild, gameBuild = Effects.OtherBuild()

    if dataBuild then
        SN:Print(string.format(L("The talent data are from build %s and the game is %s: they may be out of date.",
            "Os dados dos talentos são da versão %s e o jogo está na %s: podem estar desatualizados."), dataBuild, gameBuild))
    end
end

function Gear:Report()
    PrintTalents()
    PrintRates()
    PrintBuilds()
    PrintOtherBuildWarning()
end

function Gear:HandleCommand()
    self:Report()
end

-- The page of the panel ---------------------------------------------------------------------------------------------------

local function BuildPage(module, flow)
    local W = SN.Widgets

    SN:BuildDefaultPage(module.name, flow)
    flow:Text(L("Hover over a piece of gear: where one of your talents makes a stat worth more, the tooltip adds the value with the talent, and, for each tab of your talents, what the change is worth to its role (read from the talents): damage taken before dying for a tank, damage per second for damage, healing or spell damage and mana for healers and casters. The game already shows the plain difference, so it is not repeated.",
        "Passe o mouse sobre um equipamento: onde um talento seu faz um atributo valer mais, a dica acrescenta o valor com o talento e, para cada aba dos seus talentos, quanto a troca vale para o papel dela (lido dos talentos): vida efetiva para o tanque, dano por segundo para dano, cura ou dano mágico e mana para curandeiros e conjuradores. O jogo já mostra a diferença simples, então ela não é repetida."), W.colors.muted)
    flow:Text(L("It only informs. It does not equip anything and does not know buffs. A tab is compared after it has been active once with this addon.",
        "Ele só informa. Não equipa nada e não conhece buffs. Uma aba é comparada depois de ter sido a ativa uma vez com este addon."), W.colors.muted)
    flow:Add(W.NewFrame(flow.parent), 40, 0)
end

Gear.info = {
    category = "tools",
    kind = "feature",
    name = { enUS = "Gear compare", ptBR = "Comparar equipamento" },
    desc = {
        enUS = "Adds to the tooltip of a piece of gear what your talents change and what the change is worth to each tab of your talents.",
        ptBR = "Acrescenta à dica de um equipamento o que os seus talentos mudam e quanto a troca vale para cada aba dos seus talentos.",
    },
    help = { "/snui gear - show how many of your talents are counted, the role of each tab and where the rates come from" },
    BuildPage = BuildPage,
}

SN:RegisterModuleDefaults(Compare.MODULE, { enabled = true })
SN:RegisterModule(Compare.MODULE, Gear)
