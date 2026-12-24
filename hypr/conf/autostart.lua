-- See https://wiki.hypr.land/Configuring/Basics/Autostart/
local p = require("conf.programs")

hl.on("hyprland.start", function()
	hl.exec_cmd("awww-daemon")
	-- Só o X nas barras de título (Firefox e GTK); o GNOME volta ao padrão em autostart/gnome-window-buttons.desktop
	hl.exec_cmd("gsettings set org.gnome.desktop.wm.preferences button-layout 'appmenu:close'")
	hl.exec_cmd("hypridle") -- bloqueia/desliga a tela parada, só no ambiente home (hypr/hypridle.conf)
	hl.exec_cmd(p.qs) -- aviso de volume/brilho, menu de energia e notificações (quickshell/shell)
	hl.exec_cmd(p.ebar .. "/launch_bar --start") -- --start: não faz toggle, tenta de novo e loga em ~/.cache/eww/autostart.log
	hl.exec_cmd("sleep 1 && ~/.config/hypr/scripts/wallpaper autostart") -- religa a troca automática, se estava ligada
	--   hl.exec_cmd("nm-applet")
end)
