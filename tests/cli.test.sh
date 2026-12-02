#!/bin/bash

# Protocolo de CLI de Luma: select, input y fallback a los binarios de Omarchy.
# Usa un omarchy-shell falso para capturar el payload sin abrir el lanzador.

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/good" "$TMP/bad" "$TMP/original"

cat >"$TMP/good/omarchy-shell" <<'FAKE'
#!/bin/bash
set -euo pipefail
if [[ "${1:-}" == "angel-jasg.luma" && "${2:-}" == "ping" ]]; then
  exit 0
fi
if [[ "${1:-}" == "-q" && "${2:-}" == "angel-jasg.luma" && "${3:-}" == "ping" ]]; then
  exit 0
fi
if [[ "${1:-}" == "shell" && "${2:-}" == "summon" ]]; then
  payload="${4:-}"
  printf '%s' "$payload" > "$LUMA_CAPTURE"
  selection="$(jq -r '.selectionFile' <<<"$payload")"
  done="$(jq -r '.doneFile' <<<"$payload")"
  if [[ "$(jq -r '.mode' <<<"$payload")" == "input" ]]; then
    printf 'texto libre\n' >"$selection"
  else
    printf 'Dos\tSegundo\n' >"$selection"
  fi
  : >"$done"
  exit 0
fi
exit 1
FAKE

cat >"$TMP/bad/omarchy-shell" <<'FAKE'
#!/bin/bash
exit 1
FAKE

cat >"$TMP/original/omarchy-menu-select" <<'FAKE'
#!/bin/bash
printf 'fallback:%s\n' "$*"
FAKE

cat >"$TMP/original/omarchy-menu-input" <<'FAKE'
#!/bin/bash
printf 'fallback-input:%s\n' "$*"
FAKE

chmod +x "$TMP/good/omarchy-shell" "$TMP/bad/omarchy-shell" \
  "$TMP/original/omarchy-menu-select" "$TMP/original/omarchy-menu-input"

fail=0
check() {
  local label="$1" expected="$2" actual="$3"
  if [[ "$actual" == "$expected" ]]; then
    echo "ok   $label"
  else
    echo "FAIL $label"
    echo "     expected: $expected"
    echo "     actual:   $actual"
    fail=$((fail + 1))
  fi
}

payload="$TMP/payload.json"

# 1. Selección simple: opciones con icono y subtexto.
actual="$(PATH="$TMP/good:$PATH" LUMA_CAPTURE="$payload" \
  "$ROOT/bin/luma" select "Elige" "Uno" $'I\tDos\tSegundo')"
check "select devuelve el valor sin icono" $'Dos\tSegundo' "$actual"
check "payload de select" "select|Elige|2|false" \
  "$(jq -r '[.mode, .prompt, (.options | length), .multiple] | join("|")' "$payload")"
check "opción con tabuladores intacta" "Uno,I	Dos	Segundo" \
  "$(jq -r '.options | join(",")' "$payload")"

# 2. Selección múltiple con selected, onChange, changeKey y medidas.
actual="$(PATH="$TMP/good:$PATH" LUMA_CAPTURE="$payload" \
  "$ROOT/bin/luma" select "Elige" "a" "b" -- --multiple --selected a \
  --on-change '["echo"]' --change-key k --width 420 --maxheight 300)"
check "select múltiple devuelve el archivo tal cual" $'Dos\tSegundo' "$actual"
check "payload múltiple" "true|a|echo|k|420|300" \
  "$(jq -r '[.multiple, (.selected | join(",")), (.onChange | join(",")), .changeKey, .width, .maxHeight] | join("|")' "$payload")"

# 3. Entrada de texto.
actual="$(PATH="$TMP/good:$PATH" LUMA_CAPTURE="$payload" \
  "$ROOT/bin/luma" input "Escribe" --width 400)"
check "input devuelve el texto" "texto libre" "$actual"
check "payload de input" "input|Escribe|400" \
  "$(jq -r '[.mode, .prompt, .width] | join("|")' "$payload")"

# 4. Sin Luma cargado, el binario original recibe los mismos argumentos.
actual="$(PATH="$TMP/bad:$PATH" OMARCHY_MENU_BIN="$TMP/original" \
  "$ROOT/bin/luma" select "Elige" "Uno")"
check "fallback de select" "fallback:Elige Uno" "$actual"
actual="$(PATH="$TMP/bad:$PATH" OMARCHY_MENU_BIN="$TMP/original" \
  "$ROOT/bin/luma" input "Escribe")"
check "fallback de input" "fallback-input:Escribe" "$actual"

# 5. El shim llama a luma cuando está al lado.
actual="$(PATH="$TMP/good:$PATH" LUMA_CAPTURE="$payload" \
  "$ROOT/bin/omarchy-menu-select" "Elige" "Uno")"
check "shim de select" $'Dos\tSegundo' "$actual"

if ((fail > 0)); then
  echo "cli.test.sh: $fail failed"
  exit 1
fi

echo "cli.test.sh: 10 passed, 0 failed"
