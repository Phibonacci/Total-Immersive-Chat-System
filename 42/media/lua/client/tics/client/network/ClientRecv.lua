local AvatarManager = require('tics/client/AvatarManager')
local LanguageManager = require('tics/client/languages/LanguageManager')
local CharacterSheetManager = require('tics/client/CharacterSheetManager')
local Introductions = require('tics/client/Introductions')
local Journal = require('tics/client/journal/Journal')
local World = require('tics/shared/utils/World')
local Radio = require('tics/client/Radio')

local ClientRecv = {}

ClientRecv['ChatMessage'] = function(args)
    -- how strangers see the author (introductions)
    Introductions.rememberDescription(args['author'], args['characterName'], args['stranger'])
    ISChat.onMessagePacket(args['type'], args['author'], args['characterName'],
        args['message'], args['language'], args['color'], args['hideInChat'],
        args['target'], false, args['pitch'], args['disableVerb'], args['title'])
end

ClientRecv['RadioMessage'] = function(args)
    ISChat.onRadioPacket(
        args['type'], args['author'], args['characterName'], args['message'], args['language'], args['color'],
        args['radios'], args['pitch'], args['disableVerb'])
end

ClientRecv['RadioEmittingMessage'] = function(args)
    ISChat.onRadioEmittingPacket(
        args['type'], args['author'], args['characterName'], args['message'], args['language'], args['color'],
        args['frequency'], args['disableVerb'])
end

ClientRecv['DiscordMessage'] = function(args)
    ISChat.onDiscordPacket(args['message'])
end

ClientRecv['Typing'] = function(args)
    ISChat.onTypingPacket(args['author'], args['type'])
end

ClientRecv['ChatError'] = function(args)
    ISChat.onChatErrorPacket(args['type'], args['message'])
end

ClientRecv['KnownLanguages'] = function(args)
    LanguageManager:setKnownLanguages(args['languages'])
end

ClientRecv['LanguageBookRead'] = function(args)
    local result = args['result']
    if result == 'forgotten' then
        ISChat.sendInfoToCurrentTab(getText('UI_TICS_Messages_languages_forgotten', getText('UI_TICS_Languages_en')))
        return
    end
    local languageTranslated = LanguageManager.GetLanguageTranslated(args['language'])
    if result == 'learnt' then
        ISChat.sendInfoToCurrentTab(getText('UI_TICS_Messages_language_learnt', languageTranslated))
    elseif result == 'already_known' then
        ISChat.sendErrorToCurrentTab(getText('UI_TICS_Messages_language_already_learnt', languageTranslated))
    end
end

ClientRecv['ServerPrint'] = function(args)
    print('Server: ' .. args.message)
end

ClientRecv['SendSandboxVars'] = function(args)
    ISChat.onRecvSandboxVars(args)
end

ClientRecv['RadioSquareState'] = function(args)
    Radio.SyncSquare(
        args.turnedOn, args.mute, args.power, args.volume,
        args.frequency, args.x, args.y, args.z)
end

ClientRecv['RadioInHandState'] = function(args)
    Radio.SyncInHand(
        args.id, args.turnedOn, args.mute, args.power, args.volume,
        args.frequency)
end

ClientRecv['ApprovedAvatar'] = function(args)
    local username  = args['username']
    local firstName = args['firstName']
    local lastName  = args['lastName']
    local extension = args['extension']
    local checksum  = args['checksum']
    local data      = args['data']

    if type(username) ~= 'string' then
        print('TICS error: ApprovedAvatar packet does not contain a valid "username"')
        return
    end
    if type(firstName) ~= 'string' then
        print('TICS error: ApprovedAvatar packet does not contain a valid "firstName"')
        return
    end
    if type(lastName) ~= 'string' then
        print('TICS error: ApprovedAvatar packet does not contain a valid "lastName"')
        return
    end
    if type(extension) ~= 'string' then
        print('TICS error: ApprovedAvatar packet does not contain a valid "extension"')
        return
    end
    if type(checksum) ~= 'number' then
        print('TICS error: ApprovedAvatar packet does not contain a valid "checksum"')
        return
    end
    if type(data) ~= 'table' then
        print('TICS error: ApprovedAvatar packet does not contain a valid "data"')
        return
    end

    AvatarManager:saveApprovedAvatar(username, firstName, lastName, extension, checksum, data)
end

ClientRecv['PendingAvatar'] = function(args)
    local username  = args['username']
    local firstName = args['firstName']
    local lastName  = args['lastName']
    local extension = args['extension']
    local checksum  = args['checksum']
    local data      = args['data']

    if type(username) ~= 'string' then
        print('TICS error: PendingAvatar packet does not contain a valid "username"')
        return
    end
    if type(firstName) ~= 'string' then
        print('TICS error: PendingAvatar packet does not contain a valid "firstName"')
        return
    end
    if type(lastName) ~= 'string' then
        print('TICS error: PendingAvatar packet does not contain a valid "lastName"')
        return
    end
    if type(extension) ~= 'string' then
        print('TICS error: PendingAvatar packet does not contain a valid "extension"')
        return
    end
    if type(checksum) ~= 'number' then
        print('TICS error: PendingAvatar packet does not contain a valid "checksum"')
        return
    end
    if type(data) ~= 'table' then
        print('TICS error: PendingAvatar packet does not contain a valid "data"')
        return
    end

    AvatarManager:savePendingAvatar(username, firstName, lastName, extension, checksum, data)
end

ClientRecv['OwnPendingAvatar'] = function(args)
    args = args or {} -- a table with only nil values is received as nil
    local data = args['data']
    if type(data) == 'table' and type(args['checksum']) == 'number' and type(args['extension']) == 'string' then
        AvatarManager:setOwnPendingAvatar(args['checksum'], args['extension'], data)
    else
        AvatarManager:setOwnPendingAvatar(nil)
    end
end

ClientRecv['CharacterSheet'] = function(args)
    if type(args) == 'table' and type(args['firstName']) == 'string' and type(args['lastName']) == 'string' then
        Introductions.rememberDescription(args['username'], args['firstName'] .. ' ' .. args['lastName'], args['stranger'])
    end
    CharacterSheetManager.setSheet(args)
end

-- introductions: every character the player's character knows
ClientRecv['Introductions'] = function(args)
    Introductions.setKnown(args and args['known'] or {}, args and args['knownBy'] or {})
end

-- someone introduced themselves to the player's character
ClientRecv['Introduced'] = function(args)
    if type(args) ~= 'table' or type(args['firstName']) ~= 'string' or type(args['lastName']) ~= 'string' then
        return
    end
    local name = args['firstName'] .. ' ' .. args['lastName']
    Introductions.rememberDescription(args['username'], name, args['stranger'])
    -- as they were seen before the introduction
    local before = Introductions.displayName(args['username'], name)
    Introductions.addKnown(args)
    if ISChat.instance and before ~= args['knownAs'] then
        ISChat.sendInfoToCurrentTab(getText('UI_TICS_Intro_received', before, args['knownAs']))
    end
end

-- answer to /resetintroductions (admins)
ClientRecv['IntroductionsReset'] = function(args)
    if ISChat.instance then
        ISChat.sendInfoToCurrentTab(getText('UI_TICS_Intro_reset_done'))
    end
end

-- answer to /introduce: how many players heard it
ClientRecv['IntroductionSent'] = function(args)
    if type(args) ~= 'table' or ISChat.instance == nil then
        return
    end
    for _, entry in pairs(args['recipients'] or {}) do
        Introductions.addKnownBy(entry)
    end
    if (args['count'] or 0) == 0 then
        ISChat.sendInfoToCurrentTab(getText('UI_TICS_Intro_nobody'))
    else
        ISChat.sendInfoToCurrentTab(getText('UI_TICS_Intro_sent', args['knownAs'], args['count']))
    end
end

-- a character was renamed (/name): the client updates its copy of the character, the
-- server already changed it and saves it
ClientRecv['CharacterRenamed'] = function(args)
    if type(args) ~= 'table' or type(args['username']) ~= 'string'
        or type(args['oldFirstName']) ~= 'string' or type(args['oldLastName']) ~= 'string'
        or type(args['firstName']) ~= 'string' or type(args['lastName']) ~= 'string'
    then
        print('TICS error: CharacterRenamed packet does not contain a valid character')
        return
    end
    local username = args['username']
    local oldName = args['oldFirstName'] .. ' ' .. args['oldLastName']
    local newName = args['firstName'] .. ' ' .. args['lastName']
    local me = getPlayer()
    if me and me:getUsername():lower() == username:lower() then
        Journal.renameOwnCharacter(oldName, newName)
        ISChat.renameIntroduceName(args['oldFirstName'], args['oldLastName'], args['firstName'], args['lastName'])
    else
        Journal.renamePerson(username, oldName, newName)
    end
    Introductions.rememberDescription(username, newName, Introductions.getDescription(username, oldName))
    local player = World.getPlayerByUsername(username)
    if player then
        player:getDescriptor():setForename(args['firstName'])
        player:getDescriptor():setSurname(args['lastName'])
    end
end

-- answer to /name
ClientRecv['RenameResult'] = function(args)
    if type(args) ~= 'table' or ISChat.instance == nil then
        return
    end
    local result = args['result']
    if result == 'done' then
        ISChat.sendInfoToCurrentTab(getText('UI_TICS_Rename_done', tostring(args['firstName']) .. ' ' .. tostring(args['lastName'])))
    elseif result == 'disabled' then
        ISChat.sendErrorToCurrentTab(getText('UI_TICS_Rename_disabled'))
    elseif result == 'cooldown' then
        local minutes = tonumber(args['remainingMinutes']) or 1
        local hours = math.floor(minutes / 60)
        local wait = hours > 0 and (hours .. 'h' .. string.format('%02d', minutes % 60)) or (minutes .. ' min')
        ISChat.sendErrorToCurrentTab(getText('UI_TICS_Rename_cooldown', wait))
    else
        ISChat.sendErrorToCurrentTab(getText('UI_TICS_Rename_usage'))
    end
end

ClientRecv['ApprovedAvatarList'] = function(args)
    local avatars = {}
    for _, avatar in pairs(args and args['avatars'] or {}) do
        if type(avatar) == 'table' and type(avatar['username']) == 'string'
            and type(avatar['firstName']) == 'string' and type(avatar['lastName']) == 'string'
        then
            table.insert(avatars, avatar)
        end
    end
    AvatarManager:setApprovedAvatarList(avatars)
end

ClientRecv['AvatarDeleted'] = function(args)
    local username  = args['username']
    local firstName = args['firstName']
    local lastName  = args['lastName']
    if type(username) ~= 'string' or type(firstName) ~= 'string' or type(lastName) ~= 'string' then
        print('TICS error: AvatarDeleted packet does not contain a valid character')
        return
    end
    AvatarManager:deleteApprovedAvatar(username, firstName, lastName)
end

ClientRecv['AvatarProcessed'] = function(args)
    local username  = args['username']
    local firstName = args['firstName']
    local lastName  = args['lastName']
    local checksum  = args['checksum']

    if type(username) ~= 'string' then
        print('TICS error: PendingAvatar packet does not contain a valid "username"')
        return
    end
    if type(firstName) ~= 'string' then
        print('TICS error: PendingAvatar packet does not contain a valid "firstName"')
        return
    end
    if type(lastName) ~= 'string' then
        print('TICS error: PendingAvatar packet does not contain a valid "lastName"')
        return
    end
    if type(checksum) ~= 'number' then
        print('TICS error: PendingAvatar packet does not contain a valid "checksum"')
        return
    end
    AvatarManager:removeAvatarPending(username, firstName, lastName, checksum)
end

ClientRecv['RollResult'] = function(args)
    local username      = args['username']
    local characterName = args['characterName']
    local diceCount     = args['diceCount']
    local diceType      = args['diceType']
    local addCount      = args['addCount']
    local diceResults   = args['diceResults']
    local finalResult   = args['finalResult']

    if type(username) ~= 'string' then
        print('TICS error: RollResult packet does not contain a valid "username"')
        return
    end
    if type(characterName) ~= 'string' then
        print('TICS error: RollResult packet does not contain a valid "characterName"')
        return
    end
    if type(diceCount) ~= 'number' then
        print('TICS error: RollResult packet does not contain a valid "diceCount"')
        return
    end
    if type(diceType) ~= 'number' then
        print('TICS error: RollResult packet does not contain a valid "diceType"')
        return
    end
    if addCount ~= nil and type(addCount) ~= 'number' then
        print('TICS error: RollResult packet does not contain a valid "addCount"')
        return
    end
    if type(diceResults) ~= 'table' then
        print('TICS error: RollResult packet does not contain a valid "diceResults"')
        return
    end
    if type(finalResult) ~= 'number' then
        print('TICS error: RollResult packet does not contain a valid "finalResult"')
        return
    end
    ISChat.onDiceResult(username, characterName, diceCount, diceType, addCount, diceResults, finalResult)
end

function OnServerCommand(module, command, args)
    if module == 'TICS' and not isClient() then
        print('TICS SP: client received ' .. tostring(command)) -- TODO SP experiment
    end
    if module == 'TICS' and ClientRecv[command] then
        ClientRecv[command](args)
    end
end

Events.OnServerCommand.Add(OnServerCommand)

return ClientRecv
