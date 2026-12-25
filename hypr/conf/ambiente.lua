-- "home" ou "work": o ambiente desta máquina, em ~/.config/ambiente/atual
-- (troque com o comando: ambiente home|work, e depois hyprctl reload)
local f = io.open(os.getenv("HOME") .. "/.config/ambiente/atual")
local ambiente = f and f:read("l") or "home"
if f then
	f:close()
end
return ambiente
