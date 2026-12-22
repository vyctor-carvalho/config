-- Cada arquivo lua/themes/<nome>.lua é um tema: `:Theme <nome>`.
-- Para criar um novo, copie um deles; ele aparece no comando automaticamente.
local M = {}

M.default = "sakura-matrix"

-- Guarda o último tema escolhido, para ele valer nas próximas sessões
local state_file = vim.fn.stdpath("state") .. "/theme"

function M.list()
  local names = {}
  for file, kind in vim.fs.dir(vim.fn.stdpath("config") .. "/lua/themes") do
    local name = file:match("^(.+)%.lua$")
    if kind ~= "directory" and name and name ~= "init" then
      names[#names + 1] = name
    end
  end
  table.sort(names)
  return names
end

function M.apply(name)
  if not vim.list_contains(M.list(), name) then
    vim.notify("Tema desconhecido: " .. name, vim.log.levels.ERROR)
    return false
  end

  local theme = require("themes." .. name)
  if theme.engine then
    require("themes.engines." .. theme.engine).apply(theme)
  else
    vim.cmd.colorscheme(theme.colorscheme)
  end

  vim.g.current_theme = name
  return true
end

-- Aplica e salva a escolha
function M.select(name)
  if M.apply(name) then
    vim.fn.writefile({ name }, state_file)
  end
end

-- Usado ao abrir o nvim: último tema escolhido ou o padrão
function M.load()
  local saved = vim.fn.filereadable(state_file) == 1 and vim.fn.readfile(state_file)[1]
  if not (saved and vim.list_contains(M.list(), saved)) then
    saved = M.default
  end
  M.apply(saved)
end

function M.setup()
  vim.api.nvim_create_user_command("Theme", function(opts)
    if opts.args ~= "" then
      M.select(opts.args)
      return
    end

    vim.ui.select(M.list(), { prompt = "Tema" }, function(name)
      if name then
        M.select(name)
      end
    end)
  end, {
    nargs = "?",
    complete = function(lead)
      return vim.tbl_filter(function(name)
        return vim.startswith(name, lead)
      end, M.list())
    end,
    desc = "Troca o tema (sem argumento, abre a lista)",
  })
end

return M
