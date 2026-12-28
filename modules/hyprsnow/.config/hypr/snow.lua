-- snow.lua — optional winter snow overlay (hyprsnow).
-- snow.sh owns the seasonal gate and the control-center state: it starts
-- hyprsnow at login only when enabled and the current month is in the snow
-- months (default December, January and February). Toggle it from the
-- control center Features page or with `snow.sh toggle`.
hl.on("hyprland.start", function()
    hl.exec_cmd("snow.sh autostart")
end)
