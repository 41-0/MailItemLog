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

function M.button(parent, caption, width, height, x, y, action)
    local control = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    control:SetWidth(width)
    control:SetHeight(height)
    control:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    control:SetText(caption)
    control:SetScript("OnClick", action)
    return control
end

function M.label(parent, template, x, y)
    local font = parent:CreateFontString(nil, "OVERLAY", template)
    font:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    font:SetJustifyH("LEFT")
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

local function showItemTooltip(region)
    local item = region.item
    if not item or not item.name or not GameTooltip then return end
    GameTooltip:SetOwner(region, "ANCHOR_RIGHT")
    tooltipOwner = region
    GameTooltip:ClearLines()
    local itemString = M.itemString(item.itemString)
    if not itemString and type(GetItemInfo) == "function" then
        local ok, name, link = pcall(GetItemInfo, item.name)
        if ok and name == item.name then itemString = M.itemString(link) end
    end
    if itemString then
        local ok = pcall(GameTooltip.SetHyperlink, GameTooltip, itemString)
        if ok and (not GameTooltip.NumLines or GameTooltip:NumLines() > 0) then
            GameTooltip:Show()
            return
        end
        GameTooltip:ClearLines()
    end
    GameTooltip:AddLine(item.name)
    GameTooltip:Show()
end

local function buildWindow()
    local frame = CreateFrame("Frame", "MailItemLogWindow", UIParent)
    frame:SetWidth(825)
    frame:SetHeight(533)
    frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    frame:SetFrameStrata("DIALOG")
    frame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32,
        insets = { left = 11, right = 12, top = 12, bottom = 11 },
    })
    frame:SetMovable(true)
    frame:EnableMouse(true)
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function() frame:StartMoving() end)
    frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    frame:Hide()
    table.insert(UISpecialFrames, "MailItemLogWindow")

    local title = M.label(frame, "GameFontNormalLarge", 21, -19)
    title:SetText("Mail Item Log")
    frame.inboxAlertTitle = M.label(frame, "GameFontHighlight", 174, -21)
    frame.inboxAlertTitle:SetWidth(430)
    frame.inboxAlertTitle:SetHeight(16)
    frame.inboxAlertTitle:SetTextColor(1, 0.45, 0.2)
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -5, -5)
    close:SetScript("OnClick", function() frame:Hide() end)
    frame.sentTab = M.button(frame, "Sent Items", 110, 24, 16, -46, function()
        selectTab("sent")
    end)
    frame.inboxTab = M.button(frame, "Inbox Items", 110, 24, 129, -46, function()
        selectTab("inbox")
    end)
    frame.sharedTab = M.button(frame, "Shared Inbox", 110, 24, 242, -46, function()
        selectTab("shared")
        if ShowFriends then ShowFriends() end
    end)
    frame.rtsTab = M.button(frame, "RTS", 110, 24, 355, -46, function()
        selectTab("rts")
    end)
    if M.buildTransferControls then
        frame.transferTab = M.button(frame, "Transfer", 110, 24, 468, -46, function()
            selectTab("transfer")
        end)
        M.buildTransferControls(frame)
    end
    if M.characterModuleLoaded then
        frame.characterTab = M.button(frame, "My Characters", 121, 24, frame.transferTab and 581 or 468, -46, function()
            selectTab("characters")
        end)
        M.buildCharacterControls(frame)
    end
    M.buildRTSControls(frame)
    local menu = CreateFrame("Frame", nil, frame)
    menu:SetWidth(170)

    menu:SetFrameLevel(frame:GetFrameLevel() + 12)
    menu:EnableMouse(true)
    menu:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
    })
    menu:SetBackdropColor(0.06, 0.06, 0.08, 1)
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
    frame.itemIcons = {}
    frame.itemHover = {}
    for index = 1, M.PAGE_SIZE do
        local row = list:CreateTexture(nil, "BACKGROUND")
        row:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -196 - (index - 1) * 23)
        row:SetWidth(773)
        row:SetHeight(23)
        row:SetTexture(1, 1, 1, 0.045 * (index - 2 * math.floor(index / 2)))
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
    if active then control:Enable() else control:Disable() end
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
        window.logRTS:SetText(M.db.logRTSInSent and "Record in Sent Items: On" or "Record in Sent Items: Off")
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
            end
            x = x + column[3]
        else
            heading:Hide()
        end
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
                cell:SetTextColor(1, 1, 1)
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
