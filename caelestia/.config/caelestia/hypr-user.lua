hl.on("hyprland.start", function()
    hl.exec_cmd("thunar --daemon")
    hl.exec_cmd("blueman-applet")
end)
