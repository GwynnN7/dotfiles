hl.on("hyprland.start", function()
    hl.exec_cmd("kdeconnectd")
    hl.exec_cmd("kdeconnect-indicator")

    hl.exec_cmd("systemctl --user start hyprsunset.service")
end)