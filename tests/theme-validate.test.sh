#!/bin/bash

# La validación de temas rechaza shaders que salen del directorio del tema,
# incluso cuando el escape es un symlink en un directorio intermedio.

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
TMP2="$(mktemp -d)"
trap 'rm -r "$TMP" "$TMP2"' EXIT

mkdir -p "$TMP/config/luma/themes/symlink" "$TMP/outside"
cp "$ROOT/themes/neon/shaders/border.frag" "$TMP/outside/border.frag"
sed 's/"id": "neon"/"id": "symlink"/' "$ROOT/themes/neon/theme.jsonc" \
  >"$TMP/config/luma/themes/symlink/theme.jsonc"
ln -s "$TMP/outside" "$TMP/config/luma/themes/symlink/shaders"

set +e
output="$(XDG_CONFIG_HOME="$TMP/config" XDG_RUNTIME_DIR="$TMP" \
  node "$ROOT/scripts/theme-validate.js" --all 2>&1)"
code=$?
set -e

if [[ "$code" -ne 1 ]]; then
  echo "FAIL theme-validate.test.sh: se esperaba exit 1, fue $code"
  echo "$output"
  exit 1
fi

if [[ "$output" != *"sale del tema"* && "$output" != *"symlink"* ]]; then
  echo "FAIL theme-validate.test.sh: no se detectó el shader fuera del tema"
  echo "$output"
  exit 1
fi

echo "ok   shader fuera del tema rechazado"

# Un tema de usuario con el mismo id que uno del repo gana, no es duplicado.
mkdir -p "$TMP2/config/luma/themes"
cp -a "$ROOT/themes/neon" "$TMP2/config/luma/themes/neon"
set +e
output="$(XDG_CONFIG_HOME="$TMP2/config" XDG_RUNTIME_DIR="$TMP2" \
  node "$ROOT/scripts/theme-validate.js" --all 2>&1)"
code=$?
set -e
if [[ "$code" -ne 0 || "$output" != *"el tema de usuario reemplaza"* ]]; then
  echo "FAIL theme-validate.test.sh: el tema de usuario no reemplaza al del repo"
  echo "$output"
  exit 1
fi
echo "ok   tema de usuario reemplaza al del repo"

set +e
output="$(cd "$ROOT/themes/nocturne" && XDG_CONFIG_HOME="$TMP2/config" \
  node "$ROOT/scripts/theme-validate.js" theme.jsonc 2>&1)"
code=$?
set -e
if [[ "$code" -ne 0 || "$output" != *"ok   nocturne"* ]]; then
  echo "FAIL theme-validate.test.sh: no valida una ruta relativa"
  echo "$output"
  exit 1
fi
echo "ok   acepta una ruta relativa"

# --repo ignora los temas de usuario: el gate del repo no depende de ~/.config.
set +e
output="$(XDG_CONFIG_HOME="$TMP/config" XDG_RUNTIME_DIR="$TMP" \
  node "$ROOT/scripts/theme-validate.js" --repo 2>&1)"
code=$?
set -e
if [[ "$code" -ne 0 || "$output" == *"symlink"* ]]; then
  echo "FAIL theme-validate.test.sh: --repo no debe mirar los temas de usuario"
  echo "$output"
  exit 1
fi
if [[ "$output" != *"pixel-art"* || "$output" != *"13 tema(s)"* ]]; then
  echo "FAIL theme-validate.test.sh: --repo no validó los trece temas del repo"
  echo "$output"
  exit 1
fi
echo "ok   --repo ignora los temas de usuario y valida los trece"

echo "theme-validate.test.sh: 4 passed, 0 failed"
