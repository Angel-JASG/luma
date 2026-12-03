# AGENTS.md: Luma

Lanzador de comandos para `omarchy-shell` (Quickshell/QML + JS). No es una app independiente:
se instala como plugin (`manifest.json`, id `angel-jasg.luma`) y corre dentro del shell.

## Mapa

- `Luma.qml`: entrada `menu`/`overlay`. Contiene el estado, los procesos y las funciones del
  launcher; las dos `PanelWindow` viven en `ui/`. Ronda las 2100 líneas: las hojas van a `ui/`
  y la lógica pura a `core/`, pero no lo dividas de golpe.
- `Widget.qml`: referencia de un widget de barra que el manifiesto ya no expone; Luma no ocupa la barra.
- `assets/`: icono del proyecto (`luma.svg` y `luma.png`, 512×512).
- `ui/`: presentación pura (`GlassSurface`, `ResultList`, `ActionPreview`, `RevealText`,
  `ThemeCard`, `SettingsSections`, `SegmentedChoice`, `FeatureRow`, `SettingsFeatures`,
  `SettingsProviders`, `SettingsAbout`, `SettingsAppearance`, `SettingsWindow`, `LauncherWindow`).
- `core/*.js`: lógica pura, sin QML. Es lo único testeable fuera del shell.
- `bin/luma`: CLI delgada sobre IPC (`omarchy-shell shell toggle|summon|hide`); no compila.
  También implementa `select`/`input`, `install`/`uninstall`/`rollback` y los shims
  `bin/omarchy-menu-*` con fallback.
- `i18n/{en,es,es-MX}.json`: catálogos propios; `Strings.qml` resuelve exacto → base → inglés.
- `docs/00-investigacion.md`: hechos del shell. `docs/01-arquitectura-y-plan.md` es una
  **propuesta de fase 0**: menciona archivos que no existen (`Web.js`, `Agents.js`, `preview/`,
  `ui/CommandPreview.qml`) y una config en `shell.json` que el código ya no usa. Manda el código.
- `docs/parity.md`: comparación con `omarchy.menu`; se regenera con `node scripts/parity.js`.
- `docs/theme-spec.md`, `docs/theme-guide.md`, `theme.schema.json`, `themes/`: formato JSONC,
  guía práctica, esquema y diez temas de ejemplo. `core/ThemeSpec.js` es el intérprete; `scripts/theme-validate.js` valida.
- `core/Commands.js`, `core/Extensions.js`, `scripts/extensions-host.js`,
  `scripts/extension-runner.js`: comandos propios y extensiones con permisos. El host lanza un
  runner por extensión con `node --permission`; no hay eval en el shell.
- `examples/extensions/hello/`, `examples/commands.jsonc`: ejemplo funcional.

## Verificación (no hay CI)

```bash
./tests/run-all.sh                  # todos los tests + manifest + sintaxis del CLI
node tests/router.test.js           # un solo test (scripts node, sin runner ni package.json)
bash -n bin/luma                    # sólo sintaxis del CLI
omarchy plugin validate .           # contrato del plugin
omarchy-shell shell toggle angel-jasg.luma
journalctl --user -t omarchy-shell -n 100 | grep -i luma   # errores QML en carga real
luma theme validate --all           # esquema e intérprete de los diez temas
```

- `qmllint` no está en `PATH`; `scripts/check.sh` usa `/usr/lib/qt6/bin/qmllint` si existe.
  `shellcheck` no está: el CLI se valida con `bash -n`. La carga real se confirma en el journal.
- `run-all.sh` exige `omarchy` en `PATH`. Al añadir un `tests/*.test.js`, regístralo ahí a mano.
- `tests/menu.test.js` no está en `run-all.sh`: prueba `core/Menu.js`, legado que el QML ya no usa.
- Los tests evalúan `core/*.js` en un `vm` de node. Mantén esos módulos sin imports QML y con
  estilo ES5 (`var`, `function`); expón con `if (typeof module !== "undefined" && module.exports)`.

## Reglas que no se ven en el código

- **Config real:** `~/.config/luma/config.json` (lo escribe Ajustes con `JSON.stringify(..., null, 2)`).
  `~/.config/omarchy/shell.json` sólo aporta el `theme` de la entrada del plugin.
- **Features:** `Config.FEATURES` es la fuente de verdad. Al añadir una hay que tocar también
  `DEFAULTS`/`defaults()`, la UI de Ajustes (itera `Config.FEATURES`) y los catálogos i18n.
- **Temas:** cada built-in en `core/Themes.js` debe declarar **todos** los tokens de `TOKENS`;
  `tests/themes.test.js` fija la lista de ids. Un preset de usuario es `{base, overrides}`.
  `parts.list`, `geometry.rowJoin`/`rowGap`/`listRadius`/`listPadding` y los efectos de
  `parts.panel` (`specular`, `bevel`, `volume`, `sheen`, `sweep`, `stripe`, `glow.opacity`)
  son parte del contrato JSONC. La galería de Ajustes muestra `glass`, `omarchy` y los temas
  de usuario; el resto de built-ins sigue disponible como `extends`.
- **Router:** la prioridad de `IntentRouter.classify` es estricta y está testeada (alias de agente →
  shell → quicklink → QR → color → captura → web → unidades → hora → divisas → calc → apps/archivos).
  No la reordenes sin actualizar `tests/router.test.js`. Un texto libre nunca debe ejecutar nada.
- **Seguridad:** ejecución sólo por argv separado; prohibido `sh -c`, `eval`, `Function`. Todo texto
  de archivos/red/IPC va con `textFormat: Text.PlainText`. Previews de sólo lectura, texto máximo
  64 KB (`core/Preview.js`), sin ejecutar el archivo. Quicklinks sólo `http(s)`.
- **Idioma:** README, docs y descripciones de tests en español; los comentarios del código están
  mezclados (inglés en `core/`, español en partes del QML), así que sigue el archivo que edites.
  Las claves nuevas de UI van en `i18n/en.json` (fallback) y, si se traducen, también en
  `es.json`/`es-MX.json`.
- **Recarga:** con el plugin enlazado por symlink, los cambios de QML no se recargan solos:
  `omarchy restart shell`. El namespace de blur cubre `luma` y `luma-settings`.
- **Instalación:** `luma install` copia a `~/.local/bin`, escribe un bloque `o.rebind` en
  `~/.config/hypr/bindings.lua` y guarda backups con `sha256` en `$XDG_STATE_HOME/luma/install`.
  `uninstall`/`rollback` restauran el hash exacto. No toques `~/.local/share/omarchy`.
- **Arranque:** el manifiesto usa `keepLoaded: false`; el overlay se carga bajo demanda y
  `bin/luma-toggle` cae a `omarchy-menu` si Luma no responde.
- **Temas JSONC:** sin código; un tema inválido se descarta y el built-in sigue. Al tocar
  `core/ThemeSpec.js`, `theme.schema.json` o `themes/`, corre `luma theme validate --all` y
  `tests/theme-spec.test.js`.
