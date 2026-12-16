local M = MailItemLogAddon

local CHANNEL = "MILInboxAlerts"
local PREFIX = "MILA1"
local TTL = 24 * 60 * 60
local NOTICE_DURATION = 10
local REPORT_COOLDOWN = 30
local LIMIT = 100
local MAX_QUEUE = 24
local cache, own, shown = {}, {}, {}
local outgoing, replies, queries = {}, {}, {}
local nextTick, nextSend, nextRelay, saveAt, joinAt, queryAt
local attempt, card, sharedFile

local function normalized(name)
    if type(name) == "string" and string.len(name) <= 24 and string.find(name, "^%a+$") then
        return string.lower(name)
    end
end

local function trimCache()
    local now = time()
    local names = {}
    for name, record in pairs(cache) do
        if not own[name] then
            if record.at < now - TTL then cache[name] = nil
            else table.insert(names, name) end
        end
    end
    if table.getn(names) <= LIMIT then return end
    table.sort(names, function(a, b)
        if cache[a].at == cache[b].at then return a < b end
        return cache[a].at > cache[b].at
    end)
    for index = LIMIT + 1, table.getn(names) do cache[names[index]] = nil end
end

local function merge(name, state, stamp, fromDisk)
    local now = time()
    if not normalized(name) or (state ~= "F" and state ~= "C") or not stamp
        or (stamp < now - TTL and not (fromDisk and own[name])) or stamp > now + 300 then return end
    local previous = cache[name]
    if previous and (previous.at > stamp or (previous.at == stamp and
        (previous.state == state or previous.state == "C"))) then return end
    cache[name] = { state = state, at = stamp }
    return true
end

local function import()
    if not sharedFile then return end
    local ok, data = pcall(ImportFile, sharedFile)
    if not ok or type(data) ~= "string" or string.len(data) > 16000 then return end
    if string.sub(data, 1, 6) ~= "MILA1\n" or string.sub(data, -4) ~= "END\n" then return end
    local pos = 7
    while pos <= string.len(data) - 4 do
        local first, last, name, state, stamp = string.find(data, "([a-zA-Z]+) ([FC]) (%d+)\n", pos)
        if first ~= pos then return end
        merge(normalized(name), state, tonumber(stamp), true)
        pos = last + 1
    end
end

function M.saveInboxAlerts()
    if not M.db or not M.db.inboxAlerts then return end
    import()
    trimCache()
    if sharedFile then
        local lines = { "MILA1" }
        for name, record in pairs(cache) do
            table.insert(lines, name .. " " .. record.state .. " " .. record.at)
        end
        table.insert(lines, "END\n")
        pcall(ExportFile, sharedFile, table.concat(lines, "\n"))
    end
    saveAt = nil
end

local function buildCard()
    local frame = CreateFrame("Frame", "MailItemLogFullInboxNotice", UIParent)
    frame:SetWidth(310)
    frame:SetHeight(76)
    local position = M.db.inboxAlertPosition
    local x = position and tonumber(position.x) or -35
    local y = position and tonumber(position.y) or 145
    frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", x, y)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    if frame.SetClampedToScreen then frame:SetClampedToScreen(true) end
    frame:SetScript("OnDragStart", function()
        frame.dragging = true
        frame:StartMoving()
    end)
    local function finishDrag()
        if not frame.dragging then return end
        frame.dragging = nil
        frame:StopMovingOrSizing()
        local right, bottom = frame:GetRight(), frame:GetBottom()
        local rootRight, rootBottom = UIParent:GetRight(), UIParent:GetBottom()
        if right and bottom and rootRight and rootBottom then
            local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local x, y = right * scale - rootRight, bottom * scale - rootBottom
            M.db.inboxAlertPosition = { x = x, y = y }
            frame:ClearAllPoints()
            frame:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", x, y)
        end
    end
    frame:SetScript("OnDragStop", finishDrag)
    frame:SetScript("OnHide", finishDrag)
    frame:SetFrameStrata("DIALOG")
    frame:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 14,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    frame:SetBackdropColor(0.06, 0.05, 0.04, 0.95)
    M.label(frame, "GameFontNormal", 12, -10):SetText("Mail Item Log")
    frame.message = M.label(frame, "GameFontHighlight", 12, -32)
    frame.message:SetTextColor(1, 0.45, 0.2)
    M.label(frame, "GameFontHighlightSmall", 12, -51):SetText("Reported by MIL. Check the mailbox.")
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -3, -3)
    close:SetScript("OnClick", function()
        if frame.target and cache[frame.target] then shown[frame.target] = cache[frame.target].at end
        frame:Hide()
        frame.target, frame.visibleAt, frame.remaining = nil, nil, nil
    end)
    frame:Hide()
    return frame
end

local function refreshOwn()
    own = {}
    local names = M.alertCharacterNames and M.alertCharacterNames() or { M.characterName }
    for _, name in ipairs(names) do
        local key = normalized(name)
        if key then own[key] = name end
    end
end

function M.inboxFullReported(name)
    local key = normalized(name)
    local row = cache[key]
    return row and row.state == "F" and (own[key] ~= nil or row.at >= time() - TTL)
end

function M.inboxAlertTitleText()
    local names = {}
    for name, display in pairs(own) do
        if M.inboxFullReported(name) then table.insert(names, display) end
    end
    local count = table.getn(names)
    if count == 0 then return "" end
    table.sort(names)
    local index = math.mod(math.floor(GetTime() / 4), count) + 1
    local message = names[index] .. "'s Inbox is full!"
    if count > 1 then message = message .. " (" .. index .. "/" .. count .. ")" end
    return message
end

local function inCombat()
    local combat = UnitAffectingCombat and UnitAffectingCombat("player")
    return M.characterCombat or (combat and combat ~= 0)
end

function M.shouldFlashInboxAlert()
    if inCombat() then return false end
    for name in pairs(own) do
        if M.inboxFullReported(name) then return true end
    end
    return false
end

local function showAlerts()
    local now = GetTime()
    if card and card.target and not M.inboxFullReported(card.target) then
        card:Hide()
        card.target, card.visibleAt, card.remaining = nil, nil, nil
    end
    if inCombat() then
        if card and card:IsShown() then
            card.remaining = math.max(0, card.remaining - (now - card.visibleAt))
            card.visibleAt = nil
            card:Hide()
        end
        return
    end
    if card and card.target then
        if card:IsShown() then
            if card.dragging or now - card.visibleAt < card.remaining then return end
        elseif card.remaining > 0 then
            card.visibleAt = now
            card:Show()
            return
        end
        if cache[card.target] then shown[card.target] = cache[card.target].at end
        card:Hide()
        card.target, card.visibleAt, card.remaining = nil, nil, nil
    end
    for name, display in pairs(own) do
        if M.inboxFullReported(name) and shown[name] ~= cache[name].at then
            card = card or buildCard()
            card.target = name
            card.remaining, card.visibleAt = NOTICE_DURATION, now
            card.message:SetText(display .. "'s Inbox is full!")
            card:Show()
            return
        end
    end
end

function M.refreshInboxAlertNotice()
    showAlerts()
end

function M.replayInboxAlerts()
    for name in pairs(own) do
        if M.inboxFullReported(name) then shown[name] = nil end
    end
    showAlerts()
end

local function changed(name, state, stamp)
    if not merge(name, state, stamp) then return end
    trimCache()
    saveAt = GetTime() + 2
    if state == "C" then shown[name] = nil end
    if own[name] then
        showAlerts()
        if M.updateInboxAlertTitle then M.updateInboxAlertTitle() end
        if M.view == "characters" then M.redraw() end
    end
end

local function channelId()
    if type(GetChannelName) ~= "function" then return end
    local id = GetChannelName(CHANNEL)
    if type(id) == "number" and id > 0 then return id end
end

local function queueReport(name)
    if not outgoing[name] then
        local count = 0
        for _ in pairs(outgoing) do count = count + 1 end
        if count >= MAX_QUEUE then return end
    end
    outgoing[name] = true
end

local function sendReport(name, id)
    local record = cache[name]
    if record and record.at >= time() - TTL then
        SendChatMessage(PREFIX .. " " .. record.state .. " " .. name .. " " .. record.at, "CHANNEL", nil, id)
        return true
    end
end

local function reportFull(name)
    refreshOwn()
    local previous = cache[name]
    if previous and previous.state == "F" and time() - previous.at < REPORT_COOLDOWN then
        showAlerts()
        return
    end
    changed(name, "F", time())
    queueReport(name)
end

-- MAIL_FAILED alone cannot identify the failure reason. Only match explicit mailbox-full errors.
local function fullError(message)
    if type(message) ~= "string" then return false end
    local lower = string.lower(message)
    return string.find(lower, "recipient") and string.find(lower, "mail%s*box")
        and string.find(lower, "full")
end

function M.noteInboxAlertSend(recipient)
    local _, _, trimmed = string.find(recipient or "", "^%s*(.-)%s*$")
    local name = normalized(trimmed)
    attempt = name and { name = name, at = GetTime() } or nil
end

local function finishAttempt()
    if attempt and attempt.failed and attempt.full and math.abs(attempt.failed - attempt.full) <= 2 then
        local name = attempt.name
        attempt = nil
        reportFull(name)
    end
end

function M.inboxAlertError(message)
    if not attempt or GetTime() - attempt.at > 30 or not fullError(message) then return end
    attempt.full = GetTime()
    finishAttempt()
end

function M.inboxAlertSendResult(success)
    if not attempt then return end
    if success then attempt = nil return end
    attempt.failed = GetTime()
    finishAttempt()
end

function M.resetInboxAlertSend()
    attempt = nil
end

function M.observeInboxAlert(job)
    local name = normalized(M.characterName)
    if not name then return end
    local loaded, total = job.total, job.mailTotal
    if type(loaded) ~= "number" or loaded < 0 then return end
    -- The 1.12 client can return only one count. Prefer a valid total if provided.
    local count = loaded
    if type(total) == "number" and total >= loaded then count = total end
    if count >= 100 then return end

    local previous = cache[name]
    local now = time()
    if previous and previous.state == "C" and now - previous.at < 300 then return end
    local wasFull = previous and previous.state == "F"
    -- A local inbox observation supersedes a remote report, even with small clock skew.
    local stamp = previous and math.max(now, previous.at) or now
    changed(name, "C", stamp)
    if wasFull then
        queueReport(name)
        M.saveInboxAlerts()
        if M.updateInboxAlertIcon then M.updateInboxAlertIcon() end
    end
end

function M.isInboxAlertChannel(name)
    return type(name) == "string" and string.lower(name) == string.lower(CHANNEL)
end

function M.receiveInboxAlert(message, author, channel)
    if not M.isInboxAlertChannel(channel) or type(message) ~= "string" or string.len(message) > 240 then return end
    local _, _, state, name, stamp = string.find(message, "^" .. PREFIX .. " ([FC]) (%a+) (%d+)$")
    if state then
        name, stamp = normalized(name), tonumber(stamp)
        if not name or not stamp or stamp < time() - TTL or stamp > time() + 300 then return end
        local pending = replies[name]
        if pending then
            local record = cache[name]
            if not record or stamp >= record.at then replies[name] = nil end
        end
        changed(name, state, stamp)
        return
    end
    local _, _, payload = string.find(message, "^" .. PREFIX .. " Q ([%a ]+)$")
    if not payload or not author or string.lower(author) == string.lower(M.characterName) then return end
    local count = 0
    for _ in pairs(replies) do count = count + 1 end
    local cursor = 1
    while count < MAX_QUEUE do
        local first, last, target = string.find(payload, "(%a+)", cursor)
        if not first then break end
        cursor = last + 1
        target = normalized(target)
        local record = target and cache[target]
        if record and record.at >= time() - TTL and not replies[target] then
            replies[target] = GetTime() + 1 + math.random(1, 50) / 10
            count = count + 1
        end
    end
end

local function makeQueries()
    refreshOwn()
    local payload = PREFIX .. " Q"
    for name in pairs(own) do
        if string.len(payload) + string.len(name) + 1 > 200 then
            table.insert(queries, payload)
            payload = PREFIX .. " Q"
        end
        payload = payload .. " " .. name
    end
    if payload ~= PREFIX .. " Q" then table.insert(queries, payload) end
end

function M.initializeInboxAlerts()
    local realm = GetRealmName()
    M.db.inboxAlerts = M.db.inboxAlerts or {}
    M.db.inboxAlerts[realm] = M.db.inboxAlerts[realm] or {}
    cache = M.db.inboxAlerts[realm]
    refreshOwn()
    if type(ImportFile) == "function" and type(ExportFile) == "function" then
        sharedFile = "MailItemLog_Alerts_" .. string.gsub(realm, "[^%w]", "_")
        import()
    end
    trimCache()
    showAlerts()
    joinAt = GetTime() + 2
end

function M.pumpInboxAlerts(now)
    if nextTick and now < nextTick then return end
    nextTick = now + 0.5
    if attempt and ((attempt.failed and now - attempt.failed > 2) or now - attempt.at > 30) then attempt = nil end
    if saveAt and now >= saveAt then M.saveInboxAlerts() end
    if joinAt and now >= joinAt then
        joinAt = nil
        if not channelId() and type(JoinChannelByName) == "function" then
            pcall(JoinChannelByName, CHANNEL)
        end
        queryAt = now + 3
    end
    if queryAt and now >= queryAt then
        queryAt = nil
        makeQueries()
    end
    if not next(outgoing) and table.getn(queries) == 0 and not next(replies) then return end
    local id = channelId()
    if not id or (nextSend and now < nextSend) then return end
    local name = next(outgoing)
    if name then
        outgoing[name] = nil
        if sendReport(name, id) then nextSend = now + 2 end
        return
    end
    if table.getn(queries) > 0 then
        SendChatMessage(table.remove(queries, 1), "CHANNEL", nil, id)
        nextSend = now + 2
        return
    end
    for target, due in pairs(replies) do
        if now > due + 15 then replies[target] = nil end
    end
    if nextRelay and now < nextRelay then return end
    for target, due in pairs(replies) do
        if now >= due then
            replies[target] = nil
            if sendReport(target, id) then
                nextSend, nextRelay = now + 2, now + 10
            end
            return
        end
    end
end
