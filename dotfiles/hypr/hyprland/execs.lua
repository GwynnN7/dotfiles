local vars = require("variables")

hl.on("hyprland.start", function()
    -- Keyring and auth
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")

    -- Clipboard history
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")

    -- Auto delete trash 30 days old
    hl.exec_cmd("trash-empty 30")

    -- Removable media automount / notifications
    hl.exec_cmd("udiskie")

    -- Cursors
    hl.exec_cmd("hyprctl setcursor " .. vars.cursorTheme .. " " .. vars.cursorSize)
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme " .. vars.cursorTheme)
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-size " .. vars.cursorSize)

    -- Forward bluetooth media commands to MPRIS
    hl.exec_cmd("mpris-proxy")

    -- Hyprland services
    hl.exec_cmd("systemctl --user start hypridle.service")
    hl.exec_cmd("systemctl --user start hyprsunset.service")
    hl.exec_cmd("systemctl --user start hyprland-focused-booster.service")

    -- Plugins & desktop shell
    hl.exec_cmd("hyprpm reload")
    hl.exec_cmd("systemctl --user --quiet cat desktop-shell.service >/dev/null 2>&1 && systemctl --user start desktop-shell.service")

    -- Optional desktop integrations
    hl.exec_cmd("systemctl --user --quiet cat openrgb.service >/dev/null 2>&1 && systemctl --user start openrgb.service")
    hl.exec_cmd("command -v cortana >/dev/null 2>&1 && cortana idle off")
end)

require("hyprland.shell_execs")
