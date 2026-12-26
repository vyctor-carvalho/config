-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
--
-- Dois monitores: o principal troca de workspace (一 二 三 ...); o outro fica
-- sempre no workspace "extensão" (o 11), que não muda junto. Mande janelas
-- para lá com SUPER + SHIFT + E (veja hypr/scripts/extensao).
-- O principal e o lado do outro monitor se escolhem no menu Monitores
-- (SUPER + SHIFT + M, quickshell/shell/Monitores.qml) ou com: ambiente monitor NOME

-- O que vale nesta máquina (fora do git; o menu Monitores, SUPER + SHIFT + M, grava):
--   ~/.config/ambiente/monitor   o principal (padrão: eDP-1, o notebook)
--   ~/.config/ambiente/posicao   onde fica o outro: direita, esquerda, acima ou abaixo
--   ~/.config/ambiente/orientacao  o outro deitado ou em pé: horizontal, vertical
--                                  (girado para a direita) ou vertical-esquerda
local function ler(nome)
	local f = io.open(os.getenv("HOME") .. "/.config/ambiente/" .. nome)
	local v = f and f:read("l") or ""
	if f then
		f:close()
	end
	return v
end
local principal = ler("monitor")
if principal == "" then
	principal = "eDP-1"
end
local lados = { direita = "auto-right", esquerda = "auto-left", acima = "auto-up", abaixo = "auto-down" }
local lado = lados[ler("posicao")] or "auto-right"
-- transform do Hyprland: 0 normal, 1 girado 90° (horário), 3 girado 270° (anti-horário)
local giros = { horizontal = 0, vertical = 1, ["vertical-esquerda"] = 3 }
local giro = giros[ler("orientacao")] or 0

-- O principal fica em 0x0 e o outro do lado escolhido. Assim o CTRL + ALT + H/J/K/L,
-- que muda o foco entre janelas, passa para o outro monitor pelo lado certo.
-- Notebook: 1080p com escala 1.25 ("auto" escolhia 1.5, grande demais)
hl.monitor({
	output = "eDP-1",
	mode = "1920x1080@60",
	position = principal == "eDP-1" and "0x0" or lado,
	scale = 1.25,
	transform = principal == "eDP-1" and 0 or giro,
})
if principal ~= "eDP-1" then
	hl.monitor({ output = principal, mode = "preferred", position = "0x0", scale = "auto" })
end
-- Qualquer outro monitor: a melhor resolução dele, do lado escolhido
hl.monitor({
	output = "",
	mode = "preferred",
	position = lado,
	scale = "auto",
	transform = giro,
})

-- 1 a 10 sempre no principal: trocar de workspace nunca mexe no outro monitor
for i = 1, 10 do
	hl.workspace_rule({ workspace = tostring(i), monitor = principal, default = (i == 1) })
end
-- 11 = a extensão, o workspace próprio do segundo monitor
hl.workspace_rule({ workspace = "11", default_name = "extensão" })

-- Ao ligar um monitor que não é o principal, a extensão vai para ele
hl.on("monitor.added", function(m)
	if m and m.name ~= principal then
		hl.exec_cmd("sleep 0.5 && ~/.config/hypr/scripts/extensao arrumar")
		-- primeira vez com dois monitores nesta máquina: pergunta o lado
		if ler("posicao") == "" then
			hl.exec_cmd("sleep 1 && quickshell -c shell ipc call monitores abrir")
		end
	end
end)
