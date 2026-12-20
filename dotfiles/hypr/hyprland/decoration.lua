local vars = require("variables")

hl.config({
    decoration = {
        rounding       = vars.windowRounding,
        rounding_power = vars.windowRoundingPower,

        blur = {
            enabled           = vars.blurEnabled,
            xray              = vars.blurXray,
            special           = vars.blurSpecialWs,
            ignore_opacity    = true,
            new_optimizations = true,
            popups            = vars.blurPopups,
            input_methods     = vars.blurInputMethods,
            size              = vars.blurSize,
            passes            = vars.blurPasses,
            variant           = vars.blurVariant,

            ripple = {
                width    = vars.blurRippleWidth,
                radius   = vars.blurRippleRadius,
                duration = vars.blurRippleDuration,
            },
        },

        glow = {
            enabled = vars.glowEnabled,
            range   = vars.glowRange,
            color   = vars.activeWindowBorderColour,
        },

        shadow = {
            enabled      = vars.shadowEnabled,
            range        = vars.shadowRange,
            render_power = vars.shadowRenderPower,
            color        = vars.shadowColour,
        },

        wobble = {
            enabled   = vars.wobbleEnabled,
            mesh      = vars.wobbleMesh,
            stiffness = vars.wobbleStiffness,
        },
    },
})
