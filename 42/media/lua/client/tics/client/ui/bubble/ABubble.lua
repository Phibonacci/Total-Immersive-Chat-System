local ISTicsRichTextPanel = require('tics/client/ui/ISTicsRichTextPanel')
local ChatTheme           = require('tics/client/ui/ChatTheme')
local Parser              = require('tics/client/parser/Parser')
local StringBuilder       = require('tics/client/parser/StringBuilder')
local Typography          = require('tics/client/parser/Typography')

local ABubble = ISTicsRichTextPanel:derive("ABubble")

function ABubble:loadTextures()
    error('loadTextures not implemented in child class')
end

function ABubble:render()
    error('render not implemented in child class')
end

function ABubble:prerender()
    -- nothing
end

local function Lerp(start, target, progression)
    if progression < 0.0 then
        progression = 0.0
    elseif progression >= 1.0 then
        progression = 1.0
    end
    local distance = target - start
    distance = distance * progression
    return start + distance
end

local function BuildPlayerNameString(playerName, playerColor)
    return StringBuilder.BuildBracketColorString(ChatTheme.ReadableNameColor(playerColor)) .. playerName
end

-- 0 to 1 over the entrance of the bubble, eased out (fast start, slows down at its place)
function ABubble.EaseOut(progression)
    progression = math.max(0, math.min(1, progression))
    local inverse = 1 - progression
    return 1 - inverse * inverse * inverse
end

-- A new bubble of the same speaker replaces this one: it fades out quickly (bubbleReplaceMs)
-- instead of disappearing, its text frozen (no more voice), then dies. Player and context bubbles.
function ABubble.Retire(self)
    if self.retireStart == nil then
        self.retireStart = Calendar.getInstance():getTimeInMillis()
    end
end

-- true when the bubble is over: its time is up, or its replacement fade out (Retire) is done
function ABubble.IsOver(self, time, elapsedTime)
    if self.retireStart and time - self.retireStart >= ChatTheme.bubbleReplaceMs then
        return true
    end
    return self.messageFinishedScrolling and elapsedTime >= self.timer
end

-- opacity factor of a bubble: fade in at its start, fade out at its end (slow then faster), or
-- quick fade out when replaced (Retire). Sets fadingProgression (the portrait follows it).
function ABubble.FadeFactor(self, elapsedTime)
    local fadeIn = ABubble.EaseOut(elapsedTime / ChatTheme.bubbleEnterMs)
    local fadeOut = 1
    local remaining = self.timer - elapsedTime
    if self.messageFinishedScrolling and remaining < ChatTheme.bubbleFadeOutMs then
        local progression = 1 - math.max(0, remaining) / ChatTheme.bubbleFadeOutMs
        fadeOut = 1 - progression * progression
    end
    if self.retireStart then
        local progression = (self.startTime + elapsedTime - self.retireStart) / ChatTheme.bubbleReplaceMs
        progression = math.max(0, math.min(1, progression))
        fadeOut = fadeOut * (1 - progression)
    end
    self.fadingProgression = fadeIn * fadeOut
    return self.fadingProgression
end

-- Returns the bubble width that fits the paginated text with the same padding on
-- both sides. `maxTextWidth` caps the width of a line, longer text is wrapped.
-- The panel text must already contain the full message.
function ABubble.computeFittedWidth(panel, maxTextWidth)
    local marginLeft = panel.marginLeft
    -- same maximum width as the original formula: min(textLength, cap) + 40
    panel:setWidth(maxTextWidth + 40)
    panel:paginate()
    local textManager = getTextManager()
    local font = panel.defaultFont
    local minLeft = nil
    local maxRight = 0
    for index, line in ipairs(panel.lines) do
        if panel.fonts[index] then
            font = panel.fonts[index]
        end
        if string.trim(line) ~= '' then
            local x = panel.lineX[index] or 0
            -- our paginate keeps a leading space at the start of each text chunk
            local leadingSpaces = line:match('^%s*')
            local left = x + textManager:MeasureStringX(font, leadingSpaces)
            local right = x + textManager:MeasureStringX(font, line)
            if minLeft == nil or left < minLeft then
                minLeft = left
            end
            if right > maxRight then
                maxRight = right
            end
        end
    end
    if minLeft == nil then
        return panel:getWidth()
    end
    -- the empty space on the right matches the empty space on the left
    return math.ceil(marginLeft + maxRight + minLeft + marginLeft)
end

-- title of the character sheet: a small muted line above the message
function ABubble.buildTitlePrefix(title)
    if type(title) ~= 'string' or title == '' then
        return ''
    end
    local cleanTitle = (title:gsub('[<>]', ''))
    return StringBuilder.BuildFontSizeString('small') .. '<RGB:0.62,0.62,0.62>' .. cleanTitle .. ' <LINE> '
end

function ABubble:parseMessage(length)
    local messageLength = length
    if length and self.showPlayerName and self.playerName then
        local nameLength = length and (#self.playerName + 1) or nil -- + 1 for the trailing space
        messageLength = length - nameLength
        if messageLength < 0 then
            messageLength = 0
        end
    end
    local parsedMessages = Parser.ParseTicsMessage(self.message, self.color, nil, messageLength)
    local rawMessage = parsedMessages['rawMessage']
    local bubbleMessage = parsedMessages['bubble']
    if self.showPlayerName then
        local nameLength = length and (#self.playerName + 1) or nil -- + 1 for the trailing space
        local truncatedName = self.playerName .. ' '
        if length ~= nil and length < nameLength then
            truncatedName = truncatedName:sub(1, length)
        end
        rawMessage = truncatedName .. rawMessage
        bubbleMessage = BuildPlayerNameString(truncatedName, self.playerColor) .. ' ' .. bubbleMessage
    end
    return rawMessage, bubbleMessage
end

function ABubble:updateText(x, y)
    -- x, y were computed by the caller from the current height
    local heightBefore = self:getHeight()
    local time = Calendar.getInstance():getTimeInMillis()
    local elapsedTime = time - self.startTime
    local delta = time - self.previousTime

    -- a replaced bubble (Retire) keeps its text as it was, and no longer keeps its voice alive
    if not self.retireStart then
        local length = nil
        if self.voice ~= nil then
            length = self.voice:currentMessageIndex()
            if not self.messageFinishedScrolling and length == self.fullMessageLength then
                self.messageFinishedScrolling = true
                -- if the bubble is following the voice speed we want it to stay alive at least
                -- until 2s after all the text appeared
                self.timer = math.max(elapsedTime + 2000, self.timer)
            end
        else
            self.messageFinishedScrolling = true
        end
        local rawMessage, bubbleMessage = self:parseMessage(length)
        self.text = (self.titlePrefix or '') .. StringBuilder.BuildFontSizeString('medium')
            .. Typography.Smarten(bubbleMessage)
        self.rawText = rawMessage
        self:paginate()
        self:animateHeight()
        -- the bubble grows upward: keep its bottom (and the portrait drawn on it) in place
        y = y - (self:getHeight() - heightBefore)

        if self.voice then
            self.voice:subscribe()
        end
    end
    if not self.texturesLoaded then
        self:loadTextures()
        self.texturesLoaded = true
    end

    if self.currentProgression >= 1 then
        self.currentProgression = 1
        self.heightOffset = 0
    else
        local newProgression = delta / ChatTheme.bubbleEnterMs
        self.currentProgression = self.currentProgression + newProgression
        self.heightOffset = Lerp(self.heightOffsetStart, 0, ABubble.EaseOut(self.currentProgression))
    end

    self:setX(x)
    self.currentX = self:getX()
    self:setY(y + self.heightOffset)
    self.currentY = self:getY()
end

-- paginate sets the height needed by the text, the bubble grows to it smoothly instead of
-- jumping when the voice reaches a new line (the text is clipped, the new line is revealed
-- as the bubble opens)
function ABubble:animateHeight()
    local targetHeight = self:getHeight()
    if self.displayHeight == nil or targetHeight <= self.displayHeight then
        self.displayHeight = targetHeight
    else
        local lineHeight = getTextManager():getFontFromEnum(UIFont.Medium):getLineHeight()
        local step = UIManager.getMillisSinceLastRender() * lineHeight / ChatTheme.bubbleGrowMs
        self.displayHeight = math.min(targetHeight, self.displayHeight + step)
    end
    self:setHeight(self.displayHeight)
end

function ABubble:drawBubble()
    local tint = ChatTheme.bubbleTint
    if self.dead then
        return
    end

    local time = Calendar.getInstance():getTimeInMillis()
    local elapsedTime = time - self.startTime

    local scale = 1
    if ABubble.IsOver(self, time, elapsedTime) then
        self.dead = true
        if self.voice then
            self.voice:unsubscribe()
        end
        return
    end
    local fade = ABubble.FadeFactor(self, elapsedTime)
    self.alpha = fade * self.opacity
    self.contentTransparency = fade -- the text fades with the bubble

    local leftX = 0
    local leftW = math.floor(10 * 1 / scale)
    local rightW = math.floor(10 * 1 / scale)
    local centerW = math.floor(self:getWidth()) - rightW - leftW
    local centerX = leftX + leftW
    local rightX = centerX + centerW
    local topH = math.floor(10 * 1 / scale)
    self:drawTextureScaled(self.bubbleTopLeft, leftX, 0, leftW, topH, self.alpha, tint, tint, tint)
    self:drawTextureScaled(self.bubbleTop, centerX, 0, centerW, topH, self.alpha, tint, tint, tint)
    self:drawTextureScaled(self.bubbleTopRight, rightX, 0, rightW, topH, self.alpha, tint, tint, tint)

    local centerY = topH
    local botH = math.floor(10 * 1 / scale)
    local centerH = math.floor(self:getHeight()) - botH - topH
    local botY = centerY + centerH

    self:drawTextureScaled(self.bubbleCenterLeft, leftX, centerY, leftW, centerH, self.alpha, tint, tint, tint)
    self:drawTextureScaled(self.bubbleCenter, centerX, centerY, centerW, centerH, self.alpha, tint, tint, tint)
    self:drawTextureScaled(self.bubbleCenterRight, rightX, centerY, rightW, centerH, self.alpha, tint, tint, tint)

    if self.playerAvatar or self.playerModel then
        self:drawTextureScaled(self.bubbleBotLeftSquare, leftX, botY, leftW, botH, self.alpha, tint, tint, tint)
    else
        self:drawTextureScaled(self.bubbleBotLeft, leftX, botY, leftW, botH, self.alpha, tint, tint, tint)
    end
    self:drawTextureScaled(self.bubbleBot, centerX, botY, centerW, botH, self.alpha, tint, tint, tint)
    self:drawTextureScaled(self.bubbleBotRight, rightX, botY, rightW, botH, self.alpha, tint, tint, tint)

    if self.showArrow and self.currentX > 0 and self.currentY > self.topSpace
        and self.currentX + self:getWidth() < getCore():getScreenWidth()
        and self.currentY + self:getHeight() < getCore():getScreenHeight()
    then
        self:drawTextureScaled(self.bubbleArrow,
            centerX + centerW / 2 + 5,
            botY + 4 * botH / 5,
            7 / scale,
            9 / scale,
            self.alpha, tint, tint, tint)
    end

    ISTicsRichTextPanel.render(self)
    self.previousTime = time
end

function ABubble:setY(y)
    local ys = y
    if self:getKeepOnScreen() then
        local maxY = getCore():getScreenHeight();
        local topSpace = self.topSpace
        ys = math.max(topSpace, math.min(y, maxY - self.height));
    end

    self.y = ys;
    if self.javaObject ~= nil then
        self.javaObject:setY(ys);
    end
end

function ABubble:new(
    x, y, text, rawText, message, messageColor, timer, opacity, heightOffsetStart,
    showArrow, showPlayerName, playerName, playerColor, maxTextWidth, title)
    local textLength = getTextManager():MeasureStringX(UIFont.Medium, rawText)
    local width = math.min(textLength, maxTextWidth or ChatTheme.bubbleMaxTextWidth) + 40
    local height = 0
    local o = ISTicsRichTextPanel:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    o.titlePrefix = ABubble.buildTitlePrefix(title)
    o.text = o.titlePrefix .. StringBuilder.BuildFontSizeString('medium') .. Typography.Smarten(text)
    o.timer = timer * 1000
    o.opacity = opacity / 100
    o.message = message
    o.color = messageColor
    o.rawText = rawText
    o.fullMessageLength = #rawText
    o.messageFinishedScrolling = false
    o.background = true
    o.clip = true -- see animateHeight
    o.textShadowAlpha = ChatTheme.bubbleTextShadowOpacity
    o.ticsStyledFonts = true -- markdown bold drawn bold (ISTicsRichTextPanel)
    o.contentTransparency = 0 -- fades in (drawBubble)
    o.backgroundColor = { r = 0, g = 0, b = 0, a = 0.5 }
    o.borderColor = { r = 0.4, g = 0.4, b = 0.4, a = 1 }
    o.anchorLeft = true
    o.anchorRight = false
    o.anchorTop = true
    o.anchorBottom = false
    o.moveWithMouse = false
    o.startTime = Calendar.getInstance():getTimeInMillis()
    o.previousTime = o.startTime
    o.dead = false
    ISUIElement.initialise(o)
    width = ABubble.computeFittedWidth(o, maxTextWidth or ChatTheme.bubbleMaxTextWidth)
    o:setWidth(width)
    o:paginate()
    o.texturesLoaded = false
    o.currentX = x
    o.currentY = y
    o.currentProgression = 0
    o.heightOffsetStart = heightOffsetStart
    o.heightOffset = heightOffsetStart
    o.showArrow = showArrow
    o.showPlayerName = showPlayerName
    o.playerName = playerName
    o.playerColor = playerColor
    o.defaultWidth = width
    o.alpha = o.opacity
    o.fadingProgression = 1
    o.defaultLeftMargin = 20
    o.defaultTopMargin = 10
    -- I mean padding is already called padding in ISRichTextPanel, how do I call a real margin?
    o.topSpace = 0
    return o
end

return ABubble
