-- Programas usados nos atalhos e no autostart
return {
	terminal = "ghostty",
	fileManager = "ghostty -e yazi",
	menu = "quickshell -c shell ipc call lancador toggle", -- quickshell/shell/Lancador.qml (antes: rofi -show drun)
	browser = "firefox",
	chrome = "google-chrome-stable",
	qscripts = "~/.config/quickshell/shell/scripts", -- brilho, celular, rede...
	qs = "quickshell -c shell", -- quickshell/shell: OSD, energia e notificações
}
