local home   = os.getenv("HOME")
local config = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local hypr   = config .. "/hypr"
package.path = hypr .. "/?.lua;" .. hypr .. "/?/init.lua;" .. config .. "/caelestia/?.lua;" .. package.path

-- Load a colour scheme file, or nil if it is missing, empty or broken
local function load_scheme(file)
    local chunk = loadfile(file)
    if not chunk then return nil end

    local ok, scheme = pcall(chunk)
    return ok and type(scheme) == "table" and scheme or nil
end

-- Copy src to dst, replacing whatever is there
local function copy(src, dst)
    local input = io.open(src, "r")
    if not input then return end

    local out = io.open(dst, "w")
    if out then
        out:write(input:read("*a"))
        out:close()
    end
    input:close()
end

-- Ensure active color scheme exists and is valid, restoring/backfilling defaults if broken
local current_scheme = hypr .. "/scheme/current.lua"
local default_scheme = load_scheme(hypr .. "/scheme/default.lua") or {}
if not load_scheme(current_scheme) then
    copy(hypr .. "/scheme/default.lua", current_scheme)
end

if load_scheme(current_scheme) then
    -- Required rather than reused, so Hyprland reloads when the file changes
    local scheme = require("scheme.current")
    for name, colour in pairs(default_scheme) do
        if scheme[name] == nil then scheme[name] = colour end
    end
else
    -- The file can't be written
    package.loaded["scheme.current"] = default_scheme
end

-- Hardware & environment
require("hyprland.monitors")
require("hyprland.env")

-- Core WM, plugins, and input
require("hyprland.general")
require("hyprland.plugins")
require("hyprland.input")

-- Look & feel
require("hyprland.decoration")
require("hyprland.animations")
require("hyprland.rules")

-- Bindings & startup
require("hyprland.keybinds")
require("hyprland.execs")

-- Event-driven hooks
require("hooks.window_rules")
