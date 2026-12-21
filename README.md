# Dotfiles

Minhas configurações de `~/.config`. Cada branch guarda uma máquina ou sistema; esta (`ubunto-24`) é a do Ubuntu 24 com GNOME.

A maioria dos programas usa a paleta **Sakura Matrix**: verde `#39FF14`, rosa `#FF79C6`, lavanda `#BD93F9` e menta `#00FFB3`.

## Aplicações

| Pasta | Aplicação | O que está configurado |
|---|---|---|
| `nvim/` | [Neovim](https://neovim.io) + [LazyVim](https://www.lazyvim.org) | Java, Angular, TypeScript, Tailwind, Docker e outras linguagens; temas trocáveis com `:Theme` |
| `ghostty/` | [Ghostty](https://ghostty.org) | Terminal: fonte 0xProto Nerd Font, transparência e paleta |
| `tmux/` | [tmux](https://github.com/tmux/tmux) | Prefixo `Ctrl+a`, navegação estilo Vim, cópia com `xclip` |
| `zsh/` | [Zsh](https://www.zsh.org) + [Oh My Zsh](https://ohmyz.sh) | Modo Vim, aliases, funções e cores do fzf |
| `starship/` | [Starship](https://starship.rs) | Prompt do shell (veja a observação abaixo) |
| `yazi/` | [Yazi](https://yazi-rs.github.io) | Gerenciador de arquivos: tema e abertura de texto no Neovim |
| `lazygit/` | [lazygit](https://github.com/jesseduffield/lazygit) | Tema |
| `cava/` | [cava](https://github.com/karlstav/cava) | Visualizador de áudio: gradiente e barras |
| `claude/` | [Claude Code](https://claude.com/claude-code) | Preferências, barra de status e skill de commit |
| `systemd/` | systemd (usuário) | Timer que verifica o wallpaper da tela de bloqueio |
| `gtk-3.0/` | GTK 3 | Favoritos do gerenciador de arquivos |

## Instalação

Com os programas instalados, clone o repositório e copie ou crie links das pastas desejadas em `~/.config`:

```sh
git clone -b ubunto-24 https://github.com/vyctor-carvalho/config.git
```

Alguns programas precisam de um passo a mais:

- **Zsh:** o `.zshrc` fica fora da home, então o `~/.zshenv` precisa ter `export ZDOTDIR="$HOME/.config/zsh"`. O arquivo também espera Oh My Zsh, os plugins `zsh-autosuggestions` e `zsh-syntax-highlighting`, Starship, zoxide e Angular CLI.
- **Starship:** o arquivo só é usado com `STARSHIP_CONFIG=~/.config/starship/starship.toml`. Essa linha está comentada no `.zshrc`, então hoje vale o prompt padrão.
- **Claude Code:** crie o link `ln -s ~/.config/claude ~/.claude`. A barra de status usa `jq`.
- **systemd:** o serviço chama `~/.local/bin/lockscreen-wallpaper-check`, que não está neste repositório.
- **Neovim (Java):** o caminho do JDK, instalado pelo SDKMAN, está fixo em `nvim/lua/plugins/java.lua`.

## Temas do Neovim

`:Theme` abre a lista e `:Theme <nome>` troca direto, por exemplo `:Theme sakura`. A escolha fica salva.

Cada tema é um arquivo em `nvim/lua/themes/`. Para criar outro, copie um deles.

## Fora do repositório

O `.gitignore` exclui credenciais, histórico, cache, estado de aplicativos e configurações vazias, padrão ou geradas pelo sistema.
