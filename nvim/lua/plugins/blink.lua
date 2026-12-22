-- Autocompletar (blink.cmp): no modo de inserção as setas ficam desligadas e
-- o movimento é com Ctrl+h/j/k/l (lua/config/keymaps.lua).
-- As teclas precisam ser escritas como no blink ("<C-k>", não "<C-K>"):
-- com outra grafia viram uma segunda entrada e a do blink continua valendo.
return {
  {
    "saghen/blink.cmp",
    opts = {
      keymap = {
        -- Com o menu aberto, Ctrl+j/k escolhem a sugestão; fechado, movem o cursor
        ["<C-j>"] = { "select_next", "fallback" },
        ["<C-k>"] = { "select_prev", "fallback" },
        ["<Up>"] = false,
        ["<Down>"] = false,
      },
    },
  },
}
