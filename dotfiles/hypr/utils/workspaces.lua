-- Prefer the optional split-monitor plugin; keep native bindings usable without it.
local special_ws = require("utils.special_ws")

local ok, backend = pcall(require, "plugins.split-monitor-workspaces")
if not ok then
    backend = {
        setup = function() end,
        get_amount_of_workspaces = function() return 8 end,
        workspace = function(id) return hl.dsp.focus({ workspace = id }) end,
        move_to_workspace = function(id) return hl.dsp.window.move({ workspace = id }) end,
        move_to_workspace_silent = function(id)
            return hl.dsp.window.move({ workspace = id, follow = false })
        end,
    }
end

local function focus_workspace(direction)
    return function()
        local active_ws = hl.get_active_special_workspace()
        if active_ws and active_ws.name then
            local name_only = active_ws.name:match("^special:(.*)") or active_ws.name
            return special_ws.toggle(name_only)()
        end
        return hl.dispatch(backend.workspace(direction))
    end
end

local function swap_monitor_windows()
    local monitors = hl.get_monitors()
    if #monitors < 2 then return end

    local ws1 = monitors[1].active_workspace
    local ws2 = monitors[2].active_workspace
    if not ws1 or not ws2 then return end

    local windows1 = hl.get_windows({ workspace = ws1 })
    local windows2 = hl.get_windows({ workspace = ws2 })

    for _, w in ipairs(windows1) do
        hl.dispatch(hl.dsp.window.move({ window = w, workspace = ws2, follow = false }))
    end
    for _, w in ipairs(windows2) do
        hl.dispatch(hl.dsp.window.move({ window = w, workspace = ws1, follow = false }))
    end
end

return {
    setup                    = backend.setup,
    get_amount_of_workspaces = backend.get_amount_of_workspaces,
    workspace                = backend.workspace,
    move_to_workspace        = backend.move_to_workspace,
    move_to_workspace_silent = backend.move_to_workspace_silent,
    focus_workspace          = focus_workspace,
    swap_monitor_windows     = swap_monitor_windows,
}
