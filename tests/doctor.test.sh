#!/bin/bash

# luma doctor: estado y dependencias. Usa un PATH falso para probar tanto lo
# presente como lo ausente sin depender de lo instalado en la máquina.

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -r "$TMP"' EXIT

NODE_BIN="$(command -v node)"
DIRNAME_BIN="$(command -v dirname)"

FULL="$TMP/full"
BARE="$TMP/bare"
mkdir -p "$FULL" "$BARE" "$TMP/home"
ln -s "$DIRNAME_BIN" "$FULL/dirname"
ln -s "$DIRNAME_BIN" "$BARE/dirname"

for tool in omarchy-shell fd bwrap node jq curl qrencode ffprobe ffmpeg pdfinfo identify stat head timeout xdg-open omarchy; do
  cat >"$FULL/$tool" <<'FAKE'
#!/bin/bash
exit 0
FAKE
  chmod +x "$FULL/$tool"
done

run_doctor() {
  local path="$1"
  shift
  HOME="$TMP/home" \
  XDG_CONFIG_HOME="$TMP/home/.config" \
  XDG_STATE_HOME="$TMP/home/.state" \
  PATH="$path" \
  "$ROOT/bin/luma" doctor "$@"
}

total=0
fail=0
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

json_tool() {
  "$NODE_BIN" -e 'process.stdout.write(String(JSON.parse(process.argv[1]).tools[process.argv[2]]))' "$1" "$2"
}

json_ok() {
  "$NODE_BIN" -e 'process.stdout.write(String(JSON.parse(process.argv[1]).ok))' "$1"
}

json_missing_len() {
  "$NODE_BIN" -e 'process.stdout.write(String(JSON.parse(process.argv[1]).missing.length))' "$1"
}

json_missing_has() {
  "$NODE_BIN" -e 'process.stdout.write(String(JSON.parse(process.argv[1]).missing.includes(process.argv[2])))' "$1" "$2"
}

if full_json="$(run_doctor "$FULL" --json)"; then full_rc=0; else full_rc=$?; fi
check "doctor --json sale con 0" "0" "$full_rc"
check "detecta fd" "true" "$(json_tool "$full_json" fd)"
check "detecta bwrap" "true" "$(json_tool "$full_json" bwrap)"
check "todo presente deja ok" "true" "$(json_ok "$full_json")"
check "no falta nada" "0" "$(json_missing_len "$full_json")"

if bare_json="$(run_doctor "$BARE" --json)"; then bare_rc=0; else bare_rc=$?; fi
check "faltar core sale con 1" "1" "$bare_rc"
check "sin fd lo marca ausente" "false" "$(json_tool "$bare_json" fd)"
check "sin bwrap lo marca ausente" "false" "$(json_tool "$bare_json" bwrap)"
check "faltar core deja ok en false" "false" "$(json_ok "$bare_json")"
check "lista fd entre los que faltan" "true" "$(json_missing_has "$bare_json" fd)"

if bogus_out="$(run_doctor "$FULL" --bogus 2>&1)"; then bogus_rc=0; else bogus_rc=$?; fi
check "doctor rechaza una opción desconocida" "1" "$bogus_rc"
check "doctor explica el uso" "true" \
  "$([[ "$bogus_out" == *"uso: luma doctor"* ]] && printf true || printf false)"

printf 'doctor.test.sh: %s passed, %s failed\n' "$((total - fail))" "$fail"
[ "$fail" -eq 0 ]
