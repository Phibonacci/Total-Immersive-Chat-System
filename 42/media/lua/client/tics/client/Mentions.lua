-- Mentions of the player's character in other players' messages: the forename or the surname
-- as a whole word, case ignored. The chat highlights these messages (<TICSMENTION>, ChatText).
local Mentions = {}

local MIN_NAME_LENGTH = 2

local function IsWordCharacter(c)
    return c ~= '' and c:match('%w') ~= nil
end

-- true when `word` (lowercase) is in `text` (lowercase) with no letter or digit glued to it
local function ContainsWord(text, word)
    local start = 1
    while true do
        local first, last = text:find(word, start, true)
        if first == nil then
            return false
        end
        if not IsWordCharacter(text:sub(first - 1, first - 1)) and not IsWordCharacter(text:sub(last + 1, last + 1)) then
            return true
        end
        start = first + 1
    end
end

local function CharacterNames()
    local player = getPlayer()
    local descriptor = player and player:getDescriptor()
    if descriptor == nil then
        return {}
    end
    local names = {}
    for _, name in ipairs({ descriptor:getForename(), descriptor:getSurname() }) do
        if name ~= nil and #name >= MIN_NAME_LENGTH then
            table.insert(names, string.lower(name))
        end
    end
    return names
end

-- message: the text as the player heard it (a message in an unknown language is scrambled
-- and does not mention anyone). author: username of the sender, own messages never mention.
function Mentions.isMentioned(message, author)
    if message == nil or message == '' then
        return false
    end
    local player = getPlayer()
    if player == nil or author == nil or author == player:getUsername() then
        return false
    end
    local text = string.lower(message)
    for _, name in ipairs(CharacterNames()) do
        if ContainsWord(text, name) then
            return true
        end
    end
    return false
end

return Mentions
