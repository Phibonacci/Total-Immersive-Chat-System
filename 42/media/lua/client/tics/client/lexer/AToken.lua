local StringBuilder = require('tics/client/parser/StringBuilder')

local AToken = {}

function AToken:new(message, childs)
    local o = {}
    setmetatable(o, self)
    self.__index = self
    o.message = message
    o.childs = childs
    return o
end

function AToken:getLength()
    local length = 0
    for _, child in pairs(self.childs) do
        length = length + child:getLength()
    end
    return length
end

-- styleCall (optional): builds the font style tag written before each text chunk, from the
-- style inherited from the enclosing tokens ({ bold = bool, italic = bool }, nil at the root)
function AToken:formatCustom(wrapWords, keepTags, rgbCall, lengthLeft, styleCall, style)
    local colorObj = self:getColor()
    local color = rgbCall(colorObj)
    local childStyle = style
    if styleCall then
        local name = self.getName()
        childStyle = {
            bold = (style and style.bold) or name == 'bold',
            italic = (style and style.italic) or name == 'italic',
        }
        color = color .. styleCall(childStyle)
    end
    local newMessage = ''
    local stop = false
    local rawMessage = ''
    if keepTags and self.getTagSize() > 0 then
        newMessage = color .. self.getTag()
    end
    for _, child in pairs(self.childs) do
        if child.getName() == 'string' then
            newMessage = newMessage .. color
        end
        local subMessage, subRawMessage, subLengthLeft = child:formatCustom(wrapWords, keepTags, rgbCall, lengthLeft,
            styleCall, childStyle)
        lengthLeft = subLengthLeft
        newMessage = newMessage .. subMessage
        rawMessage = rawMessage .. subRawMessage
        if lengthLeft ~= nil and lengthLeft <= 0 then
            break
        end
    end
    if keepTags and self.getTagSize() > 0 and (lengthLeft == nil or lengthLeft > 0) then
        newMessage = newMessage .. self.getTag()
    end
    if styleCall and style == nil then
        -- end of the message: what follows it on the chat line (closing quote...) is regular
        newMessage = newMessage .. styleCall(nil)
    end
    return newMessage, rawMessage, lengthLeft
end

function AToken:formatVanillaBubble(keepTags, wrapWords)
    return self:formatCustom(wrapWords, keepTags, StringBuilder.BuildAsteriskColorString)
end

function AToken:format(keepTags, wrapWords, maxBubbleLength)
    return self:formatCustom(wrapWords, keepTags, StringBuilder.BuildBracketColorString, maxBubbleLength,
        StringBuilder.BuildFontStyleString)
end

function AToken:getColor()
    error('abstract method not implemented')
end

function AToken.getName()
    error('abstract method not implemented')
end

function AToken.getTagSize()
    error('abstract method not implemented')
end

function AToken.getTag()
    error('abstract method not implemented')
end

return AToken
