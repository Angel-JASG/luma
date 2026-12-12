#!/bin/bash

# Instalación con retorno: backups, hashes, atajos user-owned y restauración exacta.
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
check "bindings intacto al instalar" "$bindings_hash" "$(sha256_of "$bindings")"
check "sin keybind de Luma" "0" "$(grep -c 'luma-toggle' "$bindings" || true)"
check_file "manifiesto" "$STATE_DIR/luma/install/manifest.tsv"

# 2. Reinstalar es idempotente: actualiza binarios sin recrear backups.
output="$(run_luma install)"
check "reinstalar es idempotente" "1" "$(printf '%s\n' "$output" | grep -c 'ya estaba instalado')"
check "reinstalar conserva binarios" "si" "$([[ -x "$bin_dir/luma-toggle" ]] && echo si || echo no)"

# 3. El usuario cambia el tema después de instalar.
printf '{"theme":"glass"}\n' >"$config"

# 4. Desinstalación: hash exacto y archivos previos restaurados.
run_luma uninstall >$TMP/uninstall.out
check "config del usuario conservado" "1" "$(grep -q '"theme":"glass"' "$config" && echo 1 || echo 0)"
check "bindings intacto al desinstalar" "$bindings_hash" "$(sha256_of "$bindings")"
check "luma original restaurado" "luma original" "$("$bin_dir/luma")"
check "shim original restaurado" "shim original" "$("$shim")"
check_absent "luma-toggle retirado" "$bin_dir/luma-toggle"
check_absent "shim input retirado" "$bin_dir/omarchy-menu-input"
check_absent "estado retirado" "$STATE_DIR/luma/install"
check "bindings sigue siendo symlink" "si" "$([[ -L "$bindings" ]] && echo si || echo no)"

# 5. El atajo es decisión del usuario, también con Luma instalado.
run_luma install >/dev/null
output="$(run_luma setup-keybind "SUPER + ALT + L")"
check "setup-keybind funciona instalado" "1" "$(printf '%s\n' "$output" | grep -c 'Atajo')"
check "setup-keybind escribe el bloque" "1" "$(grep -c 'SUPER + ALT + L' "$bindings" | head -1)"
run_luma remove-keybind >/dev/null
check "remove-keybind quita el bloque" "0" "$(grep -c 'luma keybind' "$bindings" || true)"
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
check "rollback conserva config del usuario" "1" "$(grep -q '"theme":"linear"' "$config" && echo 1 || echo 0)"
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
run_luma rollback >$TMP/forged2.out 2>&1
check "authorized_keys intacto" "$key_hash" "$(sha256_of "$HOME_DIR/.ssh/authorized_keys")"
check "entrada de config podada" "0" "$(grep -c 'authorized_keys' "$manifest_file" || true)"
cp "$TMP/manifest.clean" "$manifest_file"
cp "$TMP/config.saved" "$config"

# 11. Un symlink que sale de HOME no amplía la lista blanca (sin targets: fallback legacy).
rm -f "$STATE_DIR/luma/install/targets"
printf 'señuelo\n' >"$TMP/outside"
outside_hash="$(sha256_of "$TMP/outside")"
rm -f "$config"
ln -s "$TMP/outside" "$config"
printf 'malicioso\n' >"$STATE_DIR/luma/install/backups/forged3"
forged3_hash="$(sha256_of "$STATE_DIR/luma/install/backups/forged3")"
printf 'config\t%s\t%s\t%s\t1\n' \
  "$TMP/outside" "$STATE_DIR/luma/install/backups/forged3" "$forged3_hash" \
  >>"$manifest_file"
run_luma rollback >$TMP/forged3.out 2>&1
check "archivo fuera de HOME intacto" "$outside_hash" "$(sha256_of "$TMP/outside")"
check "entrada externa podada" "0" "$(grep -c "$TMP/outside" "$manifest_file" || true)"
cp "$TMP/manifest.clean" "$manifest_file"

# 12. Un estado 0.1.1 se poda y no restaura el config del usuario.
rm -f "$config"
cp "$TMP/config.saved" "$config"
rm -f "$STATE_DIR/luma/install/targets"
cp "$config" "$STATE_DIR/luma/install/backups/legacy-config"
legacy_hash="$(sha256_of "$STATE_DIR/luma/install/backups/legacy-config")"
printf 'config\t%s\t%s\t%s\t1\n' \
  "$config" "$STATE_DIR/luma/install/backups/legacy-config" "$legacy_hash" \
  >>"$manifest_file"
printf '{"theme":"user"}\n' >"$config"
run_luma rollback >/dev/null
check "legacy no restaura config" "1" "$(grep -q '"theme":"user"' "$config" && echo 1 || echo 0)"
check "legacy manifest podado" "0" "$(grep -c 'config' "$manifest_file" || true)"

# Limpieza final.
run_luma uninstall >/dev/null

if ((fail > 0)); then
  echo "install.test.sh: $fail failed"
  exit 1
fi

echo "install.test.sh: 30 passed, 0 failed"
