# AGENTS.md: Luma

Lanzador de comandos para `omarchy-shell` (Quickshell/QML + JS). No es una app independiente:
se instala como plugin (`manifest.json`, id `angel-jasg.luma`) y corre dentro del shell.

## Mapa

- `Luma.qml`: entrada `menu`/`overlay`; ronda las 2200 líneas. Contiene el estado, los procesos
  y las funciones del launcher. Las dos `PanelWindow` viven en `ui/LauncherWindow.qml` y
  `ui/SettingsWindow.qml`. Las hojas nuevas van a `ui/` y la lógica pura a `core/`, pero no lo
  dividas de golpe.
- `assets/`: icono del proyecto (`luma.svg` y `luma.png`, 512×512), la fuente pixel
  `fonts/Silkscreen-Regular.ttf` con su licencia OFL y los logos de agentes en
  `agents/` con su `NOTICE.md`.
- `ui/`: presentación pura (`GlassSurface`, `GradientBorder`, `ResultList`, `ActionPreview`,
  `RevealText`, `ThemeCard`, `SettingsSections`, `SegmentedChoice`, `FeatureRow`,
  `SettingsFeatures`, `SettingsProviders`, `SettingsAbout`, `SettingsAppearance`,
  `SettingsWindow`, `LauncherWindow`). Recibe propiedades y emite señales; no lee el estado de
  `Luma.qml`.
- `core/*.js`: lógica pura, sin QML. ES5 (`var`, `function`) para que `tests/harness.js` la cargue
  en un `vm`; expón con `if (typeof module !== "undefined" && module.exports)`.
- `bin/luma`: CLI delgada sobre IPC (`omarchy-shell shell toggle|summon|hide`); no compila.
  También implementa `select`/`input`, `update`, `install`/`uninstall`/`rollback`, `install-cli`,
  `doctor`, `theme validate|import`, `setup-blur`/`remove-blur`,
  `setup-keybind`/`remove-keybind` y los shims `bin/omarchy-menu-*` con fallback.
- `i18n/{en,es,es-MX}.json`: catálogos propios; `Strings.qml` resuelve exacto → base → inglés.
- `docs/README.md`: índice único de documentos. `docs/versionado.md` fija el plan vigente y
  `docs/decisiones-seguridad.md` las decisiones de F0. `docs/00-investigacion.md` reúne hechos
  del shell y `docs/historial/01-arquitectura-y-plan.md` es la propuesta desfasada de fase 0
  (menciona archivos que no existen y un `keepLoaded` que el manifiesto ya no usa).
  `docs/parity.md` se regenera con `node scripts/parity.js`.
- `themes/` trae **trece** temas JSONC con identidad propia. `docs/theme-spec.md` define el
  formato, `docs/theme-guide.md` es la guía práctica, `theme.schema.json` el esquema,
  `core/ThemeSpec.js` el intérprete y `scripts/theme-validate.js` el validador.
  `scripts/themes-list.js` lista los curados del plugin y los del usuario; el de usuario gana
  por id. `themes/index.json` es el mismo catálogo curado ya resuelto y lo usa la galería
  cuando no hay Node; `scripts/themes-index.js` lo regenera y `--check` falla si está
  desfasado. No copies los curados a `~/.config`: se leen del plugin y se actualizan con él.
- `core/Commands.js`, `core/Extensions.js`, `scripts/extensions-host.js`,
  `scripts/extension-runner.js`: comandos propios y extensiones con permisos. El host lanza un
  runner por extensión con `node --permission` dentro de
  `bwrap --unshare-net --unshare-pid --die-with-parent` (obligatorio); no hay eval en el shell
  ni red para las extensiones.
- `host/`: anfitrión F1 (`luma-host 0.2.0-dev`) en C++ (`main.cpp`,
  `HostBridge.{hpp,cpp}`, `CMakeLists.txt`) con LayerShellQt y 13 hojas en
  `host/qml/`: `Main`, `Search`, `FilePreview`, `FilePreviewPane`, `ResultList`,
  `RevealText`, `Instant`, `ActionPreview`, `ActionFx`, `Settings`,
  `GlassSurface`, `ThemeBackground` y `MatrixRain`, sin Quickshell ni imports
  de Omarchy. `HostBridge` expone entorno, rutas, argv, archivos, `openPath()`
  bajo `bwrap`, `launchApp()` por argv validado, `resolveThemeBackground()`,
  `config()` con features, quicklinks y `animations`, y defaults acotados a QML;
  `Search` y `FilePreview` usan `core/Files.js` y `core/Preview.js`;
  `host/DesktopApps.js` ordena los `.desktop` de `HostBridge.desktopApps()`,
  y `HostBridge.theme()` entrega el catálogo, preset y JSONC del tema activo;
  `Main.qml` los resuelve con `host/Theme.js` y `core/ThemeSpec.js`, y
  `GlassSurface.qml` pinta los tokens del tema activo, `Icons.js` genera SVG
  teñidos, `appIconPath()` resuelve iconos XDG y `LumaImageProvider` sirve
  iconos y previews de imagen por fd verificado.
  0.1.4 sigue en `main` hasta 0.2.0; el corte y sus pendientes están en
  [`docs/f1-plan.md`](docs/f1-plan.md).
- `contract/`: casos, resolvedor y 136 vectores dorados de `core/` en Node.
  `contract/README.md` fija la regla de congelación; F3 debe reproducirlos.
- `examples/extensions/hello/`, `examples/commands.jsonc`: ejemplo funcional.

## Verificación (no hay CI)

```bash
./scripts/check.sh                  # gate completo: suite, qmllint, JSON, bash, espacios, guiones y manifest
./tests/run-all.sh                  # sólo la suite (también ejecuta omarchy plugin validate)
node tests/router.test.js           # un solo test (scripts node, sin runner ni package.json)
node contract/generate-vectors.js --check # vectores sin desfase
node tests/vectors.test.js          # oráculo core/ contra contract/vectors/
bash tests/host.test.sh             # compila host/ y corre --version, --check-qml y --self-test
bash -n bin/luma                    # sólo sintaxis del CLI
omarchy plugin validate .           # contrato del plugin
omarchy-shell shell toggle angel-jasg.luma
journalctl --user -t omarchy-shell -n 100 | grep -i luma   # errores QML en carga real
./bin/luma theme validate --repo    # esquema e intérprete de los trece temas del plugin
node scripts/themes-index.js --check # galería sin Node: índice al día
```

- `check.sh` exige `jq` y `omarchy`; `run-all.sh` llama a `omarchy plugin validate .`, así que
  falla sin `omarchy`. `qmllint` se busca en `PATH` y luego en `/usr/lib/qt6/bin`; sin él sólo
  avisa. `shellcheck` no está: el CLI se valida con `bash -n`.
- `check.sh` rechaza espacios finales y guiones largos en los documentos listados en
  `strict_docs` (`scripts/check.sh`); no los metas al editar. También corre `git diff --check`.
- `run-all.sh` ya incluye todos los `tests/*.test.js`. Al añadir uno, regístralo ahí a mano: no
  hay runner que los descubra.
- `qmllint` no valida la carga real: confírmala con `omarchy restart shell` y el journal.
- `tests/host.test.sh` avisa y omite la compilación si faltan `cmake`, `g++` o
  `LayerShellQtConfig.cmake`; si están, un fallo de build o de carga QML rompe el gate.
- `tests/harness.js` evalúa `core/*.js` en un `vm`. Mantén esos módulos sin imports QML ni APIs de
  Quickshell; los tests sí pueden usar JS moderno.

## Reglas que no se ven en el código

- **Config real:** `~/.config/luma/config.json` (lo escribe Ajustes con `JSON.stringify(..., null, 2)`).
  `~/.config/omarchy/shell.json` sólo aporta el `theme` de la entrada del plugin.
- **Features:** `Config.FEATURES` es la fuente de verdad. Al añadir una hay que tocar también
  `DEFAULTS`/`defaults()`, la UI de Ajustes (itera `Config.FEATURES`) y los catálogos i18n;
  `defaults()` deja todas activas.
- **Temas:** cada built-in en `core/Themes.js` debe declarar **todos** los tokens de `TOKENS`;
  `tests/themes.test.js` fija la lista de ids. Un preset de usuario es `{base, overrides}`; un
  tema suelto va en `~/.config/luma/themes/<id>/theme.jsonc`. `parts.list`,
  `geometry.rowJoin`/`rowGap`/`listRadius`/`listPadding`/`previewPadding` y los efectos de `parts.panel`
  (`specular`, `bevel`, `volume`, `sheen`, `sweep`, `stripe`, `glow.opacity`,
  `borderGradient.colors`/`speed`/`glow`) son parte del contrato JSONC. `typography.family:
  "pixel"` carga la Silkscreen de `assets/fonts/`; el resto de familias conserva la del shell.
  `animations.actions` declara `pulse`/`glow`/`flash`/`shake` por evento y `background`
  permite imagen en `assets/` o efecto `matrix`/`scanlines`; sin bloque, nada cambia.
  La galería de Ajustes
  muestra `glass`, `omarchy`, los trece curados y los temas de usuario; el resto de built-ins
  sigue disponible como `extends`.
- **Router:** la prioridad de `IntentRouter.classify` es estricta y está testeada (alias de agente →
  shell → quicklink → QR → color → captura → web → unidades → hora → divisas → calc → apps/archivos).
  No la reordenes sin actualizar `tests/router.test.js`. Un texto libre nunca debe ejecutar nada.
- **Seguridad:** ejecución sólo por argv separado; prohibido `sh -c`, `eval`, `Function`.
  Excepciones: el escape `>` que teclea el usuario y confirma en la preview (terminal con
  `bash -c`), y las acciones del menú de Omarchy, que son shell de su propio archivo y corren con
  `bash -lc`. Todo texto de archivos/red/IPC va con `textFormat: Text.PlainText`. Previews de sólo
  lectura, texto máximo 64 KB (`core/Preview.js`), sin ejecutar el archivo. Quicklinks sólo `http(s)`.
  El host de extensiones no pasa direcciones de sesión (`XDG_RUNTIME_DIR`, D-Bus, Wayland,
  Hyprland) y no monta `$HOME` ni con `process`: dentro del sandbox es un directorio vacío.
- **Idioma:** README, docs y descripciones de tests en español; los comentarios del código están
  mezclados (inglés en `core/`, español en partes del QML), así que sigue el archivo que edites.
  Las claves nuevas de UI van en `i18n/en.json` (fallback) y, si se traducen, también en
  `es.json`/`es-MX.json`. Luma sigue el idioma de Omarchy; un catálogo ausente cae a inglés.
  No usa `Commons.Translations` porque necesita el locale del sistema como respaldo.
- **Recarga:** con el plugin enlazado por symlink, los cambios de QML no se recargan solos:
  `omarchy restart shell`. El namespace de blur cubre `luma` y `luma-settings`.
- **Instalación:** `luma install` copia CLI, `luma-toggle` y shims a `~/.local/bin`, guarda
  backups con `sha256` en `$XDG_STATE_HOME/luma/install` y es idempotente. No toca
  `~/.config/hypr/bindings.lua` ni `~/.config/luma/config.json`: el atajo lo pone el usuario
  con `luma setup-keybind` o en `omarchy-menu.jsonc`. `install-cli` sólo copia `bin/luma`.
  `luma update` usa `omarchy plugin update --yes`, copia los binarios del mismo checkout que
  actualizó y termina sin error si no hay commits; no toca keybind ni config. `uninstall` y
  `rollback` restauran los binarios desde el hash exacto. No toques `~/.local/share/omarchy`.
- **Arranque:** el manifiesto usa `keepLoaded: false`; el overlay se carga bajo demanda y
  `bin/luma-toggle` consulta `omarchy plugin list --json`: si el plugin está desactivado o
  eliminado, abre `omarchy-menu` al instante; si está activo pero el shell tarda, espera su
  gracia corta antes del fallback.
- **Temas JSONC:** sin código; un tema inválido se descarta y el built-in sigue. Al tocar
  `core/ThemeSpec.js`, `theme.schema.json` o `themes/`, corre `./bin/luma theme validate --repo`
  y `tests/theme-spec.test.js`.
- **Publicación:** `origin` es `git.alpyr.net` (canónico) y GitHub es espejo. `git push` y los tags
  sólo con confirmación explícita; la lista de comprobación está en `docs/release.md`.
