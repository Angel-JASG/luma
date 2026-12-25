#!/bin/bash

# Luma — local verification. No CI, no runners, no network: everything here
# runs on the machine that owns the plugin.

set -euo pipefail
cd "$(dirname "$0")/.."

echo "· lógica pura"
node tests/greeting.test.js
node tests/apps.test.js
node tests/agents.test.js
node tests/browsers.test.js
node tests/commands.test.js
node tests/extensions.test.js
node tests/extensions-host.test.js
node tests/locale.test.js
node tests/calc.test.js
node tests/jsonc.test.js
node tests/color.test.js
node tests/theme-schema.test.js
node tests/theme-spec.test.js
node tests/router.test.js
node tests/dmenu.test.js
node tests/currency.test.js
node tests/currency-expression.test.js
node tests/files.test.js
node tests/presentation.test.js
node tests/appearance.test.js
node tests/themes-list.test.js
node tests/themes-index.test.js
node tests/settings.test.js
node tests/presets.test.js
node tests/preview.test.js
node tests/highlight.test.js
node tests/themes.test.js
node tests/config.test.js
node tests/omarchy-menu.test.js
node tests/units.test.js
node tests/duration.test.js
node tests/timezones.test.js
node contract/generate-vectors.js --check
node tests/vectors.test.js
node tests/desktop-apps.test.js
node tests/host-theme.test.js
node tests/host-icons.test.js
bash tests/host.test.sh
bash tests/cli.test.sh
bash tests/doctor.test.sh
bash tests/toggle.test.sh
bash tests/install.test.sh
bash tests/update.test.sh
bash tests/theme-validate.test.sh
bash tests/themes-import.test.sh

echo
echo "· contrato del plugin"
omarchy plugin validate .

echo
echo "· atajo y blur (sólo lectura)"
bash -n bin/luma

echo
echo "todo en verde"
