#!/bin/bash

# Luma: comprobación local, sin CI. Une los tests con las comprobaciones que
# antes se hacían a mano: sintaxis de JS y de bash, JSON válido, espacios
# finales, guiones largos en documentos nuevos y contrato del plugin.

set -uo pipefail
cd "$(dirname "$0")/.."

fail=0

step() { printf "\n· %s\n" "$*"; }
ok() { printf "  ok %s\n" "$*"; }
bad() { printf "  FAIL %s\n" "$*"; fail=$((fail + 1)); }
warn() { printf "  aviso %s\n" "$*"; }

step "tests y contrato del plugin"
if ./tests/run-all.sh; then
  ok "tests"
else
  bad "tests"
fi

step "sintaxis de JavaScript"
while IFS= read -r file; do
  if node --check "$file" >/dev/null 2>&1; then
    :
  else
    bad "sintaxis: $file"
  fi
done < <(find core tests scripts contract -name '*.js' -type f 2>/dev/null | sort)

step "sintaxis de QML"
# Qt5 y Qt6 instalan binarios con el mismo nombre. El de Qt5 no entiende los
# imports ni el pragma de Qt6, asi que se prefiere siempre el binario de Qt6.
if [ -x /usr/lib/qt6/bin/qmllint ]; then
  qml_lint=/usr/lib/qt6/bin/qmllint
else
  qml_lint="$(command -v qmllint 2>/dev/null || true)"
fi
if [ -n "$qml_lint" ]; then
  omarchy_shell="${OMARCHY_PATH:-/usr/share/omarchy}/shell"
  # Qt busca <import>/qs/Commons, pero Omarchy instala el módulo en
  # shell/Commons. Un árbol temporal de enlaces permite resolver qs.*.
  qml_imports=$(mktemp -d)
  mkdir -p "$qml_imports/qs"
  ln -s "$omarchy_shell/Commons" "$qml_imports/qs/Commons"
  ln -s "$omarchy_shell/Ui" "$qml_imports/qs/Ui"
  if "$qml_lint" -I "$qml_imports" -I /usr/lib/qt6/qml \
    Luma.qml Strings.qml ui/*.qml host/qml/Main.qml >/tmp/luma-check-qml 2>&1; then
    ok "qmllint"
  else
    bad "qmllint"
    tail -40 /tmp/luma-check-qml
  fi
  rm -f "$qml_imports/qs/Commons" "$qml_imports/qs/Ui"
  rmdir "$qml_imports/qs" "$qml_imports"
else
  warn "qmllint no está instalado; se omite la sintaxis QML"
fi

step "temas de ejemplo"
# El gate del repo no debe depender de ~/.config/luma/themes: un tema roto del
# usuario no puede tumbar la verificación del proyecto. --repo mira solo themes/.
if node scripts/theme-validate.js --repo; then
  ok "theme validate --repo"
else
  bad "theme validate --repo"
fi

step "índice de temas"
if node scripts/themes-index.js --check; then
  ok "themes/index.json"
else
  bad "themes/index.json desfasado"
fi

step "JSON válido"
for file in manifest.json docs/config.example.json theme.schema.json themes/index.json i18n/*.json contract/vectors/*.json; do
  [ -f "$file" ] || continue
  if jq empty "$file" >/dev/null 2>&1; then
    :
  else
    bad "JSON: $file"
  fi
done

step "sintaxis de bash"
for file in bin/luma bin/luma-toggle bin/omarchy-menu-select bin/omarchy-menu-input scripts/check.sh tests/host.test.sh tests/cli.test.sh tests/doctor.test.sh tests/toggle.test.sh tests/install.test.sh tests/update.test.sh tests/theme-validate.test.sh tests/themes-import.test.sh; do
  [ -f "$file" ] || continue
  if bash -n "$file"; then
    :
  else
    bad "bash: $file"
  fi
done

step "espacios finales"
if git grep -n '[[:blank:]]$' -- '*.md' '*.qml' '*.js' '*.sh' '*.json' '*.jsonc' >/tmp/luma-check-whitespace 2>/dev/null; then
  bad "espacios finales"
  cat /tmp/luma-check-whitespace
else
  ok "sin espacios finales"
fi

step "guiones largos"
strict_docs=(AGENTS.md THIRD-PARTY.md contract/README.md docs/README.md docs/decisiones-seguridad.md docs/f1-plan.md docs/versionado.md docs/parity.md docs/theme-spec.md docs/extensions.md)
for file in "${strict_docs[@]}"; do
  [ -f "$file" ] || continue
  if grep -n '—' "$file" >/tmp/luma-check-dash 2>/dev/null; then
    bad "guion largo: $file"
    cat /tmp/luma-check-dash
  fi
done
if git grep -n '—' -- '*.md' ':!AGENTS.md' ':!docs/parity.md' >/tmp/luma-check-dash-old 2>/dev/null; then
  warn "guiones largos en documentos existentes; se limpian en la fase de repositorio"
fi

step "diff"
if git diff --check && git diff --cached --check; then
  ok "sin errores de espacio en el diff"
else
  bad "git diff --check"
fi

step "manifest"
if command -v omarchy >/dev/null 2>&1; then
  if omarchy plugin validate .; then
    ok "omarchy plugin validate"
  else
    bad "omarchy plugin validate"
  fi
else
  warn "omarchy no está en PATH; se omite plugin validate"
fi

if ((fail > 0)); then
  printf "\ncheck: %s fallo(s)\n" "$fail"
  exit 1
fi

printf "\ncheck: todo limpio\n"
