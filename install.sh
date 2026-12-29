#!/usr/bin/env bash
# Instala ou atualiza o sistema completo (este repo é o ~/.config).
#
#   install.sh [home|work]            instala numa máquina com NixOS recém-instalado:
#                                     baixa o repo para ~/.config e aplica o sistema
#                                     (sem home|work, pergunta qual é a máquina)
#   install.sh atualizar [--sistema]  traz as mudanças do GitHub, regera o tema e,
#                                     se nixos/ ou o flake mudaram, refaz o sistema
#                                     (--sistema refaz o sistema de qualquer jeito)
#
# Máquina nova, logado como vyctor depois da instalação básica do NixOS:
#   curl -fsSL https://raw.githubusercontent.com/vyctor-carvalho/config/nix-os/install.sh | bash
#   (casa ou trabalho direto: ... | bash -s work)
#
# Antes de mexer em qualquer arquivo seu, guarda uma cópia em
# ~/.local/state/dotfiles-backup/<data>/ (nada vai para commit ou stash).
set -euo pipefail

REPO="https://github.com/vyctor-carvalho/config.git"
BRANCH="nix-os"
DIR="$HOME/.config"
BACKUP="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles-backup/$(date '+%Y-%m-%d_%H-%M-%S')"
export NIX_CONFIG="experimental-features = nix-command flakes"

# git do sistema; numa máquina nova ainda não tem, então vem do nix-shell
git_() {
	if command -v git >/dev/null; then
		git -C "$DIR" "$@"
	else
		nix-shell -p git --run "git -C '$DIR' $(printf '%q ' "$@")"
	fi
}

# Copia arquivos (caminhos relativos ao ~/.config) para o backup, se existirem
guardar() {
	local f
	for f in "$@"; do
		[ -e "$DIR/$f" ] || continue
		mkdir -p "$BACKUP/$(dirname "$f")"
		cp -a "$DIR/$f" "$BACKUP/$f"
	done
}

avisar_backup() {
	[ -d "$BACKUP" ] && echo ">> Cópia do que havia antes em $BACKUP" || true
}

definir_ambiente() {
	case "${1-}" in
		home | work) "$DIR/ambiente/ambiente" "$1" >/dev/null ;;
		"") ;;
		*) echo "Ambiente desconhecido: $1 (use home ou work)" >&2; exit 1 ;;
	esac
	# Casa ou trabalho escolhe a versão do sistema e o hardware (nixos/hardware/<ambiente>.nix);
	# o curl | bash lê a resposta do terminal
	if [ ! -f "$DIR/ambiente/atual" ]; then
		local resp=""
		read -rp ">> Esta máquina é a de casa (home) ou a do trabalho (work)? [home] " resp </dev/tty || true
		[ "$resp" = work ] || resp=home
		"$DIR/ambiente/ambiente" "$resp" >/dev/null
	fi
}

instalar() {
	case "${1-}" in home | work | "") ;; *) echo "Ambiente desconhecido: $1 (use home ou work)" >&2; exit 1 ;; esac

	if [ ! -d "$DIR/.git" ]; then
		echo ">> Baixando os dotfiles para $DIR"
		mkdir -p "$DIR"
		git_ init -q
		git_ remote add origin "$REPO"
		git_ fetch -q origin "$BRANCH"
		# O checkout sobrescreve os arquivos padrão que a instalação criou no ~/.config:
		# antes, guarda uma cópia dos que existirem
		local arquivos=()
		mapfile -t arquivos < <(git_ ls-tree -r --name-only "origin/$BRANCH")
		guardar "${arquivos[@]}"
		git_ checkout -q -f -B "$BRANCH" "origin/$BRANCH"
	fi

	# O Claude Code lê ~/.claude; a config dele fica versionada em ~/.config/claude
	if [ ! -e "$HOME/.claude" ]; then
		echo ">> Ligando ~/.claude a $DIR/claude"
		ln -s "$DIR/claude" "$HOME/.claude"
	fi

	definir_ambiente "${1-}"

	# O hardware desta máquina vai para o repo (nixos/rebuild --hardware)
	echo ">> Aplicando o sistema"
	"$DIR/nixos/rebuild" --hardware

	# Foto do usuário no login e no bloqueio (avatar/aplicar; troque a imagem lá)
	echo ">> Aplicando a foto do usuário"
	"$DIR/avatar/aplicar" || echo "   (não deu agora; rode depois: ~/.config/avatar/aplicar)"

	avisar_backup
	echo ">> Pronto. Reinicie para entrar no SDDM sakura."
}

atualizar() {
	local sistema=
	case "${1-}" in
		--sistema) sistema=1 ;;
		"") ;;
		*) echo "Opção desconhecida: $1 (use --sistema)" >&2; exit 1 ;;
	esac
	[ -d "$DIR/.git" ] || { echo "O $DIR ainda não é o repo: rode install.sh primeiro" >&2; exit 1; }

	echo ">> Buscando as mudanças ($BRANCH)"
	git_ fetch -q origin "$BRANCH"
	local antes remoto
	antes="$(git_ rev-parse HEAD)"
	remoto="$(git_ rev-parse "origin/$BRANCH")"

	if [ "$antes" != "$remoto" ]; then
		if git_ merge-base --is-ancestor "$remoto" HEAD; then
			echo ">> Este repo já tem tudo do GitHub (e commits a mais, ainda sem push)"
		elif ! git_ merge-base --is-ancestor HEAD "$remoto"; then
			echo "Os commits daqui e os do GitHub se separaram: junte à mão (git pull --rebase)." >&2
			echo "Nada foi mudado." >&2
			exit 1
		else
			# Alterações locais: cópia dos arquivos e um patch, antes de tudo
			local mudados=()
			mapfile -t mudados < <(git_ diff --name-only HEAD)
			if [ ${#mudados[@]} -gt 0 ]; then
				guardar "${mudados[@]}"
				git_ diff HEAD >"$BACKUP/alteracoes.patch"
			fi
			# Só avança; se uma alteração local bater com o que chegou, o git recusa sem mexer
			if ! git_ merge -q --ff-only "origin/$BRANCH"; then
				echo "Suas alterações locais batem com arquivos que mudaram no GitHub." >&2
				echo "Nada foi mudado; resolva essas alterações e rode de novo." >&2
				avisar_backup
				exit 1
			fi
			echo ">> Chegou:"
			git_ log --oneline --no-decorate "$antes..HEAD" | sed 's/^/   /'
		fi
	else
		echo ">> Já estava atualizado"
	fi

	# Arquivos de cores (fora do git): regera com o tema atual e recarrega o que está aberto
	echo ">> Regerando o tema"
	"$DIR/temas/tema" -a || echo "   (não deu: rode depois: tema -a)"

	if [ -z "$sistema" ] && [ -n "$(git_ diff --name-only "$antes" HEAD -- flake.nix flake.lock nixos)" ]; then
		sistema=1
	fi
	if [ -n "$sistema" ]; then
		echo ">> Refazendo o sistema"
		"$DIR/nixos/rebuild"
	else
		echo ">> Sistema sem mudanças (nixos/ e flake iguais): sem rebuild"
	fi

	avisar_backup
	echo ">> Pronto."
}

case "${1-}" in
	atualizar | -u | --atualizar) shift; atualizar "$@" ;;
	-h | --help) sed -n '2,16s/^# \{0,1\}//p' "$0" ;;
	*) instalar "$@" ;;
esac
