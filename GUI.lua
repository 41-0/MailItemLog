local M = MailItemLogAddon

M.tabState = {
    sent = { sort = "timestamp", ascending = false, filters = {} },
    inbox = { sort = "name", ascending = true, filters = {} },
    shared = { sort = "name", ascending = true, filters = {} },
    characters = { sort = "name", ascending = true, filters = {} },
    rts = { sort = "timestamp", ascending = false, filters = {} },
    transfer = { filters = {} },
}
local openingTabs = {
    { "last", "Last used tab" },
    { "sent", "Sent Items" },
    { "inbox", "Inbox Items" },
    { "shared", "Shared Inbox" },
    { "rts", "RTS" },
    { "transfer", "Transfer" },
    { "characters", "My Characters" },
}
local filterFields = {
    { "name", "Item" },
    { "sender", "From" },
    { "recipient", "To" },
}
local window

local media = "Interface\\AddOns\\MailItemLog\\Media\\"
local textColor = { 0.88, 0.92, 0.96 }
local mutedColor = { 0.64, 0.71, 0.79 }
local disabledColor = { 0.42, 0.49, 0.57 }
local accentColor = { 0.65, 0.94, 0.88 }

local function useFont(widget, size, bold)
    if widget and widget.SetFont then
        local ok, result = pcall(widget.SetFont, widget,
            media .. (bold and "Inter-Bold.ttf" or "Inter-Regular.ttf"), size, "")
        if not ok or result == false then
            pcall(widget.SetFont, widget, "Fonts\\FRIZQT__.TTF", size, "")
        end
    end
end

local function tint(widget, color)
    if widget and widget.SetTextColor then widget:SetTextColor(color[1], color[2], color[3]) end
end

function M.skinPanel(frame, secondary)
    frame:SetBackdrop({
        bgFile = media .. "Solid.tga",
        edgeFile = media .. "Edge.tga",
        edgeSize = 1,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    if secondary then
        frame:SetBackdropColor(0.105, 0.15, 0.20, 0.99)
    else
        frame:SetBackdropColor(0.065, 0.097, 0.135, 0.99)
    end
    frame:SetBackdropBorderColor(0.23, 0.31, 0.39, 1)
end

function M.surface(parent, x, y, width, height, r, g, b, alpha)
    local texture = parent:CreateTexture(nil, "BACKGROUND")
    texture:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    texture:SetWidth(width)
    texture:SetHeight(height)
    texture:SetTexture(r, g, b, alpha or 1)
    return texture
end

local buttonLooks = {
    button = { normal = "Button", disabled = "Disabled", size = 11 },
    tab = { normal = "Tab", disabled = "Selected", size = 12, bold = true, active = true },
    heading = { normal = "Heading", disabled = "Disabled", size = 11, bold = true, left = true },
    sorted = { normal = "Sorted", disabled = "Disabled", size = 11, bold = true, left = true, color = accentColor },
    selected = { normal = "Selected", disabled = "Disabled", size = 11, color = accentColor },
    sidebar = { normal = "Tab", disabled = "Selected", size = 11, active = true },
    close = { normal = "Tab", disabled = "Disabled", size = 16 },
}

local buttonFonts = {}

local function applyButtonFonts(control, role, look)
    if not CreateFont then return end
    local fonts = buttonFonts[role]
    if not fonts then
        fonts = {}
        for _, state in ipairs({ "Normal", "Disabled", "Highlight" }) do
            local font = CreateFont("MailItemLogFont" .. role .. state)
            useFont(font, look.size, look.bold)
            if state == "Disabled" then
                tint(font, look.active and accentColor or disabledColor)
            else
                tint(font, state == "Highlight" and accentColor or look.color or textColor)
            end
            fonts[state] = font
        end
        buttonFonts[role] = fonts
    end
    -- SetTextFontObject is the name used by the 1.12 client.
    local normal = control.SetTextFontObject or control.SetNormalFontObject
    if normal then normal(control, fonts.Normal) end
    if control.SetDisabledFontObject then control:SetDisabledFontObject(fonts.Disabled) end
    if control.SetHighlightFontObject then control:SetHighlightFontObject(fonts.Highlight) end
end

local function buttonText(control)
    if not control.GetFontString then return end
    local font = control:GetFontString()
    if not font then return end
    local look = buttonLooks[control.milStyle or "button"]
    useFont(font, look.size, look.bold)
    if control.milEnabled == false then
        tint(font, look.active and accentColor or disabledColor)
    else
        tint(font, look.color or textColor)
    end
end

function M.styleButton(control, role)
    role = role or "button"
    if control.milStyle == role then return end
    control.milStyle = role
    local look = buttonLooks[role]
    applyButtonFonts(control, role, look)
    control:SetNormalTexture(media .. look.normal .. ".tga")
    control:SetPushedTexture(media .. "Pressed.tga")
    control:SetDisabledTexture(media .. look.disabled .. ".tga")
    control:SetHighlightTexture(media .. "Hover.tga", "BLEND")
    for _, method in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture" }) do
        local texture = control[method] and control[method](control)
        if texture then
            texture:SetTexCoord(0, 1, 0, 1)
            texture:ClearAllPoints()
            texture:SetAllPoints(control)
        end
    end
    if control.SetPushedTextOffset then control:SetPushedTextOffset(0, -1) end
    local font = control.GetFontString and control:GetFontString()
    if font and look.left then
        font:ClearAllPoints()
        font:SetPoint("LEFT", control, "LEFT", 7, 0)
        font:SetPoint("RIGHT", control, "RIGHT", -7, 0)
        font:SetJustifyH("LEFT")
    end
    buttonText(control)
end

function M.button(parent, caption, width, height, x, y, action)
    local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    control:SetWidth(width)
    control:SetHeight(height)
    control:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    control:SetText(caption)
    control:SetScript("OnClick", action)
    M.styleButton(control, "button")
    return control
end

function M.closeButton(parent, action)
    local close = M.button(parent, "×", 24, 24, 0, 0, action)
    close:ClearAllPoints()
    close:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -9, -15)
    M.styleButton(close, "close")
    return close
end

function M.styleInput(box)
    local name = box:GetName()
    if name then
        for _, suffix in ipairs({ "Left", "Middle", "Right" }) do
            local texture = getglobal(name .. suffix)
            if texture then texture:Hide() end
        end
    end
    M.skinPanel(box, true)
    if box.SetTextInsets then box:SetTextInsets(7, 7, 0, 0) end
    useFont(box, 12)
    tint(box, textColor)
end

function M.label(parent, template, x, y)
    local font = parent:CreateFontString(nil, "OVERLAY", template)
    font:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    font:SetJustifyH("LEFT")
    if template == "GameFontNormalLarge" then
        useFont(font, 18, true)
        tint(font, textColor)
    elseif template == "GameFontNormal" then
        useFont(font, 12, true)
        tint(font, accentColor)
    elseif template == "GameFontNormalSmall" then
        useFont(font, 11, true)
        tint(font, mutedColor)
    elseif template == "GameFontHighlightSmall" then
        useFont(font, 11)
        tint(font, mutedColor)
    else
        useFont(font, 12)
        tint(font, textColor)
    end
    return font
end

function M.addMinimapIcon()
    local icon = CreateFrame("Button", "MailItemLogMinimapButton", Minimap)
    icon:SetWidth(31)
    icon:SetHeight(31)
    icon:SetFrameStrata("MEDIUM")
    icon:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local art = icon:CreateTexture(nil, "BACKGROUND")
    art:SetWidth(19)
    art:SetHeight(19)
    art:SetPoint("CENTER", icon, "CENTER", -1, 0)
    art:SetTexture("Interface\\Icons\\INV_Letter_15")
    function M.updateInboxAlertIcon()
        local flash = M.shouldFlashInboxAlert and M.shouldFlashInboxAlert()
        local alpha = flash and math.mod(math.floor(GetTime() * 2), 2) == 1 and 0.25 or 1
        art:SetAlpha(alpha)
    end
    local border = icon:CreateTexture(nil, "OVERLAY")
    border:SetWidth(53)
    border:SetHeight(53)
    border:SetPoint("TOPLEFT", icon, "TOPLEFT", 0, 0)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    -- Position an anchor in UIParent units so the minimap's scale cannot affect the offset.
    local screenAnchor = CreateFrame("Frame", nil, UIParent)
    screenAnchor:SetWidth(1)
    screenAnchor:SetHeight(1)
    local function place(x, y)
        local scale = UIParent:GetEffectiveScale()
        local screen = WorldFrame or UIParent
        local screenScale = screen:GetEffectiveScale()
        local left = (screen:GetLeft() or 0) * screenScale - (UIParent:GetLeft() or 0) * scale
        local bottom = (screen:GetBottom() or 0) * screenScale - (UIParent:GetBottom() or 0) * scale
        local iconScale = icon:GetEffectiveScale()
        local halfWidth = icon:GetWidth() * iconScale / 2
        local halfHeight = icon:GetHeight() * iconScale / 2
        local right = left + screen:GetWidth() * screenScale
        local top = bottom + screen:GetHeight() * screenScale
        x = math.max(left + halfWidth, math.min(right - halfWidth, x))
        y = math.max(bottom + halfHeight, math.min(top - halfHeight, y))
        screenAnchor:ClearAllPoints()
        screenAnchor:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
        icon:ClearAllPoints()
        icon:SetPoint("CENTER", screenAnchor, "CENTER", 0, 0)
        return x, y
    end

    local saved = M.db.minimapPosition
    if saved and type(saved.x) == "number" and type(saved.y) == "number" then
        if saved.pixels then
            place(saved.x, saved.y)
        else
            local scale = UIParent:GetEffectiveScale()
            place(saved.x * UIParent:GetWidth() * scale, saved.y * UIParent:GetHeight() * scale)
        end
    else
        icon:SetPoint("TOP", Minimap, "BOTTOM", 0, -7)
    end

    local offsetX, offsetY
    local function hasOwnAnchor()
        local _, parent = icon:GetPoint(1)
        return icon:GetParent() == Minimap and (parent == screenAnchor or parent == Minimap)
    end

    local function updatePosition()
        if not hasOwnAnchor() then return end
        local x, y = GetCursorPosition()
        return place(x + offsetX, y + offsetY)
    end

    icon:RegisterForClicks("LeftButtonUp")
    icon:RegisterForDrag("LeftButton")
    icon:SetScript("OnClick", function() M.toggleWindow() end)
    icon:SetScript("OnDragStart", function()
        if not hasOwnAnchor() then return end
        local centerX, centerY = icon:GetCenter()
        if not centerX or not centerY then return end
        local x, y = GetCursorPosition()
        local iconScale, rootScale = icon:GetEffectiveScale(), UIParent:GetEffectiveScale()
        offsetX = centerX * iconScale - (UIParent:GetLeft() or 0) * rootScale - x
        offsetY = centerY * iconScale - (UIParent:GetBottom() or 0) * rootScale - y
        icon:SetScript("OnUpdate", updatePosition)
    end)
    icon:SetScript("OnDragStop", function()
        icon:SetScript("OnUpdate", nil)
        if offsetX and hasOwnAnchor() then
            local x, y = updatePosition()
            M.db.minimapPosition = { x = x, y = y, pixels = true }
        end
        offsetX, offsetY = nil, nil
    end)
    icon:SetScript("OnEnter", function()
        GameTooltip:SetOwner(icon, "ANCHOR_LEFT")
        GameTooltip:SetText("Mail Item Log")
        GameTooltip:AddLine("Click to open. Drag to move.", 1, 1, 1)
        GameTooltip:Show()
    end)
    icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function M.stamp(timestamp)
    return timestamp and date("%Y-%m-%d %H:%M", timestamp) or "-"
end

local columnsByTab = { sent = M.sentColumns, inbox = M.inboxColumns, shared = M.sharedColumns, rts = M.rtsColumns, characters = M.characterColumns }

local function visibleItems(items, inboxRecipient, now)
    local state = M.tabState[M.view]
    local entries = {}
    for index, item in ipairs(items) do
        local recipient = inboxRecipient or item.recipient
        local matches = not item.expires or item.expires > now
        for _, filter in ipairs(filterFields) do
            local field = filter[1]
            local query = state.filters[field]
            local value = field == "recipient" and recipient or item[field]
            if query and not string.find(string.lower(value or ""), string.lower(query), 1, true) then
                matches = false
                break
            end
        end
        if matches then
            local value = state.sort == "recipient" and recipient or item[state.sort]
            if state.sort == "returnedAt" then value = value or 0 end
            if type(value) == "string" then value = string.lower(value) end
            table.insert(entries, { item = item, recipient = recipient, index = index, value = value })
        end
    end

    table.sort(entries, function(left, right)
        local a, b = left.value, right.value
        if a == b then
            if M.view == "sent" or M.view == "rts" then return left.index > right.index end
            return left.index < right.index
        end
        if a == nil then return false end
        if b == nil then return true end
        if state.ascending then return a < b end
        return a > b
    end)
    return entries
end

local function selectTab(tab)
    M.view, M.page = tab, 1
    M.db.lastTab = tab
    if tab == "characters" then M.reloadCharacters() end
    for _, field in ipairs(filterFields) do
        local key = field[1]
        local box = window.filterBoxes[key]
        box:ClearFocus()
        box:SetText(M.tabState[tab] and M.tabState[tab].filters[key] or "")
    end
    M.redraw()
end

local tooltipOwner

local function hideItemTooltip(region)
    if tooltipOwner == region then
        if not GameTooltip.IsOwned or GameTooltip:IsOwned(region) then GameTooltip:Hide() end
        tooltipOwner = nil
    end
end

local function tooltipHasLines(ok)
    return ok and (not GameTooltip.NumLines or GameTooltip:NumLines() > 0)
end

local function liveInboxTooltip(item)
    if M.view ~= "inbox" or not M.mailboxOpen or M.inboxScanPending
        or not M.liveInboxSlots or not GameTooltip.SetInboxItem then return end
    local index = M.liveInboxSlots[item]
    if not index then return end
    -- Use only the latest mailbox scan, and verify the attachment before displaying it.
    local name, count = M.inboxItem(index)
    local _, _, sender = GetInboxHeaderInfo(index)
    if name == item.name and count == item.count and (sender or "?") == item.sender then
        return tooltipHasLines(pcall(GameTooltip.SetInboxItem, GameTooltip, index))
    end
end

local function liveBagTooltip(item, itemString)
    if M.view ~= "characters" or not M.isCurrentBagView or not M.isCurrentBagView()
        or not GameTooltip.SetBagItem or not GetContainerItemLink or not GetContainerNumSlots then return end
    local foundBag, foundSlot, foundLink
    for bag = 0, 4 do
        for slot = 1, GetContainerNumSlots(bag) or 0 do
            local link = GetContainerItemLink(bag, slot)
            local current = M.itemString(link)
            if current then
                local _, _, name = string.find(link, "|h%[(.-)%]")
                if (itemString and current == itemString) or (not itemString and name == item.name) then
                    if foundLink and foundLink ~= current then return end
                    foundBag, foundSlot, foundLink = bag, slot, current
                    if itemString then
                        return tooltipHasLines(pcall(GameTooltip.SetBagItem, GameTooltip, bag, slot))
                    end
                end
            end
        end
    end
    if foundBag then
        return tooltipHasLines(pcall(GameTooltip.SetBagItem, GameTooltip, foundBag, foundSlot))
    end
end

local function showItemTooltip(region)
    local item = region.item
    if not item or not item.name or not GameTooltip then return end
    GameTooltip:Hide()
    GameTooltip:SetOwner(region, "ANCHOR_RIGHT")
    tooltipOwner = region
    GameTooltip:ClearLines()

    local itemString = M.itemString(item.itemString)
    if liveInboxTooltip(item) or liveBagTooltip(item, itemString) then
        GameTooltip:Show()
        return
    end

    -- Historical and other characters' items still use the native hyperlink tooltip.
    itemString = itemString or M.cachedItemString(item.name)
    if itemString and GameTooltip.SetHyperlink then
        GameTooltip:ClearLines()
        if tooltipHasLines(pcall(GameTooltip.SetHyperlink, GameTooltip, itemString)) then
            GameTooltip:Show()
            return
        end
    end

    GameTooltip:ClearLines()
    GameTooltip:AddLine(item.name)
    GameTooltip:Show()
end

local function buildWindow()
    local frame = CreateFrame("Frame", "MailItemLogWindow", UIParent)
    frame:SetWidth(825)
    frame:SetHeight(533)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetFrameStrata("DIALOG")
    M.skinPanel(frame)
    M.surface(frame, 1, -1, 823, 42, 0.085, 0.13, 0.18)
    M.surface(frame, 16, -14, 3, 24, 0.38, 0.82, 0.74)
    M.surface(frame, 16, -74, 793, 1, 0.19, 0.26, 0.34)
    M.surface(frame, 16, -479, 793, 1, 0.19, 0.26, 0.34)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    if frame.SetClampedToScreen then frame:SetClampedToScreen(false) end
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function() frame:StartMoving() end)
    frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    frame:Hide()
    table.insert(UISpecialFrames, "MailItemLogWindow")

    local title = M.label(frame, "GameFontNormalLarge", 27, -16)
    title:SetText("Mail Item Log")
    frame.inboxAlertTitle = M.label(frame, "GameFontHighlight", 197, -20)
    frame.inboxAlertTitle:SetWidth(406)
    frame.inboxAlertTitle:SetHeight(16)
    frame.inboxAlertTitle:SetTextColor(1, 0.45, 0.2)
    M.closeButton(frame, function() frame:Hide() end)
    frame.sentTab = M.button(frame, "Sent Items", 126, 24, 16, -46, function()
        selectTab("sent")
    end)
    frame.inboxTab = M.button(frame, "Inbox Items", 126, 24, 146, -46, function()
        selectTab("inbox")
    end)
    frame.sharedTab = M.button(frame, "Shared Inbox", 126, 24, 276, -46, function()
        selectTab("shared")
        if ShowFriends then ShowFriends() end
    end)
    frame.rtsTab = M.button(frame, "RTS", 126, 24, 406, -46, function()
        selectTab("rts")
    end)
    if M.buildTransferControls then
        frame.transferTab = M.button(frame, "Transfer", 126, 24, 536, -46, function()
            selectTab("transfer")
        end)
        M.buildTransferControls(frame)
    end
    if M.characterModuleLoaded then
        frame.characterTab = M.button(frame, "My Characters", 126, 24, frame.transferTab and 666 or 536, -46, function()
            selectTab("characters")
        end)
        M.buildCharacterControls(frame)
    end
    for _, tab in ipairs({frame.sentTab, frame.inboxTab, frame.sharedTab, frame.rtsTab}) do
        M.styleButton(tab, "tab")
    end
    if frame.transferTab then M.styleButton(frame.transferTab, "tab") end
    if frame.characterTab then M.styleButton(frame.characterTab, "tab") end
    M.buildRTSControls(frame)
    local menu = CreateFrame("Frame", nil, frame)
    menu:SetWidth(170)

    menu:SetFrameLevel(frame:GetFrameLevel() + 12)
    menu:EnableMouse(true)
    M.skinPanel(menu, true)
    menu:Hide()
    frame:SetScript("OnHide", function() menu:Hide() end)
    local opener = M.button(frame, "", 170, 24, 615, -15, function()
        if menu:IsShown() then menu:Hide() else menu:Show() end
    end)
    menu:SetPoint("TOPRIGHT", opener, "BOTTOMRIGHT", 0, -1)
    local optionCount = 0
    for _, option in ipairs(openingTabs) do
        local key, title = option[1], option[2]
        if (key ~= "characters" or M.characterModuleLoaded) and (key ~= "transfer" or frame.transferTab) then
            optionCount = optionCount + 1
            M.button(menu, title, 152, 22, 9, -8 - (optionCount - 1) * 26, function()
                M.db.openingTab = key
                opener:SetText("Open on: " .. title)
                menu:Hide()
            end)
            if M.db.openingTab == key then opener:SetText("Open on: " .. title) end
        end
    end
    menu:SetHeight(12 + optionCount * 26)
    M.buildSharedControls(frame)
    M.buildInboxControls(frame)
    local list = CreateFrame("Frame", nil, frame)
    list:SetAllPoints(frame)
    frame.itemList = list
    M.surface(list, 16, -101, 793, 34, 0.085, 0.125, 0.17)
    frame.status = M.label(list, "GameFontHighlightSmall", 21, -81)
    frame.sharedOwner = M.label(frame, "GameFontNormal", 183, -144)
    frame.filterBoxes = {}
    for index, filter in ipairs(filterFields) do
        local field = filter[1]
        local x = 21 + (index - 1) * 210
        M.label(list, "GameFontNormalSmall", x, -115):SetText(filter[2])
        local box = CreateFrame("EditBox", "MailItemLogFilter" .. index, list, "InputBoxTemplate")
        box:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 44, -107)
        box:SetWidth(151)
        box:SetHeight(22)
        box:SetAutoFocus(false)
        box:SetMaxLetters(100)
        M.styleInput(box)
        box:SetScript("OnTextChanged", function()
            local value = box:GetText() or ""
            if value == (M.tabState[M.view].filters[field] or "") then return end
            M.tabState[M.view].filters[field] = value ~= "" and value or nil
            M.page = 1
            M.redraw()
        end)
        box:SetScript("OnEnterPressed", function() box:ClearFocus() end)
        box:SetScript("OnEscapePressed", function() box:ClearFocus() end)
        frame.filterBoxes[field] = box
    end
    M.button(list, "Clear filters", 97, 22, 660, -107, function()
        M.tabState[M.view].filters = {}
        selectTab(M.view)
    end)
    frame.headings = {}
    for index = 1, table.getn(M.rtsColumns) do
        local columnIndex = index
        frame.headings[index] = M.button(list, "", 100, 23, 16, -170, function()
            local current = columnsByTab[M.view]
            local column = current and current[columnIndex]
            if not column then return end
            local field = column[1]
            local state = M.tabState[M.view]
            if state.sort == field then
                state.ascending = not state.ascending
            else
                state.sort = field
                state.ascending = field ~= "timestamp" and field ~= "count"
            end
            M.page = 1
            M.redraw()
        end)
    end
    frame.rows = {}
    frame.rowBackgrounds = {}
    frame.itemIcons = {}
    frame.itemHover = {}
    for index = 1, M.PAGE_SIZE do
        local row = list:CreateTexture(nil, "BACKGROUND")
        row:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -196 - (index - 1) * 23)
        row:SetWidth(773)
        row:SetHeight(23)
        if math.mod(index, 2) == 1 then
            row:SetTexture(0.095, 0.14, 0.19, 1)
        else
            row:SetTexture(0.077, 0.116, 0.16, 1)
        end
        frame.rowBackgrounds[index] = row
        local cells = {}
        for col = 1, table.getn(M.rtsColumns) do
            cells[col] = M.label(list, "GameFontHighlight", 21, -201 - (index - 1) * 23)
            cells[col]:SetHeight(16)
        end
        frame.rows[index] = cells
        local icon = list:CreateTexture(nil, "ARTWORK")
        icon:SetWidth(16)
        icon:SetHeight(16)
        icon:Hide()
        frame.itemIcons[index] = icon
        local hover = CreateFrame("Frame", nil, list)
        hover:EnableMouse(true)
        hover:SetHeight(23)
        hover:SetScript("OnEnter", function() showItemTooltip(hover) end)
        hover:SetScript("OnLeave", function() hideItemTooltip(hover) end)
        hover:SetScript("OnHide", function() hideItemTooltip(hover) end)
        hover:Hide()
        frame.itemHover[index] = hover
    end
    frame.previous = M.button(list, "Previous", 90, 23, 16, -487, function()
        M.page = M.page - 1
        M.redraw()
    end)
    frame.next = M.button(list, "Next", 90, 23, 112, -487, function()
        M.page = M.page + 1
        M.redraw()
    end)
    frame.pageLabel = M.label(list, "GameFontHighlight", 218, -493)
    return frame
end

function M.enable(control, active)
    active = active and true or false
    if control.milEnabled == active then return end
    control.milEnabled = active
    if active then control:Enable() else control:Disable() end
    buttonText(control)
end

function M.updateInboxAlertTitle()
    if not window or not window:IsShown() then return end
    window.inboxAlertTitle:SetText(M.inboxAlertTitleText and M.inboxAlertTitleText() or "")
end

M.redraw = function()
    if not window or not window:IsShown() then return end

    M.updateInboxAlertTitle()
    local now = time()
    local items, status, inboxRecipient
    local columns = columnsByTab[M.view]
    local state = M.tabState[M.view]
    M.enable(window.sentTab, M.view ~= "sent")
    M.enable(window.inboxTab, M.view ~= "inbox")
    M.enable(window.sharedTab, M.view ~= "shared")
    M.enable(window.rtsTab, M.view ~= "rts")
    if window.characterTab then
        for _, button in pairs(window.characterModeButtons) do
            if M.view == "characters" then button:Show() else button:Hide() end
        end
        if M.view == "characters" then
            window.characterList:Show()
            window.characterInfo:Show()
        else
            window.characterList:Hide()
            window.characterInfo:Hide()
        end
        M.enable(window.characterTab, M.view ~= "characters")
    end
    if M.view == "inbox" then
        window.clearInboxes:Show()
        M.enable(window.clearInboxes, next(M.db.inboxes) ~= nil)
    else
        window.clearInboxes:Hide()
    end
    if M.view == "rts" then
        window.autoRTS:SetText(M.db.autoReturnRTS and "Auto-return RTS: On" or "Auto-return RTS: Off")
        M.styleButton(window.autoRTS, M.db.autoReturnRTS and "selected" or "button")
        window.logRTS:SetText(M.db.logRTSInSent and "Record in Sent Items: On" or "Record in Sent Items: Off")
        M.styleButton(window.logRTS, M.db.logRTSInSent and "selected" or "button")
        window.autoRTS:Show()
        window.logRTS:Show()
        window.rtsHelp:Show()
    else
        window.autoRTS:Hide()
        window.logRTS:Hide()
        window.rtsHelp:Hide()
    end
    if M.view == "shared" then
        window.friends:Show()
        window.sharedOwner:Show()
        window.sharedOwner:SetText("")
    else
        window.friends:Hide()
        window.sharedOwner:Hide()
    end
    if M.view ~= "inbox" then window.chooseInbox:Hide() end
    if window.transferTab then
        local transferShown = M.view == "transfer"
        M.enable(window.transferTab, not transferShown)
        if transferShown then
            window.itemList:Hide()
            window.transferPanel:Show()
            M.redrawTransferControls(window.transferPanel)
            return
        end
        window.transferPanel:Hide()
    end
    window.itemList:Show()
    if M.view == "sent" then
        items, status = M.db.sent, "Successful sends | Last 30 days"
    elseif M.view == "rts" then
        items, status = M.getRTSTabItems()
    elseif M.view == "characters" then
        items, status, inboxRecipient = M.getCharacterTabItems(window)
    elseif M.view == "shared" then
        items, status, inboxRecipient = M.getSharedTabItems(window, now)
    else
        items, status, inboxRecipient = M.getInboxTabItems(window)
    end

    local entries = visibleItems(items, inboxRecipient, now)
    local count = table.getn(entries)
    if M.view == "shared" and M.sharedSnapshot and table.getn(items) > 0 and count == 0 then
        status = status .. " | No items match the current filters or expiration."
    end
    local pages = math.max(1, math.ceil(count / M.PAGE_SIZE))
    M.page = math.min(pages, math.max(1, M.page))
    window.status:SetText(status)
    window.pageLabel:SetText(string.format("Page %d / %d  (%d items)", M.page, pages, count))
    M.enable(window.previous, M.page > 1)
    M.enable(window.next, M.page < pages)

    local x = (M.view == "shared" or M.view == "characters") and 183 or 16
    local tableLeft = x
    for index, heading in ipairs(window.headings) do
        local column = columns[index]
        if column then
            local title = column[2]
            if state.sort == column[1] then
                title = title .. (state.ascending and " +" or " -")
            end
            heading:ClearAllPoints()
            heading:SetPoint("TOPLEFT", window, "TOPLEFT", x, -170)
            heading:SetWidth(column[3])
            heading:SetText(title)
            M.styleButton(heading, state.sort == column[1] and "sorted" or "heading")
            heading:Show()
            for rowIndex, cells in ipairs(window.rows) do
                local cell = cells[index]
                cell:ClearAllPoints()
                local inset = 5
                if column[1] == "name" then
                    local icon = window.itemIcons[rowIndex]
                    icon:ClearAllPoints()
                    icon:SetPoint("TOPLEFT", window, "TOPLEFT", x + 5, -199 - (rowIndex - 1) * 23)
                    local hover = window.itemHover[rowIndex]
                    hover:ClearAllPoints()
                    hover:SetPoint("TOPLEFT", window, "TOPLEFT", x, -196 - (rowIndex - 1) * 23)
                    hover:SetWidth(column[3])
                    inset = inset + 21
                end
                cell:SetPoint("TOPLEFT", window, "TOPLEFT", x + inset, -201 - (rowIndex - 1) * 23)
                cell:SetWidth(column[3] - inset - 5)
                cell:SetJustifyH((column[1] == "count" or column[1] == "delta") and "RIGHT" or "LEFT")
            end
            x = x + column[3]
        else
            heading:Hide()
        end
    end
    for index, background in ipairs(window.rowBackgrounds) do
        background:ClearAllPoints()
        background:SetPoint("TOPLEFT", window, "TOPLEFT", tableLeft, -196 - (index - 1) * 23)
        background:SetWidth(x - tableLeft)
    end
    if M.view == "characters" or M.view == "inbox" then
        local button = M.view == "characters" and window.characterModeButtons.Changes or window.clearInboxes
        local lastHeading = window.headings[table.getn(columns)]
        button:ClearAllPoints()
        button:SetPoint("BOTTOMRIGHT", lastHeading, "TOPRIGHT", 0, 9)
        if M.view == "characters" then
            local occupiedWidth = 8
            for _, modeButton in pairs(window.characterModeButtons) do
                occupiedWidth = occupiedWidth + modeButton:GetWidth()
            end
            window.characterInfo:SetWidth(x - 183 - occupiedWidth - 8)
        end
    end
    for index, cells in ipairs(window.rows) do
        local entry = entries[(M.page - 1) * M.PAGE_SIZE + index]
        local item = entry and entry.item
        local hover = window.itemHover[index]
        if hover.item ~= item then hideItemTooltip(hover) end
        hover.item = item
        if item and item.name then
            hover:Show()
        else
            hover:Hide()
        end
        local icon = window.itemIcons[index]
        if item and item.icon then
            icon:SetTexture("Interface\\Icons\\" .. item.icon)
            icon:Show()
        else
            icon:Hide()
        end
        local color = item and item.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[item.quality]
        for col, cell in ipairs(cells) do
            local column = columns[col]
            local value
            if entry and column then
                local field = column[1]
                value = field == "recipient" and entry.recipient or entry.item[field]
                if field == "timestamp" or field == "expires" then value = M.stamp(value) end
                if field == "delta" and value and value > 0 then value = "+" .. value end
                if field == "returnedAt" then value = value and "Returned" or "Not seen yet" end
                if M.view == "rts" and field == "name" and not value and (entry.item.money or 0) > 0 then
                    value = entry.item.money .. " copper"
                end
            end
            if column and column[1] == "name" and color then
                cell:SetTextColor(color.r, color.g, color.b)
            else
                tint(cell, column and (column[1] == "name" or column[1] == "count") and textColor or mutedColor)
            end
            cell:SetText(value and tostring(value) or "")
        end
    end
end

function M.toggleWindow()
    if not M.db then return end
    if not window then window = buildWindow() end
    if window:IsShown() then
        window:Hide()
    else
        local tab = M.db.openingTab == "last" and M.db.lastTab or M.db.openingTab
        window:Show()
        if M.view ~= tab then
            selectTab(tab)
        else
            if tab == "characters" then M.reloadCharacters() end
            M.db.lastTab = tab
            M.redraw()
        end
        if tab == "shared" and ShowFriends then ShowFriends() end
    end
end
