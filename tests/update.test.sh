#!/bin/bash

# `luma update`: actualiza el plugin con omarchy y refresca los binarios que
# gestiona `luma install`. Trabaja sobre un HOME temporal y un omarchy falso.

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -r "$TMP"' EXIT

PLUGIN="$TMP/plugin"
HOME_DIR="$TMP/home"
CONFIG_DIR="$HOME_DIR/.config"
STATE_DIR="$HOME_DIR/.local/state"
BIN_DIR="$HOME_DIR/.local/bin"
FAKE_BIN="$TMP/bin"
mkdir -p "$PLUGIN/bin" "$CONFIG_DIR/omarchy/plugins/angel-jasg.luma" \
  "$STATE_DIR/luma/install" "$BIN_DIR" "$FAKE_BIN"
git -C "$CONFIG_DIR/omarchy/plugins/angel-jasg.luma" init -q
git -C "$CONFIG_DIR/omarchy/plugins/angel-jasg.luma" remote add origin \
  https://example.invalid/luma.git

cp "$ROOT/bin/luma" "$PLUGIN/bin/luma"
cp "$ROOT/bin/luma-toggle" "$PLUGIN/bin/luma-toggle"
cp "$ROOT/bin/omarchy-menu-select" "$PLUGIN/bin/omarchy-menu-select"
cp "$ROOT/bin/omarchy-menu-input" "$PLUGIN/bin/omarchy-menu-input"
printf '{"schemaVersion":1,"id":"angel-jasg.luma"}\n' >"$PLUGIN/manifest.json"
printf 'installed\n' >"$STATE_DIR/luma/install/status"
: >"$STATE_DIR/luma/install/manifest.tsv"
printf '#!/bin/bash\nprintf "old luma\\n"\n' >"$BIN_DIR/luma"
printf '#!/bin/bash\nprintf "old toggle\\n"\n' >"$BIN_DIR/luma-toggle"
printf '#!/bin/bash\nprintf "old select\\n"\n' >"$BIN_DIR/omarchy-menu-select"
printf '#!/bin/bash\nprintf "old input\\n"\n' >"$BIN_DIR/omarchy-menu-input"
chmod +x "$BIN_DIR"/*

cat >"$FAKE_BIN/omarchy" <<FAKE
#!/bin/bash
if [[ "\${1:-}" == "plugin" && "\${2:-}" == "update" ]]; then
  printf '%s\n' "\$*" >>"$TMP/update.log"
  printf '#!/bin/bash\nprintf "new toggle\\\\n"\n' >"$PLUGIN/bin/luma-toggle"
  exit 0
fi
exit 1
FAKE
chmod +x "$FAKE_BIN/omarchy"

run_luma() {
  HOME="$HOME_DIR" \
  XDG_CONFIG_HOME="$CONFIG_DIR" \
  XDG_STATE_HOME="$STATE_DIR" \
  PATH="$FAKE_BIN:$BIN_DIR:/usr/bin:/bin" \
  "$PLUGIN/bin/luma" "$@"
}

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

output="$(run_luma update)"
check "llama a omarchy plugin update --yes" "plugin update angel-jasg.luma --yes" \
  "$(cat "$TMP/update.log")"
check "avisa de la actualización" "1" "$(printf '%s\n' "$output" | grep -c 'Plugin y binarios al día')"
check "refresca luma" "si" "$(cmp -s "$PLUGIN/bin/luma" "$BIN_DIR/luma" && echo si || echo no)"
check "refresca luma-toggle" "new toggle" "$("$BIN_DIR/luma-toggle")"

# Sin instalación gestionada no toca los binarios existentes.
rm -f "$STATE_DIR/luma/install/status"
printf '#!/bin/bash\nprintf "old luma\\n"\n' >"$BIN_DIR/luma"
chmod +x "$BIN_DIR/luma"
output="$(run_luma update)"
check "sin install no copia" "old luma" "$("$BIN_DIR/luma")"
check "sin install sugiere install-cli" "1" "$(printf '%s\n' "$output" | grep -c 'install-cli')"

# Un remoto http:// no debe ni llegar a omarchy plugin update.
: >"$TMP/update.log"
git -C "$CONFIG_DIR/omarchy/plugins/angel-jasg.luma" remote set-url origin \
  http://example.invalid/luma.git
set +e
run_luma update >/dev/null 2>&1
code=$?
set -e
check "rechaza remoto http" "1" "$code"
check "no actualiza con http" "" "$(cat "$TMP/update.log")"

if ((fail > 0)); then
  echo "update.test.sh: $fail failed"
  exit 1
fi

echo "update.test.sh: 8 passed, 0 failed"
