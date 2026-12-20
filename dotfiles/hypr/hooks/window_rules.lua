local win_utils = require("utils.windows")

-- Track applied resizer rule per window so subsequent title updates don't snap
-- user-moved or resized windows back to center.
local applied_resizer = {}
local last_tags = {}

local function match_str(pattern, field, exact)
    return function(w)
        return w[field] and string.find(w[field], pattern, 1, exact)
    end
end

local function match_title(pattern, exact) return match_str(pattern, "title", exact) end
local function match_class(pattern, exact) return match_str(pattern, "class", exact) end

local function match_tag(tag)
    return function(w)
        for _, t in ipairs(w.tags) do
            if t == tag or t == tag .. "*" then
                return true
            end
        end
        return false
    end
end

local function apply_resizer_rules(win)
    if not win or not win.stable_id then return end

    local function apply_once(rule_key, predicate, x_percent, y_percent, actions)
        if applied_resizer[win.stable_id] == rule_key then
            return
        end
        if predicate(win) then
            applied_resizer[win.stable_id] = rule_key
            win_utils.resizer(win, function() return true end, x_percent, y_percent, actions)
        end
    end

    local float_center = {
        hl.dsp.window.float({ action = "on", window = win }),
        hl.dsp.window.center({ window = win }),
    }
    local pip_actions = win_utils.move_actions(win) or {}

    -- Bitwarden
    apply_once("bitwarden_native", match_class("Bitwarden", true), 20, 54, float_center)
    apply_once("bitwarden_ff", match_title("^Extension: %(Bitwarden Password Manager%) %- Bitwarden", false), 20, 54, float_center)
    apply_once("bitwarden_chr", match_class("nngceckbapebfimnlniiiahkandclblb", true), 20, 54, float_center)

    -- Picture in picture
    apply_once("pip", match_title("^Picture[- ]in[- ][Pp]icture$", false), 0, 0, pip_actions)

    -- Tags, because window rules are unreliable for dynamic tag changes
    apply_once("float_60_70", match_tag("float_60_70"), 60, 70, float_center)
    apply_once("float_70_80", match_tag("float_70_80"), 70, 80, float_center)
    apply_once("float_50_60", match_tag("float_50_60"), 50, 60, float_center)
end

local function tag_key(tags)
    local copy = {}
    for _, tag in ipairs(tags) do
        copy[#copy + 1] = tag:gsub("%*$", "")
    end
    table.sort(copy)
    return table.concat(copy, "\0")
end

hl.on("window.open", apply_resizer_rules)
hl.on("window.class", apply_resizer_rules)
hl.on("window.title", apply_resizer_rules)

hl.on("window.update_rules", function(win)
    local id = win.stable_id
    local key = tag_key(win.tags)
    if last_tags[id] == key then
        return
    end
    last_tags[id] = key
    apply_resizer_rules(win)
end)

-- Keep Steam notification toasts on the active regular workspace if they ever spawn inside a special workspace
hl.on("window.open", function(win)
    if win == nil then return end

    if win.class == "steam" and win.title and win.title:match("^notificationtoasts_") then
        if win.workspace and win.workspace.special then
            local mon = hl.get_active_monitor()
            local active_ws = mon and mon.active_workspace
            if active_ws then
                hl.dispatch(hl.dsp.window.move({ window = win, workspace = active_ws, follow = false }))
            end
        end
        return
    end

    if win.class ~= "steam" then
        hl.dispatch(hl.dsp.focus({ window = win }))
    end
end)

hl.on("window.close", function(win)
    if win ~= nil and win.class ~= "steam" then
        last_tags[win.stable_id] = nil
        applied_resizer[win.stable_id] = nil
    end
end)
