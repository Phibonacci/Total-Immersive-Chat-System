local Character = require('tics/shared/utils/Character')

local ClientSend = {}

function ClientSendCommand(commandName, args)
    sendClientCommand('TICS', commandName, args)
end

local function FormatCharacterName(player)
    local first, last = Character.getFirstAndLastName(player)
    return first .. ' ' .. last
end

function ClientSend.sendChatMessage(message, language, playerColor, type, pitch, disableVerb)
    local player = getPlayer()
    ClientSendCommand('ChatMessage', {
        author = player:getUsername(),
        characterName = FormatCharacterName(player),
        message = message,
        language = language,
        type = type,
        color = playerColor,
        pitch = pitch,
        disableVerb = disableVerb,
    })
end

function ClientSend.sendPrivateMessage(message, language, playerColor, target, pitch)
    local player = getPlayer()
    ClientSendCommand('ChatMessage', {
        author = getPlayer():getUsername(),
        characterName = FormatCharacterName(player),
        message = message,
        language = language,
        type = 'pm',
        target = target,
        color = playerColor,
        pitch = pitch,
    })
end

-- sent on every keystroke otherwise, and the server logs every client command (cmd log):
-- at most one per TYPING_INTERVAL_MS, at once when the channel changes. The dots of the
-- others last longer than that interval (ISChat.onTypingPacket).
local TYPING_INTERVAL_MS = 1000
local lastTypingMs = nil
local lastTypingType = nil

function ClientSend.sendTyping(author, type)
    local now = getTimestampMs()
    if type == lastTypingType and lastTypingMs ~= nil and now - lastTypingMs < TYPING_INTERVAL_MS then
        return
    end
    lastTypingMs = now
    lastTypingType = type
    ClientSendCommand('Typing', {
        author = author,
        type = type,
    })
end

-- the message is sent: its bubble removed the dots, the next keystroke shows them again
function ClientSend.resetTyping()
    lastTypingMs = nil
    lastTypingType = nil
end

function ClientSend.sendAskKnownLanguages()
    ClientSendCommand('AskKnownLanguages', {})
end

-- only used to migrate the languages learnt before they were stored on the server
function ClientSend.sendLearnLanguage(language)
    ClientSendCommand('LearnLanguage', { language = language })
end

function ClientSend.sendAskSandboxVars()
    ClientSendCommand('AskSandboxVars', {})
end

function ClientSend.sendMuteRadio(radio, state)
    local radioData = radio:getDeviceData()
    if radioData == nil then
        print('TICS error: ClientSend.sendMuteRadio: no radioData found')
        return
    end
    if radioData:isIsoDevice() then
        ClientSendCommand('MuteSquareRadio', {
            mute = state,
            x = radio:getX(),
            y = radio:getY(),
            z = radio:getZ(),
        })
    elseif instanceof(radio, 'Radio') then -- is an inventoryItem radio
        local id = radio:getID()
        local player = getPlayer()
        local primary = player:getPrimaryHandItem()
        local secondary = player:getSecondaryHandItem()
        local beltType = nil
        if (primary == nil or primary:getID() ~= id)
            and (secondary == nil or secondary:getID() ~= id)
        then
            -- the ID is unreliable for non-in-hand items so we're going with the type
            -- and pray to find the right radio, or (un)mute the wrong one...
            beltType = radio:getType()
        end
        if id == nil then
            print('TICS error: ClientSend.sendMuteRadio: no id found')
            return
        end
        ClientSendCommand('MuteInHandRadio', {
            mute = state,
            id = id,
            belt = beltType,
            player = getPlayer():getUsername(),
        })
    end
end

-- only for belt items
function ClientSend.sendGiveRadioState(radio)
    local radioData = radio:getDeviceData()
    if radioData == nil then
        print('TICS error: ClientSend.sendTellRadioState: no radioData found')
        return
    end

    if instanceof(radio, 'Radio') then -- is an inventoryItem radio
        local player = getPlayer()
        local primary = player:getPrimaryHandItem()
        local secondary = player:getSecondaryHandItem()
        local beltType = nil
        local id = radio:getID()
        -- is not in-hand (so the server is not sync with it already)
        if (primary == nil or primary:getID() ~= id)
            and (secondary == nil or secondary:getID() ~= id)
        then
            -- the ID is unreliable for non-in-hand items so we're going with the type
            -- and pray to find the right radio, or sync the wrong one...
            beltType = radio:getType()

            ClientSendCommand('GiveBeltRadioState', {
                belt = beltType,
                player = getPlayer():getUsername(),
                turnedOn = radioData:getIsTurnedOn(),
                mute = radioData:getMicIsMuted(),
                volume = radioData:getDeviceVolume(),
                frequency = radioData:getChannel(),
                battery = radioData:getPower(),
                headphone = radioData:getHeadphoneType(),
                isTwoWay = radioData:getIsTwoWay(),
                transmitRange = radioData:getTransmitRange(),
            })
        end
    end
end

function ClientSend.sendAskRadioState(radio)
    local radioData = radio:getDeviceData()
    if radioData == nil then
        print('TICS error: ClientSend.sendAskRadioState: no radioData found')
        return
    end
    if radioData:isIsoDevice() then
        -- the device window is also used for TVs, only radios have a TICS state on the server
        if not instanceof(radio, 'IsoRadio') then
            return
        end
        ClientSendCommand('AskSquareRadioState', {
            x = radio:getX(),
            y = radio:getY(),
            z = radio:getZ(),
        })
    elseif instanceof(radio, 'Radio') then -- is an inventoryItem radio
        local id = radio:getID()
        local player = getPlayer()
        local primary = player:getPrimaryHandItem()
        local secondary = player:getSecondaryHandItem()
        local beltType = nil
        if (primary == nil or primary:getID() ~= id)
            and (secondary == nil or secondary:getID() ~= id)
        then
            -- the ID is unreliable for non-in-hand items so we're going with the type
            -- and pray to find the right radio, or (un)mute the wrong one...
            beltType = radio:getType()
        end
        if id == nil then
            print('TICS error: ClientSend.sendAskRadioState: no id found')
            return
        end
        ClientSendCommand('AskInHandRadioState', {
            id = id,
            belt = beltType,
            player = getPlayer():getUsername(),
        })
    end
end

function ClientSend.sendKnownAvatars(knownAvatars)
    ClientSendCommand('KnownAvatars', {
        avatars = knownAvatars,
    })
end

function ClientSend.sendAvatarRequest(avatarRequest)
    ClientSendCommand('AvatarRequest', avatarRequest)
end

function ClientSend.sendAskOwnPendingAvatar()
    ClientSendCommand('AskOwnPendingAvatar', {})
end

-- avatar management window (admins and moderators)
function ClientSend.sendAskApprovedAvatarList()
    ClientSendCommand('AskApprovedAvatarList', {})
end

function ClientSend.sendAskApprovedAvatarImage(username, firstName, lastName)
    ClientSendCommand('AskApprovedAvatarImage', { username = username, firstName = firstName, lastName = lastName })
end

function ClientSend.sendAdminDeleteAvatar(username, firstName, lastName)
    ClientSendCommand('AdminDeleteAvatar', { username = username, firstName = firstName, lastName = lastName })
end

-- character sheets
function ClientSend.sendSetCharacterSheet(title, background, ooc, stranger)
    ClientSendCommand('SetCharacterSheet', { title = title, background = background, ooc = ooc, stranger = stranger })
end

function ClientSend.sendAskIntroductions()
    ClientSendCommand('AskIntroductions', {})
end

-- name: a false name, nil for the character name; target: one username, nil for everyone near
function ClientSend.sendIntroduce(name, target)
    -- 'introduce' keeps the table from being empty: empty arguments are received as nil
    ClientSendCommand('Introduce', { introduce = true, name = name, target = target })
end

-- /name First Last
function ClientSend.sendRename(firstName, lastName)
    ClientSendCommand('Rename', { firstName = firstName, lastName = lastName })
end

function ClientSend.sendAdminResetIntroductions()
    -- 'reset' keeps the table from being empty: empty arguments are received as nil
    ClientSendCommand('AdminResetIntroductions', { reset = true })
end

function ClientSend.sendAskCharacterSheet(username)
    ClientSendCommand('AskCharacterSheet', { username = username })
end

function ClientSend.sendAdminClearCharacterSheet(username, firstName, lastName)
    ClientSendCommand('AdminClearCharacterSheet', { username = username, firstName = firstName, lastName = lastName })
end

function ClientSend.sendDeleteAvatar()
    ClientSendCommand('DeleteAvatar', {})
end

function ClientSend.sendApprovePendingAvatar(username, firstName, lastName, checksum)
    ClientSendCommand('ApproveAvatar', {
        username = username,
        firstName = firstName,
        lastName = lastName,
        checksum = checksum,
    })
end

function ClientSend.sendRejectPendingAvatar(username, firstName, lastName, checksum)
    ClientSendCommand('RejectAvatar', {
        username = username,
        firstName = firstName,
        lastName = lastName,
        checksum = checksum,
    })
end

function ClientSend.sendRoll(diceCount, diceType, addCount)
    ClientSendCommand('Roll', {
        diceCount = diceCount,
        diceType = diceType,
        addCount = addCount,
    })
end

return ClientSend
