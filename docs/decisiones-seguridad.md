# Decisiones de seguridad de F0 y F1

Decisiones sobre las excepciones de shell, `commands.jsonc` y rutas, más el
modelo de riesgo del anfitrión F1. Las dos excepciones de shell siguen en 0.1.4
y quedan retiradas en F1; el anfitrión compila y corre con los controles de
esta tabla.

- **Propósito**: dejar por escrito el modelo de riesgo vigente y sus límites.
- **Estado**: vigente para 0.1.4 y F1 (`luma-host 0.2.0-dev`).
- **Última revisión**: 2026-12-28.
- **Verificación**: `./scripts/check.sh`.

## Dos excepciones de shell

El resto del lanzador ejecuta argv separado: sin `sh -c`, `eval` ni `Function`.

- **Escape `>`**: `Luma.qml:1679` lanza `bash -c "<texto>; exec bash -i"` en
  una terminal. Lo teclea la persona con la preview delante.
  Riesgo: puede encadenar comandos. Mitigación en F1: confirmar o usar argv.
- **Acciones del menú de Omarchy**: `Luma.qml:1216` ejecuta `bash -lc` con
  `row.action`, leído de `omarchy-menu.jsonc`.
  Nunca viene de la consulta del usuario. Riesgo: shell externo arbitrario.
  Mitigación: retirar el camino al eliminar el acoplamiento en F1.

## `commands.jsonc` y symlinks

- `core/Commands.js:4-24` valida `keyword`, `title` y `argv`: hasta 32
  elementos, cada uno de 1 a 4096 caracteres.
  `Luma.qml:1187` pasa el argv a `runLater` sin shell (`Luma.qml:1505-1519`).
  La preview muestra `argv` unido (`core/Commands.js:59`). No hay `sh -c`.
- `bin/luma:30,37` exige `$XDG_STATE_HOME` absoluto. Los backups con `sha256`
  van a `$XDG_STATE_HOME/luma/install` (`bin/luma:409,454,586,628`).
  `bin/luma:912,916,991,995` fija `0700` en el directorio dmenu y `0600` en
  `selection`. `done` se escribe por `Luma.qml:2252-2257` con umask.
- `core/Dmenu.js:80-92` y `Luma.qml:768` solo aceptan rutas
  `<prefijo><token>/selection` o `/done`, con el mismo token.
  En temas, `scripts/theme-file.js:31,62` rechaza symlinks de shaders y fondo;
  `scripts/theme-import.js:62,97` los rechaza al importar.
  El host rechaza symlinks en `scripts/extensions-host.js:71,75,80,94,106`.

## Checklist de F0

| Punto | Estado | Evidencia | Acción propuesta |
|---|---|---|---|
| Escape `>` (`bash -c`) | riesgo | `Luma.qml:1679` | Confirmación visible en F1; hoy lo teclea y confirma la persona |
| Acciones menú Omarchy (`bash -lc`) | pendiente F1 | `Luma.qml:1216` | Retirar con el acoplamiento a `omarchy-menu.jsonc` en F1 |
| `commands.jsonc`: argv y preview | ok | `core/Commands.js:4-24,59`, `Luma.qml:1187,1505-1519` | Mantener argv separado; seguir fuera de `bwrap` |
| Symlinks y rutas | ok | `core/Dmenu.js:80-92`, `bin/luma:409,454,586,628` | Mantener token y hash; fijar `0600` en `done` en F1 |
| Host de extensiones | ok | `scripts/extensions-host.js:18-19,157,214-215` | Mantener `bwrap`, `--permission`, 6 s y tope de salida |
| Red de divisas | ok | `core/Currency.js:39-50`, `HostBridge::run()` (argv de `curl`), `host/qml/Instant.qml` | Sólo dos hosts HTTPS con `curl -q` sin redirecciones, códigos de la lista cerrada, caché `0700/0600` enlazada a la URL y caducidad de 6 h |
| Preview y escape HTML | ok | `core/Preview.js:7`, `core/Highlight.js:65-70`, `ui/ActionPreview.qml:85,97,115,134` | Mantener 64 KB y `Text.PlainText` |
| IPC `open()` | ok | `Luma.qml:660` | Mantener filtro `^\s*[>%!]`; `@` solo abre quicklink |
| Permisos de estado y producto | ok | `bin/luma:125,478,516`, `HostBridge::writeText()` | F1 fija `0700` en padres existentes o creados y `0600` en hojas; 0.1.4 mantiene su umask |
| Anfitrión F1 (QML y entorno Qt) | ok | `host/main.cpp`: `scrubHostEnv()`, `qmlMainPath()`, `configureLayerShell()` | Sin override de ruta ni symlinks en el camino, fallo cerrado sin layer-shell; al arrancar borra `QT_*`, `QML*`, `LD_PRELOAD`, `LD_LIBRARY_PATH`, `LD_AUDIT`, `XDG_DATA_DIRS` y `XDG_CONFIG_DIRS`, fija `wayland` (`offscreen` en `--check-qml`) y configura layer-shell con el tema resuelto por QML |
| Servicios del anfitrión (`HostBridge`) | riesgo | `host/HostBridge.cpp`: `run()`, `openPath()`, `launchApp()`, `theme()`, `readText()`, `writeText()`, `loadImage()` | argv validado por programa (`wl-copy --` sin controles; `xdg-open` retirado de `run()`), `openPath()` desacoplado bajo `/usr/bin/bwrap` con `--clearenv`, `--ro-bind-fd`, XDG en tmpfs y sin D-Bus, `launchApp()` con `Exec` tokenizado a argv y programa resuelto sin shell ni intérpretes, lectura y sondas limitadas a `previewRoots`, `desktopApps()` en `$HOME/.local/share/applications` y dos directorios fijos del sistema sin `Exec`, `loadImage()` y `appIconPath()` abren imágenes e iconos con fd verificado
(`O_NOFOLLOW`, `uid`, `st_nlink == 1`, 8 MB) bajo `previewRoots` y cuatro
directorios fijos de iconos, servidos por `LumaImageProvider` sin pasar rutas
del sistema a QML, con `QImageReader::setAllocationLimit(32)`, formatos
permitidos y decodificación escalada en el proceso anfitrión (riesgo residual:
decodificación in-process sin `bwrap`); `theme()` lee `themes/index.json`, `$XDG_CONFIG_HOME/luma/config.json`, `$XDG_CONFIG_HOME/omarchy/shell.json` y `$XDG_CONFIG_HOME/luma/themes/<id>/theme.jsonc` con `openat(O_NOFOLLOW)` y `uid`/`st_nlink` (uid 0 sólo para el catálogo fijo), y `Main.qml` resuelve el mapa con `host/Theme.js` (`core/ThemeSpec.js` y
`cleanValue`, que acota rangos, enums y claves dentro del motor QML); escritura
y `config()` a roots de config, `curl` a dos hosts HTTPS, entorno limpio en `run()` salvo variables de sesión sólo para `wl-copy`; `launchApp()` pasa variables de sesión a las apps GUI, grupo de procesos, `setrlimit` (128 MiB, 512 MiB para `ffprobe`, 6 s, 64 KB), `openat`/`renameat` con `O_NOFOLLOW` en padres y `0700/0600` al crear, `st_uid == getuid()` y `st_nlink == 1` en la hoja leída (uid 0 sólo en directorios fijos del sistema), fd verificado heredado a las sondas; quedan la carrera de `fd`, el visor desacoplado de `openPath()` y las apps lanzadas fuera de `bwrap` |

| Fondos de tema y cierre | ok | `HostBridge::resolveThemeBackground()`, `Main.qml:closeLauncher()` | `background.image` resuelto a `assets/` raster ≤8 MiB sin `..`, symlinks bajo la raíz del tema ni propietario ajeno; `closeLauncher()` aplica `animations.exit` y `Qt.quit()` sin sombrear `QQuickWindow::close()` |

## Detalle de los puntos en riesgo

La consulta de divisas sale a `https://api.frankfurter.dev/v1/latest` o a
`https://open.er-api.com/v6/latest/`. `Luma.qml:1904` lanza `curl` con
`--max-time 6 --max-filesize 65536`.

Solo viajan la moneda base y los códigos de la canasta (`core/Currency.js:39-50`).
En F1 la respuesta se cachea por proveedor y base en
`~/.cache/luma/rates-<hash>.json` (`host/qml/Instant.qml`), con la URL y
`savedAt` enlazados a la respuesta y caducidad de 6 h. No se envía la consulta
ni lista de archivos. `HostBridge.writeText()` fija `0700` en el directorio
padre, incluso si ya existía, y `0600` en el archivo. 0.1.4 sigue usando el
umask del sistema.

El host de extensiones lanza `node --permission` dentro de
`bwrap --unshare-net --unshare-pid --die-with-parent`, sin `--allow-net`.
Aplica timeout de 6 s y `maxBuffer` de 1 MiB
(`scripts/extensions-host.js:18-19,157,214-215`).

`scripts/extension-runner.js:13` limita el texto a 64 KB.
`scripts/extensions-host.js:170-180` monta `$HOME` vacío incluso con `process`.
Sin `bwrap`, no se ejecuta ninguna extensión
(`scripts/extensions-host.js:134`).

Las sondas `stat`, `head`, `identify`, `pdfinfo` y `ffprobe` abren el archivo
en el padre con `openat(O_DIRECTORY|O_NOFOLLOW)` y validan `uid`, `st_nlink`
y tipo en el fd abierto. El hijo recibe ese fd por stdin, salvo `stat`, que
usa `/proc/self/fd/N` con `-L` al no leer stdin. Así no reabre la ruta por
nombre, el fd N conserva `CLOEXEC` frente a delegados y `ffprobe` usa
`-protocol_whitelist pipe`, sin que un playlist abra otros archivos. Renuncia
funcional: al entrar por `pipe:0`, `ffprobe` pierde seekabilidad y puede no
leer MP4 o MOV con `moov` al final. `ffprobe` necesita 512 MiB de `RLIMIT_AS`
por sus bibliotecas (menos de 384 MiB falla aquí); el resto mantiene 128 MiB.

`openPath()` retira `xdg-open` de `run()`. Abre el archivo con
`openVerifiedRead()`, lo monta en su ruta original con `/usr/bin/bwrap
--ro-bind-fd` y lanza `xdg-open` desacoplado en `--unshare-net --unshare-pid`.
`--clearenv` fija un entorno cerrado: HOME, XDG_CONFIG_HOME y XDG_DATA_HOME
apuntan a un tmpfs vacío, y XDG_DATA_DIRS y XDG_CONFIG_DIRS apuntan a rutas
del sistema. No se pasa `DBUS_SESSION_BUS_ADDRESS`, así que los portales no
pueden abrir fuera del namespace. Sólo se monta el socket de Wayland y los
nodos `/dev/dri/renderD*`, nunca `card*`. El visor puede hablar con el
compositor: `bwrap` aísla archivos y MIME, no el IPC de Wayland.

`openPath()` queda fuera de los límites de `run()`: un visor EGL necesita más
de 512 MiB de espacio de direcciones y debe sobrevivir a la salida del
lanzador, igual que en 0.1.4. Matar a `bwrap` cierra su namespace de PID.

`launchApp()` no pasa `Exec` a QML ni a un shell. `readDesktopEntry()` lee el
`.desktop` de los tres directorios fijos con `openat(O_NOFOLLOW)` y valida
`uid`, `st_nlink` y tamaño. `parseExec()` tokeniza comillas, escapes y códigos
`%`; `resolveProgram()` fija el binario en `/usr/bin`, `/usr/local/bin`,
`/bin` o `$HOME/.local/bin`, exige `uid` de root o usuario, sin escritura de
grupo/otros y sin symlinks bajo `$HOME`, y rechaza shells e intérpretes.
`Terminal=true` se descarta también de la lista. La app corre desacoplada,
fuera de `bwrap`, con un `procEnv` construido desde cero más
`WAYLAND_DISPLAY`, `XDG_RUNTIME_DIR`, `DBUS_SESSION_BUS_ADDRESS` y
`XDG_CURRENT_DESKTOP`: las GUI las necesitan, pero ese IPC de sesión queda
abierto al proceso lanzado. Las asociaciones del sistema son de confianza;
un `.desktop` del usuario puede lanzar cualquier binario permitido con sus
propios argumentos.

Queda una ventana TOCTOU residual en `fd`: valida la raíz por nombre y luego
la recorre. No sigue symlinks de directorio por defecto, `Search.qml` filtra
al prefijo del root y cada lectura posterior pasa por `readText`.

Sólo `wl-copy` recibe `WAYLAND_DISPLAY`, `XDG_RUNTIME_DIR`,
`DBUS_SESSION_BUS_ADDRESS` y `XDG_CURRENT_DESKTOP`; el resto corre con
entorno limpio. `readText` y `writeText` ya resuelven padres con
`openat(O_DIRECTORY|O_NOFOLLOW)`, crean directorios con `mkdirat(0700)` y
reemplazan con `renameat`, sin seguir symlinks en ningún componente.
`desktopApps()` lee sólo `$HOME/.local/share/applications`,
`/usr/local/share/applications` y `/usr/share/applications`, sin seguir
`XDG_DATA_DIRS` arbitrarias, y no devuelve `Exec` a QML.

`resolveThemeBackground()` resuelve `background.image` contra la raíz del tema
activo (spec de usuario o catálogo) y devuelve una URL `file://` ya verificada:
prefijo `assets/`, extensión raster (`png`, `jpg`, `jpeg`, `webp`, `avif`,
`gif`), ≤8 MiB, sin `..`, sin symlinks bajo la raíz del tema y sin propietario
ajeno (root o usuario). `Main.qml` no construye rutas: pasa el `id` y la
imagen resuelta por `host/Theme.js`, así un `spec` que sobrescribe
`background.image` gana sobre el catálogo. Pueden existir symlinks en los
directorios que contienen al tema (HOME o checkout enlazado); no dentro de la
raíz del tema.

El cierre del anfitrión usa `closeLauncher()` y no `close()`, porque `close()`
resuelve a `QQuickWindow::close()` en QML y dejaría el proceso vivo. Los
efectos de `animations.actions`, los keyframes del borde y las transiciones se
detienen con `reduceMotion` (`HostBridge::config()` expone `animations` como
booleano desde `config.json`, `true` por defecto) y al cerrar
(`GlassSurface::stop()`). La apertura de URLs de `web`/`quicklinks` sigue
pendiente y exigirá un método acotado distinto de `openPath()`.
