-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Environment-variables/

-- Cursor rosa (catppuccin mocha pink, em ~/.local/share/icons) combinando com o tema sakura
hl.env("XCURSOR_THEME", "catppuccin-mocha-pink-cursors")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_THEME", "catppuccin-mocha-pink-cursors")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("GTK_IM_MODULE", "simple")

-- home ou work (ver ~/.config/ambiente/ambiente); o mesmo $AMBIENTE do zsh.
-- require("conf.ambiente") devolve "home" ou "work".
-- Entre parênteses de propósito: na primeira vez que carrega o módulo, o require
-- do Lua devolve também o caminho do arquivo, que iria como 3º argumento do
-- hl.env (o "dbus", que precisa ser true/false) e dava erro no Hyprland.
hl.env("AMBIENTE", (require("conf.ambiente")))

-- Permissões (mudanças aqui exigem reiniciar o Hyprland)
-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Permissions/
hl.config({
	ecosystem = {
		enforce_permissions = true,
	},
	cursor = {
		no_warps = true,
	},
})

-- hl.permission("/usr/(bin|local/bin)/grim", "screencopy", "allow")
-- A tela de bloqueio captura a tela ao abrir; sem isso o Hyprland pergunta
-- "permitir captura?" antes dela aparecer (no NixOS o binário fica em /nix/store)
hl.permission(".*/bin/(hyprlock|quickshell|\\.quickshell-wrapped)", "screencopy", "allow")
hl.permission(".*/bin/grim", "screencopy", "allow") -- print da tela (hypr/scripts/print)
