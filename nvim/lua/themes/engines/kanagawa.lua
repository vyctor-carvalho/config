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
    overrides = profile.overrides,
  })

  vim.cmd.colorscheme("kanagawa-" .. profile.theme)
end

return M
