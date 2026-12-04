#!/bin/bash

# Importación de temas JSONC: valida, copia y no pisa sin --force.

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -r "$TMP"' EXIT

HOME_DIR="$TMP/home"
CONFIG_DIR="$HOME_DIR/.config"
mkdir -p "$CONFIG_DIR"

run_luma() {
  HOME="$HOME_DIR" \
  XDG_CONFIG_HOME="$CONFIG_DIR" \
  XDG_STATE_HOME="$TMP/state" \
  PATH="$PATH" \
  "$ROOT/bin/luma" "$@"
}

fail=0
total=0
check() {
  local label="$1" expected="$2" actual="$3"
  total=$((total + 1))
  if [[ "$actual" == "$expected" ]]; then
    printf 'ok   %s\n' "$label"
  else
    printf 'FAIL %s\n     esperado: %s\n     obtenido: %s\n' "$label" "$expected" "$actual"
    fail=$((fail + 1))
  fi
}

if run_luma theme import "$ROOT/themes/paper" >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "importa un tema válido" "0" "$rc"
check "copia theme.jsonc" "1" "$([ -f "$CONFIG_DIR/luma/themes/paper/theme.jsonc" ] && echo 1 || echo 0)"

if run_luma theme import "$ROOT/themes/paper" >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "no pisa sin --force" "1" "$rc"

if run_luma theme import "$ROOT/themes/paper" --force >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "reemplaza con --force" "0" "$rc"
check "deja backup fuera de themes" "1" "$(ls -d "$TMP/state/luma/theme-backups/paper.bak."* >/dev/null 2>&1 && echo 1 || echo 0)"
check "no deja backup dentro de themes" "0" "$(ls -d "$CONFIG_DIR/luma/themes/paper.bak."* >/dev/null 2>&1 && echo 1 || echo 0)"

mkdir -p "$TMP/roto"
printf '{ no jsonc\n' >"$TMP/roto/theme.jsonc"
if run_luma theme import "$TMP/roto" >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "rechaza un tema inválido" "1" "$rc"
check "no copia el inválido" "0" "$([ -e "$CONFIG_DIR/luma/themes/roto" ] && echo 1 || echo 0)"

if run_luma theme import "$CONFIG_DIR/luma/themes/paper" --force >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "no importa el destino sobre sí mismo" "1" "$rc"

if run_luma theme import "$ROOT/themes/neon/theme.jsonc" >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "importa un archivo suelto" "0" "$rc"
check "copia sus shaders" "1" "$([ -f "$CONFIG_DIR/luma/themes/neon/shaders/border.frag" ] && echo 1 || echo 0)"

mkdir -p "$TMP/linktheme"
sed 's/"id": "paper"/"id": "linktheme"/' "$ROOT/themes/paper/theme.jsonc" >"$TMP/linktheme/theme.jsonc"
ln -s /tmp "$TMP/linktheme/assets"
if run_luma theme import "$TMP/linktheme" >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "rechaza assets symlink" "1" "$rc"
check "no copia el symlink" "0" "$([ -e "$CONFIG_DIR/luma/themes/linktheme" ] && echo 1 || echo 0)"

mkdir -p "$TMP/linkshaders"
sed 's/"id": "paper"/"id": "linkshaders"/' "$ROOT/themes/paper/theme.jsonc" >"$TMP/linkshaders/theme.jsonc"
ln -s /tmp "$TMP/linkshaders/shaders"
if run_luma theme import "$TMP/linkshaders" >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "rechaza shaders symlink" "1" "$rc"
check "no copia shaders symlink" "0" "$([ -e "$CONFIG_DIR/luma/themes/linkshaders" ] && echo 1 || echo 0)"

mkdir -p "$TMP/linkbg/assets"
: >"$TMP/bg.png"
ln -s "$TMP/bg.png" "$TMP/linkbg/assets/bg.png"
sed 's/"id": "paper"/"id": "linkbg"/; s/"name": "Paper"/"name": "Link BG"/' \
  "$ROOT/themes/paper/theme.jsonc" >"$TMP/linkbg/theme.jsonc"
# inserta el background antes del cierre del objeto
sed -i '$d' "$TMP/linkbg/theme.jsonc"
printf ',\n  "background": { "image": "assets/bg.png" }\n}\n' >>"$TMP/linkbg/theme.jsonc"
if run_luma theme import "$TMP/linkbg" >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "rechaza background symlink" "1" "$rc"
check "no copia background symlink" "0" "$([ -e "$CONFIG_DIR/luma/themes/linkbg" ] && echo 1 || echo 0)"

mkdir -p "$TMP/linkfile"
ln -s "$ROOT/themes/paper/theme.jsonc" "$TMP/linkfile/theme.jsonc"
if run_luma theme import "$TMP/linkfile" >/dev/null 2>&1; then rc=0; else rc=$?; fi
check "rechaza theme.jsonc symlink" "1" "$rc"

printf 'themes-import.test.sh: %s passed, %s failed\n' "$((total - fail))" "$fail"
[ "$fail" -eq 0 ]
