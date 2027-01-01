-- Atalhos de teclado
-- See https://wiki.hypr.land/Configuring/Basics/Binds/
--
-- Use bind(teclas, ação, "descrição", opções). A descrição aparece
-- na lista de atalhos (SUPER + F1).

local p = require("conf.programs")
local mainMod = "SUPER"

local function bind(keys, dispatcher, desc, opts)
	opts = opts or {}
	opts.description = desc
	return hl.bind(keys, dispatcher, opts)
end

local function mod(keys)
	return mainMod .. " + " .. keys
end

-- =========================
-- AJUDA
-- =========================
bind(mod("F1"), hl.dsp.exec_cmd(p.qs .. " ipc call lancador abrir atalhos"), "Mostrar todos os atalhos")
-- Dois toques no SUPER (sozinho, em menos de 1 s): lista compacta no canto (Atalhos.qml)
bind("SUPER + Super_L", hl.dsp.exec_cmd(p.qs .. " ipc call atalhos toque"), "Dois toques no SUPER: lista de atalhos no canto", { release = true })

-- =========================
-- PROGRAMAS
-- =========================
bind(mod("Return"), hl.dsp.exec_cmd(p.terminal), "Abrir terminal")
bind(mod("T"), hl.dsp.exec_cmd(p.qs .. " ipc call temas toggle"), "Escolher o tema (prévia no terminal com Neovim)")
bind(mod("E"), hl.dsp.exec_cmd(p.fileManager), "Abrir gerenciador de arquivos (yazi)")
bind(mod("R"), hl.dsp.exec_cmd(p.menu), "Lançador: apps, janelas, comandos, arquivos")
-- Navegadores: SUPER + F o Firefox, SUPER + Y o Chrome (pedido da esposa)
bind(mod("F"), hl.dsp.exec_cmd(p.browser), "Abrir o Firefox")
bind(mod("Y"), hl.dsp.exec_cmd(p.chrome), "Abrir o Google Chrome")
bind(mod("B"), hl.dsp.exec_cmd(p.qs .. " ipc call barra toggle"), "Mostrar/ocultar barra")
bind(mod("N"), hl.dsp.exec_cmd(p.qs .. " ipc call calendario toggle"), "Calendário (Google Agenda e Tarefas)")
bind(mod("A"), hl.dsp.exec_cmd(p.qs .. " ipc call volume toggle"), "Volume, microfone e brilho")
bind(mod("Space"), hl.dsp.exec_cmd(p.qs .. " ipc call central toggle"), "Menu central: música, Wi-Fi, Bluetooth, volume, sistema, áreas...")
bind("CTRL + ALT + S", hl.dsp.exec_cmd("~/.config/hypr/scripts/lockscreen"), "Bloquear a tela (wallpaper do horário)")
-- Print (hypr/scripts/print): salva em ~/Imagens/Capturas de tela e copia
local print = "~/.config/hypr/scripts/print"
bind("Print", hl.dsp.exec_cmd(print .. " tela"), "Print da tela inteira")
bind("SHIFT + Print", hl.dsp.exec_cmd(print .. " area"), "Print de uma área (selecione com o mouse)")
bind("ALT + Print", hl.dsp.exec_cmd(print .. " janela"), "Print da janela em foco")
-- para teclados sem a tecla Print
bind(mod("SHIFT + P"), hl.dsp.exec_cmd(print .. " area"), "Print de uma área (sem tecla Print)")
bind(mod("CTRL + P"), hl.dsp.exec_cmd(print .. " tela"), "Print da tela inteira (sem tecla Print)")
bind(mod("X"), hl.dsp.exec_cmd(p.qs .. " ipc call energia toggle"), "Menu de energia (bloquear, sair, desligar...)")
bind(mod("SHIFT + N"), hl.dsp.exec_cmd(p.qs .. " ipc call notificacoes toggle"), "Central de notificações")
bind(mod("G"), hl.dsp.exec_cmd(p.qs .. " ipc call tokens toggle"), "Tokens do git (GitHub e GitLab): copiar, apagar, adicionar")
bind(mod("BackSpace"), hl.dsp.exec_cmd(p.qs .. " ipc call notificacoes descartar"), "Descartar a notificação na tela (do celular: apaga lá também)")

-- Wallpaper (imagens em ~/.config/wallpapers)
local wall = "~/.config/hypr/scripts/wallpaper"
bind(mod("W"), hl.dsp.exec_cmd(p.qs .. " ipc call wallpapers toggle"), "Escolher wallpaper (prévia na tela)")
bind(mod("CTRL + ALT + W"), hl.dsp.exec_cmd(wall .. " pick"), "Escolher wallpaper (seletor antigo, rofi)")
bind(mod("SHIFT + W"), hl.dsp.exec_cmd(wall .. " next"), "Próximo wallpaper")
bind(mod("CTRL + W"), hl.dsp.exec_cmd(wall .. " prev"), "Wallpaper anterior")
bind(mod("ALT + W"), hl.dsp.exec_cmd(wall .. " random"), "Wallpaper aleatório")
-- Música: o que está tocando, com controles pelo teclado (sair do Hyprland fica no SUPER + X)
bind(mod("M"), hl.dsp.exec_cmd(p.qs .. " ipc call musica toggle"), "Música: tocar/pausar, anterior/próxima, avançar")

-- =========================
-- JANELAS
-- =========================
bind(mod("Q"), hl.dsp.window.close(), "Fechar janela")
bind(mod("C"), hl.dsp.window.close(), "Fechar janela")
bind(mod("V"), hl.dsp.window.float({ action = "toggle" }), "Alternar janela flutuante")
bind(mod("SHIFT + F"), hl.dsp.window.fullscreen(), "Tela cheia")
bind(mod("P"), hl.dsp.window.pseudo(), "Pseudo-tile")
bind(mod("O"), hl.dsp.window.pin({ action = "toggle" }), "Fixar janela flutuante em todos os workspaces")
-- I de "inverter" (o J ficou para mover a janela)
bind(mod("I"), hl.dsp.layout("togglesplit"), "Alternar divisão (dwindle)")

-- Foco: CTRL + ALT + H/J/K/L
bind("CTRL + ALT + H", hl.dsp.focus({ direction = "left" }), "Focar janela à esquerda")
bind("CTRL + ALT + L", hl.dsp.focus({ direction = "right" }), "Focar janela à direita")
bind("CTRL + ALT + K", hl.dsp.focus({ direction = "up" }), "Focar janela acima")
bind("CTRL + ALT + J", hl.dsp.focus({ direction = "down" }), "Focar janela abaixo")

-- Mover: SUPER + H/J/K/L
-- Lado a lado, troca de lugar com a vizinha (swap): o move tira a janela e encaixa
-- de novo, e o dwindle refazia a divisão escolhida no Super+I. Flutuante, move.
local function mover(direcao)
	return function()
		local w = hl.get_active_window()
		if w and w.floating then
			hl.dispatch(hl.dsp.window.move({ direction = direcao }))
		else
			hl.dispatch(hl.dsp.window.swap({ direction = direcao }))
		end
	end
end
bind(mod("H"), mover("left"), "Mover janela para a esquerda")
bind(mod("J"), mover("down"), "Mover janela para baixo")
bind(mod("K"), mover("up"), "Mover janela para cima")
bind(mod("L"), mover("right"), "Mover janela para a direita")

-- Mouse: SUPER + botão esquerdo/direito arrastando
bind(mod("mouse:272"), hl.dsp.window.drag(), "Arrastar janela", { mouse = true })
bind(mod("mouse:273"), hl.dsp.window.resize(), "Redimensionar janela", { mouse = true })

-- Redimensionar pelo teclado: SUPER + SHIFT + H/J/K/L (segure para repetir)
local passo = 40
bind(mod("SHIFT + H"), hl.dsp.window.resize({ x = -passo, y = 0, relative = true }), "Diminuir a largura da janela", { repeating = true })
bind(mod("SHIFT + L"), hl.dsp.window.resize({ x = passo, y = 0, relative = true }), "Aumentar a largura da janela", { repeating = true })
bind(mod("SHIFT + K"), hl.dsp.window.resize({ x = 0, y = -passo, relative = true }), "Diminuir a altura da janela", { repeating = true })
bind(mod("SHIFT + J"), hl.dsp.window.resize({ x = 0, y = passo, relative = true }), "Aumentar a altura da janela", { repeating = true })

-- =========================
-- WORKSPACES
-- =========================
for i = 1, 10 do
	local key = i % 10
	bind(mod(key), hl.dsp.focus({ workspace = i }), "Ir para workspace " .. i)
	bind(mod("SHIFT + " .. key), hl.dsp.window.move({ workspace = i }), "Mover janela para workspace " .. i)
end

bind("SUPER + ALT + H", hl.dsp.focus({ workspace = "-1" }), "Workspace anterior")
bind("SUPER + ALT + L", hl.dsp.focus({ workspace = "+1" }), "Próximo workspace")
bind(mod("mouse_down"), hl.dsp.focus({ workspace = "e-1" }), "Workspace anterior (scroll)")
bind(mod("mouse_up"), hl.dsp.focus({ workspace = "e+1" }), "Próximo workspace (scroll)")

-- Workspaces especiais
bind(mod("S"), hl.dsp.workspace.toggle_special("magic"), "Mostrar/ocultar workspace magic")
bind(mod("SHIFT + S"), hl.dsp.window.move({ workspace = "special:magic" }), "Mover janela para magic")
-- Segundo monitor como extensão (workspace 11, não muda com os do principal)
local ext = "~/.config/hypr/scripts/extensao"
bind(mod("SHIFT + E"), hl.dsp.exec_cmd(ext .. " janela"), "Mandar janela para o outro monitor (e trazer de volta)")
bind(mod("ALT + E"), hl.dsp.exec_cmd(ext .. " tudo"), "Mandar todas as janelas do workspace para o outro monitor (e de volta)")
-- o foco passa para o outro monitor com CTRL + ALT + H/J/K/L, pelo lado definido no menu Monitores
bind(mod("SHIFT + M"), hl.dsp.exec_cmd(p.qs .. " ipc call monitores toggle"), "Monitores: principal e lado do outro monitor")
-- Mostrar a área de trabalho: esconde todas as janelas do workspace e, de novo, traz de volta
bind(mod("D"), hl.dsp.exec_cmd("~/.config/hypr/scripts/area-de-trabalho"), "Mostrar a área de trabalho (de novo: traz as janelas de volta)")

-- =========================
-- ÁUDIO, BRILHO E MÍDIA
-- =========================
local hw = { locked = true, repeating = true }
bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), "Aumentar volume", hw)
bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), "Diminuir volume", hw)
bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), "Mutar som", hw)
bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), "Mutar microfone", hw)
-- Depois de mudar, mostra o aviso de brilho do quickshell (o de volume é automático)
local brilho = p.qscripts .. "/brightness"
local osdBrilho = " && " .. p.qs .. " ipc call osd brilho $(" .. brilho .. " get)"
bind("XF86MonBrightnessUp", hl.dsp.exec_cmd(brilho .. " up 5" .. osdBrilho), "Aumentar brilho", { locked = true, repeating = true })
bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(brilho .. " down 5" .. osdBrilho), "Diminuir brilho", { locked = true, repeating = true })

-- Requer playerctl
bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), "Próxima música", { locked = true })
bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), "Play/pause", { locked = true })
bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), "Play/pause", { locked = true })
bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), "Música anterior", { locked = true })
