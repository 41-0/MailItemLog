local M = MailItemLogAddon

local events = CreateFrame("Frame", "MailItemLogEvents")
local mailboxFailed
local reportedFailures = {}

local function reportFailure(area, message)
    if reportedFailures[area] then return end
    reportedFailures[area] = true
    local detail = "Mail Item Log (" .. area .. "): " .. tostring(message)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage(detail)
    else
        error(detail)
    end
end

local function updateMailbox(now)
    M.pumpInbox(now)
    M.pumpRTS(now)
end

events:RegisterEvent("FRIENDLIST_UPDATE")
events:RegisterEvent("CHAT_MSG_WHISPER")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_LOGOUT")
events:RegisterEvent("BAG_UPDATE")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("MAIL_SHOW")
events:RegisterEvent("MAIL_CLOSED")
events:RegisterEvent("MAIL_INBOX_UPDATE")
events:RegisterEvent("MAIL_SEND_SUCCESS")
events:RegisterEvent("MAIL_FAILED")
events:SetScript("OnEvent", function()
    if event == "PLAYER_LOGIN" then
        MailItemLogDB = MailItemLogDB or {}
        local db = MailItemLogDB
        M.db = db
        if not M.characterModuleLoaded then
            M.tabState.characters = nil
            if DEFAULT_CHAT_FRAME then
                DEFAULT_CHAT_FRAME:AddMessage("Mail Item Log: My Characters did not load. Close WoW, check that MyCharacters.lua is installed, then restart the client.")
            end
        end
        if not M.buildTransferControls then M.tabState.transfer = nil end
        if not M.tabState[db.openingTab] then db.openingTab = "last" end
        if not M.tabState[db.lastTab] then db.lastTab = "sent" end
        db.sent = db.sent or {}
        db.inboxes = db.inboxes or {}
        M.characterName = UnitName("player")
        M.characterKey = M.characterName .. " - " .. GetRealmName()
        M.initializeRTS()
        M.prune(time())
        M.installSendHook()
        M.addMinimapIcon()
        M.initializeSharing()
        if M.characterModuleLoaded then M.initializeCharacters() end
    elseif M.db then
        local rts = M.rts
        if event == "CHAT_MSG_WHISPER" then
            if arg1 then M.receivePacket(arg1, arg2) end
        elseif event == "FRIENDLIST_UPDATE" then
            if M.view == "shared" then M.redraw() end
        elseif event == "BAG_UPDATE" then
            if M.characterModuleLoaded then M.characterBagChanged() end
        elseif event == "PLAYER_REGEN_DISABLED" then
            M.characterCombat = true
        elseif event == "PLAYER_REGEN_ENABLED" then
            M.characterCombat = nil
        elseif event == "MAIL_SHOW" then
            M.mailboxOpen = true
            rts.mailboxOpenedAt = GetTime()
            rts.firstInboxUpdateAt = nil
            mailboxFailed = nil
            M.pending, M.sendInProgress = nil, nil
            rts.inboxReady, rts.autoBlocked = nil, nil
        elseif event == "MAIL_CLOSED" then
            if M.closeForward then M.closeForward() end
            M.mailboxOpen = false
            M.cancelInboxScan()
            if rts.returning then M.stopRTSReturn("RTS stopped: mailbox closed.") end
            rts.inboxReady, rts.inboxRefreshDeferred = nil, nil
            rts.mailboxOpenedAt, rts.firstInboxUpdateAt = nil, nil
            if M.view == "inbox" then M.redraw() end
        elseif event == "MAIL_INBOX_UPDATE" and M.mailboxOpen and not mailboxFailed then
            rts.firstInboxUpdateAt = rts.firstInboxUpdateAt or GetTime()
            M.scheduleInboxScan()
            if M.forwardInboxUpdate then M.forwardInboxUpdate() end
        elseif event == "MAIL_SEND_SUCCESS" then
            M.sendInProgress = nil
            if M.forwardResult then M.forwardResult(true) end
            M.finishSend()
        elseif event == "MAIL_FAILED" then
            M.sendInProgress = nil
            local wasSending = M.pending
            M.pending = nil
            local forwarded = M.forwardResult and (M.forwardResult(false) or M.forwardTakeFailed())
            if not wasSending and not forwarded then M.noteRTSFailure() end
        elseif event == "PLAYER_LOGOUT" then
            M.prune(time())
        end
    end
end)

local elapsed = 0
events:SetScript("OnUpdate", function()
    if not M.db then return end
    if type(arg1) == "number" then elapsed = elapsed + arg1 end
    if not reportedFailures["sharing"] then
        local ok, message = pcall(M.pumpSharing)
        if not ok then reportFailure("sharing", message) end
    end
    if M.inboxScanPending or M.rts.returning then
        local ok, message = pcall(updateMailbox, GetTime())
        if not ok then
            mailboxFailed = true
            M.cancelInboxScan()
            M.rts.inboxRefreshDeferred = nil
            M.stopRTSReturn("RTS stopped: mailbox scan paused.")
            M.rts.inboxReady = nil
            M.rts.autoBlocked = true
            reportFailure("mailbox scan paused", message)
        end
    end
    if M.pumpForward and not reportedFailures["forward"] then
        local ok, message = pcall(M.pumpForward, GetTime())
        if not ok then
            M.closeForward()
            reportFailure("forward", message)
        end
    end
    if M.characterModuleLoaded then M.pumpCharacters(GetTime()) end
    if elapsed >= 60 then
        elapsed = 0
        M.prune(time())
        M.redraw()
    end
end)

SLASH_MAILITEMLOG1 = "/maillog"
SlashCmdList["MAILITEMLOG"] = M.toggleWindow

SLASH_MAILITEMLOGRTSTIMING1 = "/milrtstime"
SlashCmdList["MAILITEMLOGRTSTIMING"] = M.toggleRTSTiming

if M.forwardCommand then
    SLASH_MAILITEMLOGSENDTO1 = "/milsendto"
    SlashCmdList["MAILITEMLOGSENDTO"] = M.forwardCommand
end
