local vars = require("variables")

local PREFERRED_PLAYERS = { "sone", "tidal-hifi", "zen-bin", "spotify", "celluloid", "mpv", "vlc" }

local function volume(direction)
    return function()
        hl.exec_cmd("[ -f /usr/share/sounds/freedesktop/stereo/audio-volume-change.oga ] && pw-play /usr/share/sounds/freedesktop/stereo/audio-volume-change.oga")

        local sinks = {}
        local current_id, current_name, current_vol

        local handle = io.popen("pactl list sink-inputs")
        if handle then
            for line in handle:lines() do
                local id = line:match("^Sink Input #(%d+)")
                if id then
                    if current_id then
                        table.insert(sinks, { id = current_id, name = current_name or "Unknown", vol = current_vol or 0 })
                    end
                    current_id = id
                    current_name = nil
                    current_vol = nil
                elseif current_id then
                    local v = line:match("Volume:.-(%d+)%%")
                    if v and not current_vol then
                        current_vol = tonumber(v)
                    end

                    local bin = line:match('application%.process%.binary = "(.-)"')
                    if bin then
                        current_name = bin
                    elseif not current_name then
                        local app = line:match('application%.name = "(.-)"')
                        if app then current_name = app end
                    end
                end
            end
            if current_id then
                table.insert(sinks, { id = current_id, name = current_name or "Unknown", vol = current_vol or 0 })
            end
            handle:close()
        end

        local target_id, target_name, target_vol
        for _, player in ipairs(PREFERRED_PLAYERS) do
            for _, sink in ipairs(sinks) do
                if sink.name:lower():find(player:lower(), 1, true) then
                    target_id = sink.id
                    target_name = sink.name
                    target_vol = sink.vol
                    break
                end
            end
            if target_id then break end
        end

        if target_id then
            local new_vol = direction == "+"
                and math.min(150, target_vol + 5)
                or math.max(0, target_vol - 5)

            local display_name = target_name:gsub("^%l", string.upper)

            hl.exec_cmd(string.format("pactl set-sink-input-volume %s %d%%", target_id, new_vol))
            hl.exec_cmd(string.format(
                'command -v caelestia >/dev/null 2>&1 && caelestia shell ipc toaster info "Media Player" "%s Volume %d%%" music_note',
                display_name, new_vol
            ))
        else
            if direction == "+" then
                hl.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume -l " .. (vars.volumeMax / 100) .. " @DEFAULT_AUDIO_SINK@ " .. vars.volumeStep .. "%+")
            else
                hl.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; wpctl set-volume @DEFAULT_AUDIO_SINK@ " .. vars.volumeStep .. "%-")
            end
        end
    end
end

return {
    volume = volume,
}
