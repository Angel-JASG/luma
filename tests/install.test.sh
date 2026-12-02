#!/bin/bash

# Instalación con retorno: backups, hashes, keybind y restauración exacta.
# Trabaja sobre un HOME temporal; no toca la configuración real.

set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -r "$TMP"' EXIT

HOME_DIR="$TMP/home"
CONFIG_DIR="$HOME_DIR/.config"
STATE_DIR="$HOME_DIR/.local/state"
DATA_DIR="$HOME_DIR/.local/share"
FAKE_BIN="$TMP/bin"
mkdir -p "$CONFIG_DIR/hypr" "$CONFIG_DIR/luma" "$HOME_DIR/.local/bin" "$FAKE_BIN"

cat >"$FAKE_BIN/hyprctl" <<'FAKE'
#!/bin/bash
exit 0
FAKE
chmod +x "$FAKE_BIN/hyprctl"

run_luma() {
  HOME="$HOME_DIR" \
  XDG_CONFIG_HOME="$CONFIG_DIR" \
  XDG_STATE_HOME="$STATE_DIR" \
  XDG_DATA_HOME="$DATA_DIR" \
  PATH="$FAKE_BIN:/usr/bin:/bin" \
  "$ROOT/bin/luma" "$@"
}

sha256_of() {
  sha256sum "$1" | cut -d' ' -f1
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

check_file() {
  local label="$1" file="$2"
  if [[ -f "$file" ]]; then echo "ok   $label"; else echo "FAIL $label"; fail=$((fail + 1)); fi
}

check_absent() {
  local label="$1" file="$2"
  if [[ ! -e "$file" ]]; then echo "ok   $label"; else echo "FAIL $label"; fail=$((fail + 1)); fi
}

bindings="$CONFIG_DIR/hypr/bindings.lua"
config="$CONFIG_DIR/luma/config.json"
bin_dir="$HOME_DIR/.local/bin"
shim="$bin_dir/omarchy-menu-select"

cat >"$bindings" <<'LUA'
o.bind("SUPER + SPACE", "Omarchy menu", { menu = "root" })
o.bind("SUPER + Q", "Custom", "true")
-- >>> luma keybind (managed by luma; remove with: luma remove-keybind)
o.bind("ALT + SPACE", "Luma", "omarchy-shell shell toggle angel-jasg.luma")
-- <<< luma keybind
LUA
printf '{"theme":"graphite"}\n' >"$config"
printf '#!/bin/bash\nprintf "shim original\\n"\n' >"$shim"
printf '#!/bin/bash\nprintf "luma original\\n"\n' >"$bin_dir/luma"
chmod +x "$shim" "$bin_dir/luma"

config_hash="$(sha256_of "$config")"
bindings_hash="$(sha256_of "$bindings")"

# 1. Instalación.
run_luma install >/tmp/luma-install.out
check_file "instala luma" "$bin_dir/luma"
check_file "instala luma-toggle" "$bin_dir/luma-toggle"
check_file "instala shim select" "$shim"
check_file "instala shim input" "$bin_dir/omarchy-menu-input"
check "config intacto al instalar" "$config_hash" "$(sha256_of "$config")"
check "keybind SUPER + SPACE" "si" "$(grep -q 'o.rebind("SUPER + SPACE", "Luma", "luma-toggle")' "$bindings" && echo si || echo no)"
check "bloque anterior reemplazado" "0" "$(grep -c 'ALT + SPACE' "$bindings" || true)"
check_file "manifiesto" "$STATE_DIR/luma/install/manifest.tsv"

# 2. No se reinstala encima.
if run_luma install >/dev/null 2>&1; then
  check "reinstalar falla" "1" "0"
else
  check "reinstalar falla" "1" "1"
fi

# 3. El usuario cambia el tema después de instalar.
printf '{"theme":"glass"}\n' >"$config"

# 4. Desinstalación: hash exacto y archivos previos restaurados.
run_luma uninstall >/tmp/luma-uninstall.out
check "config vuelve al hash previo" "$config_hash" "$(sha256_of "$config")"
check "keybind vuelve al hash previo" "$bindings_hash" "$(sha256_of "$bindings")"
check "luma original restaurado" "luma original" "$("$bin_dir/luma")"
check "shim original restaurado" "shim original" "$("$shim")"
check_absent "luma-toggle retirado" "$bin_dir/luma-toggle"
check_absent "shim input retirado" "$bin_dir/omarchy-menu-input"
check_absent "estado retirado" "$STATE_DIR/luma/install"

# 5. Desinstalar dos veces falla.
if run_luma uninstall >/dev/null 2>&1; then
  check "segundo uninstall falla" "1" "0"
else
  check "segundo uninstall falla" "1" "1"
fi

# 6. Rollback conserva el estado y también restaura el hash.
run_luma install >/dev/null
printf '{"theme":"linear"}\n' >"$config"
run_luma rollback >/tmp/luma-rollback.out
check "rollback restaura config" "$config_hash" "$(sha256_of "$config")"
check "rollback conserva estado" "si" "$([[ "$(cat "$STATE_DIR/luma/install/status")" == "rolledback" ]] && echo si || echo no)"

# 7. Tras rollback, instalar de nuevo archiva el estado anterior.
run_luma install >/dev/null
check "reinstala tras rollback" "si" "$([[ -f "$STATE_DIR/luma/install/manifest.tsv" ]] && echo si || echo no)"

# Limpieza final.
run_luma uninstall >/dev/null

if ((fail > 0)); then
  echo "install.test.sh: $fail failed"
  exit 1
fi

echo "install.test.sh: 20 passed, 0 failed"
