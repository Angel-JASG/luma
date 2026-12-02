#!/bin/bash

# Wrapper de SUPER+SPACE: responde con Luma o cae a omarchy.menu sin dejar al
# usuario sin lanzador. Usa un omarchy-shell falso para no abrir nada.

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -r "$TMP"' EXIT

mkdir -p "$TMP/good" "$TMP/unknown" "$TMP/slow" "$TMP/weird" "$TMP/no-shell"

cat >"$TMP/good/omarchy-shell" <<'FAKE'
#!/bin/bash
if [[ "${1:-}" == "shell" && "${2:-}" == "listPlugins" ]]; then
  printf '[{"id":"angel-jasg.luma","enabled":true}]\n'; exit 0
fi
if [[ "${1:-}" == "shell" && "${2:-}" == "ping" ]]; then printf 'ok\n'; exit 0; fi
if [[ "${1:-}" == "shell" && "${2:-}" == "toggle" ]]; then printf 'ok\n'; exit 0; fi
if [[ "${1:-}" == "shell" && "${2:-}" == "call" ]]; then printf 'ok\n'; exit 0; fi
if [[ "${1:-}" == "shell" && "${2:-}" == "hide" ]]; then exit 0; fi
exit 1
FAKE

cat >"$TMP/unknown/omarchy-shell" <<'FAKE'
#!/bin/bash
if [[ "${1:-}" == "shell" && "${2:-}" == "listPlugins" ]]; then
  printf '[{"id":"angel-jasg.luma","enabled":false}]\n'; exit 0
fi
if [[ "${1:-}" == "shell" && "${2:-}" == "ping" ]]; then printf 'ok\n'; exit 0; fi
if [[ "${1:-}" == "shell" && "${2:-}" == "hide" ]]; then exit 0; fi
exit 1
FAKE

cat >"$TMP/slow/omarchy-shell" <<'FAKE'
#!/bin/bash
if [[ "${1:-}" == "shell" && "${2:-}" == "listPlugins" ]]; then
  printf '[{"id":"angel-jasg.luma","enabled":true}]\n'; exit 0
fi
sleep 1
printf 'ok\n'
FAKE

mkdir -p "$TMP/weird"
cat >"$TMP/weird/omarchy-shell" <<'FAKE'
#!/bin/bash
if [[ "${1:-}" == "shell" && "${2:-}" == "listPlugins" ]]; then
  printf '[{"id":"angel-jasg.luma","enabled":true}]\n'; exit 0
fi
if [[ "${1:-}" == "shell" && "${2:-}" == "ping" ]]; then printf 'ok\n'; exit 0; fi
if [[ "${1:-}" == "shell" && "${2:-}" == "toggle" ]]; then printf 'unknown\n'; exit 0; fi
if [[ "${1:-}" == "shell" && "${2:-}" == "hide" ]]; then exit 0; fi
exit 1
FAKE

for dir in "$TMP/good" "$TMP/unknown" "$TMP/slow" "$TMP/weird"; do
  cat >"$dir/omarchy-menu" <<'FAKE'
#!/bin/bash
printf '%s\n' "$*" >> "$FALLBACK_LOG"
FAKE
done

cat >"$TMP/no-shell/omarchy-menu" <<'FAKE'
#!/bin/bash
printf '%s\n' "$*" >> "$FALLBACK_LOG"
FAKE

chmod +x "$TMP"/*/omarchy-shell "$TMP"/*/omarchy-menu 2>/dev/null || true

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

log="$TMP/fallback.log"

# 1. Luma responde: no se abre Omarchy.
: >"$log"
PATH="$TMP/good:$PATH" FALLBACK_LOG="$log" "$ROOT/bin/luma-toggle"
sleep 0.3
check "Luma responde" "" "$(cat "$log")"

# 2. El plugin devuelve unknown: se abre Omarchy.
: >"$log"
PATH="$TMP/unknown:$PATH" FALLBACK_LOG="$log" "$ROOT/bin/luma-toggle"
check "unknown cae a Omarchy" "toggle root" "$(cat "$log")"

# 3. El shell no responde en 300 ms: se abre Omarchy.
: >"$log"
PATH="$TMP/slow:$PATH" FALLBACK_LOG="$log" "$ROOT/bin/luma-toggle"
check "timeout cae a Omarchy" "toggle root" "$(cat "$log")"

# 4. Toggle devuelve unknown pero el plugin está habilitado: no se cae a Omarchy.
: >"$log"
PATH="$TMP/weird:$PATH" FALLBACK_LOG="$log" "$ROOT/bin/luma-toggle"
check "unknown no cierra Luma" "" "$(cat "$log")"

# 5. El hook de prueba fuerza el fallback sin deshabilitar el plugin.
: >"$log"
PATH="$TMP/good:$PATH" FALLBACK_LOG="$log" LUMA_FORCE_FALLBACK=1 "$ROOT/bin/luma-toggle"
check "fallback forzado" "toggle root" "$(cat "$log")"

# 6. Sin omarchy-shell: se abre Omarchy.
: >"$log"
PATH="$TMP/no-shell" FALLBACK_LOG="$log" "$ROOT/bin/luma-toggle"
check "sin shell cae a Omarchy" "toggle root" "$(cat "$log")"

if ((fail > 0)); then
  echo "toggle.test.sh: $fail failed"
  exit 1
fi

echo "toggle.test.sh: 6 passed, 0 failed"
