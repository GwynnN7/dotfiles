local vars = require("variables")
local smw  = require("utils.workspaces")

hl.config({
    input = {
        kb_layout          = "it",
        kb_variant         = "us",
        kb_options         = "lv3:ralt_switch,fkeys:basic_13-24",
        numlock_by_default = false,
        repeat_delay       = 250,
        repeat_rate        = 35,
        focus_on_close     = 1,

        touchpad = {
            natural_scroll       = true,
            disable_while_typing = vars.touchpadDisableTyping,
            scroll_factor        = vars.touchpadScrollFactor,
        },
    },

    binds = {
        scroll_event_delay               = 0,
        hide_special_on_workspace_change = true,
    },

    cursor = {
        hotspot_padding = 1,
    },

    gestures = {
        workspace_swipe_distance                 = 500,
        workspace_swipe_cancel_ratio             = 0.15,
        workspace_swipe_min_speed_to_force       = 4,
        workspace_swipe_direction_lock           = true,
        workspace_swipe_direction_lock_threshold = 10,
        workspace_swipe_create_new               = true,
    },
})

-- Touchpad gestures
hl.gesture({ fingers = vars.gestureFingers, direction = "up", action = smw.focus_workspace("+1") })
hl.gesture({ fingers = vars.gestureFingers, direction = "down", action = smw.focus_workspace("-1") })
hl.gesture({ fingers = vars.gestureFingers, direction = "left", action = function() hl.dispatch(hl.dsp.layout("focus r")) end })
hl.gesture({ fingers = vars.gestureFingers, direction = "right", action = function() hl.dispatch(hl.dsp.layout("focus l")) end })

hl.gesture({ fingers = vars.gestureFingersMore, direction = "up", action = "fullscreen" })
hl.gesture({ fingers = vars.gestureFingersMore, direction = "down", action = "fullscreen", mode = "maximize" })
