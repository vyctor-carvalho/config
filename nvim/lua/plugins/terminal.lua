-- Terminal do nvim (<C-/>)

-- Usa o TERM do Ghostty (cores, itálico, sublinhado curvo e teclas como no
-- Ghostty) só se o sistema conhece esse terminal; senão, mantém o padrão
local function term()
  local ok = vim.fn.executable("infocmp") == 1
    and vim.system({ "infocmp", "xterm-ghostty" }):wait().code == 0
  return ok and "xterm-ghostty" or nil
end

return {
  {
    "folke/snacks.nvim",
    opts = {
      terminal = {
        env = { TERM = term() },
      },
      styles = {
        terminal = {
          -- Fundo do editor em todos os temas, em vez do fundo de janela
          -- flutuante, que em alguns temas é outro tom (preto no kanagawa)
          wo = {
            winhighlight = "Normal:Normal,NormalNC:NormalNC,WinBar:SnacksWinBar,WinBarNC:SnacksWinBarNC",
          },
        },
      },
    },
  },
}
