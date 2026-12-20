local function resize_by_screen(x, y)
    local screen = hl.get_active_monitor()
    if screen and type(screen.width) == "number" and type(screen.height) == "number" then
        local scale = (type(screen.scale) == "number" and screen.scale > 0) and screen.scale or 1
        local logical_w = screen.width / scale
        local logical_h = screen.height / scale
        if not (x == 0 and y == 0) then
            local w = (x and x > 0) and math.floor(logical_w * x / 100) or math.floor(logical_w)
            local h = (y and y > 0) and math.floor(logical_h * y / 100) or math.floor(logical_h)
            return { x = w, y = h, relative = false }
        end
    end
end

local function resize_active_window(x, y)
    return function()
        local win = hl.get_active_window()
        if win and win.size then
            local w = (win.size.x * (x / 100)) or 800
            local h = (win.size.y * (y / 100)) or 600
            hl.dispatch(hl.dsp.window.resize({ x = w, y = h, relative = true }))
        else
            hl.dispatch(hl.dsp.no_op())
        end
    end
end

local function resizer(window, predicate, x_percent, y_percent, actions)
    if window and predicate(window) then
        local disp = (type(actions) == "table") and actions or { actions }
        for _, action in ipairs(disp) do
            hl.dispatch(action)
        end

        -- Target the matched window explicitly so resize acts on it rather than focus.
        local sz = resize_by_screen(x_percent, y_percent)
        if sz then
            sz.window = window
            hl.dispatch(hl.dsp.window.resize(sz))
        end
    end
end

local function move_actions(win)
    local screen = hl.get_active_monitor()

    if screen and screen.width and screen.height and win and win.size and win.size.x > 0 and win.size.y > 0 then
        local scale = (type(screen.scale) == "number" and screen.scale > 0) and screen.scale or 1
        local monitor_height = screen.height / scale
        local monitor_width  = screen.width / scale

        local scale_factor   = (monitor_height / 4) / win.size.y
        local target_width   = win.size.x * scale_factor
        local target_height  = win.size.y * scale_factor

        local x_resize       = math.floor(math.max(200, target_width))
        local y_resize       = math.floor(math.max(150, target_height))
        local offset         = math.min(monitor_width, monitor_height) * 0.03

        local move_x         = math.floor(screen.x + monitor_width - x_resize - offset)
        local move_y         = math.floor(screen.y + monitor_height - y_resize - offset)

        return {
            hl.dsp.window.resize({ x = x_resize, y = y_resize, relative = false, window = win }),
            hl.dsp.window.move({ x = move_x, y = move_y, relative = false, window = win }),
            hl.dsp.window.set_prop({ prop = "keep_aspect_ratio", value = "true", window = win }),
        }
    end
end

return {
    resize_by_screen     = resize_by_screen,
    resize_active_window = resize_active_window,
    resizer              = resizer,
    move_actions         = move_actions,
}
