-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Setas desligadas no modo de inserção
vim.keymap.set("i", "<Up>", "<Nop>")
vim.keymap.set("i", "<Down>", "<Nop>")
vim.keymap.set("i", "<Left>", "<Nop>")
vim.keymap.set("i", "<Right>", "<Nop>")

-- Movimento no modo de inserção (Ctrl+j/k também navegam o menu do
-- autocompletar: lua/plugins/blink.lua)
vim.keymap.set("i", "<C-h>", "<Left>", { desc = "Cursor para a esquerda" })
vim.keymap.set("i", "<C-j>", "<Down>", { desc = "Cursor para baixo" })
vim.keymap.set("i", "<C-k>", "<Up>", { desc = "Cursor para cima" })
vim.keymap.set("i", "<C-l>", "<Right>", { desc = "Cursor para a direita" })

-- Assinatura da função, que antes ficava no Ctrl+k
-- (substitui o "salvar" do LazyVim no Ctrl+s, só no modo de inserção)
vim.keymap.set("i", "<C-s>", vim.lsp.buf.signature_help, { desc = "Assinatura da função" })
