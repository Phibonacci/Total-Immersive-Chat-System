local ChatTheme           = require('tics/client/ui/ChatTheme')
local ISTicsRichTextPanel = require('tics/client/ui/ISTicsRichTextPanel')

local ChatText = ISTicsRichTextPanel:derive("ChatText")

-- from ISRichTextPanel:render
-- Additions: one background stripe per message, lines scrolling under the tabs fade out,
-- and in HUD mode (chat unfocused) the text gets a shadow and older messages fade out.
function ChatText:render()
    self.r = 1
    self.g = 1
    self.b = 1

    if self.lines == nil then
        return
    end

    if self.keybinds then
        for binding, text in pairs(self.keybinds) do
            if getKeyName(getCore():getKey(binding)) ~= text then
                self.textDirty = true
                break
            end
        end
    end

    if self.clip then self:setStencilRect(0, 0, self.width, self.height) end
    if self.textDirty then
        self:paginate()
    end
    -- the chat can be resized after messages were added (window layout restored at game
    -- start, player resizing it), keep showing the last messages unless the player scrolled up
    if self.followBottom ~= false and not self:isScrolledToBottom() then
        self:scrollToBottom()
    end
    for c, v in ipairs(self.images) do
        self:drawTextureScaled(v, self.imageX[c] + self.marginLeft, self.imageY[c] + self.marginTop, self.imageW[c],
            self.imageH[c], self.contentTransparency, 1, 1, 1)
    end

    local chat = ISChat.instance
    local hudWeight = chat and chat.hudWeight or 0
    local chromeAlpha = chat and chat.chromeAlpha or 1
    local lineMessage = self.lineMessage or {}
    local messageMention = self.messageMention or {}
    local lastMessage = lineMessage[#self.lines] or 1
    local yScroll = self:getYScroll()
    local hasContentAbove = yScroll < 0

    -- the newest message fades in (eased), set when it is added (ISChat AddMessageToTab)
    local fadeIn = 1
    if self.newestMessageArrival then
        local progress = (getTimestampMs() - self.newestMessageArrival) / ChatTheme.messageFadeInMs
        if progress >= 1 then
            self.newestMessageArrival = nil
        else
            progress = math.max(0, progress)
            fadeIn = progress * progress * (3 - 2 * progress)
        end
    end

    -- opacity of a line: scrolled under the tabs, age in HUD mode, fade in of a new message
    local function LineAlpha(c)
        local alpha = self.contentTransparency
        if fadeIn < 1 and (lineMessage[c] or lastMessage) == lastMessage then
            alpha = alpha * fadeIn
        end
        if hudWeight > 0 then
            local age = lastMessage - (lineMessage[c] or lastMessage)
            local recency = math.max(0, math.min(1, 1 - age * ChatTheme.hudFadePerMessage))
            alpha = alpha * (1 - hudWeight + hudWeight * recency)
        end
        if hasContentAbove then
            -- the line cut by the top edge is drawn (clipped) and faded by its hidden part
            local screenY = self.lineY[c] + self.marginTop + yScroll
            if screenY < 0 then
                local lineHeight = getTextManager():getFontFromEnum(self.font):getLineHeight()
                alpha = alpha * math.max(0, math.min(1, (screenY + lineHeight) / lineHeight))
            end
        end
        return alpha
    end

    -- style: markdown font style of the chunk (ISTicsRichTextPanel), nil when regular. Bold is
    -- the text drawn again shifted to the right (fake bold, ISTicsRichTextPanel.GetBoldOffset).
    -- text shadow: as strong as the window background is transparent (ChatTheme.textShadowOpacity)
    local shadowOpacity = ChatTheme.textShadowOpacity * (1 - math.max(0, math.min(1, chromeAlpha)))
    local function DrawLineText(text, x, y, r, g, b, alpha, font, style)
        local boldOffset = ISTicsRichTextPanel.GetBoldOffset(font, style)
        local shadowAlpha = alpha * shadowOpacity
        if shadowAlpha > 0.01 then
            for i = 0, boldOffset do
                self:drawText(text, x + 1 + i, y + 1, 0, 0, 0, shadowAlpha, font)
            end
        end
        for i = 0, boldOffset do
            self:drawText(text, x + i, y, r, g, b, alpha, font)
        end
    end

    local lineStyle = self.lineStyle or {}
    local style = nil
    local function UpdateStyle(c)
        if lineStyle[c] then
            style = lineStyle[c] ~= 'r' and lineStyle[c] or nil
        end
    end

    self.font = self.defaultFont
    local orient = "left"
    local c = 1
    if self.lines[self.firstPrintableLine] ~= nil then
        c = self.firstPrintableLine
        if self.firstPrintableLineColor then
            self.r = self.firstPrintableLineColor.r
            self.g = self.firstPrintableLineColor.g
            self.b = self.firstPrintableLineColor.b
        end
        if self.firstPrintableLineOrient then
            orient = self.firstPrintableLineOrient
        end
        if self.firstPrintableLineFont then
            self.font = self.firstPrintableLineFont
        end
        style = self.firstPrintableLineStyle
    else
        self.firstPrintableLine = 1
    end
    local previousLineY = nil
    local previousRowMessage = nil
    local printableLineFound = false
    while c <= #self.lines do
        local v = self.lines[c]

        if self.lineY[c] + self.marginTop + yScroll >= self:getHeight() then
            if not self.textHasReachedBottomOnce then
                self.textHasReachedBottomOnce = true
                self:scrollToBottom()
            end
            break
        end
        if self.rgb[c] then
            self.r = self.rgb[c].r
            self.g = self.rgb[c].g
            self.b = self.rgb[c].b
        end

        if self.orient[c] then
            orient = self.orient[c]
        end

        if self.fonts[c] then
            self.font = self.fonts[c]
        end
        UpdateStyle(c)

        if self.marginTop + yScroll + self.lineY[c] + getTextManager():getFontHeight(self.font) + self:getHeight() * 2 > 0 then
            if not printableLineFound then
                printableLineFound = true
                self.firstPrintableLine = c
                self.firstPrintableLineColor = {
                    r = self.r,
                    g = self.g,
                    b = self.b,
                }
                self.firstPrintableLineOrient = orient
                self.firstPrintableLineFont = self.font
                self.firstPrintableLineStyle = style
            end
        end

        if self.marginTop + yScroll + self.lineY[c] + getTextManager():getFontHeight(self.font) > 0 then
            local r = self.r
            local b = self.b
            local g = self.g

            if v:contains("&lt") then
                v = v:gsub("&lt", "<")
            end
            if v:contains("&gt") then
                v = v:gsub("&gt", ">")
            end

            if string.trim(v) ~= "" then
                local alpha = LineAlpha(c)
                -- one stripe per row, every other message
                if self.lineY[c] ~= previousLineY then
                    local messageIndex = lineMessage[c] or 1
                    local isFirstRow = previousRowMessage ~= messageIndex
                    previousLineY = self.lineY[c]
                    previousRowMessage = messageIndex
                    local hasStripe = messageIndex % 2 == 0 and chromeAlpha > 0.01
                    local isMention = messageMention[messageIndex]
                    if hasStripe or isMention then
                        -- the stripe covers the spacing too: down to the next line of the message,
                        -- and half the space between messages above and under it
                        local lineHeight = getTextManager():getFontFromEnum(self.font):getLineHeight()
                        local messageGap = self:getRowGap(lineHeight, true)
                        local top = self.lineY[c]
                        if isFirstRow then
                            top = top - math.floor(messageGap / 2)
                        end
                        local bottom = self.lineY[c] + lineHeight + messageGap - math.floor(messageGap / 2)
                        local nextChunk = c + 1
                        while nextChunk <= #self.lines and self.lineY[nextChunk] == self.lineY[c] do
                            nextChunk = nextChunk + 1
                        end
                        if nextChunk <= #self.lines and lineMessage[nextChunk] == messageIndex then
                            bottom = self.lineY[nextChunk]
                        end
                        if hasStripe then
                            local stripeAlpha = ChatTheme.stripeOpacity * chromeAlpha
                            if self.contentTransparency > 0 then
                                stripeAlpha = stripeAlpha * alpha / self.contentTransparency
                            end
                            self:drawRect(0, top + self.marginTop, self.width, bottom - top,
                                stripeAlpha, 1, 1, 1)
                        end
                        if isMention then
                            -- follows the text opacity: fades with the message in HUD mode
                            local accent = ChatTheme.accent
                            self:drawRect(0, top + self.marginTop, self.width, bottom - top,
                                alpha * ChatTheme.mentionOpacity, accent.r, accent.g, accent.b)
                            self:drawRect(0, top + self.marginTop, ChatTheme.mentionBarWidth, bottom - top,
                                alpha * ChatTheme.mentionBarOpacity, accent.r, accent.g, accent.b)
                        end
                    end
                end
                if orient == "centre" then
                    local lineY = self.lineY[c]
                    local lineLength = 0
                    local c2 = c
                    while (c2 <= #self.lines) and (self.lineY[c2] == lineY) do
                        local font = self.fonts[c2] or self.font
                        lineLength = lineLength + getTextManager():MeasureStringX(font, string.trim(self.lines[c2]))
                        c2 = c2 + 1
                    end
                    local lineX = self.marginLeft + (self.width - self.marginLeft - self.marginRight - lineLength) / 2
                    while (c <= #self.lines) and (self.lineY[c] == lineY) do
                        if self.rgb[c] then
                            self.r = self.rgb[c].r
                            self.g = self.rgb[c].g
                            self.b = self.rgb[c].b
                        end
                        if self.orient[c] then
                            orient = self.orient[c]
                        end
                        if self.fonts[c] then
                            self.font = self.fonts[c]
                        end
                        UpdateStyle(c)
                        DrawLineText(string.trim(self.lines[c]), lineX + self.lineX[c], self.lineY[c] + self.marginTop,
                            self.r, self.g, self.b, LineAlpha(c), self.font)
                        c = c + 1
                    end
                    c = c - 1
                elseif orient == "right" then
                    self:drawTextRight(string.trim(v), self.lineX[c] + self.marginLeft, self.lineY[c] + self.marginTop, r,
                        g, b, alpha, self.font)
                else
                    local text = string.trim(v)
                    if self.lineChip and self.lineChip[c] then
                        -- channel tag: a label like the input box one, smaller text on a box,
                        -- vertically centered on the line (see ISTicsRichTextPanel)
                        local textManager = getTextManager()
                        local chipFont = self.chipFont or self.font
                        local padding = ChatTheme.tagChipPadding
                        local lineHeight = textManager:getFontFromEnum(self.font):getLineHeight()
                        local chipFontHeight = textManager:getFontHeight(chipFont)
                        local boxHeight = math.min(chipFontHeight + 2, lineHeight)
                        local boxY = self.lineY[c] + self.marginTop + math.floor((lineHeight - boxHeight) / 2)
                        local textX = self.lineX[c] + self.marginLeft
                        local textWidth = textManager:MeasureStringX(chipFont, text)
                        local chip = ChatTheme.chip
                        self:drawRect(textX - padding, boxY, textWidth + padding * 2, boxHeight,
                            alpha * ChatTheme.tagChipOpacity, chip.r, chip.g, chip.b)
                        DrawLineText(text, textX, boxY + math.floor((boxHeight - chipFontHeight) / 2),
                            r, g, b, alpha, chipFont)
                    else
                        DrawLineText(text, self.lineX[c] + self.marginLeft, self.lineY[c] + self.marginTop,
                            r, g, b, alpha, self.font, style)
                    end
                end
            end
        else
            self.textHasReachedBottomOnce = true -- text was scrolled already
        end
        c = c + 1
    end

    if ISRichTextPanel.drawMargins then
        self:drawRectBorder(0, 0, self.width, self:getScrollHeight(), 0.5, 1, 1, 1)
        self:drawRect(self.marginLeft, 0, 1, self:getScrollHeight(), 1, 1, 1, 1)
        self:drawRect(self.width - self.marginRight, 0, 1, self:getScrollHeight(), 1, 1, 1, 1)
        self:drawRect(0, self.marginTop, self.width, 1, 1, 1, 1, 1)
        self:drawRect(0, self:getScrollHeight() - self.marginBottom, self.width, 1, 1, 1, 1, 1)
    end

    if self.clip then self:clearStencilRect() end
end

-- function ChatText:paginate()
--     ChatText_paginate(self)
-- end

-- function ChatText_paginate(self)
-- 	local lines = 1;
-- 	self.textDirty = false;
-- 	self.imageCount = 1;
-- 	self.font = self.defaultFont;
-- 	self.fonts = {};
-- 	self.images = {}
-- 	self.imageX = {}
-- 	self.imageY = {}
-- 	self.rgb = {};
-- 	self.rgbCurrent = { r = 1, g = 1, b = 1 }
-- 	self.rgbStack = {}
-- 	self.orient = {}
-- 	self.indent = 0

-- 	self.imageW = {}
-- 	self.imageH = {}

-- 	self.lineY = {}
-- 	self.lineX = {}
-- 	self.lines = {}

-- 	self.keybinds = {}

--     self.videoCount = 1;
-- 	self.videos = {}
-- 	self.videoX = {}
--     self.videoY = {}
--     self.videoW = {}
--     self.videoH = {}

-- 	local bDone = false;
-- 	local leftText = self:replaceKeyNames(self.text) .. ' ';
-- 	local cur = 0;
-- 	local y = 0;
-- 	local x = 0;
-- 	local lineImageHeight = 0;
-- 	leftText = leftText:gsub("\n", " <LINE> ")
-- 	if self.maxLines > 0 then
-- 		local lines = leftText:split("<LINE>")
-- 		for i=1,(#lines - self.maxLines) do
-- 			table.remove(lines,1)
-- 		end
-- 		leftText = ' '
-- 		for k,v in ipairs(lines) do
-- 			leftText = leftText..v.." <LINE> "
-- 		end
-- 	end
-- 	local maxLineWidth = self.maxLineWidth or (self.width - self.marginRight - self.marginLeft)
-- 	-- Always go through at least once.
-- 	while not bDone do
--         local openingBracket = string.find(leftText, "<", cur+2)
-- 		cur = string.find(leftText, " ", cur+1);
--         if cur == nil and openingBracket ~= nil or (openingBracket and openingBracket < cur) then
--             cur = openingBracket - 1
--         end
-- 		if cur ~= nil then
-- 			local token = string.sub(leftText, 0, cur);
--             local leftTokenBracket = string.find(token, "<")
--             local rightTokenBracket = string.find(token, ">")
-- 			if leftTokenBracket and rightTokenBracket then -- handle missing ' ' after '>'
-- 				cur = rightTokenBracket + 1;
-- 				token = string.sub(leftText, 0, cur - 1);
-- 			end
-- 			leftText = string.sub(leftText, cur);
-- 			cur = 1
-- 			if string.find(token, "<") and string.find(token, ">") then
-- 				if not self.lines[lines] then
-- 					self.lines[lines] = ''
-- 					self.lineX[lines] = x
-- 					self.lineY[lines] = y
-- 				end
-- 				lines = lines + 1
-- 				local st = string.find(token, "<");
-- 				local en = string.find(token, ">");
-- 				local escSeq = string.sub(token, st+1, en-1);
-- 				local lineHeight = getTextManager():getFontFromEnum(self.font):getLineHeight();
-- 				if lineHeight < 10 then
-- 					lineHeight = 10;
-- 				end
-- 				if lineHeight < lineImageHeight then
-- 					lineHeight = lineImageHeight;
-- 				end
-- 				self.currentLine = lines;
-- 				x, y, lineImageHeight = self:processCommand(escSeq, x, y, lineImageHeight, lineHeight);
-- 			else
-- 				if token:contains("&lt;") then
-- 					token = token:gsub("&lt;", "<")
-- 				end
-- 				if token:contains("&gt;") then
-- 					token = token:gsub("&gt;", ">")
-- 				end
-- 				local chunkText = self.lines[lines] or ''
-- 				local chunkX = self.lineX[lines] or x
-- 				if chunkText == '' then
-- 					chunkText = ' ' .. string.trim(token)
-- 				elseif string.trim(token) ~= '' then
-- 					chunkText = chunkText .. ' ' .. string.trim(token)
-- 				end
-- 				local pixLen = getTextManager():MeasureStringX(self.font, chunkText);
-- 				if chunkX + pixLen > maxLineWidth then
-- 					if self.lines[lines] and self.lines[lines] ~= '' then
-- 						lines = lines + 1;
-- 					end
-- 					local lineHeight = getTextManager():getFontFromEnum(self.font):getLineHeight();
-- 					if lineHeight < lineImageHeight then
-- 						lineHeight = lineImageHeight;
-- 					end
-- 					lineImageHeight = 0;
-- 					y = y + lineHeight;
-- 					x = 0;
-- 					self.lines[lines] = string.trim(token)
-- 					if self.lines[lines] ~= "" then
-- 						x = self.indent
-- 					end
-- 					self.lineX[lines] = x
-- 					self.lineY[lines] = y
-- 					x = x + getTextManager():MeasureStringX(self.font, self.lines[lines])
-- 				else
-- 					if not self.lines[lines] then
-- 						self.lines[lines] = ''
-- 						self.lineX[lines] = x
-- 						self.lineY[lines] = y
-- 					end
-- 					self.lines[lines] = chunkText
-- 					if self.lineX[lines] == 0 and self.lines[lines] ~= "" then
-- 						self.lineX[lines] = self.indent
-- 					end
-- 					x = self.lineX[lines] + pixLen
-- 				end
-- 			end
-- 		else
-- 			if string.trim(leftText) ~= '' then
-- 				local str = leftText
-- 				if str:contains("&lt;") then
-- 					str = str:gsub("&lt;", "<")
-- 				end
-- 				if str:contains("&gt;") then
-- 					str = str:gsub("&gt;", ">")
-- 				end
-- 				self.lines[lines] = string.trim(str);
-- 				if x == 0 and self.lines[lines] ~= "" then
-- 					x = self.indent
-- 				end
-- 				self.lineX[lines] = x;
-- 				self.lineY[lines] = y;
-- 				local lineHeight = getTextManager():getFontFromEnum(self.font):getLineHeight();
-- 				y = y + lineHeight
-- 			elseif self.lines[lines] and self.lines[lines] ~= '' then
-- 				local lineHeight = getTextManager():getFontFromEnum(self.font):getLineHeight();
-- 				if lineHeight < lineImageHeight then
-- 					lineHeight = lineImageHeight;
-- 				end
-- 				y = y + lineHeight
-- 			end
-- 			bDone = true;
-- 		end
-- 	end

-- 	if self.autosetheight then
-- 		self:setHeight(self.marginTop + y + self.marginBottom);
-- 	end

-- 	self:setScrollHeight(self.marginTop + y + self.marginBottom);
-- end

function ChatText:setYScroll(y)
    self.firstPrintableLine = 1
    ISRichTextPanel.setYScroll(self, y)
end

-- scrolling by the player: new messages are followed again once back at the bottom
function ChatText:updateScroll(value)
    self:setYScroll(self:getYScroll() - (value * 18))
    self.followBottom = self:isScrolledToBottom()
    return true
end

function ChatText:onMouseWheel(del)
    return self:updateScroll(del)
end

function ChatText:scrollToTop()
    self:setYScroll(0)
    self.followBottom = self:isScrolledToBottom()
    return true
end

-- computed from the scroll offset: the scroll bar is hidden so its position is never updated
function ChatText:isScrolledToBottom()
    local maxScroll = self:getScrollHeight() - self:getScrollAreaHeight()
    if maxScroll <= 0 then
        return true
    end
    return -self:getYScroll() >= maxScroll - 4
end

function ChatText:scrollToBottom()
    self.followBottom = true
    self:setYScroll(-(self:getScrollHeight() - self:getScrollAreaHeight()))
    return true
end

function ChatText:onMouseMove(dx, dy)
    ISRichTextPanel.onMouseMove(self, dx, dy)
    self._isFocused = true
end

function ChatText:onMouseMoveOutside(dx, dy)
    ISRichTextPanel.onMouseMoveOutside(self, dx, dy)
    self._isFocused = false
end

local VK_PRIOR = 201 -- PAGE UP key
local VK_NEXT  = 209 -- PAGE DOWN key
local VK_HOME  = 199 -- HOME key
local VK_END   = 207 -- END key

function ChatText:onKey(key)
    if self._isFocused then
        if key == VK_PRIOR then
            self:updateScroll(-1)
        elseif key == VK_NEXT then
            self:updateScroll(1)
        elseif key == VK_HOME then
            self:scrollToTop()
        elseif key == VK_END then
            self:scrollToBottom()
        end
    end
end

function ChatText:new(x, y, width, height)
    -- setmetatable(self, { __index = ISRichTextPanel })
    local o = ISTicsRichTextPanel:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    local lambda = function(key)
        o:onKey(key)
    end
    o._isFocused = false
    o.ticsStyledFonts = true -- markdown bold/italic drawn with bold/italic fonts
    o.lineSpacingRatio = ChatTheme.lineSpacingRatio
    o.messageSpacingRatio = ChatTheme.messageSpacingRatio
    Events.OnKeyStartPressed.Add(lambda)
    Events.OnKeyKeepPressed.Add(lambda)
    return o
end

return ChatText
