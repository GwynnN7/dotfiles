hl.on("hyprland.start", function()
    hl.exec_cmd("easyeffects --service-mode")
    hl.exec_cmd("sleep 5 && caelestia-rgb-sync apply")
end)