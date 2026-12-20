-- The voice of the letters beyond A-Z: accented Latin letters, Cyrillic, Greek, Korean, Japanese
-- kana, and a made-up sound for the letters of any other script (Chinese, Arabic, Thai...).
-- The letters are written by their code to keep this file in ASCII (Kahlua strings are Java
-- strings: a character is one UTF-16 unit, string.char and string.byte take and give its code).
-- The message is in capitals (Java toUpperCase), so only the uppercase letters are listed.

local ExtendedLetters = {}

-- character -> list of phonemes (empty: a silent letter, inside the word)
local Letters = {}

local function Split(phonemes)
    local list = {}
    for phoneme in phonemes:gmatch('%S+') do
        table.insert(list, phoneme)
    end
    return list
end

local function Add(code, phonemes)
    Letters[string.char(code)] = Split(phonemes)
end

local function AddRange(first, last, phonemes)
    for code = first, last do
        Add(code, phonemes)
    end
end

local function AddAll(phonemes, codes)
    for _, code in ipairs(codes) do
        Add(code, phonemes)
    end
end

-- Latin letters with accents (Spanish, Portuguese, French, German, Polish, Turkish, Czech,
-- Nordic, Romanian, Vietnamese...)
AddAll('A', { 0xC0, 0xC1, 0xC2, 0xC3, 0xC4, 0xC5, 0xC6, 0x100, 0x102, 0x104 })
AddAll('S', { 0xC7 })                                  -- c cedilla
AddAll('CH', { 0x106, 0x108, 0x10A, 0x10C })           -- c acute, c caron...
AddAll('D', { 0x10E, 0x110 })
AddAll('TH', { 0xD0, 0xDE })                           -- eth, thorn
AddAll('E', { 0xC8, 0xC9, 0xCA, 0xCB, 0x112, 0x114, 0x116, 0x118, 0x11A })
AddAll('G', { 0x11C, 0x11E, 0x120, 0x122 })
AddAll('H', { 0x124, 0x126 })
AddAll('EE', { 0xCC, 0xCD, 0xCE, 0xCF, 0x128, 0x12A, 0x12C, 0x12E, 0x130, 0xDD, 0x176, 0x178 })
AddAll('J', { 0x134 })
AddAll('K', { 0x136 })
AddAll('L', { 0x139, 0x13B, 0x13D, 0x13F })
AddAll('W', { 0x141, 0x174 })                          -- Polish l stroke sounds like a w
AddAll('N', { 0xD1, 0x143, 0x145, 0x147 })
AddAll('NG', { 0x14A })
AddAll('O', { 0xD2, 0xD3, 0xD4, 0xD5, 0x14C, 0x14E, 0x1A0 })
AddAll('ER', { 0xD6, 0xD8, 0x150, 0x152 })             -- o umlaut, o stroke, oe
AddAll('R', { 0x154, 0x156, 0x158 })
AddAll('SH', { 0x15A, 0x15C, 0x15E, 0x160, 0x218 })
AddAll('S', { 0x1E9E })                                -- capital sharp s
AddAll('T', { 0x162, 0x164, 0x166, 0x21A })
AddAll('OO', { 0xD9, 0xDA, 0xDB, 0xDC, 0x168, 0x16A, 0x16C, 0x16E, 0x170, 0x172, 0x1AF })
AddAll('Z', { 0x179 })
AddAll('IS', { 0x17B, 0x17D })                         -- z dot, z caron: like the Russian zhe
-- Vietnamese vowels with their tone marks
AddRange(0x1EA0, 0x1EB7, 'A')
AddRange(0x1EB8, 0x1EC7, 'E')
AddRange(0x1EC8, 0x1ECB, 'EE')
AddRange(0x1ECC, 0x1EE3, 'O')
AddRange(0x1EE4, 0x1EF1, 'OO')
AddRange(0x1EF2, 0x1EF9, 'EE')
-- full-width Latin letters
for code = 0xFF21, 0xFF3A do
    local letter = string.char(code - 0xFF21 + 65)
    Letters[string.char(code)] = { letter == 'Q' and 'K' or letter == 'X' and 'S' or letter }
end
-- combining accents (a letter written as e + accent): silent, inside the word
AddRange(0x300, 0x36F, '')

-- Cyrillic (Russian, then Ukrainian, Belarusian, Serbian, Macedonian, Bulgarian letters)
local Cyrillic = {
    'A', 'B', 'V', 'G', 'D', 'E', 'IS', 'Z', 'EE', 'I', 'K', 'L', 'M', 'N', 'O', 'P', -- a .. pe
    'R', 'S', 'T', 'OO', 'F', 'H', 'S', 'CH', 'SH', 'SH', '', 'ER', '', 'E', 'Y', 'Y', -- er .. ya
}
for i, phonemes in ipairs(Cyrillic) do
    Add(0x410 + i - 1, phonemes)
end
Add(0x401, 'ER')     -- yo
Add(0x400, 'E')      -- e grave
Add(0x40D, 'EE')     -- i grave
Add(0x406, 'EE')     -- Ukrainian i
Add(0x407, 'Y EE')   -- yi
Add(0x404, 'Y E')    -- ye
Add(0x490, 'G')      -- ghe with upturn
Add(0x40E, 'W')      -- short u
Add(0x408, 'Y')      -- je
Add(0x409, 'L')      -- lje
Add(0x40A, 'N')      -- nje
Add(0x402, 'J')      -- dje
Add(0x40B, 'CH')     -- tshe
Add(0x40F, 'J')      -- dzhe
Add(0x403, 'J')      -- gje
Add(0x40C, 'CH')     -- kje
Add(0x405, 'Z')      -- dze

-- Greek (modern pronunciation)
local Greek = {
    'A', 'V', 'G', 'TH', 'E', 'Z', 'EE', 'TH', 'EE', 'K', 'L', 'M', 'N', 'K S', 'O', 'P', -- alpha .. pi
    'R', '', 'S', 'T', 'EE', 'F', 'H', 'P S', 'O', -- rho, (no letter), sigma .. omega
}
for i, phonemes in ipairs(Greek) do
    Add(0x391 + i - 1, phonemes)
end
Add(0x386, 'A')
Add(0x388, 'E')
Add(0x389, 'EE')
Add(0x38A, 'EE')
Add(0x38C, 'O')
Add(0x38E, 'EE')
Add(0x38F, 'O')
Add(0x3AA, 'EE')
Add(0x3AB, 'EE')

-- Japanese kana, from their romaji (the small kana are the same sounds)
local Kana = {
    'a', 'a', 'i', 'i', 'u', 'u', 'e', 'e', 'o', 'o',                         -- 0x3041
    'ka', 'ga', 'ki', 'gi', 'ku', 'gu', 'ke', 'ge', 'ko', 'go',               -- 0x304B
    'sa', 'za', 'shi', 'ji', 'su', 'zu', 'se', 'ze', 'so', 'zo',              -- 0x3055
    'ta', 'da', 'chi', 'ji', '', 'tsu', 'zu', 'te', 'de', 'to', 'do',         -- 0x305F (small tsu: silent)
    'na', 'ni', 'nu', 'ne', 'no',                                             -- 0x306A
    'ha', 'ba', 'pa', 'hi', 'bi', 'pi', 'fu', 'bu', 'pu', 'he', 'be', 'pe', 'ho', 'bo', 'po', -- 0x306F
    'ma', 'mi', 'mu', 'me', 'mo',                                             -- 0x307E
    'ya', 'ya', 'yu', 'yu', 'yo', 'yo',                                       -- 0x3083
    'ra', 'ri', 'ru', 're', 'ro',                                             -- 0x3089
    'wa', 'wa', 'wi', 'we', 'o', 'n', 'vu', 'ka', 'ke',                       -- 0x308E
}
local RomajiConsonants = { ch = 'CH', sh = 'SH', ts = 'T S', j = 'J', f = 'F', y = 'Y', w = 'W', v = 'V',
    n = 'N', k = 'K', g = 'G', s = 'S', z = 'Z', t = 'T', d = 'D', h = 'H', b = 'B', p = 'P', m = 'M', r = 'R' }
local RomajiVowels = { a = 'A', i = 'EE', u = 'OO', e = 'E', o = 'O' }
local function RomajiPhonemes(romaji)
    local vowel = romaji:sub(-1)
    if RomajiVowels[vowel] == nil then
        return RomajiConsonants[romaji] or ''
    end
    local consonant = romaji:sub(1, -2)
    if consonant == '' then
        return RomajiVowels[vowel]
    end
    return RomajiConsonants[consonant] .. ' ' .. RomajiVowels[vowel]
end
for i, romaji in ipairs(Kana) do
    local phonemes = RomajiPhonemes(romaji)
    Add(0x3041 + i - 1, phonemes)   -- hiragana
    Add(0x30A1 + i - 1, phonemes)   -- katakana
end
Add(0x30F7, 'V A')
Add(0x30F8, 'V EE')
Add(0x30F9, 'V E')
Add(0x30FA, 'V O')
Add(0x30FC, '')                     -- long vowel mark

-- Korean: a syllable block is an initial consonant, a vowel and an optional final consonant
local HangulInitials = Split('G K N D T R M B P S S - J J CH K T P H')   -- '-': silent
local HangulVowels = { 'A', 'E', 'Y A', 'Y E', 'U', 'E', 'Y U', 'Y E', 'O', 'W A', 'W E', 'W E', 'Y O', 'OO',
    'W U', 'W E', 'W EE', 'Y OO', 'ER', 'ER EE', 'EE' }
local HangulFinals = Split('- K K K N N N T L K M L L L P L M P P T T NG T T K T P T')
local function HangulPhonemes(code)
    local syllable = code - 0xAC00
    local initial = math.floor(syllable / 588) + 1
    local vowel = math.floor((syllable % 588) / 28) + 1
    local final = syllable % 28 + 1
    local phonemes = {}
    if HangulInitials[initial] ~= '-' then
        table.insert(phonemes, HangulInitials[initial])
    end
    for _, phoneme in ipairs(Split(HangulVowels[vowel])) do
        table.insert(phonemes, phoneme)
    end
    if HangulFinals[final] ~= '-' then
        table.insert(phonemes, HangulFinals[final])
    end
    return phonemes
end
-- single letters (compatibility jamo, as in "kkk" written with the letter k, a laugh)
local HangulLetters = Split('K K K N N N D T R K M L L L P L M B P P S S - J J CH K T P H')
for i, phoneme in ipairs(HangulLetters) do
    Add(0x3131 + i - 1, phoneme == '-' and '' or phoneme)
end
for i, phonemes in ipairs(HangulVowels) do
    Add(0x314F + i - 1, phonemes)
end

-- Any other letter (Chinese, Arabic, Hebrew, Thai, Hindi...): a made-up sound, always the same
-- for the same letter. A Chinese character (or any letter from 0x3400) is a syllable.
local FallbackConsonants = Split('B D G H K L M N P R S T SH CH Z F V W Y J')
local FallbackVowels = Split('A E EE O OO AI ER OW')
local FallbackAll = Split('B D G H K L M N P R S T SH CH Z F V W Y J A E EE O OO AI ER OW A E O')
local function IsOtherLetter(code)
    return (code >= 0x100 and code < 0x2000)
        or (code >= 0x2C00 and code < 0x2E00)
        or (code >= 0x3040 and code < 0xD800) -- not 0xD800-0xDFFF: emoji
        or (code >= 0xF900 and code < 0xFB50)
        or (code >= 0xFF66 and code < 0xFF9E) -- half-width katakana
end
local function FallbackPhonemes(code)
    if code >= 0x3400 then
        local consonant = FallbackConsonants[code % #FallbackConsonants + 1]
        local vowel = FallbackVowels[math.floor(code / #FallbackConsonants) % #FallbackVowels + 1]
        return { consonant, vowel }
    end
    return { FallbackAll[code % #FallbackAll + 1] }
end

-- the phonemes of the first character of nextLetters (empty list: a silent letter, inside the
-- word) and the number of characters they take (a repeated letter of one sound is one sound),
-- nil if it is a character from A-Z or not a letter
function ExtendedLetters.get(nextLetters)
    local letter = nextLetters:sub(1, 1)
    local code = letter:byte()
    if code == nil or code < 0x80 then
        return nil
    end
    local phonemes = Letters[letter]
    if phonemes == nil then
        if code >= 0xAC00 and code <= 0xD7A3 then
            phonemes = HangulPhonemes(code)
        elseif IsOtherLetter(code) then
            phonemes = FallbackPhonemes(code)
        else
            return nil
        end
    end
    local length = 1
    if #phonemes == 1 then
        while nextLetters:sub(length + 1, length + 1) == letter do
            length = length + 1
        end
    end
    return phonemes, length
end

-- punctuation of other languages, as the ASCII mark it stands for
local Punctuation = {}
for code, mark in pairs({
    [0x3000] = ' ', [0x3001] = ',', [0x3002] = '.', [0xFF61] = '.', [0xFF64] = ',', -- CJK
    [0xFF01] = '!', [0xFF0C] = ',', [0xFF0E] = '.', [0xFF1A] = ':', [0xFF1B] = ';', [0xFF1F] = '?', -- full-width
    [0x37E] = '?', -- Greek question mark
    [0x60C] = ',', [0x61B] = ';', [0x61F] = '?', -- Arabic
    [0x964] = '.', -- Devanagari danda
    [0x2026] = '.', -- ellipsis
    [0xA0] = ' ', -- no-break space
}) do
    Punctuation[string.char(code)] = mark
end

function ExtendedLetters.punctuation(letter)
    return Punctuation[letter]
end

-- sharp s: Java's toUpperCase makes it 'SS', one character longer, which would shift the
-- positions of the message the voice follows
function ExtendedLetters.upper(message)
    return message:gsub(string.char(0xDF), 's'):upper()
end

return ExtendedLetters
