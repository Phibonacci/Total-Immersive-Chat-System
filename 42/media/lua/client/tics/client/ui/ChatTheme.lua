-- Colors and sizes of the chat window, in one place.
-- Colors are { r, g, b } in [0, 1].

local function rgb(r, g, b)
    return { r = r / 255, g = g / 255, b = b / 255 }
end

local ChatTheme = {
    accent         = rgb(201, 162, 74), -- muted gold: active tab, unread dot, focused input, active icons
    titleBar       = rgb(21, 21, 21),
    body           = rgb(28, 28, 28),
    tabStrip       = rgb(25, 25, 25),
    separator      = rgb(44, 44, 44),
    inputBorder    = rgb(58, 58, 58),
    textActive     = rgb(244, 244, 244),
    textMuted      = rgb(163, 163, 163),
    textHover      = rgb(215, 215, 215),
    iconIdle       = rgb(169, 169, 169),
    pill           = rgb(0, 0, 0),
    chip           = rgb(58, 58, 58),  -- channel label in the input box
    rowHover       = rgb(42, 42, 42),  -- hovered row of the chat popups (language list, settings)

    bodyOpacity    = 0.92, -- multiplied by the player's chat opacity settings
    stripeOpacity  = 0.045,
    inputOpacity   = 0.35,
    pillOpacity    = 0.55,

    iconSize       = 14,
    inputPadding   = 6,  -- space between the window border and the input box
    chipMargin     = 6,  -- space between the input box border and the channel label
    chipPaddingX   = 6,
    buttonGap      = 2,
    textPaddingX   = 12,
    textPaddingTop = 6,
    wrapIndent     = 16, -- continuation lines of a wrapped message
    -- extra space between the lines of a message, and between two messages, as a fraction of
    -- the font's line height (it follows the chat font size and the game font scale)
    lineSpacingRatio    = 0.08,
    messageSpacingRatio = 0.18,

    -- text shadow at full strength, when the window background is not drawn (HUD mode); it
    -- follows the background transparency: none on the opaque background (a black shadow on
    -- it is invisible), stronger when the player lowers the chat opacity
    textShadowOpacity = 0.85,
    -- messages mentioning the player's character: accent tinted background and a bar on the left
    mentionOpacity    = 0.10,
    mentionBarOpacity = 0.85,
    mentionBarWidth   = 2,

    -- bubbles: maximum width of the text before it wraps, and a tint applied to the bubble
    -- textures (dark grey fill, white border) to match the chat window palette
    -- channel tags of the chat lines: a label like the input box one, lighter
    tagChipOpacity = 0.55,
    tagChipPadding = 4,

    bubbleMaxTextWidth = 280,
    bubbleTint     = 0.72,
    bubbleGrowMs   = 120, -- time for a bubble to grow by one line when a new line starts
    bubbleEnterMs  = 220, -- a new bubble fades in while it rises to its place (slowing down)
    bubbleFadeOutMs = 1000, -- end of a bubble: slow at first, faster at the end
    bubbleReplaceMs = 350, -- a bubble replaced by a new one of the same speaker fades out quickly
    bubbleTextShadowOpacity = 0.6, -- the ground shows through the bubble, the text gets a shadow

    -- a new message fades in over this time (milliseconds)
    messageFadeInMs = 350,

    -- HUD mode (chat not focused): how fast older messages fade out
    hudFadePerMessage = 0.16,

    -- system lines of the chat, in 0-255 like the channel colors (rich text <RGB> tags):
    -- TICS information (rolls, command answers...), server announcements (welcome message),
    -- errors (a label then the message)
    systemInfo     = { 168, 186, 214 }, -- pale steel blue
    systemServer   = { 222, 196, 140 }, -- pale gold, the accent of the chat
    systemErrorLabel = { 232, 112, 98 },
    systemError    = { 236, 166, 156 },

    -- popups opened from the chat (language list, settings panel)
    popupOpacity   = 0.97,
    popupGap       = 4, -- space between a popup and what opened it
}

ChatTheme.icons = {
    close   = 'media/ui/tics/icons/chat-close.png',
    lock    = 'media/ui/tics/icons/chat-lock.png',
    unlock  = 'media/ui/tics/icons/chat-unlock.png',
    gear    = 'media/ui/tics/icons/chat-gear.png',
    info    = 'media/ui/tics/icons/chat-info.png',
    eye     = 'media/ui/tics/icons/chat-eye.png',
    eyeOff  = 'media/ui/tics/icons/chat-eye-off.png',
    eyePlus = 'media/ui/tics/icons/chat-eye-plus.png',
    mic     = 'media/ui/tics/icons/chat-mic.png',
    micOff  = 'media/ui/tics/icons/chat-mic-off.png',
    upload  = 'media/ui/tics/icons/chat-upload.png',
    portrait = 'media/ui/tics/icons/chat-portrait.png',
    sheet   = 'media/ui/tics/icons/chat-sheet.png',
    check   = 'media/ui/tics/icons/chat-check.png',
    book    = 'media/ui/tics/icons/chat-book.png',
    star    = 'media/ui/tics/icons/chat-star.png',
    search  = 'media/ui/tics/icons/chat-search.png',
    introduce = 'media/ui/tics/icons/chat-introduce.png',
}

-- Player name colors are chosen by the players, a dark one disappears on the chat background:
-- a color with a perceived brightness under this (0-255) is mixed with white up to it, its
-- hue kept.
ChatTheme.minNameBrightness = 110

-- color: { r, g, b } in 0-255 (rich text <RGB> tags)
function ChatTheme.ReadableNameColor(color)
    if color == nil then
        return color
    end
    local r, g, b = color[1], color[2], color[3]
    local brightness = 0.2126 * r + 0.7152 * g + 0.0722 * b
    local minimum = ChatTheme.minNameBrightness
    if brightness >= minimum then
        return color
    end
    local t = (minimum - brightness) / (255 - brightness)
    return {
        r + (255 - r) * t,
        g + (255 - g) * t,
        b + (255 - b) * t,
    }
end

return ChatTheme
