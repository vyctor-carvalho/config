-- Kanagawa Neon: verde e ciano sobre o Kanagawa
return {
  engine = "kanagawa",
  theme = "wave",
  transparent = true,

  colors = {
    palette = {
      sumiInk0 = "#000000",
      sumiInk1 = "#050505",
      sumiInk2 = "#0A0A0A",
      sumiInk3 = "#0A0A0A",
      fujiWhite = "#D8FFE0",
      fujiGray = "#3E7A3A",
      springGreen = "#39FF14",
      springBlue = "#00D7FF",
      crystalBlue = "#00D7FF",
      waveAqua2 = "#39FF14",
    },
  },

  overrides = function()
    return {
      LineNr = { fg = "#3E7A3A", bg = "NONE" },
      CursorLineNr = { fg = "#39FF14", bold = true },
      SignColumn = { fg = "#39FF14", bg = "NONE" },
      FoldColumn = { fg = "#00D7FF", bg = "NONE" },
      WinSeparator = { fg = "#1C7C1C", bg = "NONE" },

      DiagnosticSignError = { fg = "#FF5555", bg = "NONE" },
      DiagnosticSignWarn = { fg = "#FFB86C", bg = "NONE" },
      DiagnosticSignInfo = { fg = "#00D7FF", bg = "NONE" },
      DiagnosticSignHint = { fg = "#39FF14", bg = "NONE" },

      GitSignsAdd = { fg = "#39FF14", bg = "NONE" },
      GitSignsChange = { fg = "#00D7FF", bg = "NONE" },
      GitSignsDelete = { fg = "#FF5555", bg = "NONE" },
    }
  end,
}
