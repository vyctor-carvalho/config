-- Aplica no kanagawa as cores definidas em lua/themes/<nome>.lua
local M = {}

function M.apply(profile)
  require("kanagawa").setup({
    theme = profile.theme,
    transparent = profile.transparent,
    terminalColors = true,
    commentStyle = {},
    keywordStyle = {},
    statementStyle = { bold = true },
    functionStyle = {},
    typeStyle = {},
    colors = profile.colors,
    overrides = function(colors)
      local hl = profile.overrides and profile.overrides(colors) or {}
      -- Transparente: janelas flutuantes (e o terminal, que usa as mesmas
      -- cores) ficam sem fundo, como o editor, em vez de preto
      if profile.transparent then
        local float = colors.theme.ui.float
        hl.NormalFloat = vim.tbl_extend("force", { fg = float.fg }, hl.NormalFloat or {}, { bg = "NONE" })
        hl.FloatBorder = vim.tbl_extend("force", { fg = float.fg_border }, hl.FloatBorder or {}, { bg = "NONE" })
        hl.FloatTitle = vim.tbl_extend("force", { fg = float.fg_border, bold = true }, hl.FloatTitle or {}, { bg = "NONE" })
      end
      return hl
    end,
  })

  vim.cmd.colorscheme("kanagawa-" .. profile.theme)
end

return M
