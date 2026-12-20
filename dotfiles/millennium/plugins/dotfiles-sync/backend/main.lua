local millennium = require("millennium")

function get_caelestia_scheme()
    local home = os.getenv("HOME") or ""
    local state = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
    local file = io.open(state .. "/caelestia/scheme.json", "r")
    if not file then
        return "null"
    end
    local content = file:read("*a")
    file:close()
    return content or "null"
end

return {
    on_load = function()
        millennium.ready()
    end,
    on_unload = function() end,
    on_frontend_loaded = function() end,
}
