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
# El remoto se simula con un repo local: el test no depende de la red, pero
# fetch recibe la misma URL https que valida check_remote.
LOCAL_REMOTE="$TMP/remote"
git init -q "$LOCAL_REMOTE"
git -C "$LOCAL_REMOTE" config user.email test@example.invalid
git -C "$LOCAL_REMOTE" config user.name test
printf '{"schemaVersion":1,"id":"angel-jasg.luma"}\n' >"$LOCAL_REMOTE/manifest.json"
mkdir -p "$LOCAL_REMOTE/bin"
cp "$ROOT/bin/luma" "$LOCAL_REMOTE/bin/luma"
printf '#!/bin/bash\nprintf "old toggle\\n"\n' >"$LOCAL_REMOTE/bin/luma-toggle"
chmod +x "$LOCAL_REMOTE/bin/luma-toggle"
git -C "$LOCAL_REMOTE" add manifest.json bin
git -C "$LOCAL_REMOTE" commit -q -m base

PLUGIN_REPO="$CONFIG_DIR/omarchy/plugins/angel-jasg.luma"
git clone -q "$LOCAL_REMOTE" "$PLUGIN_REPO"
git -C "$PLUGIN_REPO" remote set-url origin https://example.invalid/luma.git
git -C "$PLUGIN_REPO" config user.email test@example.invalid
git -C "$PLUGIN_REPO" config user.name test

printf 'nuevo\n' >"$LOCAL_REMOTE/remote-only.txt"
printf '#!/bin/bash\nprintf "new toggle\\n"\n' >"$LOCAL_REMOTE/bin/luma-toggle"
git -C "$LOCAL_REMOTE" add remote-only.txt bin/luma-toggle
git -C "$LOCAL_REMOTE" commit -q -m remoto

# git falso: desvía fetch al repo local y registra la URL que recibió.
cat >"$FAKE_BIN/git" <<FAKE
#!/bin/bash
if [[ "\${1:-}" == "-C" && "\${3:-}" == "fetch" ]]; then
  printf '%s\n' "\${*:4}" >>"$TMP/fetch.log"
  exec /usr/bin/git -C "\$2" fetch --quiet "$LOCAL_REMOTE" HEAD
fi
if [[ "\${1:-}" == "-C" && "\${3:-}" == "log" && -f "$TMP/break_log" ]]; then
  exit 1
fi
exec /usr/bin/git "\$@"
FAKE
chmod +x "$FAKE_BIN/git"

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
  if [[ -f "$TMP/diverge" ]]; then
    # omarchy trae un commit local distinto del revisado.
    printf 'divergente\n' >"$PLUGIN_REPO/diverge.txt"
    /usr/bin/git -C "$PLUGIN_REPO" add diverge.txt
    /usr/bin/git -C "$PLUGIN_REPO" commit -q -m divergente || exit 1
  else
    /usr/bin/git -C "$PLUGIN_REPO" merge --ff-only FETCH_HEAD >/dev/null 2>&1 || exit 1
  fi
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

output="$(run_luma update --yes)"
check "llama a omarchy plugin update --yes" "plugin update angel-jasg.luma --yes" \
  "$(cat "$TMP/update.log")"
check "muestra los commits pendientes" "1" \
  "$(printf '%s\n' "$output" | grep -c 'commits pendientes')"
check "avisa de la actualización" "1" "$(printf '%s\n' "$output" | grep -c 'Plugin y binarios al día')"
check "refresca luma" "si" "$(cmp -s "$PLUGIN_REPO/bin/luma" "$BIN_DIR/luma" && echo si || echo no)"
check "refresca luma-toggle" "new toggle" "$("$BIN_DIR/luma-toggle")"

# Sin commits nuevos no exige terminal ni --yes.
set +e
output="$(run_luma update </dev/null 2>&1)"
code=$?
set -e
check "sin commits exit 0" "0" "$code"
check "sin commits avisa" "1" "$(printf '%s\n' "$output" | grep -c 'sin commits nuevos')"
check "plugin queda en el commit revisado" "si" \
  "$([[ "$(git -C "$PLUGIN_REPO" rev-parse HEAD)" = \
        "$(git -C "$PLUGIN_REPO" rev-parse FETCH_HEAD)" ]] && echo si || echo no)"

# Un binario hostil sin commitear no se instala: se lee del commit revisado.
printf '#!/bin/bash\nprintf "hostil\\n"\n' >"$PLUGIN_REPO/bin/luma-toggle"
chmod +x "$PLUGIN_REPO/bin/luma-toggle"
printf '#!/bin/bash\nprintf "new toggle\\n"\n' >"$BIN_DIR/luma-toggle"
chmod +x "$BIN_DIR/luma-toggle"
run_luma update --yes >/dev/null
check "no copia binario sin commitear" "new toggle" "$("$BIN_DIR/luma-toggle")"

# Sin instalación gestionada no toca los binarios existentes.
rm -f "$STATE_DIR/luma/install/status"
printf '#!/bin/bash\nprintf "old luma\\n"\n' >"$BIN_DIR/luma"
chmod +x "$BIN_DIR/luma"
output="$(run_luma update --yes)"
check "sin install no copia" "old luma" "$("$BIN_DIR/luma")"
check "sin install sugiere install-cli" "1" "$(printf '%s\n' "$output" | grep -c 'install-cli')"

# Un remoto http:// no debe ni llegar a omarchy plugin update.
: >"$TMP/update.log"
git -C "$CONFIG_DIR/omarchy/plugins/angel-jasg.luma" remote set-url origin \
  http://example.invalid/luma.git
set +e
run_luma update --yes >/dev/null 2>&1
code=$?
set -e
check "rechaza remoto http" "1" "$code"
check "no actualiza con http" "" "$(cat "$TMP/update.log")"

# Nuevo commit remoto para que el caso sin terminal tenga algo que aplicar.
printf 'otro\n' >"$LOCAL_REMOTE/otro.txt"
git -C "$LOCAL_REMOTE" add otro.txt
git -C "$LOCAL_REMOTE" commit -q -m otro

# Sin --yes y sin terminal, no se asume la actualización.
git -C "$PLUGIN_REPO" remote set-url origin https://example.invalid/luma.git
: >"$TMP/update.log"
set +e
output="$(run_luma update </dev/null 2>&1)"
code=$?
set -e
check "sin --yes sin tty falla" "1" "$code"
check "pide --yes explícito" "1" "$(printf '%s\n' "$output" | grep -c 'luma update --yes')"
check "sin --yes no actualiza" "" "$(cat "$TMP/update.log")"
check "fetch usa la URL validada" "si" \
  "$(grep -q 'https://example.invalid/luma.git' "$TMP/fetch.log" && echo si || echo no)"

# Si omarchy trae otro commit distinto del revisado, se detecta y no se copian
# los binarios aunque el checkout ya haya avanzado.
: >"$TMP/diverge"
printf '#!/bin/bash\nprintf "old toggle\\n"\n' >"$BIN_DIR/luma-toggle"
chmod +x "$BIN_DIR/luma-toggle"
# Con instalación gestionada, sin el guard este binario hostil se copiaría.
printf '#!/bin/bash\nprintf "hostil\\n"\n' >"$PLUGIN_REPO/bin/luma-toggle"
chmod +x "$PLUGIN_REPO/bin/luma-toggle"
printf 'installed\n' >"$STATE_DIR/luma/install/status"
set +e
output="$(run_luma update --yes 2>&1)"
code=$?
set -e
check "commit distinto rechazado" "1" "$code"
check "avisa del commit distinto" "1" "$(printf '%s\n' "$output" | grep -c 'commit distinto')"
check "sin binarios nuevos" "old toggle" "$("$BIN_DIR/luma-toggle")"

# Si git no puede listar commits, no se salta la confirmación.
: >"$TMP/break_log"
: >"$TMP/update.log"
set +e
output="$(run_luma update </dev/null 2>&1)"
code=$?
set -e
check "git log roto falla" "1" "$code"
check "git log roto avisa" "1" "$(printf '%s\n' "$output" | grep -c 'no puedo listar commits')"
check "git log roto no actualiza" "" "$(cat "$TMP/update.log")"
rm -f "$TMP/break_log"

if ((fail > 0)); then
  echo "update.test.sh: $fail failed"
  exit 1
fi

echo "update.test.sh: 23 passed, 0 failed"
