local addonName, SN = ...

--[[
    Small flat widgets built from plain frames, so the panel does not depend on Blizzard templates that differ between
    clients (only the optional BackdropTemplate is used, when the client has it).
]]

local W = {}
SN.Widgets = W

W.colors = {
    background = { 0.035, 0.035, 0.09, 0.97 }, -- deep space
    panel = { 0.07, 0.065, 0.15, 1 },
    border = { 0.22, 0.2, 0.42, 1 },            -- dusk violet
    accent = { 0.22, 0.74, 0.97, 1 },           -- the SuperNovaUI cyan
    hover = { 0.13, 0.12, 0.27, 1 },
    selected = { 0.15, 0.18, 0.4, 1 },          -- nebula blue
    text = { 0.9, 0.93, 0.96 },
    muted = { 0.64, 0.65, 0.82 },
    good = { 0.35, 0.85, 0.5 },
    bad = { 0.95, 0.4, 0.4 },
    warn = { 0.98, 0.78, 0.3 },
}

local FLAT = "Interface\\Buttons\\WHITE8x8"

-- Fonts. The window draws its text with its own font objects pointing at the font file Blizzard ships (Friz Quadrata),
-- so it looks the same whatever a font addon did to the game's GameFont objects. A client in another alphabet (Russian,
-- Korean, Chinese) keeps the font its own client chose, because Friz Quadrata has no letters for it.
local LATIN_CLIENTS = { enUS = true, enGB = true, esES = true, esMX = true, ptBR = true, ptPT = true, frFR = true, deDE = true, itIT = true }

local function FontFile()
    local locale = GetLocale and GetLocale() or "enUS"

    if LATIN_CLIENTS[locale] then
        return "Fonts\\FRIZQT__.TTF"
    end

    return STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
end

local FONT_SIZES = { huge = 22, large = 16, body = 12, small = 10 }

-- Which of ours replaces each GameFont template the pages ask for.
local FONT_OF_TEMPLATE = {
    GameFontNormalHuge = "huge",
    GameFontNormalLarge = "large",
    GameFontNormal = "body",
    GameFontHighlight = "body",
    GameFontDisable = "body",
    GameFontDisableSmall = "small",
}

W.fonts = {}

for key, size in pairs(FONT_SIZES) do
    local font = CreateFont(SN.config.panelName .. "Font" .. key)
    font:SetFont(FontFile(), size, "")
    font:SetShadowColor(0, 0, 0, 1)
    font:SetShadowOffset(1, -1)
    W.fonts[key] = font
end

function W.FontFor(template)
    return W.fonts[FONT_OF_TEMPLATE[template or "GameFontHighlight"] or "body"]
end

-- Tooltips: a widget with a .tooltip function (returning a title and a list of lines) shows it while the mouse is over it.
function W.ShowTooltip(owner)
    if not owner.tooltip or not GameTooltip then
        return
    end

    local title, lines = owner.tooltip()

    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    GameTooltip:SetText(title or "", 1, 1, 1)

    for _, line in ipairs(lines or {}) do
        if line ~= "" then
            GameTooltip:AddLine(line, 0.75, 0.8, 0.86, true)
        end
    end

    GameTooltip:Show()
end

function W.HideTooltip()
    if GameTooltip then
        GameTooltip:Hide()
    end
end

function W.SetColor(texture, color)
    if texture.SetColorTexture then
        texture:SetColorTexture(color[1], color[2], color[3], color[4] or 1)
    else
        texture:SetTexture(color[1], color[2], color[3], color[4] or 1)
    end
end

-- Scatters small dim stars on a frame. The same seed always gives the same sky. `exclude` ({ left, top, right, bottom },
-- from the top left corner) is a region that stays empty so no star sits behind text.
function W.Stars(frame, count, seed, exclude)
    local width, height = frame:GetWidth(), frame:GetHeight()
    local state = seed

    local function Random()
        state = (state * 16807) % 2147483647
        return state / 2147483647
    end

    local tints = { { 1, 1, 1 }, { 0.75, 0.85, 1 }, { 0.85, 0.78, 1 } }
    local made, tries = 0, 0

    while made < count and tries < count * 40 do
        tries = tries + 1

        local x, y = 2 + Random() * (width - 6), 2 + Random() * (height - 6)
        local size = Random() < 0.2 and 2 or 1
        local tint = tints[math.floor(Random() * #tints) + 1]
        local alpha = 0.25 + Random() * 0.45
        local blocked = exclude and x > exclude[1] and x < exclude[3] and y > exclude[2] and y < exclude[4]

        if not blocked then
            local star = frame:CreateTexture(nil, "BORDER")
            star:SetSize(size, size)
            star:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
            W.SetColor(star, { tint[1], tint[2], tint[3], alpha })
            made = made + 1
        end
    end
end

function W.NewFrame(parent, name)
    return CreateFrame("Frame", name, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
end

function W.Backdrop(frame, background, border)
    if not frame.SetBackdrop then
        return
    end

    frame:SetBackdrop({ bgFile = FLAT, edgeFile = FLAT, edgeSize = 1 })
    frame:SetBackdropColor(unpack(background))
    frame:SetBackdropBorderColor(unpack(border))
end

function W.Text(parent, template, text, color)
    local label = parent:CreateFontString(nil, "OVERLAY")
    label:SetFontObject(W.FontFor(template))
    label:SetJustifyH("LEFT")
    label:SetJustifyV("TOP")
    label:SetText(text or "")
    color = color or W.colors.text
    label:SetTextColor(color[1], color[2], color[3])
    return label
end

local function PaintButton(button, selected, hovered)
    if not button.SetBackdropColor then
        return
    end

    button:SetBackdropColor(unpack((hovered and W.colors.hover) or (selected and W.colors.selected) or W.colors.panel))
end

local function SetButtonSelected(button, selected)
    button.selected = selected

    if button.SetBackdropColor then
        PaintButton(button, selected)
        button:SetBackdropBorderColor(unpack(selected and W.colors.accent or W.colors.border))
    end
end

-- A button with a flat look. Returns the button; button.label is its text.
function W.Button(parent, text, width, height, onClick)
    local button = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    button:SetSize(width, height or 24)
    W.Backdrop(button, W.colors.panel, W.colors.border)

    button.label = W.Text(button, "GameFontHighlight", text)
    button.label:SetPoint("CENTER")
    button.label:SetJustifyH("CENTER")

    local needed = (button.label:GetStringWidth() or 0) + 14
    if needed > width then
        button:SetWidth(needed)
    end

    button:SetScript("OnEnter", function(self)
        PaintButton(self, self.selected, not self.selected)
        W.ShowTooltip(self)
    end)
    button:SetScript("OnLeave", function(self)
        PaintButton(self, self.selected)
        W.HideTooltip()
    end)

    if onClick then
        button:SetScript("OnClick", onClick)
    end

    button.SetSelected = SetButtonSelected
    return button
end

-- A check box with a text. get() says whether it is on; set(value) is called when it is clicked.
function W.Check(parent, text, get, set)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(22)

    local box = W.NewFrame(row)
    box:SetSize(18, 18)
    box:SetPoint("LEFT", row, "LEFT", 0, 0)
    W.Backdrop(box, W.colors.panel, W.colors.border)

    local mark = box:CreateTexture(nil, "OVERLAY")
    mark:SetSize(10, 10)
    mark:SetPoint("CENTER")
    W.SetColor(mark, W.colors.accent)

    row.label = W.Text(row, "GameFontHighlight", text)
    row.label:SetPoint("LEFT", box, "RIGHT", 8, 0)

    function row:Refresh()
        if get() then
            mark:Show()
        else
            mark:Hide()
        end
    end

    row:SetScript("OnClick", function(self)
        set(not get())
        self:Refresh()
    end)
    row:SetScript("OnEnter", W.ShowTooltip)
    row:SetScript("OnLeave", W.HideTooltip)

    row:SetWidth(40 + (row.label:GetStringWidth() or 100))
    row:Refresh()
    return row
end

-- A row of buttons, one per value; the current one is highlighted.
function W.Choice(parent, values, get, set)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(24)
    row.buttons = {}

    local x = 0

    for _, entry in ipairs(values) do
        local button = W.Button(row, entry.text, 10, 24, function()
            set(entry.value)
            row:Refresh()
        end)
        button:SetWidth(math.max(70, (button.label:GetStringWidth() or 60) + 24))
        button:SetPoint("LEFT", row, "LEFT", x, 0)
        x = x + button:GetWidth() + 6
        button.value = entry.value
        table.insert(row.buttons, button)
    end

    row:SetWidth(math.max(x, 1))

    function row:Refresh()
        local current = get()

        for _, button in ipairs(self.buttons) do
            button:SetSelected(button.value == current)
        end
    end

    row:Refresh()
    return row
end

-- A horizontal slider with its value written next to it.
-- The bar and the handle of a slider drawn flat.
local function NewSliderBar(row, option)
    local slider = CreateFrame("Slider", nil, row)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(180, 14)
    slider:SetPoint("LEFT", row, "LEFT", 0, 0)
    slider:SetMinMaxValues(option.min, option.max)
    slider:SetValueStep(option.step or 1)

    local track = slider:CreateTexture(nil, "BACKGROUND")
    track:SetPoint("LEFT", slider, "LEFT", 0, 0)
    track:SetPoint("RIGHT", slider, "RIGHT", 0, 0)
    track:SetHeight(4)
    W.SetColor(track, W.colors.border)

    slider:SetThumbTexture(FLAT)
    local thumb = slider:GetThumbTexture()
    if thumb then
        thumb:SetSize(10, 16)
        thumb:SetVertexColor(unpack(W.colors.accent))
    end

    return slider
end

function W.Slider(parent, option, get, set)
    local row = CreateFrame("Frame", nil, parent)
    row:SetHeight(22)

    local slider = NewSliderBar(row, option)
    local valueText = W.Text(row, "GameFontHighlight", "")
    valueText:SetPoint("LEFT", slider, "RIGHT", 10, 0)
    row.valueText = valueText

    local updating = false

    slider:SetScript("OnValueChanged", function(_, value)
        if updating then
            return
        end

        set(value)
        valueText:SetText(tostring(get()))
    end)

    function row:Refresh()
        updating = true
        slider:SetValue(get())
        updating = false
        valueText:SetText(tostring(get()))
    end

    row:SetWidth(260)
    row:Refresh()
    return row
end

-- A scrolling area: returns the scroll frame and the content frame to put things in.
-- The thin bar at the right edge that shows how far a scroll frame is scrolled; returns the function that redraws it.
local function NewScrollBar(scroll)
    local bar = scroll:CreateTexture(nil, "OVERLAY")
    bar:SetWidth(3)
    bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 0, 0)
    W.SetColor(bar, W.colors.border)
    bar:Hide()

    return function()
        local range = scroll:GetVerticalScrollRange() or 0
        local height = scroll:GetHeight() or 1

        if range <= 0 then
            bar:Hide()
            return
        end

        local barHeight = math.max(24, height * height / (height + range))
        local offset = (scroll:GetVerticalScroll() or 0) / range * (height - barHeight)
        bar:SetHeight(barHeight)
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", 0, -offset)
        bar:Show()
    end
end

function W.ScrollArea(parent, width)
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(width, 10)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)

    local UpdateBar = NewScrollBar(scroll)

    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange() or 0
        local target = (self:GetVerticalScroll() or 0) - delta * 36
        self:SetVerticalScroll(math.max(0, math.min(range, target)))
        UpdateBar()
    end)

    function scroll:SetContentHeight(height)
        content:SetHeight(math.max(height, 10))
        self:UpdateScrollChildRect()
        UpdateBar()
    end

    function scroll:ScrollToTop()
        self:SetVerticalScroll(0)
        UpdateBar()
    end

    return scroll, content
end

-- What every text box shares: an "x" that empties it (shown only while it holds text) and, for a box that searches by name,
-- a magnifier and the word "Search" while it is empty.
local MAGNIFIER_TEXTURE = "Interface\Common\UI-Searchbox-Icon"
local CLEAR_TEXTURE = "Interface\FriendsFrame\ClearBroadcastIcon"
local ICON_SIZE, ICON_MARGIN = 14, 8
local SEARCH_INSET = ICON_MARGIN + ICON_SIZE + 6 -- where the text starts in a search box
local CLEAR_INSET = ICON_MARGIN + ICON_SIZE + 4   -- how far from the right edge the text stops
local DIM, BRIGHT = 0.6, 1
W.SEARCH_INSET, W.CLEAR_INSET = SEARCH_INSET, CLEAR_INSET

-- Runs `handler` whenever the text changes, after any handler the box already has.
local function WatchText(edit, handler)
    local previous = edit:GetScript("OnTextChanged")

    edit:SetScript("OnTextChanged", function(self, ...)
        if previous then
            previous(self, ...)
        end

        handler(self)
    end)
end

local function IsSingleLine(box)
    return (box:GetHeight() or 0) <= 40
end

function W.AddClearButton(box, edit)
    local clear = CreateFrame("Button", nil, box)
    clear:SetSize(ICON_SIZE, ICON_SIZE)

    if IsSingleLine(box) then
        clear:SetPoint("RIGHT", box, "RIGHT", -ICON_MARGIN, 0)
    else
        clear:SetPoint("TOPRIGHT", box, "TOPRIGHT", -ICON_MARGIN, -ICON_MARGIN)
    end

    local icon = clear:CreateTexture(nil, "OVERLAY")
    icon:SetAllPoints(clear)
    icon:SetTexture(CLEAR_TEXTURE)
    icon:SetAlpha(DIM)

    clear:SetScript("OnEnter", function() icon:SetAlpha(BRIGHT) end)
    clear:SetScript("OnLeave", function() icon:SetAlpha(DIM) end)
    clear:SetScript("OnClick", function()
        edit:SetText("")
        edit:SetFocus()
    end)

    local function ShowWhenFilled()
        clear:SetShown((edit:GetText() or "") ~= "")
    end

    WatchText(edit, ShowWhenFilled)
    ShowWhenFilled()
    box.clearButton = clear
    return clear
end

-- The magnifier and the word shown while the box is empty. Returns the word (a FontString), so the page can set its text.
function W.AddSearchHint(box, edit)
    local magnifier = box:CreateTexture(nil, "OVERLAY")
    magnifier:SetSize(ICON_SIZE, ICON_SIZE)
    magnifier:SetPoint(IsSingleLine(box) and "LEFT" or "TOPLEFT", box, IsSingleLine(box) and "LEFT" or "TOPLEFT", ICON_MARGIN, IsSingleLine(box) and 0 or -ICON_MARGIN)
    magnifier:SetTexture(MAGNIFIER_TEXTURE)
    magnifier:SetAlpha(DIM)

    local hint = W.Text(box, "GameFontDisable", "", W.colors.muted)
    hint:SetPoint("LEFT", magnifier, "RIGHT", 6, 0)

    local function ShowWhenEmpty()
        hint:SetShown((edit:GetText() or "") == "")
    end

    WatchText(edit, ShowWhenEmpty)
    ShowWhenEmpty()
    box.searchHint = hint
    return hint
end

-- Text box with room for several lines. Returns the box (a Frame) and its edit box.
-- options.search: a box that looks something up by name (magnifier and "Search" while empty); every box has the "x".
function W.MultiLineBox(parent, width, height, options)
    local search = options and options.search
    local leftInset = search and SEARCH_INSET or 6
    local box = W.NewFrame(parent)
    box:SetSize(width, height)
    W.Backdrop(box, W.colors.background, W.colors.border)

    local scroll = CreateFrame("ScrollFrame", nil, box)
    scroll:SetPoint("TOPLEFT", box, "TOPLEFT", leftInset, -6)
    scroll:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -CLEAR_INSET, 6)

    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(W.fonts.body)
    edit:SetWidth(width - leftInset - CLEAR_INSET)
    edit:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
    end)
    scroll:SetScrollChild(edit)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local range = self:GetVerticalScrollRange() or 0
        self:SetVerticalScroll(math.max(0, math.min(range, (self:GetVerticalScroll() or 0) - delta * 24)))
    end)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function()
        edit:SetFocus()
    end)

    W.AddClearButton(box, edit)

    if search then
        W.AddSearchHint(box, edit):SetText(SN:T("search"))
    end

    return box, edit
end

-- Stacks things top to bottom inside a frame and remembers what has to be refreshed when the state changes.
local Flow = {}
Flow.__index = Flow

function Flow:Place(frame, height, gap, indent)
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", self.parent, "TOPLEFT", indent or 0, -self.y)
    self.y = self.y + height + (gap or 10)
end

function Flow:Header(text)
    self.y = self.y + 6
    local label = W.Text(self.parent, "GameFontNormalLarge", text, W.colors.accent)
    self:Place(label, 20, 8)
    return label
end

function Flow:Text(text, color, template, indent)
    local label = W.Text(self.parent, template or "GameFontHighlight", text, color)
    label:SetWidth(self.width - (indent or 0))
    label:SetWordWrap(true)
    self:Place(label, label:GetStringHeight() or 14, 10, indent)
    return label
end

function Flow:Add(widget, height, gap, refresh)
    self:Place(widget, height or widget:GetHeight() or 24, gap or 10)

    if refresh then
        table.insert(self.refreshers, refresh)
    elseif widget.Refresh then
        table.insert(self.refreshers, function()
            widget:Refresh()
        end)
    end

    return widget
end

function Flow:Buttons(definitions)
    local row = CreateFrame("Frame", nil, self.parent)
    row:SetSize(self.width, 26)
    local x = 0

    for _, definition in ipairs(definitions) do
        local button = W.Button(row, definition.text, definition.width or 150, 26, definition.onClick)
        button:SetPoint("LEFT", row, "LEFT", x, 0)
        x = x + button:GetWidth() + 8
        row[definition.id or definition.text] = button
    end

    self:Place(row, 26, 12)
    return row
end

function Flow:Refresh()
    for _, callback in ipairs(self.refreshers) do
        callback()
    end
end

function Flow:Height()
    return self.y
end

function W.NewFlow(parent, width)
    return setmetatable({ parent = parent, width = width, y = 0, refreshers = {} }, Flow)
end
