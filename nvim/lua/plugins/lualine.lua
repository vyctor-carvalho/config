-- Barra de status (lualine) do LazyVim, só com acréscimos às opções padrão.
return {
  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      -- Codificação do arquivo atual (fileencoding, ex.: utf-8, latin1)
      -- no fim da seção x, antes do progresso e da posição do cursor.
      table.insert(opts.sections.lualine_x, {
        "encoding",
        show_bomb = true,
      })
    end,
  },
}
