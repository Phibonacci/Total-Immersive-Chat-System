-- Volume of the sounds of TICS (the voices, the typing). They are plain sound files, which the
-- game plays outside of its sound banks: its "Sound Volume" option does not reach them, so it
-- is applied here. The voices also have their own volume in Options > Mods.
-- (PZAPI.ModOptions and MainOptions are files of the game, loaded before the files of every mod.)

require 'ISUI/ISVolumeControl'

local VoiceVolume = {}

local MAX = 10 -- like the volumes of the game: 0 to 10

local options = PZAPI.ModOptions:create('TICS', 'Total Immersive Chat System')
local voiceSlider = options:addSlider('voiceVolume', getText('UI_TICS_Options_voiceVolume'), 0, MAX, 1, MAX,
    getText('UI_TICS_Options_voiceVolume_tooltip', getText('UI_optionscreen_sound_volume')))

-- the game reads the saved values of the mod options only when its Options screen opens
PZAPI.ModOptions:load()

-- the game's "Sound Volume", 0 to 1
function VoiceVolume.sound()
    return getCore():getOptionSoundVolume() / 10
end

-- the voices: the game's sound volume and the volume of TICS, 0 to 1
function VoiceVolume.voice()
    local value = tonumber(voiceSlider:getValue()) or MAX
    if value > MAX then
        value = value / 10 -- saved by the first version, which went from 0 to 100
    end
    return VoiceVolume.sound() * math.max(0, math.min(value, MAX)) / MAX
end

-- The Mods page of the options draws every slider the same way (a bar and a number): the one
-- of TICS is shown as the volume blocks of the Sound page instead. The slider stays, hidden:
-- it holds the value the game saves, and the blocks follow and change it.
local function ShowAsVolumeControl(mainOptions)
    local slider = voiceSlider.element
    local row = slider and slider.parent
    if row == nil or mainOptions.mainPanel == nil then
        return
    end
    if slider:getCurrentValue() > MAX then
        slider:setCurrentValue(slider:getCurrentValue() / 10, true)
    end
    -- the width of the volumes of the Sound page
    local width = 45 * (getCore():getOptionFontSizeReal() + 1) + 60
    local control = ISVolumeControl:new(row:getX(), row:getY(), width, row:getHeight(), nil,
        function(_, _, volume)
            slider:setCurrentValue(volume) -- the options see the change (save, cancel)
        end)
    control:initialise()
    control.volume = slider:getCurrentValue()
    control.prerender = function(self)
        -- the value can also change from the game (cancel, defaults)
        if not self.dragging then
            self.volume = slider:getCurrentValue()
        end
        ISVolumeControl.prerender(self)
    end
    control.tooltip = voiceSlider.tooltip
    row:setVisible(false)
    mainOptions.mainPanel:addChild(control)
end

local AddModOptionsPanel = MainOptions.addModOptionsPanel
function MainOptions:addModOptionsPanel()
    AddModOptionsPanel(self)
    local ok, err = pcall(ShowAsVolumeControl, self)
    if not ok then
        print('TICS error: voice volume in the options: ' .. tostring(err))
    end
end

return VoiceVolume
