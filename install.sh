#!/usr/bin/env bash
# Instala o sistema completo numa máquina com NixOS recém-instalado:
# coloca este repo em ~/.config e aplica a config do NixOS (nixos/ + flake.nix).
#
# Uso, logado como vyctor depois da instalação básica do NixOS:
#   curl -fsSL https://raw.githubusercontent.com/vyctor-carvalho/config/nix-os/install.sh | bash
# ou, se o ~/.config já for o repo:
#   ~/.config/install.sh
set -euo pipefail

REPO="https://github.com/vyctor-carvalho/config.git"
BRANCH="nix-os"
DIR="$HOME/.config"
HOST="nixos-btw"
export NIX_CONFIG="experimental-features = nix-command flakes"

git_() { nix-shell -p git --run "git -C '$DIR' $*"; }

if [ ! -d "$DIR/.git" ]; then
	echo ">> Baixando os dotfiles para $DIR"
	mkdir -p "$DIR"
	git_ init -q
	git_ remote add origin "$REPO"
	git_ fetch -q origin "$BRANCH"
	# -f: sobrescreve os arquivos padrão que a instalação criou no ~/.config
	git_ checkout -q -f -B "$BRANCH" "origin/$BRANCH"
fi

if [ ! -f /etc/nixos/hardware-configuration.nix ]; then
	echo ">> Gerando /etc/nixos/hardware-configuration.nix"
	sudo nixos-generate-config
fi

# O Claude Code lê ~/.claude; a config dele fica versionada em ~/.config/claude
if [ ! -e "$HOME/.claude" ]; then
	echo ">> Ligando ~/.claude a $DIR/claude"
	ln -s "$DIR/claude" "$HOME/.claude"
fi

echo ">> Aplicando o sistema ($HOST)"
sudo nixos-rebuild switch --flake "$DIR#$HOST" --impure

# Foto do usuário no login e no bloqueio (avatar/aplicar; troque a imagem lá)
echo ">> Aplicando a foto do usuário"
"$DIR/avatar/aplicar" || echo "   (não deu agora; rode depois: ~/.config/avatar/aplicar)"

echo ">> Pronto. Reinicie para entrar no SDDM sakura."
