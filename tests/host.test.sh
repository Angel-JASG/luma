#!/bin/bash

# Compila el anfitrión F1 y comprueba el binario y la carga de QML sin Wayland.
# El directorio de build es privado y se retira al terminar, fuera del repo.

set -euo pipefail
cd "$(dirname "$0")/.."

if ! command -v cmake >/dev/null 2>&1 || ! command -v g++ >/dev/null 2>&1; then
  echo "aviso: falta cmake o g++; se omite el anfitrión"
  exit 0
fi

if ! find /usr/lib /usr/local/lib -name LayerShellQtConfig.cmake -print -quit 2>/dev/null | grep -q .; then
  echo "aviso: falta el paquete de desarrollo de layer-shell-qt; se omite el anfitrión"
  exit 0
fi

# umask 022 prueba que 0700/0600 se fijan en código, no por herencia.
umask 022
build="$(mktemp -d /tmp/opencode/luma-host.XXXXXX)"
trap 'rm -rf -- "$build"' EXIT

if ! cmake -S host -B "$build" >/dev/null; then
  echo "FAIL: cmake no configuró host"
  exit 1
fi

cmake --build "$build" >/dev/null
mkdir -p "$build/Documents"
printf 'luma-qml-probe\n' > "$build/Documents/probe.txt"
"$build/luma-host" --version
HOME="$build" XDG_CONFIG_HOME="$build/.config" XDG_CACHE_HOME="$build/.cache" \
  XDG_STATE_HOME="$build/.local/state" "$build/luma-host" --check-qml
"$build/luma-host" --self-test
