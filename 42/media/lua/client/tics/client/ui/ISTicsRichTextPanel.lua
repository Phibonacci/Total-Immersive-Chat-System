local ISTicsRichTextPanel = ISRichTextPanel:derive("ISTicsRichTextPanel");

-- Markdown bold (<TICSFONT:b|bi>, panels with ticsStyledFonts): the chat font has no bold
-- variant usable from Lua (the game's SDF fonts are blurry without their shader, which Lua cannot
-- start), the text is drawn again shifted to the right by this many pixels (ChatText), 1 for the
-- chat fonts at the default font scale, more when the game font size is larger.
-- Italic (<TICSFONT:i>) is drawn regular, only its color tells it.
local boldOffsets = {}

function ISTicsRichTextPanel.GetBoldOffset(font, style)
	if style ~= 'b' and style ~= 'bi' then
		return 0
	end
	local key = tostring(font)
	local offset = boldOffsets[key]
	if offset == nil then
		local lineHeight = getTextManager():getFontFromEnum(font):getLineHeight()
		offset = math.max(1, math.floor(lineHeight / 24))
		boldOffsets[key] = offset
	end
	return offset
end

-- Extra space under a line (lineSpacingRatio) or under the last line of a message
-- (messageSpacingRatio, <LINE>), in pixels: none unless the panel sets the ratios (ChatText).
function ISTicsRichTextPanel:getRowGap(lineHeight, betweenMessages)
	local ratio = betweenMessages and self.messageSpacingRatio or self.lineSpacingRatio
	if not ratio then
		return 0
	end
	return math.floor(lineHeight * ratio + 0.5)
end

-- Width a chunk takes on its line. MeasureStringX counts the last character's glyph width
-- instead of its advance, a chunk ending with a narrow glyph ("1", "l"...) is then measured
-- too short and the next colored chunk is drawn against it. With a trailing space (no glyph)
-- every character of the text counts its full advance.
-- advance of a space (MeasureStringX of ' ' alone counts its glyph, not its advance)
local function SpaceWidth(font)
	local textManager = getTextManager()
	return textManager:MeasureStringX(font, ' a') - textManager:MeasureStringX(font, 'a')
end

local function ChunkWidth(font, text, style)
	return getTextManager():MeasureStringX(font, text .. ' ') + ISTicsRichTextPanel.GetBoldOffset(font, style)
end

-- true when a chunk of the row at `y` (chunks before `lastChunk` included) has text
function ISTicsRichTextPanel:rowHasText(lastChunk, y)
	for i = lastChunk, 1, -1 do
		local lineY = self.lineY[i]
		if lineY ~= nil then
			if lineY < y then
				return false
			end
			if self.lines[i] and string.trim(self.lines[i]) ~= '' then
				return true
			end
		end
	end
	return false
end

function ISTicsRichTextPanel:paginate()
	local lines = 1;
	self.textDirty = false;
	self.imageCount = 1;
	self.font = self.defaultFont;
	self.fonts = {};
	self.images = {}
	self.imageX = {}
	self.imageY = {}
	self.rgb = {};
	self.rgbCurrent = { r = 1, g = 1, b = 1 }
	self.rgbStack = {}
	self.orient = {}
	self.indent = 0

	self.imageW = {}
	self.imageH = {}

	self.lineY = {}
	self.lineX = {}
	self.lines = {}
	-- index of the message (separated by <LINE>) each line belongs to
	self.lineMessage = {}
	local messageIndex = 1
	-- <TICSCOL:x> (chat): the rest of the message starts at x, its wrapped lines too
	self.currentWrapIndent = nil
	-- <TICSCHIP> (chat): the next text chunk is a label drawn on a box (ChatText), padding
	-- is reserved around it
	self.lineChip = {}
	-- <TICSMENTION> (chat): index of the messages to highlight
	self.messageMention = {}
	local pendingChip = false
	-- Each chunk keeps a leading space, measured but not drawn (lines are drawn trimmed): it
	-- separates the chunk from the next one. Text glued to the previous chunk with only tags in
	-- between ('**Test**.', '"<RGB:...>hello') starts one space back, over that separator.
	local spaceSinceText = true
	local textFont = nil -- font of the previous text chunk, its separator is a space in it
	local chipPadding = self.chipPadding or 4
	local chipFont = self.chipFont -- the label text is drawn smaller (ChatText)
	-- <TICSFONT:x> (chat): font style of the chunks that follow, nil when regular
	self.lineStyle = {}
	local style = nil

	self.keybinds = {}

    self.videoCount = 1;
	self.videos = {}
	self.videoX = {}
    self.videoY = {}
    self.videoW = {}
    self.videoH = {}

	local bDone = false;
	local leftText = self:replaceKeyNames(self.text) .. ' ';
	local cur = 0;
	local y = 0;
	local x = 0;
	local lineImageHeight = 0;
	leftText = leftText:gsub("\n", " <LINE> ")
	if self.maxLines > 0 then
		local lines = leftText:split("<LINE>")
		for i=1,(#lines - self.maxLines) do
			table.remove(lines,1)
		end
		leftText = ' '
		for k,v in ipairs(lines) do
			leftText = leftText..v.." <LINE> "
		end
	end
	local maxLineWidth = self.maxLineWidth or (self.width - self.marginRight - self.marginLeft)
	-- Always go through at least once.
	while not bDone do
        local openingBracket = string.find(leftText, "<", cur+2)
		cur = string.find(leftText, " ", cur+1);
		-- the token ends at the next space (kept at the start of the rest, as the separator) or
		-- just before the next tag (the rest starts at the tag)
		local endsBeforeTag = false
        if cur == nil and openingBracket ~= nil or (openingBracket and openingBracket < cur) then
            cur = openingBracket - 1
			endsBeforeTag = true
        end
		if cur ~= nil then
			local token = string.sub(leftText, 0, cur);
			local nextStart = cur
			if endsBeforeTag then
				nextStart = cur + 1
			end
            local leftTokenBracket = string.find(token, "<")
            local rightTokenBracket = string.find(token, ">")
			if leftTokenBracket and rightTokenBracket then -- handle missing ' ' after '>'
				if leftTokenBracket > 1 and string.trim(string.sub(token, 1, leftTokenBracket - 1)) ~= '' then
					-- text glued before the tag: the '<' search above starts 2 characters ahead,
					-- a one character word right after a tag ('<RGB:...>"<RGB:...>') is missed.
					-- The word first, the tag next turn (it was dropped with the tag).
					nextStart = leftTokenBracket;
				else
					nextStart = rightTokenBracket + 1;
				end
				token = string.sub(leftText, 0, nextStart - 1);
			end
			leftText = string.sub(leftText, nextStart);
			cur = 1
			if string.find(token, "<") and string.find(token, ">") then
				if token:match('^%s') or token:match('%s$') then
					spaceSinceText = true
				end
				if not self.lines[lines] then
					self.lines[lines] = ''
					self.lineX[lines] = x
					self.lineY[lines] = y
					self.lineMessage[lines] = messageIndex
				end
				lines = lines + 1
				local st = string.find(token, "<");
				local en = string.find(token, ">");
				local escSeq = string.sub(token, st+1, en-1);
				local lineHeight = getTextManager():getFontFromEnum(self.font):getLineHeight();
				if lineHeight < 10 then
					lineHeight = 10;
				end
				if lineHeight < lineImageHeight then
					lineHeight = lineImageHeight;
				end
				self.currentLine = lines;
				local column = tonumber(escSeq:match('^TICSCOL:([%d%.]+)$') or '')
				local fontStyle = escSeq:match('^TICSFONT:(%a+)$')
				if escSeq == 'TICSCHIP' then
					pendingChip = true
				elseif escSeq == 'TICSMENTION' then
					self.messageMention[messageIndex] = true
				elseif fontStyle then
					-- panels without styled fonts (bubbles) keep the regular font
					if self.ticsStyledFonts then
						style = fontStyle ~= 'r' and fontStyle or nil
						self.lineStyle[lines] = style or 'r'
					end
				elseif column then
					x = math.max(x, column)
					self.currentWrapIndent = column
				else
					if escSeq == 'LINE' then
						lineHeight = lineHeight + self:getRowGap(lineHeight, true)
					end
					x, y, lineImageHeight = self:processCommand(escSeq, x, y, lineImageHeight, lineHeight);
				end
				if escSeq == 'LINE' then
					spaceSinceText = true
					messageIndex = messageIndex + 1
					self.currentWrapIndent = nil
					-- every message starts regular, also for a render starting at a chunk
					-- whose style it does not know (ChatText firstPrintableLine)
					style = nil
					if self.ticsStyledFonts then
						self.lineStyle[lines] = 'r'
					end
				end
			else
				-- a word wider than a whole line is cut where the line ends, with a dash, the rest
				-- goes back to the text and continues on the next line
				local word = string.trim(token)
				local available = maxLineWidth - self.indent - (self.currentWrapIndent or self.wrapIndent or 0)
				if not pendingChip and #word > 1 and ChunkWidth(self.font, ' ' .. word, style) > available then
					local cut = #word - 1
					while cut > 1 and ChunkWidth(self.font, ' ' .. word:sub(1, cut) .. '-', style) > available do
						cut = cut - 1
					end
					token = ' ' .. word:sub(1, cut) .. '- '
					leftText = ' ' .. word:sub(cut + 1) .. leftText
				end
				if token:contains("&lt;") then
					token = token:gsub("&lt;", "<")
				end
				if token:contains("&gt;") then
					token = token:gsub("&gt;", ">")
				end
				local chunkText = self.lines[lines] or ''
				local chunkX = self.lineX[lines] or x
				local hasText = string.trim(token) ~= ''
				local glued = hasText and not spaceSinceText and textFont ~= nil and not token:match('^%s')
					and not self.lines[lines] and not pendingChip
				if glued then
					chunkX = math.max(0, x - SpaceWidth(textFont))
				end
				if hasText then
					spaceSinceText = token:match('%s$') ~= nil
					textFont = self.font
				else
					spaceSinceText = true
				end
				if chunkText == '' then
					-- a blank token starting a chunk takes no space (ChunkWidth would measure a space)
					if string.trim(token) ~= '' then
						chunkText = ' ' .. string.trim(token)
					end
				elseif string.trim(token) ~= '' then
					chunkText = chunkText .. ' ' .. string.trim(token)
				end
				-- a label chunk (current one, or the one this token starts) is measured in its font
				local isChipChunk = self.lineChip[lines]
					or (pendingChip and not self.lines[lines] and string.trim(token) ~= '')
				local pixLen
				if isChipChunk then
					pixLen = ChunkWidth(chipFont or self.font, chunkText)
				else
					pixLen = ChunkWidth(self.font, chunkText, style)
				end
				if chunkX + pixLen > maxLineWidth then
					if self.lines[lines] and self.lines[lines] ~= '' then
						lines = lines + 1;
					end
					local lineHeight = getTextManager():getFontFromEnum(self.font):getLineHeight();
					if lineHeight < lineImageHeight then
						lineHeight = lineImageHeight;
					end
					lineImageHeight = 0;
					y = y + lineHeight + self:getRowGap(lineHeight, false);
					x = 0;
					-- leading space like any chunk start: lines are drawn trimmed at a position measured
					-- with it, without it the next colored chunk on this line is glued to the text
					self.lines[lines] = string.trim(token)
					if self.lines[lines] ~= "" then
						self.lines[lines] = ' ' .. self.lines[lines]
					end
					if self.lines[lines] ~= "" then
						-- continuation of a wrapped message
						x = self.indent + (self.currentWrapIndent or self.wrapIndent or 0)
					end
					self.lineX[lines] = x
					self.lineY[lines] = y
					self.lineMessage[lines] = messageIndex
					x = x + ChunkWidth(self.font, self.lines[lines], style)
				else
					if not self.lines[lines] then
						self.lines[lines] = ''
						self.lineX[lines] = chunkX
						self.lineY[lines] = y
						self.lineMessage[lines] = messageIndex
						if pendingChip and string.trim(token) ~= '' then
							pendingChip = false
							self.lineChip[lines] = true
							self.lineX[lines] = x + chipPadding
						end
					end
					self.lines[lines] = chunkText
					if self.lineX[lines] == 0 and self.lines[lines] ~= "" then
						self.lineX[lines] = self.indent
					end
					x = self.lineX[lines] + pixLen
					if self.lineChip[lines] then
						x = x + chipPadding
					end
				end
			end
		else
			if string.trim(leftText) ~= '' then
				local str = leftText
				if str:contains("&lt;") then
					str = str:gsub("&lt;", "<")
				end
				if str:contains("&gt;") then
					str = str:gsub("&gt;", ">")
				end
				self.lines[lines] = string.trim(str);
				if x == 0 and self.lines[lines] ~= "" then
					x = self.indent
				end
				self.lineX[lines] = x;
				self.lineY[lines] = y;
				self.lineMessage[lines] = messageIndex
				local lineHeight = getTextManager():getFontFromEnum(self.font):getLineHeight();
				y = y + lineHeight
			elseif self:rowHasText(lines, y) then
				-- the text can end with tags after the last word (<TICSFONT:r> closes every
				-- formatted message): the last row still takes its height
				local lineHeight = getTextManager():getFontFromEnum(self.font):getLineHeight();
				if lineHeight < lineImageHeight then
					lineHeight = lineImageHeight;
				end
				y = y + lineHeight
			end
			bDone = true;
		end
	end

	if self.autosetheight then
		self:setHeight(self.marginTop + y + self.marginBottom);
	end

	self:setScrollHeight(self.marginTop + y + self.marginBottom);
end

-- from ISRichTextPanel:render. Additions, off unless the panel sets them (the output is then
-- vanilla's): textShadowAlpha (a shadow under the text, as a fraction of the text opacity) and
-- the bold of <TICSFONT> (ticsStyledFonts, see paginate). ChatText has its own render.
function ISTicsRichTextPanel:render()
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
	for c, v in ipairs(self.images) do
		self:drawTextureScaled(v, self.imageX[c] + self.marginLeft, self.imageY[c] + self.marginTop, self.imageW[c],
			self.imageH[c], self.contentTransparency, 1, 1, 1)
	end
	for c, v in ipairs(self.videos) do
		v:RenderFrame()
		self:drawTextureScaled(v, self.videoX[c] + self.marginLeft, self.videoY[c] + self.marginTop, self.videoW[c],
			self.videoH[c], self.contentTransparency, 1, 1, 1)
	end

	local alpha = self.contentTransparency
	local shadowAlpha = (self.textShadowAlpha or 0) * alpha
	local lineStyle = self.lineStyle or {}
	local style = nil
	local function Draw(text, x, y, r, g, b, font)
		local boldOffset = ISTicsRichTextPanel.GetBoldOffset(font, style)
		if shadowAlpha > 0.01 then
			for i = 0, boldOffset do
				self:drawText(text, x + 1 + i, y + 1, 0, 0, 0, shadowAlpha, font)
			end
		end
		for i = 0, boldOffset do
			self:drawText(text, x + i, y, r, g, b, alpha, font)
		end
	end
	local function Update(c)
		if self.rgb[c] then
			self.r = self.rgb[c].r
			self.g = self.rgb[c].g
			self.b = self.rgb[c].b
		end
		if self.fonts[c] then
			self.font = self.fonts[c]
		end
		if lineStyle[c] then
			style = lineStyle[c] ~= 'r' and lineStyle[c] or nil
		end
	end

	self.font = self.defaultFont
	local orient = "left"
	local c = 1
	while c <= #self.lines do
		local v = self.lines[c]

		if self.lineY[c] + self.marginTop + self:getYScroll() >= self:getHeight() then
			break
		end
		Update(c)
		if self.orient[c] then
			orient = self.orient[c]
		end

		if self.marginTop + self:getYScroll() + self.lineY[c] + getTextManager():getFontHeight(self.font) > 0 then
			if v:contains("&lt;") then
				v = v:gsub("&lt;", "<")
			end
			if v:contains("&gt;") then
				v = v:gsub("&gt;", ">")
			end

			if string.trim(v) ~= "" then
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
						Update(c)
						if self.orient[c] then
							orient = self.orient[c]
						end
						Draw(string.trim(self.lines[c]), lineX + self.lineX[c], self.lineY[c] + self.marginTop,
							self.r, self.g, self.b, self.font)
						c = c + 1
					end
					c = c - 1
				elseif orient == "right" then
					self:drawTextRight(string.trim(v), self.lineX[c] + self.marginLeft, self.lineY[c] + self.marginTop,
						self.r, self.g, self.b, alpha, self.font)
				else
					Draw(string.trim(v), self.lineX[c] + self.marginLeft, self.lineY[c] + self.marginTop,
						self.r, self.g, self.b, self.font)
				end
			end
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

	if self.clip then
		self:clearStencilRect()
		if self.doRepaintStencil then
			self:repaintStencilRect(0, 0, self.width, self.height)
		end
	end

	self:updateAutoScroll()
end

function ISTicsRichTextPanel:new(x, y, width, height)
    local o = ISRichTextPanel:new(x, y, width, height)
    setmetatable(o, self)
    self.__index = self
    return o
end

return ISTicsRichTextPanel
