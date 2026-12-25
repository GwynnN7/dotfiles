local millennium = require("millennium")

local function get_settings_path()
    local home = os.getenv("HOME") or ""
    local data = os.getenv("XDG_DATA_HOME") or (home .. "/.local/share")
    return data .. "/millennium/plugins/dotfiles-sync/settings.json"
end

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

function get_settings()
    local file = io.open(get_settings_path(), "r")
    if not file then
        return "null"
    end
    local content = file:read("*a")
    file:close()
    return content or "null"
end

function save_settings(settings_json)
    if type(settings_json) ~= "string" or #settings_json == 0 then
        return "error: empty payload"
    end

    local path = get_settings_path()
    local tmp = path .. ".tmp"
    local file, err = io.open(tmp, "w")
    if not file then
        return "error: " .. tostring(err)
    end

    local ok, write_err = file:write(settings_json)
    file:close()
    if not ok then
        os.remove(tmp)
        return "error: " .. tostring(write_err)
    end

    local renamed, rename_err = os.rename(tmp, path)
    if not renamed then
        os.remove(tmp)
        local direct, direct_err = io.open(path, "w")
        if not direct then
            return "error: " .. tostring(rename_err or direct_err)
        end
        direct:write(settings_json)
        direct:close()
    end

    return "ok"
end

return {
    on_load = function()
        millennium.ready()
    end,
    on_unload = function() end,
    on_frontend_loaded = function() end,
    get_caelestia_scheme = get_caelestia_scheme,
    get_settings = get_settings,
    save_settings = save_settings,
}
