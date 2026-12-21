local home       = os.getenv("HOME")
local config_dir = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local json       = require("utils.json")

local function default_config()
    return {
        communication = {
            discord  = { enable = false, match = { { class = "equibop" } }, command = { "equibop" }, move = true },
            telegram = { enable = true, match = { { class = "org.telegram.desktop" } }, command = { "Telegram" }, move = true },
        },
        gaming = {
            steam = {
                enable  = true,
                match   = { { class = "steam", title = "Steam" } },
                command = { "steam" },
                move    = true,
            },
        },
        music = {
            spotify = {
                enable  = true,
                match   = { { class = "sone" } },
                command = { "sone" },
                move    = true,
            },
        },
        sysmon = {
            btop = {
                enable  = true,
                match   = { { class = "btop", title = "btop", workspace = { name = "special:sysmon" } } },
                command = { "foot", "-a", "btop", "-T", "btop", "fish", "-C", "exec btop" },
            },
        },
    }
end

local function merge(default_conf, user_conf)
    for category, apps in pairs(user_conf) do
        default_conf[category] = default_conf[category] or {}
        for app_name, options in pairs(apps) do
            default_conf[category][app_name] = default_conf[category][app_name] or {}
            for key, value in pairs(options) do
                default_conf[category][app_name][key] = value
            end
        end
    end
end

local function get_field(obj, key)
    local value = obj[key]
    if value == nil and type(key) == "string" then
        value = obj[(key:gsub("(%u)", "_%1")):lower()]
    end
    return value
end

local function deep_match(actual, expected)
    if type(expected) == "table" then
        if type(actual) ~= "table" and type(actual) ~= "userdata" then
            return false
        end
        for key, sub_expected in pairs(expected) do
            if not deep_match(get_field(actual, key), sub_expected) then
                return false
            end
        end
        return true
    else
        return actual and string.find(tostring(actual), tostring(expected), 1, true)
    end
end

local function get_clients(clients, app_config, target_special)
    local matched_clients = {}
    if app_config and app_config.match then
        for _, window in ipairs(clients) do
            for _, rule in ipairs(app_config.match) do
                local is_a_match = true
                for key, expected_value in pairs(rule) do
                    if not deep_match(get_field(window, key), expected_value) then
                        is_a_match = false
                        break
                    end
                end
                if is_a_match then
                    local client_workspace = window.workspace and window.workspace.name
                    table.insert(matched_clients, {
                        window = window,
                        is_in_place = (client_workspace == "special:" .. target_special),
                    })
                    break
                end
            end
        end
        return #matched_clients > 0, matched_clients
    end
    return false, matched_clients
end

local function shell_join(argv)
    local quoted = {}
    for i, arg in ipairs(argv) do
        quoted[i] = "'" .. tostring(arg):gsub("'", [['"'"']]) .. "'"
    end
    return table.concat(quoted, " ")
end

local function load_toggle_config()
    local config = default_config()

    local config_file = config_dir .. "/caelestia/config.json"
    local user_file = io.open(config_file, "r")
    if not user_file then
        config_file = config_dir .. "/caelestia/cli.json"
        user_file = io.open(config_file, "r")
    end
    if not user_file then
        return config
    end

    local content = user_file:read("*a")
    user_file:close()

    local recognized, conf_or_error = pcall(json.decode, content)
    if recognized and type(conf_or_error) == "table" then
        merge(config, conf_or_error.toggles or {})
    else
        local reason = recognized and "Expected a JSON object" or tostring(conf_or_error):gsub("^.-:%d+: ", "")
        hl.exec_cmd("command -v caelestia >/dev/null 2>&1 && caelestia shell ipc toaster error " ..
            shell_join({ "Failed to parse " .. config_file:match("[^/]+$"), reason }) .. " error")
    end

    return config
end

local function place_apps(apps, special_workspace)
    local target = "special:" .. special_workspace
    local clients = hl.get_windows() or {}

    for _, app in pairs(apps) do
        if app.enable then
            local is_running, target_clients = get_clients(clients, app, special_workspace)

            if not is_running then
                if app.command then
                    hl.dispatch(hl.dsp.exec_cmd(shell_join(app.command), { workspace = target }))
                end
            elseif app.move then
                for _, target_client in ipairs(target_clients) do
                    if not target_client.is_in_place then
                        hl.dispatch(hl.dsp.window.move({
                            window = target_client.window,
                            workspace = target,
                            follow = false,
                        }))
                    end
                end
            end
        end
    end
end

local function toggle(special_workspace)
    return function()
        local active_workspace = hl.get_active_special_workspace()

        -- Generic special workspace toggle: switch directly to "special" from any other
        -- special workspace, or close it if already active.
        if special_workspace == "specialws" then
            if active_workspace and active_workspace.name == "special:special" then
                return hl.dispatch(hl.dsp.workspace.toggle_special("special"))
            end
            return hl.dispatch(hl.dsp.focus({ workspace = "special:special" }))
        end

        -- Bind same-key workspaces together
        if active_workspace and active_workspace.name == "special:music" and special_workspace == "communication" then
            return hl.dispatch(hl.dsp.workspace.toggle_special("music"))
        end

        local on_correct_ws = active_workspace and active_workspace.name == "special:" .. special_workspace

        -- Hide workspace immediately if already active (avoid relaunching closed apps)
        if on_correct_ws then
            return hl.dispatch(hl.dsp.workspace.toggle_special(special_workspace))
        end

        -- Focus workspace before placing apps
        hl.dispatch(hl.dsp.focus({ workspace = "special:" .. special_workspace }))

        local apps = load_toggle_config()[special_workspace]
        if apps then
            place_apps(apps, special_workspace)
        end
    end
end

return {
    toggle = toggle,
}
