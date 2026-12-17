local M = MailItemLogAddon
local active, scanAt, receiptBlocked
local timeout = 8

local function refreshTransfer()
    if M.view == "transfer" and M.redraw then M.redraw() end
end

local function say(message)
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("Mail Item Log SENDTO: " .. message) end
    refreshTransfer()
end

local function settings()
    local all = M.db.forwarding or {}
    M.db.forwarding = all
    local config = all[M.characterKey] or { names = {}, seen = {} }
    config.failures = config.failures or {}
    config.successes = config.successes or {}
    all[M.characterKey] = config
    return config
end

local function namesAllowed(config, sender, recipient)
    return config.allowEveryone or (config.names[string.lower(sender)] and config.names[string.lower(recipient)])
end

local function removeFailure(config, key)
    for index = table.getn(config.failures), 1, -1 do
        if config.failures[index].key == key then table.remove(config.failures, index) end
    end
end

local function recordTransfer(list, job, status, reason)
    table.insert(list, 1, {
        key = job.key, sender = job.sender, recipient = job.recipient,
        name = job.name, count = job.count, status = status, reason = reason, timestamp = time(),
    })
    if table.getn(list) > 100 then table.remove(list) end
end

local function recordFailure(job, status, reason)
    local config = settings()
    removeFailure(config, job.key)
    recordTransfer(config.failures, job, status, reason)
end

local function itemLink(api, index)
    local link = M.mailItemString(api, index)
    if link and string.find(link, "^item:%d+:%d+:%-?%d+:%-?%d+$") then return link end
end

local function draftMatches(job)
    local name, count = M.itemDetails(GetSendMailItem())
    if not job.link then return not name end
    return name == job.name and count == job.count and itemLink(GetSendMailItemLink) == job.link
end

local function noOutgoingMoney()
    if (GetSendMailMoney() or 0) ~= 0 then return false end
    if type(GetSendMailCOD) == "function" then return (GetSendMailCOD() or 0) == 0 end
    -- Older clients expose COD through the send form.
    return SendMailCODButton and not SendMailCODButton:GetChecked()
end

local function emptyDraft()
    return not GetSendMailItem() and noOutgoingMoney()
        and SendMailNameEditBox and (SendMailNameEditBox:GetText() or "") == ""
        and SendMailSubjectEditBox and (SendMailSubjectEditBox:GetText() or "") == ""
        and SendMailBodyEditBox and (SendMailBodyEditBox:GetText() or "") == ""
end

local function bagItems(link)
    local slots = {}
    for bag = 0, 4 do
        for slot = 1, GetContainerNumSlots(bag) do
            if M.itemString(GetContainerItemLink(bag, slot)) == link then
                local _, count, locked = GetContainerItemInfo(bag, slot)
                table.insert(slots, { bag = bag, slot = slot, count = count, locked = locked })
            end
        end
    end
    return slots
end

local function addedSlot(before, after, count)
    local old = {}
    for _, slot in ipairs(before) do old[slot.bag * 1000 + slot.slot] = slot.count end
    local found
    for _, slot in ipairs(after) do
        local key = slot.bag * 1000 + slot.slot
        local delta = slot.count - (old[key] or 0)
        if delta ~= 0 then
            if delta ~= count or found then return end
            found = slot
        end
        old[key] = nil
    end
    if not next(old) then return found end
end

local function hold(reason, retry, status, quiet)
    if not active then return end
    local job = active
    status = status or (job.phase == "taking" and "Receipt unverified" or "Needs review")
    recordFailure(job, status, reason)
    job.phase = retry and "retry" or "review"
    settings().pending.phase = job.phase
    settings().pending.reason = reason
    settings().pending.status = status
    if not retry then active = nil end
    if quiet then
        refreshTransfer()
    else
        say(reason .. (retry and " Use /milsendto retry while this mailbox is open." or " Review manually."))
    end
end

local function send(job)
    local config = settings()
    if not config.enabled or not namesAllowed(config, job.sender, job.recipient) then
        hold("Forwarding or one of the names is no longer allowed.")
        return
    end
    if not draftMatches(job) or not noOutgoingMoney() then
        hold("Outgoing attachment or amount did not match.")
        return
    end
    if GetMoney() < GetSendMailPrice() then
        hold("Not enough money for postage.", true, "Send failed")
        return
    end
    job.phase, job.deadline = "sending", GetTime() + timeout
    config.pending.phase = job.phase
    config.pending.status, config.pending.reason = nil, nil
    refreshTransfer()
    job.authorized = true
    local ok = pcall(SendMail, job.recipient, "Forwarded mail", job.body)
    job.authorized = nil
    if not ok and active == job then hold("Send result is unknown.") end
end

function M.canSendDuringForward()
    return not active or active.authorized
end

function M.forwardSending()
    return active and active.phase == "sending"
end

function M.forwardResult(success)
    if not M.forwardSending() then return false end
    if success then
        local config = settings()
        config.seen[active.key] = time()
        removeFailure(config, active.key)
        recordTransfer(config.successes, active, "Forwarded")
        local recipient = active.recipient
        config.pending = nil
        active, scanAt = nil, GetTime() + 0.5
        say("Forwarded to " .. recipient .. ".")
    else
        hold("The server rejected the send.", true, "Send failed")
    end
    return true
end

function M.forwardInboxUpdate()
    if active and active.phase == "taking" then active.inboxUpdated = true end
    scanAt = GetTime() + 0.5
end

function M.closeForward()
    if active then
        local reason = active.phase == "sending" and "Send result is unknown after mailbox close."
            or "Mailbox closed with an unfinished transfer."
        hold(reason)
    end
    scanAt, receiptBlocked = nil, nil
end

local function transferRecipient(subject)
    local _, _, recipient, suffix = string.find(subject or "", "^SENDTO%s+(%a+)(.*)$")
    if not recipient then return end

    -- Bulk mail addons can append more than one numeric suffix.
    while string.find(suffix, "%S") do
        local _, last = string.find(suffix, "^%s*%(%s*%d+%s*%)")
        if not last then _, last = string.find(suffix, "^%s*%[%s*%d+%s*%]") end
        if not last then _, last = string.find(suffix, "^%s*%(%s*%d+%s*/%s*%d+%s*%)") end
        if not last then _, last = string.find(suffix, "^%s*%[%s*%d+%s*/%s*%d+%s*%]") end
        if not last then return end
        suffix = string.sub(suffix, last + 1)
    end
    return recipient
end

local function start(config)
    if not emptyDraft() or CursorHasItem() then return end
    local total = GetInboxNumItems()
    for index = 1, total do
        local _, _, sender, subject, money, cod, _, hasItem, _, returned, _, _, gm = GetInboxHeaderInfo(index)
        local recipient = transferRecipient(subject)
        if sender and recipient and string.lower(recipient) ~= string.lower(M.characterName)
            and namesAllowed(config, sender, recipient)
            and (money or 0) == 0 and (cod or 0) == 0
            and (not returned or returned == 0) and (not gm or gm == 0) then
            local body = GetInboxText(index)
            if type(body) ~= "string" then body = "" end
            local key = string.lower(sender) .. "\n" .. subject .. "\n" .. body
            if not config.seen[key] then
                local job = { recipient = recipient, sender = sender, subject = subject, index = index, body = body, key = key }
                if hasItem and hasItem ~= 0 then
                    job.link = itemLink(GetInboxItemLink, index)
                    job.name, job.count = M.inboxItem(index)
                    if not job.link or not job.name or type(job.count) ~= "number" or job.count < 1 or math.floor(job.count) ~= job.count
                        or type(GetSendMailItemLink) ~= "function" then
                        recordFailure(job, "Not received", "Attachment identity could not be verified.")
                        say("Attachment identity could not be verified. Mail left in the inbox.")
                        return
                    end
                    job.before = bagItems(job.link)
                end
                local _, _, currentSender, currentSubject = GetInboxHeaderInfo(index)
                if currentSender ~= sender or currentSubject ~= subject
                    or (job.link and itemLink(GetInboxItemLink, index) ~= job.link) then return end
                config.pending = { key = key, sender = sender, recipient = recipient, link = job.link,
                    name = job.name, count = job.count, timestamp = time() }
                active = job
                if job.link then
                    job.phase, job.deadline = "taking", GetTime() + timeout
                    config.pending.phase = job.phase
                    refreshTransfer()
                    TakeInboxItem(index)
                else
                    send(job)
                end
                return
            end
        end
    end
end

local function sourceStillHasAttachment(job)
    local _, _, sender, subject, _, _, _, attached = GetInboxHeaderInfo(job.index)
    return attached and attached ~= 0 and sender == job.sender and subject == job.subject
        and itemLink(GetInboxItemLink, job.index) == job.link
end

function M.pumpForward(now)
    if not M.mailboxOpen then return end
    if active then
        if active.phase == "sending" and now >= active.deadline then
            hold("No send confirmation received.")
        elseif active.phase == "taking" then
            local job = active
            if job.inboxUpdated and not sourceStillHasAttachment(job) then
                local slot = addedSlot(job.before, bagItems(job.link), job.count)
                if slot and not slot.locked then
                    if not emptyDraft() or CursorHasItem() then
                        hold("A draft or cursor item blocked forwarding.")
                        return
                    end
                    if slot.count == job.count then
                        PickupContainerItem(slot.bag, slot.slot)
                    else
                        SplitContainerItem(slot.bag, slot.slot, job.count)
                    end
                    if CursorHasItem() then ClickSendMailItemButton() end
                    if CursorHasItem() then
                        ClearCursor()
                        hold("Could not attach the received item.")
                        return
                    end
                    send(job)
                    return
                end
            end
            if now >= job.deadline then
                hold("Receipt could not be verified. Check the inbox and bags.")
            end
        end
        return
    end
    if scanAt and now >= scanAt and not M.inboxScanPending and not M.rts.returning and not M.sendInProgress then
        scanAt = nil
        local config = settings()
        if config.enabled and not config.pending and not receiptBlocked then start(config) end
    end
end

function M.forwardTakeFailed()
    if not active or active.phase ~= "taking" then return false end
    local job = active
    local _, _, sender, subject = GetInboxHeaderInfo(job.index)
    local _, count = M.inboxItem(job.index)
    if sender == job.sender and subject == job.subject and count == job.count
        and itemLink(GetInboxItemLink, job.index) == job.link then
        recordFailure(job, "Not received", "Receipt rejected. Mail remains in the inbox.")
        settings().pending = nil
        active = nil
        scanAt, receiptBlocked = nil, true
        say("Receipt rejected. Mail remains in the inbox. Reopen the mailbox to try again.")
    else
        hold("Receipt failed and the original mail could not be verified.", false, "Not received")
    end
    return true
end

function M.forwardBusy()
    return active ~= nil
end

local function forwardCommand(message, quiet)
    if not M.db then return end
    local config = settings()
    local _, _, command, name = string.find(message or "", "^%s*(%a+)%s*(%a*)%s*$")
    if command == "on" or command == "off" then
        config.enabled = command == "on"
        if config.enabled and M.mailboxOpen then scanAt = GetTime() + 0.5 end
        if not config.enabled and active and active.phase == "taking" then hold("Forwarding disabled during receipt.", false, nil, quiet) end
        if quiet then
            refreshTransfer()
        else
            say(config.enabled and "Automatic forwarding enabled." or "Automatic forwarding disabled.")
        end
    elseif (command == "allow" or command == "remove") and name ~= "" then
        local key = string.lower(name)
        config.names[key] = command == "allow" and name or nil
        if not quiet then say(name .. (config.names[key] and " allowed." or " removed.")) end
    elseif command == "retry" then
        if active and active.phase == "retry" and M.mailboxOpen and not M.sendInProgress
            and config.enabled and namesAllowed(config, active.sender, active.recipient) and not CursorHasItem() then
            send(active)
        else
            say("No verified draft to retry. Check the inbox and bags.")
        end
    elseif command == "resolve" and config.pending and (not active or active.phase == "retry") then
        config.seen[config.pending.key] = time()
        config.pending, active = nil, nil
        say("Marked as manually resolved. This request will not be retried.")
    else
        say(config.enabled and "Enabled." or "Disabled.")
        if config.pending then
            say("Pending for " .. config.pending.recipient .. ": " .. (config.pending.reason or config.pending.phase or "review") .. ".")
        end
        say("/milsendto on | off | allow Name | remove Name | retry | resolve")
    end
end

function M.forwardCommand(message)
    forwardCommand(message, false)
end

local function allowedNames(config)
    local names = {}
    for key in pairs(config.names) do table.insert(names, key) end
    table.sort(names)
    return names
end

local function popup(parent, title, width, height)
    local frame = CreateFrame("Frame", nil, parent)
    frame:SetWidth(width)
    frame:SetHeight(height)
    frame:SetPoint("CENTER", parent, "CENTER", 0, 0)
    frame:SetFrameStrata("FULLSCREEN_DIALOG")
    frame:EnableMouse(true)
    M.skinPanel(frame, true)
    M.surface(frame, 1, -1, width - 2, 39, 0.085, 0.13, 0.18)
    M.surface(frame, 16, -14, 3, 24, 0.38, 0.82, 0.74)
    M.label(frame, "GameFontNormalLarge", 27, -13):SetText(title)
    M.closeButton(frame, function() frame:Hide() end)
    frame:Hide()
    return frame
end

local function buildAllowed(panel)
    local help = M.label(panel, "GameFontHighlightSmall", 21, -49)
    help:SetWidth(338)
    help:SetHeight(28)
    help:SetText("When Allow everyone is off, both the sender and recipient must be listed.")
    local input = CreateFrame("EditBox", "MailItemLogTransferName", panel, "InputBoxTemplate")
    input:SetPoint("TOPLEFT", panel, "TOPLEFT", 26, -82)
    input:SetWidth(170)
    input:SetHeight(24)
    input:SetAutoFocus(false)
    input:SetMaxLetters(24)
    M.styleInput(input)
    panel.nameInput = input
    panel.message = M.label(panel, "GameFontHighlightSmall", 21, -111)

    local function addName()
        local _, _, name = string.find(input:GetText() or "", "^%s*(%a+)%s*$")
        if not name then
            panel.message:SetText("Enter a character name.")
            return
        end
        forwardCommand("allow " .. name, true)
        panel.message:SetText("")
        input:SetText("")
        input:ClearFocus()
        local names = allowedNames(settings())
        for index, key in ipairs(names) do
            if key == string.lower(name) then
                panel.page = math.ceil(index / table.getn(panel.rows))
                break
            end
        end
        M.redraw()
    end
    input:SetScript("OnEnterPressed", addName)
    input:SetScript("OnEscapePressed", function() input:ClearFocus() end)
    panel:SetScript("OnHide", function() input:ClearFocus() end)
    M.button(panel, "Add", 84, 24, 209, -82, addName)

    panel.page = 1
    panel.rows = {}
    for index = 1, 9 do
        local y = -137 - (index - 1) * 26
        M.surface(panel, 16, y + 1, 348, 25, 0.085, 0.13, 0.18, math.mod(index, 2) == 1 and 0.9 or 0.45)
        local row = { label = M.label(panel, "GameFontHighlight", 24, y - 5) }
        row.remove = M.button(panel, "Remove", 84, 22, 272, y, function()
            if not row.key then return end
            forwardCommand("remove " .. row.key, true)
            M.redraw()
        end)
        panel.rows[index] = row
    end
    panel.previous = M.button(panel, "Previous", 90, 23, 21, -378, function()
        panel.page = panel.page - 1
        M.redraw()
    end)
    panel.next = M.button(panel, "Next", 90, 23, 117, -378, function()
        panel.page = panel.page + 1
        M.redraw()
    end)
    panel.pageLabel = M.label(panel, "GameFontHighlightSmall", 218, -385)
end

local function redrawAllowed(panel, config)
    local names = allowedNames(config)
    local size = table.getn(panel.rows)
    local pages = math.max(1, math.ceil(table.getn(names) / size))
    panel.page = math.min(pages, math.max(1, panel.page))
    for index, row in ipairs(panel.rows) do
        row.key = names[(panel.page - 1) * size + index]
        if row.key then
            local name = config.names[row.key]
            row.label:SetText(type(name) == "string" and name or row.key)
            row.remove:Show()
        else
            row.label:SetText("")
            row.remove:Hide()
        end
    end
    M.enable(panel.previous, panel.page > 1)
    M.enable(panel.next, panel.page < pages)
    panel.pageLabel:SetText(table.getn(names) == 0 and "No allowed characters"
        or string.format("Page %d / %d", panel.page, pages))
end


local function buildHistory(parent, top, bottom, width)
    local list = { page = 1, rows = {} }
    for index = 1, 8 do
        local y = top - (index - 1) * 34
        M.surface(parent, 16, y + 3, width, 33, 0.10, 0.15, 0.20, math.mod(index, 2) == 1 and 0.95 or 0.48)
        local title = M.label(parent, "GameFontHighlight", 24, y)
        title:SetWidth(width - 16)
        title:SetHeight(15)
        local detail = M.label(parent, "GameFontHighlightSmall", 24, y - 16)
        detail:SetWidth(width - 16)
        detail:SetHeight(14)
        list.rows[index] = { title = title, detail = detail }
    end
    list.previous = M.button(parent, "Previous", 90, 23, 21, bottom, function()
        list.page = list.page - 1
        M.redraw()
    end)
    list.next = M.button(parent, "Next", 90, 23, 117, bottom, function()
        list.page = list.page + 1
        M.redraw()
    end)
    list.pageLabel = M.label(parent, "GameFontHighlightSmall", 218, bottom - 7)
    return list
end

local function redrawHistory(list, entries, empty)
    local size, count = table.getn(list.rows), table.getn(entries)
    local pages = math.max(1, math.ceil(count / size))
    list.page = math.min(pages, math.max(1, list.page))
    for index, row in ipairs(list.rows) do
        local entry = entries[(list.page - 1) * size + index]
        if entry then
            local item = entry.name or (entry.count and "Attachment" or "Mail")
            if entry.count then item = item .. " x" .. entry.count end
            row.title:SetText((entry.status or "Pending") .. " | " .. (entry.sender or "?")
                .. " -> " .. entry.recipient .. " | " .. item)
            local stamp = entry.timestamp and M.stamp(entry.timestamp) or ""
            row.detail:SetText(entry.reason and (stamp ~= "" and stamp .. " | " or "") .. entry.reason or stamp)
        else
            row.title:SetText("")
            row.detail:SetText("")
        end
    end
    M.enable(list.previous, list.page > 1)
    M.enable(list.next, list.page < pages)
    list.pageLabel:SetText(count == 0 and empty or string.format("Page %d / %d", list.page, pages))
end

function M.buildTransferControls(frame)
    local panel = CreateFrame("Frame", nil, frame)
    panel:SetAllPoints(frame)
    panel:Hide()
    frame.transferPanel = panel

    local allowed = popup(panel, "Allowed characters", 380, 421)
    panel.allowed = allowed
    buildAllowed(allowed)
    local success = popup(panel, "Successful transfers", 760, 395)
    panel.success = success
    success.history = buildHistory(success, -54, -352, 728)
    panel:SetScript("OnHide", function()
        allowed:Hide()
        success:Hide()
    end)

    panel.toggle = M.button(panel, "", 148, 24, 21, -80, function()
        forwardCommand(settings().enabled and "off" or "on", true)
    end)
    M.button(panel, "Allow all friends", 136, 24, 177, -80, function()
        local names = settings().names
        local added = 0
        for index = 1, GetNumFriends() do
            local name = GetFriendInfo(index)
            if name and string.find(name, "^%a+$") then
                local key = string.lower(name)
                if not names[key] then
                    names[key] = name
                    added = added + 1
                end
            end
        end
        say("Added " .. added .. " friend(s) to allowed characters.")
    end)
    panel.allowEveryone = M.button(panel, "", 140, 24, 321, -80, function()
        local config = settings()
        config.allowEveryone = not config.allowEveryone
        if config.allowEveryone and config.enabled and M.mailboxOpen then scanAt = GetTime() + 0.5 end
        M.redraw()
    end)
    M.button(panel, "Allowed characters", 148, 24, 469, -80, function()
        success:Hide()
        allowed:Show()
        M.redraw()
    end)
    M.button(panel, "Successful transfers", 152, 24, 625, -80, function()
        allowed:Hide()
        success:Show()
        M.redraw()
    end)
    M.label(panel, "GameFontHighlightSmall", 21, -116):SetText(
        "Use SENDTO Name as the subject and a different body for each request.")
    M.label(panel, "GameFontNormal", 21, -148):SetText("Pending and failed transfers")
    panel.history = buildHistory(panel, -180, -487, 793)
end

function M.redrawTransferControls(panel)
    local config = settings()
    panel.toggle:SetText(config.enabled and "Auto-forward: On" or "Auto-forward: Off")
    panel.allowEveryone:SetText(config.allowEveryone and "Allow everyone: On" or "Allow everyone: Off")
    M.styleButton(panel.toggle, config.enabled and "selected" or "button")
    M.styleButton(panel.allowEveryone, config.allowEveryone and "selected" or "button")
    local entries = {}
    if config.pending then table.insert(entries, config.pending) end
    for _, entry in ipairs(config.failures) do
        if not config.pending or config.pending.key ~= entry.key then table.insert(entries, entry) end
    end
    redrawHistory(panel.history, entries, "No pending or failed transfers")
    if panel.allowed:IsShown() then redrawAllowed(panel.allowed, config) end
    if panel.success:IsShown() then redrawHistory(panel.success.history, config.successes, "No successful transfers") end
end
