local vars       = require("variables")
local kb         = require("utils.keybinds")
local win_utils  = require("utils.windows")
local special_ws = require("utils.special_ws")
local media      = require("utils.media")
local smw        = require("utils.workspaces")

local bind    = kb.bind
local combine = kb.combine
local flags   = kb.flags
local rep_kbd = kb.repeating_unless_mouse

-- Kill / restart desktop shell
bind(vars.kbKillRestart, hl.dsp.exec_cmd("systemctl --user stop desktop-shell"))
bind(vars.kbKillRestart, hl.dsp.exec_cmd("systemctl --user restart desktop-shell"), flags.hold)

-- Monitor navigation
bind(combine(vars.kbFocus, "TAB"), hl.dsp.focus({ monitor = "+1" }))
bind(combine(vars.kbMove, "TAB"), hl.dsp.window.move({ monitor = "+1" }))
bind(combine(vars.kbFocus, "CTRL + TAB"), smw.swap_monitor_windows)

-- Numbered workspaces
for i = 1, smw.get_amount_of_workspaces() do
    local key = tostring(i)
    bind(combine(vars.kbFocus, key), smw.workspace(i), rep_kbd)
    bind(combine(vars.kbMove, key), smw.move_to_workspace(i), rep_kbd)
end

-- Relative workspace switching & vertical window moves
for _, key in ipairs({ "mouse_up", "up", "W" }) do
    bind(combine(vars.kbFocus, key), smw.focus_workspace("-1"), rep_kbd)
    bind(combine(vars.kbMove, key), smw.move_to_workspace("-1"), rep_kbd)
    bind(combine(vars.kbMoveWin, key), hl.dsp.window.move({ direction = "up" }), rep_kbd)
end

for _, key in ipairs({ "mouse_down", "down", "S" }) do
    bind(combine(vars.kbFocus, key), smw.focus_workspace("+1"), rep_kbd)
    bind(combine(vars.kbMove, key), smw.move_to_workspace("+1"), rep_kbd)
    bind(combine(vars.kbMoveWin, key), hl.dsp.window.move({ direction = "down" }), rep_kbd)
end

-- Directional focus & scrolling columns (Arrow keys + WASD)
for _, key in ipairs({ "left", "right", "up", "down" }) do
    bind(combine(vars.kbFocusWin, key), hl.dsp.focus({ direction = key }), rep_kbd)
    if key == "left" or key == "right" then
        local abbr = key == "left" and "l" or "r"
        local dir  = key == "left" and "prev" or "next"
        bind(combine(vars.kbFocus, key), hl.dsp.layout("focus " .. abbr), rep_kbd)
        bind(combine(vars.kbMove, key), hl.dsp.layout("swapcol " .. abbr), rep_kbd)
        bind(combine(vars.kbMoveWin, key), hl.dsp.layout("consume_or_expel " .. dir), rep_kbd)
    end
end

for _, key in ipairs({ "W", "A", "S", "D" }) do
    local direction = key == "W" and "up" or key == "S" and "down" or key == "A" and "left" or "right"
    bind(combine(vars.kbFocusWin, key), hl.dsp.focus({ direction = direction }), rep_kbd)

    if key == "A" or key == "D" then
        local abbr = key == "A" and "l" or "r"
        local dir  = key == "A" and "prev" or "next"
        bind(combine(vars.kbFocus, key), hl.dsp.layout("focus " .. abbr), rep_kbd)
        bind(combine(vars.kbMove, key), hl.dsp.layout("swapcol " .. abbr), rep_kbd)
        bind(combine(vars.kbMoveWin, key), hl.dsp.layout("consume_or_expel " .. dir), rep_kbd)
    end
end

bind(vars.kbAltTab, hl.dsp.focus({ direction = "right" }), rep_kbd)

-- Special workspaces
bind(vars.kbScratchpad, special_ws.toggle("specialws"))
bind(combine("SHIFT", vars.kbScratchpad), smw.move_to_workspace_silent("special:special"))
bind(vars.kbSystemMonitorWs, special_ws.toggle("sysmon"))
bind(vars.kbSpecialWs, special_ws.toggle("music"), flags.hold)
bind(vars.kbSpecialWs, special_ws.toggle("communication"))
bind(vars.kbGamingWs, special_ws.toggle("gaming"))
bind(combine("SHIFT", vars.kbCloseWindow), smw.move_to_workspace("e+0"))

-- Resize & mouse drag
bind(vars.kbResizeColShrink, hl.dsp.layout("colresize -0.15"))
bind(vars.kbResizeColGrow, hl.dsp.layout("colresize +0.15"))
bind(vars.kbResizeColShrinkConf, hl.dsp.layout("colresize -conf"))
bind(vars.kbResizeColGrowConf, hl.dsp.layout("colresize +conf"))
bind(vars.kbResizeWinShrink, win_utils.resize_active_window(-5, 0), rep_kbd)
bind(vars.kbResizeWinGrow, win_utils.resize_active_window(5, 0), rep_kbd)
bind("SUPER + mouse:272", hl.dsp.window.drag(), flags.mouse)
bind("SUPER + mouse:273", hl.dsp.window.resize(), flags.mouse)

-- Window utilities
bind(vars.kbPinWindow, hl.dsp.window.pin())
bind(vars.kbFullscreen, hl.dsp.window.fullscreen({ mode = "fullscreen" }))
bind(vars.kbBorderless, hl.dsp.window.fullscreen({ mode = "maximized" }))
bind(vars.kbCloseWindow, hl.dsp.window.close())

-- Press: toggle floating/tiled (unpins first if pinned/PiP)
bind(vars.kbFloating, function()
    local win = hl.get_active_window()
    if not win then return end

    if win.floating then
        if win.pinned then
            hl.dispatch(hl.dsp.window.pin({ action = "off", window = win }))
            hl.dispatch(hl.dsp.window.set_prop({ prop = "keep_aspect_ratio", value = "false", window = win }))
        end
        hl.dispatch(hl.dsp.window.float({ action = "off", window = win }))
    else
        hl.dispatch(hl.dsp.window.float({ action = "on", window = win }))
    end
end)

-- Hold: tiled/floating -> PiP (float + resize/move corner + pin); PiP -> tile
bind(vars.kbFloating, function()
    local win = hl.get_active_window()
    if not win then return end

    if win.floating and win.pinned then
        hl.dispatch(hl.dsp.window.pin({ action = "off", window = win }))
        hl.dispatch(hl.dsp.window.set_prop({ prop = "keep_aspect_ratio", value = "false", window = win }))
        hl.dispatch(hl.dsp.window.float({ action = "off", window = win }))
    else
        if not win.floating then
            hl.dispatch(hl.dsp.window.float({ action = "on", window = win }))
        end
        local pip = win_utils.move_actions(win) or {}
        table.insert(pip, hl.dsp.window.pin({ action = "on", window = win }))
        for _, action in ipairs(pip) do
            hl.dispatch(action)
        end
    end
end, flags.hold)

bind(vars.kbCenter, function()
    local win = hl.get_active_window()
    if not win then return end

    if win.floating then
        hl.dispatch(hl.dsp.window.resize(win_utils.resize_by_screen(55, 70)))
        hl.dispatch(hl.dsp.window.center())
    else
        hl.dispatch(hl.dsp.layout("fit expand"))
    end
end)

bind(vars.kbCenter, function()
    local win = hl.get_active_window()
    if not win or win.floating then return end

    hl.config({
        scrolling = {
            focus_fit_method = (hl.get_config("scrolling.focus_fit_method") == 0) and 1 or 0,
        },
    })
end, flags.hold)

-- Applications
bind(vars.kbTerminal, hl.dsp.exec_cmd(vars.launchWrapper .. vars.terminal))
bind(vars.kbBrowser, hl.dsp.exec_cmd(vars.launchWrapper .. vars.browser))
bind(vars.kbFileExplorer, hl.dsp.exec_cmd(vars.launchWrapper .. vars.fileExplorer))
bind(vars.kbYazi, hl.dsp.exec_cmd(vars.launchWrapper .. vars.terminal .. ' fish -C "y"'))
bind(vars.kbAudioSettings, hl.dsp.exec_cmd(vars.launchWrapper .. vars.audioSettings))

-- Media & volume
bind("SUPER + Page_Up", media.volume("+"), flags.locked_repeating)
bind("SUPER + Page_Down", media.volume("-"), flags.locked_repeating)

bind({ "XF86AudioMicMute", "F13" }, hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), flags.locked)
bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), flags.locked)
bind(
    "XF86AudioRaiseVolume",
    hl.dsp.exec_cmd(
        "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume -l " ..
        (vars.volumeMax / 100) .. " @DEFAULT_AUDIO_SINK@ " .. vars.volumeStep .. "%+"
    ),
    flags.locked_repeating
)
bind(
    "XF86AudioLowerVolume",
    hl.dsp.exec_cmd(
        "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume @DEFAULT_AUDIO_SINK@ " .. vars.volumeStep .. "%-"
    ),
    flags.locked_repeating
)

-- Cortana API
bind("SUPER + F1", hl.dsp.exec_cmd("cortana api devices/lamp -act on | cortana notify"), flags.locked)
bind("SUPER + F2", hl.dsp.exec_cmd("cortana api devices/lamp -act off | cortana notify"), flags.locked)
bind("SUPER + F5", hl.dsp.exec_cmd("cortana api automation -act off | cortana notify"), flags.locked)
bind("SUPER + F6", hl.dsp.exec_cmd("cortana api automation -act on | cortana notify"), flags.locked)

-- Passthrough submap
bind(vars.kbSubmap, hl.dsp.submap("passthru"))
hl.define_submap("passthru", function()
    bind(vars.kbFullscreen, hl.dsp.window.fullscreen({ mode = "fullscreen" }))
    bind(vars.kbTerminal, hl.dsp.exec_cmd(vars.launchWrapper .. vars.terminal))
    bind(vars.kbSubmap, hl.dsp.submap("reset"))
end)

require("hyprland.shell_keybinds")
