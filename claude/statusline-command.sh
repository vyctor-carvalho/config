#!/bin/bash
# Status line: <pasta ou caminho> | 5h <barra> (reset) | 7d <barra> (reset)
export LC_NUMERIC=C  # pt_BR locale breaks printf on decimals like 42.3
input=$(cat)
cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd')

# Detecta se cwd está dentro de um projeto (subindo até a raiz procurando marcadores)
is_project() {
  local d=$1 m
  local markers=(.git pom.xml build.gradle build.gradle.kts settings.gradle mvnw gradlew
    package.json Cargo.toml go.mod pyproject.toml setup.py requirements.txt Pipfile
    composer.json Gemfile mix.exs pubspec.yaml CMakeLists.txt Makefile deno.json
    '*.csproj' '*.sln')
  while [ -n "$d" ] && [ "$d" != "/" ] && [ "$d" != "$HOME" ]; do
    for m in "${markers[@]}"; do
      compgen -G "$d/$m" >/dev/null && return 0
    done
    d=$(dirname "$d")
  done
  return 1
}

# Caminho a partir de ~, abreviando diretórios intermediários quando longo
short_path() {
  local p=$1 max=40 out="" i last
  [[ "$p" == "$HOME"* ]] && p="~${p#$HOME}"
  if [ ${#p} -le $max ]; then printf '%s' "$p"; return; fi
  IFS='/' read -ra parts <<< "$p"
  last=$((${#parts[@]} - 1))
  for i in "${!parts[@]}"; do
    if [ "$i" -eq "$last" ] || [ "$i" -eq 0 ]; then out+="${parts[$i]}"
    else out+="${parts[$i]:0:1}"; fi
    [ "$i" -lt "$last" ] && out+="/"
  done
  printf '%s' "$out"
}

if is_project "$cwd"; then
  printf '\033[01;34m%s\033[00m' "$(basename "$cwd")"
  branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null \
    || git -C "$cwd" --no-optional-locks rev-parse --short HEAD 2>/dev/null)
  [ -n "$branch" ] && printf ' on \033[35m\ue0a0 %s\033[00m' "$branch"
else
  printf '\033[01;34m%s\033[00m' "$(short_path "$cwd")"
fi

# Barra de 10 caracteres braille (8 pontos cada = 80 passos de 1,25%).
# Usado em verde, preenchendo coluna esquerda de baixo p/ cima e depois a direita; vazio em cinza escuro.
bar() {
  local pct=$1 width=10 units full rem i out=""
  local steps=(⡀ ⡄ ⡆ ⡇ ⣇ ⣧ ⣷ ⣿)
  units=$(( (pct * width * 8 + 99) / 100 ))  # arredonda pra cima: qualquer uso > 0 aparece
  [ "$units" -gt $((width * 8)) ] && units=$((width * 8))
  full=$((units / 8)); rem=$((units % 8))
  out+="[38;2;40;200;70m"
  for ((i = 0; i < full; i++)); do out+="⣿"; done
  [ "$rem" -gt 0 ] && out+="${steps[$((rem - 1))]}"
  out+="[38;2;70;70;70m"
  for ((i = full + (rem > 0 ? 1 : 0); i < width; i++)); do out+="⣿"; done
  out+="[00m"
  printf '%b' "$out"
}

# Print " | label <barra> (reset DUR)" para uma janela de rate limit; pula se ausente
segment() {
  local label=$1 key=$2 pct reset ts
  pct=$(echo "$input" | jq -r ".rate_limits.$key.used_percentage // empty" 2>/dev/null)
  [ -z "$pct" ] && return
  printf '%s' "$pct" | grep -Eq '^[0-9]+(\.[0-9]+)?$' || return
  pct=$(printf '%.0f' "$pct")
  [ "$pct" -gt 100 ] && pct=100
  printf ' | %s ' "$label"
  bar "$pct"
  printf ' %s%%' "$pct"
  reset=$(echo "$input" | jq -r ".rate_limits.$key.resets_at // empty" 2>/dev/null)
  if [ -n "$reset" ]; then
    if printf '%s' "$reset" | grep -Eq '^[0-9]+(\.[0-9]+)?$'; then
      ts=${reset%.*}
    else
      ts=$(date -d "$reset" +%s 2>/dev/null)
    fi
    if [ -n "$ts" ]; then
      # mesmo dia: só a hora; outro dia: dia da semana + hora
      if [ "$(date -d "@$ts" +%F)" = "$(date +%F)" ]; then
        printf ' - reset %s' "$(date -d "@$ts" +%H:%M)"
      else
        printf ' - reset %s' "$(date -d "@$ts" '+%a %H:%M')"
      fi
    fi
  fi
}

segment 5h five_hour
segment 7d seven_day
