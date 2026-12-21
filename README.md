# Dotfiles

Minhas configurações de `~/.config`. Cada branch guarda uma máquina ou sistema; esta (`ubunto-24`) é a do Ubuntu 24 com GNOME.

O comando `tema` troca as cores de todos os programas de uma vez ([detalhes](#temas)).

## Aplicações

| Pasta | Aplicação | O que está configurado |
|---|---|---|
| `nvim/` | [Neovim](https://neovim.io) + [LazyVim](https://www.lazyvim.org) | Java, Angular, TypeScript, Tailwind, Docker e outras linguagens; temas trocáveis com `:Theme` |
| `ghostty/` | [Ghostty](https://ghostty.org) | Terminal: fonte 0xProto Nerd Font, transparência e paleta |
| `tmux/` | [tmux](https://github.com/tmux/tmux) | Prefixo `Ctrl+a`, navegação estilo Vim, cópia com `xclip` |
| `zsh/` | [Zsh](https://www.zsh.org) + [Oh My Zsh](https://ohmyz.sh) | Modo Vim, aliases, funções e cores do fzf |
| `temas/` | Comando `tema` | Paletas e modelos usados para gerar as cores dos outros programas |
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

- **Temas:** as cores são geradas ao abrir o primeiro Zsh. Sem o Zsh, rode `~/.config/temas/tema -a`.
- **Zsh:** o `.zshrc` fica fora da home, então o `~/.zshenv` precisa ter `export ZDOTDIR="$HOME/.config/zsh"`. O arquivo também espera Oh My Zsh, os plugins `zsh-autosuggestions` e `zsh-syntax-highlighting`, Starship, zoxide e Angular CLI.
- **Starship:** o arquivo só é usado com `STARSHIP_CONFIG=~/.config/starship/starship.toml`. Essa linha está comentada no `.zshrc`, então hoje vale o prompt padrão.
- **Claude Code:** crie o link `ln -s ~/.config/claude ~/.claude`. A barra de status usa `jq`.
- **systemd:** o serviço chama `~/.local/bin/lockscreen-wallpaper-check`, que não está neste repositório.
- **Neovim (Java):** o caminho do JDK, instalado pelo SDKMAN, está fixo em `nvim/lua/plugins/java.lua`.

## Temas

```sh
tema            # escolhe numa lista
tema gruvbox    # troca direto
tema -l         # mostra os nomes
```

Muda Neovim, Ghostty, tmux, Yazi, lazygit, cava e fzf. O Yazi e o lazygit precisam ser reabertos.

Para criar um tema, copie uma paleta de `temas/paletas/` e um tema de `nvim/lua/themes/`, os dois com o mesmo nome novo.

Os arquivos gerados ficam fora do Git. Para mudar o Yazi, o lazygit ou o cava além das cores, edite `temas/modelos/` e rode `tema` de novo.

Dentro do Neovim, `:Theme <nome>` troca só o tema dele.

## Fora do repositório

O `.gitignore` exclui credenciais, histórico, cache, estado de aplicativos e configurações vazias, padrão ou geradas pelo sistema.
