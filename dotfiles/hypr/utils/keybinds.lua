local flags = {
    locked           = { locked = true },
    hold             = { long_press = true },
    mouse            = { mouse = true },
    release          = { release = true },
    repeating        = { repeating = true },
    locked_repeating = { locked = true, repeating = true },
}

local function normalise(key)
    return key:gsub("%s+", ""):lower()
end

local function valid(key)
    return type(key) == "string" and key:match("%S") ~= nil
end

local function flatten(keybinds, keys)
    keys = keys or {}

    if type(keybinds) == "table" then
        for _, keybind in pairs(keybinds) do
            flatten(keybind, keys)
        end
    elseif valid(keybinds) then
        keys[#keys + 1] = keybinds
    end

    return keys
end

local function repeating_unless_mouse(key)
    return not normalise(key):find("mouse", 1, true) and flags.repeating or nil
end

local function bind(keybinds, action, opts)
    local get_opts = type(opts) == "function" and opts or function()
        return opts
    end

    for _, key in ipairs(flatten(keybinds)) do
        hl.bind(key, action, get_opts(key))
    end
end

local function combine(base, suffix)
    return valid(base) and base .. " + " .. suffix or nil
end

return {
    flags                  = flags,
    normalise              = normalise,
    repeating_unless_mouse = repeating_unless_mouse,
    bind                   = bind,
    combine                = combine,
}
