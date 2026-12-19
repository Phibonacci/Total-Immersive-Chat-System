-- Typographic punctuation for the chat display: straight quotes become curly quotes, '--'
-- an em dash and '...' an ellipsis (the chat fonts have these glyphs). Only the displayed
-- line is changed, what players type and the RP log keep the plain characters.
-- Rich text tags (<RGB:...>, <SIZE:...>...) are copied untouched and do not count as the
-- character before a quote: the closing quote TICS adds after a colored message is closing.
local Typography = {}

-- Kahlua strings are Java strings, string.char builds the character from its code point
local LDQUO = string.char(8220)
local RDQUO = string.char(8221)
local LSQUO = string.char(8216)
local RSQUO = string.char(8217)
local MDASH = string.char(8212)
local HELLIP = string.char(8230)

-- a quote after these characters (or at the start) opens, otherwise it closes
local OPENING_CONTEXT = {
    [' '] = true,
    ['('] = true,
    ['['] = true,
    ['{'] = true,
    ['/'] = true,
    ['-'] = true,
    [LDQUO] = true,
    [LSQUO] = true,
    [MDASH] = true,
}

function Typography.Smarten(text)
    if text == nil or not text:find('["\'%-%.]') then
        return text
    end
    local out = {}
    local previous = nil
    local i = 1
    local length = #text
    while i <= length do
        local c = text:sub(i, i)
        local closingBracket = c == '<' and text:find('>', i, true)
        if closingBracket then
            out[#out + 1] = text:sub(i, closingBracket)
            i = closingBracket + 1
        else
            local replacement = c
            local consumed = 1
            if c == '"' or c == "'" then
                local opening = previous == nil or OPENING_CONTEXT[previous]
                if c == '"' then
                    replacement = opening and LDQUO or RDQUO
                else
                    replacement = opening and LSQUO or RSQUO
                end
            elseif c == '.' and text:sub(i, i + 2) == '...' then
                replacement = HELLIP
                consumed = 3
            elseif c == '-' and text:sub(i + 1, i + 1) == '-' then
                local dashes = 2
                while text:sub(i + dashes, i + dashes) == '-' do
                    dashes = dashes + 1
                end
                consumed = dashes
                -- longer runs are drawings or separators, kept as typed
                replacement = dashes <= 3 and MDASH or text:sub(i, i + dashes - 1)
            end
            out[#out + 1] = replacement
            previous = replacement:sub(-1)
            i = i + consumed
        end
    end
    return table.concat(out)
end

return Typography
