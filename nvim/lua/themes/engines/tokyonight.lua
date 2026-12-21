-- Aplica no tokyonight as cores definidas em lua/themes/<nome>.lua
local M = {}

function M.apply(profile)
  local ui = profile.ui

  require("tokyonight").setup({
    style = profile.style,
    transparent = profile.transparent,

    styles = {
      sidebars = "dark",
      floats = "transparent",
    },

    on_colors = function(colors)
      for name, value in pairs(profile.colors) do
        colors[name] = value
      end
    end,

    on_highlights = function(highlights, colors)
      highlights.Normal = { fg = colors.fg, bg = "NONE" }
      highlights.NormalNC = { fg = colors.fg, bg = "NONE" }
      highlights.NormalFloat = { fg = colors.fg, bg = "NONE" }
      highlights.FloatBorder = { fg = colors.border, bg = "NONE" }

      highlights.NeoTreeNormal = { fg = colors.fg, bg = ui.sidebar }
      highlights.NeoTreeNormalNC = { fg = colors.fg, bg = ui.sidebar }

      highlights.LineNr = { fg = ui.line_nr, bg = ui.line_nr_bg }
      highlights.CursorLineNr = { fg = ui.cursor_nr, bg = ui.sidebar, bold = true }
      highlights.CursorLine = { bg = ui.cursor_line }

      highlights.WinSeparator = { fg = ui.separator }
      highlights.VertSplit = { fg = ui.separator }

      highlights.Comment = { fg = ui.comment, italic = true }
    end,
  })

  vim.cmd.colorscheme("tokyonight-" .. profile.style)
end

return M
