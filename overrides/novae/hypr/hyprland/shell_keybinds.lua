local vars = require("variables")
local kb   = require("utils.keybinds")

local bind  = kb.bind
local flags = kb.flags

-- Launcher
local launcher_default = kb.normalise("SUPER + SUPER_L")
bind(
    vars.kbLauncher,
    hl.dsp.global("caelestia:launcher"),
    function(key)
        return kb.normalise(key) == launcher_default and flags.release or nil
    end
)

-- Shell panels & lock
bind(vars.kbSession, hl.dsp.global("caelestia:session"))
bind(vars.kbShowSidebar, hl.dsp.global("caelestia:sidebar"))
bind(vars.kbClearNotifs, hl.dsp.global("caelestia:clearNotifs"), flags.locked)
bind(vars.kbShowPanels, hl.dsp.global("caelestia:showall"))
bind(vars.kbLock, hl.dsp.global("caelestia:lock"))

-- Overview
if hl.plugin.scrolloverview ~= nil then
    bind(vars.kbOverview, function() hl.plugin.scrolloverview.overview("toggle") end)
else
    bind(vars.kbOverview, hl.dsp.global("caelestia:overview"))
end

-- Utilities
bind(vars.kbScreenshot, hl.dsp.exec_cmd("caelestia screenshot screen -c"), flags.locked)
bind(vars.kbScreenshotFreeze, hl.dsp.global("caelestia:screenshotFreeze"))
bind(vars.kbScreenshotRegion, hl.dsp.global("caelestia:screenshot"))
bind(vars.kbRecord, hl.dsp.exec_cmd("caelestia record toggle screen"))
bind(vars.kbRecordSound, hl.dsp.exec_cmd("caelestia record toggle screen -s"))
bind(vars.kbRecordRegion, hl.dsp.exec_cmd("caelestia record toggle region"))
bind(vars.kbColorPicker, hl.dsp.exec_cmd("hyprpicker -a"))

-- Utils
bind(vars.kbClipboard, hl.dsp.global("caelestia:clipboard"))
bind(vars.kbEmoji, hl.dsp.global("caelestia:emoji"))
bind(vars.kbUtils, hl.dsp.global("caelestia:utilities"))
bind(vars.kbScrollLeft, hl.dsp.global("caelestia:notifPopoutOpenOrNextTab"))
bind(vars.kbScrollRight, hl.dsp.global("caelestia:notifPopoutClose"))
bind(vars.kbWallpaper, hl.dsp.exec_cmd("caelestia wallpaper random"))

-- Brightness
bind("XF86MonBrightnessUp", hl.dsp.global("caelestia:brightnessUp"), flags.locked)
bind("XF86MonBrightnessDown", hl.dsp.global("caelestia:brightnessDown"), flags.locked)

-- Media
bind({ "XF86AudioPlay", "XF86AudioPause" }, hl.dsp.global("caelestia:mediaToggle"), flags.locked)
bind("XF86AudioNext", hl.dsp.global("caelestia:mediaNext"), flags.locked)
bind("XF86AudioPrev", hl.dsp.global("caelestia:mediaPrev"), flags.locked)
bind("XF86AudioStop", hl.dsp.global("caelestia:mediaStop"), flags.locked)
bind("SUPER + Page_Up", hl.dsp.global("caelestia:mediaVolumeUp"), flags.locked_repeating)
bind("SUPER + Page_Down", hl.dsp.global("caelestia:mediaVolumeDown"), flags.locked_repeating)

-- Volume
bind("XF86AudioMute", hl.dsp.global("caelestia:volumeMute"), flags.locked)
bind({ "XF86AudioMicMute", "F13" }, hl.dsp.global("caelestia:micMute"), flags.locked)
bind("XF86AudioRaiseVolume", hl.dsp.global("caelestia:volumeUp"), flags.locked_repeating)
bind("XF86AudioLowerVolume", hl.dsp.global("caelestia:volumeDown"), flags.locked_repeating)
