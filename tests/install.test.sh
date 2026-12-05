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
  PATH="$FAKE_BIN:$HOME_DIR/.local/bin:/usr/bin:/bin" \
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

mkdir -p "$TMP/dotfiles"
cat >"$TMP/dotfiles/bindings.lua" <<'LUA'
o.bind("SUPER + SPACE", "Omarchy menu", { menu = "root" })
o.bind("SUPER + Q", "Custom", "true")
-- >>> luma keybind (managed by luma; remove with: luma remove-keybind)
o.bind("ALT + SPACE", "Luma", "omarchy-shell shell toggle angel-jasg.luma")
-- <<< luma keybind
LUA
ln -s "$TMP/dotfiles/bindings.lua" "$bindings"
printf '{"theme":"graphite"}\n' >"$config"
printf '#!/bin/bash\nprintf "shim original\\n"\n' >"$shim"
printf '#!/bin/bash\nprintf "luma original\\n"\n' >"$bin_dir/luma"
chmod +x "$shim" "$bin_dir/luma"

config_hash="$(sha256_of "$config")"
bindings_hash="$(sha256_of "$bindings")"

# 1. Instalación.
run_luma install >$TMP/install.out
check_file "instala luma" "$bin_dir/luma"
check_file "instala luma-toggle" "$bin_dir/luma-toggle"
check_file "instala shim select" "$shim"
check_file "instala shim input" "$bin_dir/omarchy-menu-input"
check "config intacto al instalar" "$config_hash" "$(sha256_of "$config")"
check "keybind SUPER + SPACE" "si" "$(grep -q 'o.rebind("SUPER + SPACE", "Luma", ".*luma-toggle")' "$bindings" && echo si || echo no)"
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
run_luma uninstall >$TMP/uninstall.out
check "config vuelve al hash previo" "$config_hash" "$(sha256_of "$config")"
check "keybind vuelve al hash previo" "$bindings_hash" "$(sha256_of "$bindings")"
check "luma original restaurado" "luma original" "$("$bin_dir/luma")"
check "shim original restaurado" "shim original" "$("$shim")"
check_absent "luma-toggle retirado" "$bin_dir/luma-toggle"
check_absent "shim input retirado" "$bin_dir/omarchy-menu-input"
check_absent "estado retirado" "$STATE_DIR/luma/install"
check "bindings sigue siendo symlink" "si" "$([[ -L "$bindings" ]] && echo si || echo no)"

# 5. Con Luma instalado, setup-keybind no pisa el wrapper.
run_luma install >/dev/null
if run_luma setup-keybind "SUPER + ALT + L" >/dev/null 2>&1; then
  check "setup-keybind bloqueado" "1" "0"
else
  check "setup-keybind bloqueado" "1" "1"
fi
run_luma uninstall >/dev/null

# 6. Desinstalar dos veces falla.
if run_luma uninstall >/dev/null 2>&1; then
  check "segundo uninstall falla" "1" "0"
else
  check "segundo uninstall falla" "1" "1"
fi

# 7. Rollback conserva el estado y también restaura el hash.
run_luma install >/dev/null
printf '{"theme":"linear"}\n' >"$config"
run_luma rollback >$TMP/rollback.out
check "rollback restaura config" "$config_hash" "$(sha256_of "$config")"
check "rollback conserva estado" "si" "$([[ "$(cat "$STATE_DIR/luma/install/status")" == "rolledback" ]] && echo si || echo no)"

# 8. Tras rollback, instalar de nuevo archiva el estado anterior.
run_luma install >/dev/null
check "reinstala tras rollback" "si" "$([[ -f "$STATE_DIR/luma/install/manifest.tsv" ]] && echo si || echo no)"

# 9. Un manifest.tsv forjado no puede restaurar una ruta arbitraria.
manifest_file="$STATE_DIR/luma/install/manifest.tsv"
cp "$manifest_file" "$TMP/manifest.clean"
printf 'intacto\n' >"$HOME_DIR/.bashrc"
bashrc_hash="$(sha256_of "$HOME_DIR/.bashrc")"
printf 'malicioso\n' >"$STATE_DIR/luma/install/backups/forged"
forged_hash="$(sha256_of "$STATE_DIR/luma/install/backups/forged")"
printf 'bin\t%s\t%s\t%s\t1\n' \
  "$HOME_DIR/.bashrc" "$STATE_DIR/luma/install/backups/forged" "$forged_hash" \
  >>"$manifest_file"
if run_luma uninstall >$TMP/forged.out 2>&1; then
  check "manifiesto forjado rechazado" "1" "0"
else
  check "manifiesto forjado rechazado" "1" "1"
fi
check ".bashrc intacto" "$bashrc_hash" "$(sha256_of "$HOME_DIR/.bashrc")"
cp "$TMP/manifest.clean" "$manifest_file"

# 10. Un symlink cambiado después de instalar no amplía la lista blanca.
cp "$config" "$TMP/config.saved"
mkdir -p "$HOME_DIR/.ssh"
printf 'clave real\n' >"$HOME_DIR/.ssh/authorized_keys"
key_hash="$(sha256_of "$HOME_DIR/.ssh/authorized_keys")"
mv "$config" "$TMP/config.link"
ln -s "$HOME_DIR/.ssh/authorized_keys" "$config"
printf 'malicioso\n' >"$STATE_DIR/luma/install/backups/forged2"
forged2_hash="$(sha256_of "$STATE_DIR/luma/install/backups/forged2")"
printf 'config\t%s\t%s\t%s\t1\n' \
  "$HOME_DIR/.ssh/authorized_keys" "$STATE_DIR/luma/install/backups/forged2" "$forged2_hash" \
  >>"$manifest_file"
if run_luma uninstall >$TMP/forged2.out 2>&1; then
  check "symlink cambiado rechazado" "1" "0"
else
  check "symlink cambiado rechazado" "1" "1"
fi
check "authorized_keys intacto" "$key_hash" "$(sha256_of "$HOME_DIR/.ssh/authorized_keys")"
cp "$TMP/manifest.clean" "$manifest_file"
cp "$TMP/config.saved" "$config"

# Limpieza final.
run_luma uninstall >/dev/null

if ((fail > 0)); then
  echo "install.test.sh: $fail failed"
  exit 1
fi

echo "install.test.sh: 26 passed, 0 failed"
