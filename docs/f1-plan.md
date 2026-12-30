# Plan de F1: anfitrión Linux independiente

F1 es la aplicación independiente de Luma: `luma-host`, un binario C++ con
Qt6 Quick y `layer-shell-qt` que corre en Wayland sin `omarchy-shell` ni
Quickshell. **0.1.4 sigue siendo la versión publicada** (el plugin de
`omarchy-shell`); F1 se construye en `main` como `0.2.0-dev`, con las
funciones principales ya operativas y puntos de paridad y empaquetado pendientes.

- **Propósito**: delimitar el corte de F1, lo ya implementado y sus pendientes.
- **Estado**: en desarrollo (`luma-host 0.2.0-dev`); 0.1.4 sigue vigente.
- **Última revisión**: 2026-12-30.
- **Verificación**: `./scripts/check.sh` (incluye `bash tests/host.test.sh`).

## Decisiones tomadas

- Anfitrión: binario C++ `luma-host 0.2.0-dev` con `QGuiApplication`,
  `QQmlApplicationEngine` y `LayerShellQt::Window`.
- Transición: 0.1.4 sigue instalado y funcionando en `main` hasta 0.2.0.
- Estado: `host/` compila y carga 13 hojas en `host/qml/` sin Quickshell ni
  imports de Omarchy; `tests/host.test.sh` comprueba `--version`, `--check-qml`
  y `--self-test` (97 aserciones de `HostBridge`, con `umask 022` y `HOME`
  aislado), y `tests/host-theme.test.js` añade 13 casos del intérprete de
  temas. `--check-qml` ejecuta una integración aislada de búsqueda, preview,
  ajustes, aplicaciones, intenciones, divisas en caché, FX, keyframes, cierre,
  fondo de tema y carga del tema activo.
- Cierre: `closeLauncher()` aplica `animations.exit` y `animations.actions.close`
  antes de `Qt.quit()`, que vive en `closeTimer` de `Main.qml`; `--check-qml`
  termina con `return 0` en `main.cpp` sin llamar a `Qt.quit()`.
- Fondo de tema: `HostBridge::resolveThemeBackground()` resuelve `assets/`
  contra el tema de usuario o el catálogo y solo devuelve URL de raster
  `png/jpg/jpeg/webp/avif/gif` ≤8 MiB, sin `..`, symlinks bajo la raíz del
  tema ni propietario ajeno; `ThemeBackground.qml` dibuja imagen, tinte, dim,
  `kenburns`/`parallax` y efectos `scanlines`/`matrix` del tema.

## Entorno verificado en esta máquina

- `qmake6` y `pkg-config Qt6Quick` están presentes.
- `/usr/lib/qt6/qml/org/kde/layershell` existe: módulo QML de layer-shell-qt.
- No están `qml`, `qmlscene` ni `q6launch`.
- `Quickshell` y `qs.Commons`/`qs.Ui` viven en `/usr/lib/qt6/qml` y
  `/usr/share/omarchy/shell`.
- `/usr/share/omarchy/bin/omarchy-shell` sigue instalado.

## Acoplamiento actual a Omarchy

- `Luma.qml` importa `Quickshell`, `Quickshell.Hyprland`, `Quickshell.Io`,
  `Quickshell.Wayland`, `qs.Commons` y `qs.Ui`.
- Las hojas de `ui/` importan `qs.Commons`; varias importan `Quickshell`.
- El shell aporta `appLibrary`, IPC `shell toggle|summon|hide`, tema global,
  idioma y el namespace de blur de Hyprland.
- `core/OmarchyMenu.js`, `bin/omarchy-menu-*` y `docs/parity.md` espejan el
  menú de Omarchy.
- `Luma.qml:1216` ejecuta `bash -lc` sobre acciones del menú de Omarchy.
- `core/Config.js:7` deja las 15 features activas por defecto.

## Corte en curso

1. **Anfitrión mínimo**: binario C++ con LayerShellQt y QML propio, sin tocar
   `core/`. La superficie cuelga del 22 % de la altura con ancho de tarjeta
   según `Luma.qml`, anclada arriba y centrada. `host/qml/GlassSurface.qml`
   dibuja el material con `borderStyle`, `stripe`, `specular`, `volume`,
   `bevel`, `sheen`, `sweep`, `borderGradient`, `borderKeyframes`, halos,
   latidos de acción y `host/qml/ThemeBackground.qml` (imagen acotada por
   `HostBridge::resolveThemeBackground()`, `fit`/`position`/`blur`/`dim`/
   `motion`, imágenes GIF/WebP animadas y efectos `scanlines`/`matrix`); `host/qml/ActionFx.qml` traduce `animations.actions` en
   `pulse`/`glow`/`flash`/`shake`, y la tarjeta aplica `entrance`/`exit` y
   respeta `reduceMotion`. `host/qml/ActionPreview.qml` muestra en una fila
   compacta con icono SVG y valor a la derecha calc, divisas, unidades, hora,
   quicklinks y web, y `host/Icons.js` tiñe los SVG con el tema.
   `HostBridge::appIconPath()` resuelve iconos XDG de apps y
   `LumaImageProvider` sirve iconos y previews de imagen desde fd verificado.
   El cuerpo crece según el contenido, sin cajas vacías.
   `host/Theme.js` resuelve JSONC de usuario, catálogo curado,
   presets `{base, overrides}` y built-ins sobre `core/` con `cleanValue`
   (rangos y enums acotados). Queda el blur de escritorio sin Hyprland.
2. **Servicios propios**: `HostBridge` ya aporta entorno, rutas, `run(argv)`
   con argumentos validados por programa (`fd`, `stat`, `head`, `identify`,
   `pdfinfo`, `ffprobe`, `curl`, `jq`, `echo`, `sleep` y `wl-copy`)
   y lectura o escritura
   acotada sin symlinks. Las sondas de archivo heredan un fd abierto con
   `O_NOFOLLOW`, sin ventana TOCTOU. `host/qml/` ya ejecuta búsqueda `fd` y
   previews de archivos con `core/Files.js` y `core/Preview.js`.
   `openPath()` abre con `openVerifiedRead()` y pasa el fd a `bwrap
   --ro-bind-fd`, con `xdg-open` desacoplado y XDG aislados. `launchApp()`
   lanza `.desktop` con `Exec` tokenizado a argv y programa resuelto, sin shell.
   El root de dmenu en `XDG_RUNTIME_DIR` queda fuera hasta validar token y
   propietario.
3. **Dividir `Luma.qml`**: las 13 hojas de `host/qml/` cubren búsqueda con
   debounce; `FilePreviewPane.qml` con cabecera de tipo, gutter de líneas,
   metadatos etiquetados, marco de imagen/vídeo/audio y transición al cambiar
   de selección; preview de tamaño, texto (64 KB), imagen, PDF y vídeo/audio
   (metadatos); `ResultList.qml` con píldora deslizante, escalonado al abrir,
   hover con cursor, rueda y `PageUp/PageDown` ±5; `RevealText.qml` con saludo
   centrado, `focusRule` y estado vacío; `Enter` (`openPath` en tipos pasivos o
   `launchApp` en apps), `Shift+Enter` (`wl-copy --`), `Instant.qml` con calc,
   divisas, unidades, hora, quicklinks y web sobre el oráculo puro y caché
   `0700/0600`, y `Settings.qml` con las 15 features; al guardar conserva el
   resto de claves de `config.json`, y `host/DesktopApps.js` lista aplicaciones
   `.desktop` sin `appLibrary` de Omarchy ni `Exec` en el modelo. Faltan
   miniaturas de vídeo y GIF/WebP animados en el preview de archivo (el fondo
   de tema sí anima GIF/WebP). Sin cambiar el comportamiento cubierto por los
   136 vectores.
4. **Defaults y limpieza**: `HostBridge.config()` activa tres features
   (`files`, `previews`, `calc`) sobre la capa del anfitrión, sin tocar el
   oráculo `core/Config.js`; la UI respeta `files`, `previews` y `calc`, y
   `currency`, `units`, `time`, `quicklinks` y `web` se activan por ajustes.
   Quedan cero imports
   de Omarchy y la retirada de `bash -lc` y del espejo del menú.
5. **Cierre**: pendientes de paridad (miniaturas de vídeo, GIF/WebP animados en
   el preview, galería de temas e i18n en Ajustes, `qr`, `color`, `shell`,
   `agents`, `system`, `commands`, `extensions`, apertura de URLs de
   `web`/`quicklinks`, blur sin Hyprland e IPC dmenu), empaquetado,
   verificación local y versión `0.2.0`.

## Decisiones abiertas

- Empaquetado y arranque: script, service de usuario o paquete; comprobar
  `layer-shell-qt` en la máquina destino antes de fijarlo.
- Configuración: sin migración destructiva. `~/.config/luma/config.json`
  gana tal cual, incluso con las 15 features de 0.1.4; F1 sólo consume las
  implementadas y conserva las demás claves al guardar ajustes.
- Apertura de URLs: método acotado en `HostBridge` (`http(s)` sin credenciales
  ni redirecciones) separado de `openPath()` de archivos locales.
- Transición: conservar el plugin 0.1.4 instalado hasta publicar 0.2.0.

## Gate de F1

Sin CI. `./scripts/check.sh` (incluye `bash tests/host.test.sh`,
`node tests/host-theme.test.js`, `node tests/host-icons.test.js`,
`node scripts/themes-index.js --check` y `node contract/generate-vectors.js
--check`), los 136 vectores de `contract/vectors/` y arranque real en Wayland.

Verificado en esta máquina: arranque real con `QT_PLUGIN_PATH` y
`QML_IMPORT_PATH` hostiles, sin errores; primera superficie layer-shell a
~175 ms; PSS idle 56 MiB. El mínimo de Qt6 Quick con LayerShellQt y Mesa
supera el objetivo inicial de 40 MiB, así que el presupuesto se fija en
≤64 MiB PSS idle. Frío ≤300 ms (límite 400) queda cubierto; caliente ≤120 ms
y tecla a acción p95 ≤10 ms siguen pendientes de medición. El alcance de
0.2.0 está en [`versionado.md`](versionado.md).
