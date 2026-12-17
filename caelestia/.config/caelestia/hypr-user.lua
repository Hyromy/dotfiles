hl.on("hyprland.start", function()
    hl.exec_cmd("sleep 2 && xrandr --output DP-4 --primary")
end)

hl.window_rule({
    name = "silent-hill-f",
    match = { class = "^steam_app_2947440$" },
    monitor = "DP-1",
})
