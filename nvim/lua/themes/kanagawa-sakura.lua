-- Kanagawa Sakura: rosa e lilás sobre o Kanagawa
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
      fujiWhite = "#F5DDF5",
      fujiGray = "#8B668B",
      springGreen = "#FF79C6",
      springBlue = "#BD93F9",
      crystalBlue = "#BD93F9",
      waveAqua2 = "#FF79C6",
      oniViolet = "#BD93F9",
      sakuraPink = "#FF79C6",
    },
  },

  overrides = function()
    return {
      LineNr = { fg = "#8B668B", bg = "NONE" },
      CursorLineNr = { fg = "#FF79C6", bold = true },
      SignColumn = { fg = "#FF79C6", bg = "NONE" },
      FoldColumn = { fg = "#BD93F9", bg = "NONE" },
      WinSeparator = { fg = "#BD93F9", bg = "NONE" },

      DiagnosticSignError = { fg = "#FF5555", bg = "NONE" },
      DiagnosticSignWarn = { fg = "#FFB86C", bg = "NONE" },
      DiagnosticSignInfo = { fg = "#BD93F9", bg = "NONE" },
      DiagnosticSignHint = { fg = "#FF79C6", bg = "NONE" },

      GitSignsAdd = { fg = "#FF79C6", bg = "NONE" },
      GitSignsChange = { fg = "#BD93F9", bg = "NONE" },
      GitSignsDelete = { fg = "#FF5555", bg = "NONE" },
    }
  end,
}
