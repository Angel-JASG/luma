# Investigación del shell de Omarchy

Hechos medidos en esta máquina el 2026-12-01, con fuente cuando no se midieron.
Sirven de base para el acoplamiento actual; el plan vigente está en
[`versionado.md`](versionado.md) y el índice en [`README.md`](README.md).

- **Propósito**: registrar cómo funciona `omarchy-shell` y Omarchy Find.
- **Estado**: vigente como referencia de hechos; describe la versión auditada.
- **Última revisión**: 2026-12-28.
- **Verificación**: n/a (auditoría de 2026-12-01).

Entorno auditado: **Omarchy 4.5.0-3**, **Hyprland 0.56.2** (configuración en Lua),
**Quickshell 0.3.2** (distribuido por Omarchy), **Qt 6.12**, `LANG=es_MX.UTF-8`,
`~/.config/omarchy/language` ausente (Omarchy cae a inglés por ahora).

Estos hechos describen el acoplamiento de 0.1.4 con `omarchy-shell`. El
anfitrión F1 (`host/`, `luma-host 0.2.0-dev`) no depende de `appLibrary`, IPC
del shell ni `shell.json` salvo para leer el tema: lista `.desktop` con
`HostBridge::desktopApps()` y `host/DesktopApps.js`, y guarda su configuración
en `~/.config/luma/config.json`.

## 0. Resumen ejecutivo

1. El escritorio de Omarchy es **un solo proceso Quickshell de larga vida** (`omarchy-shell`)
   en el que todo (barra, paneles, overlays, menús, servicios) es un **plugin**. Un plugin
   de terceros es un repo git con `manifest.json` y QML; se instala con `omarchy plugin add`
   y **nunca ejecuta hooks de instalación**.
2. Ese modelo da gratis: arranque instantáneo de la UI (no hay proceso que levantar), tema,
   i18n de 50 idiomas, tipografía, movimiento accesible, IPC y empaquetado.
3. La **app library oficial** (búsqueda/lanzamiento de aplicaciones) sólo se entrega a
   plugins que declaran el kind `menu`. Luma debe declararlo, o reimplementar la búsqueda
   de aplicaciones a mano (peor: lista desactualizada, iconos rotos).
4. **Omarchy Find** (MIT) demuestra que el camino QML/JS es viable: 4.900 líneas de QML/JS,
   75 KB de tests que corren en node, `fd` como motor de archivos. También demuestra el
   problema que hay que evitar: un `Find.qml` monolítico de 1.928 líneas.
5. El **blur real** no lo dibuja Quickshell: lo hace Hyprland (`decoration:blur` +
   `layerrule` por namespace). En tu equipo está **desactivado**. El "negro moderno con
   blur" exige un cambio explícito y reversible en `~/.config/hypr/`, con caída elegante a
   negro opaco si no está.

## 1. Fuentes y método

Documentación oficial (vigente para 4.5):

- `https://omarchy.org/manual/shell-plugins/`: modelo de plugins, instalación, publicación.
- `https://raw.githubusercontent.com/omacom/omarchy/quattro/docs/omarchy-shell.md`: referencia
  técnica del shell: manifest, kinds, IPC, `shell.json`, tokens de tema, i18n, movimiento.
  (Las copias locales en `/usr/share/omarchy/shell/README.md` apuntan a `../docs/` y
  `../manual/`, que **no se empaquetan**; por eso se leen de la rama `quattro`.)
- `https://raw.githubusercontent.com/omacom/omarchy/quattro/docs/theming.md`: tokens, plantillas.
- `https://raw.githubusercontent.com/omacom/omarchy/quattro/agents/skills/shell-dev.md`.
- Código real instalado: `/usr/share/omarchy/shell/{shell.qml,services/PluginRegistry.qml,
  plugins/menu/Menu.qml, Commons/*.qml, Ui/*.qml}` y `$(which omarchy-plugin-validate)`.

Referencia analizada: `https://github.com/jesseburlamaque/omarchy-find` (árbol completo vía
API de GitHub y archivos `raw`, sin clonar).

Comandos usados para verificar el entorno:

```bash
omarchy version                      # 4.5.0-3
hyprctl version                      # Hyprland 0.56.2 (Lua)
quickshell --version                 # 0.3.2
omarchy plugin --help                # add|clone|disable|enable|list|remove|update|validate
omarchy plugin validate <carpeta>    # validador real, espeja PluginRegistry.qml
omarchy commands --json              # catálogo de comandos
cat /usr/share/omarchy/shell/services/PluginRegistry.qml
```

## 2. Modelo real de plugins de Omarchy 4.5

### 2.1 Contrato

```json
{
  "schemaVersion": 1,
  "id": "angel-jasg.luma",
  "name": "Luma",
  "version": "0.1.4",
  "author": "Angel-JASG",
  "license": "MIT",
  "description": "…",
  "kinds": ["menu", "overlay"],
  "keepLoaded": false,
  "entryPoints": { "menu": "Luma.qml", "overlay": "Luma.qml" }
}
```

Hechos verificados en `omarchy-plugin-validate` y `PluginRegistry.qml`:

- `id` debe casar `^[A-Za-z0-9][A-Za-z0-9._-]*$` y **no** puede empezar por `omarchy.`
  (namespace reservado). `angel-jasg.luma` es válido.
- `schemaVersion` debe ser el número `1` (ni `"1"`).
- Cada kind declarado **exige** su entrada en `entryPoints` (`menu`, `overlay`, `panel`,
  `bar`, `barWidget`, `service`). Dos kinds pueden apuntar al **mismo archivo**; el validador
  no exige rutas únicas.
- Rutas de `entryPoints` relativas, sin `..`, sin `/` inicial, y el archivo debe existir.
- **Ningún symlink dentro de la carpeta del plugin** (excepto `.git`). Un directorio de plugin
  *en sí mismo* symlinkeado sí es aceptado (es el flujo de `plugin remove`: "unlinks it if
  it's a symlink"), lo que permite desarrollar desde `~/Documents/GIT/luma` sin copiar.

### 2.2 Kinds

| Kind | Qué es |
|---|---|
| `bar-widget` | Componente que la barra coloca en una sección |
| `bar` | Barra completa que reemplaza `omarchy.bar` |
| `panel` | Ventana flotante |
| `overlay` | Overlay a pantalla completa |
| `menu` | Superficie de menú invocable |
| `service` | Singleton headless |

Los plugins `panel`/`overlay`/`menu` exportan `open(payloadJson)` y `close()`; el host les
inyecta `omarchyPath`, `shell`, `manifest`, `pluginRegistry`, `barWidgetRegistry`.
`keepLoaded: true` mantiene la instancia entre invocaciones (arranque en caliente real).

### 2.3 Capacidades y límites de terceros

- Los built-ins (`omarchy.*`) reciben objetos del host "confiables". Los de terceros reciben
  **fachadas con capacidades acotadas**. Concretamente (`shell.qml:635`):
  `appLibrary` sólo se inyecta si el manifest declara el kind `menu`.
- `shell.appLibrary` expone `sortedEntries(query)`, `entryName`, `entrySubtext`,
  `iconSource`, `refreshIcons`, `launch(desktopId, name)`, `appsChanged`.
- La búsqueda por kind en el cargador prefiere `panel > overlay > menu` (`shell.qml:1375`),
  así que declarar `menu` + `overlay` da la fachada de aplicación **y** la ventana de overlay.
- "Plugins run as arbitrary, unsandboxed code inside your long-lived shell process": no hay
  sandbox QML. La seguridad se construye en nuestro código.

### 2.4 Instalación, actualización, desinstalación

```bash
omarchy plugin add https://github.com/Angel-JASG/luma.git --enable
omarchy plugin update angel-jasg.luma      # fast-forward + diff + rollback si la validación falla
~/.config/omarchy/plugins/angel-jasg.luma/bin/luma update  # plugin + CLI/shims instalados
~/.config/omarchy/plugins/angel-jasg.luma/bin/luma install # idempotente; sin atajos ni config
omarchy plugin remove angel-jasg.luma      # deshabilita primero; backups si no es un checkout git
```

- Se clona en `~/.config/omarchy/plugins/<id>/`, se valida y se hace fast-forward.
- **Nunca** ejecuta nada del plugin, **nunca** ejecuta hooks de instalación, **nunca** pide sudo.
- `luma install` no escribe keybindings ni `config.json`; el atajo se añade con
  `luma setup-keybind` o a mano en la config de Hyprland.
- Guardar un archivo bajo `~/.config/omarchy/plugins/` recarga el plugin en caliente;
  `omarchy-shell shell rescanPlugins` fuerza el rescaneo.

### 2.5 Configuración

- `~/.config/omarchy/shell.json`: barra, plugins, idle. **Los ajustes van inline en la entrada**
  del plugin ("no `config:` sub-object, no merge layers").
- `~/.config/omarchy/shell.toml`: tokens de tema/estructura; el `shell.toml` del usuario gana
  sobre el del tema y se vigila en vivo.
- Un plugin de terceros se considera habilitado si su id aparece en `shell.json`
  (en `plugins[]`, en la barra, o como `bar.id`).

### 2.6 IPC

`omarchy-shell shell <método>` con `summon <id> <json>`, `hide <id>`, `toggle <id> <json>`,
`call <id> <método> <arg>`, `rescanPlugins`, `reloadConfig`, `listPlugins`, `ping`.
`omarchy-shell -q` para best-effort. Es el canal que usa `omarchy-find` desde su wrapper bash.

### 2.7 Tema, movimiento, i18n

- `Commons.Color`: `foreground`, `background`, `accent`, `urgent` y roles por superficie
  (`menu.*`, `popups.*`, `tooltip.*`, `notifications.*`, `lock.*`, `imagePicker.*`).
  `Color.shellValues` expone **todas** las claves de `shell.toml`, incluida la sección
  `[launcher]` (que hoy el shell no consume), así que Luma puede honrarla.
- `Commons.Style`: `cornerRadius`, `gapsOut`, escala tipográfica (`Style.font.*`), espaciado
  (`Style.spacing.*`), y **movimiento**: `Style.duration(ms)` devuelve `0` cuando el usuario
  desactiva animaciones, y `Style.easeOut` es la curva fuerte de entrada.
- `Commons.Border` + `Ui.BorderSurface`: bordes con gradiente tipo Hyprland y por lado.
- i18n: la convención es catálogos planos en `i18n/<code>.json` leídos con `Commons.Translations`,
  que sigue el idioma elegido en Omarchy (50 idiomas). Luma **no** usa `Commons.Translations`
  porque éste cae a inglés cuando `~/.config/omarchy/language` no existe, aunque `LANG` sea
  `es_MX`; Luma lee sus propios catálogos con `FileView` y resuelve el idioma con
  `core/Locale.js` (Omarchy → LC_ALL → LC_MESSAGES → LANG → en). Mismo formato y mismas claves
  planas, así que migrar a `Commons.Translations` es trivial el día que Omarchy exponga el
  locale del sistema. Verificado en `Commons/I18n.qml:77-81`.
  fallback `<code>-REGION` → `<code>` → `en` → clave. Números con `Commons.I18n.formatNumber`,
  fechas con `Qt.locale(Commons.I18n.formatLocale)`, RTL con `LayoutMirroring` y
  `Util.readingKey(event)`.

Reglas de movimiento del shell (`plugins.md`): 180 ms de entrada, 120 ms de salida, nunca
`ease-in`, nunca escalar desde 0 (0,95–0,97), no animar lo que se abre y cierra decenas de
veces al día.

### 2.8 Seguridad que el propio Omarchy exige a los plugins

- `Text` de QML usa `Text.AutoText` por defecto: texto no confiable con forma de markup
  (`<img src=…>`) **carga recursos**. Hay que usar `textFormat: Text.PlainText` en todo dato
  que venga de archivos, red, IPC o entorno.
- Red: HTTPS fijo, timeout, límite de tamaño, validación, sin ejecutar contenido descargado,
  sin interpolar valores en comandos de shell.

## 3. Qué ya existe y no debemos duplicar

| Necesidad | Mecanismo oficial | Uso en Luma |
|---|---|---|
| Listar/lanzar apps | `shell.appLibrary` (facade `menu`) | Fuente única en 0.1.4; en F1, `.desktop` vía `HostBridge::desktopApps()` |
| Abrir apps del escritorio | `omarchy.dock apps`, `omarchy.menu` ruta `apps` | Referencia; Luma no duplica el dock |
| Navegador | `xdg-settings` / `omarchy launch browser` | Abrir URLs |
| Terminal | `omarchy launch terminal` | "Abrir terminal aquí" |
| Copiar | `wl-copy` (wl-clipboard 2.3) | Copiar ruta/resultado |
| Agente por defecto | `~/.config/omarchy/defaults/agent` (aquí: `grok`) + `omarchy-agent-*` | Detección de agentes |
| Buscar archivos | `fd 10.5`, `rg 15.2` | Motor de archivos |
| Metadatos imagen/vídeo | ImageMagick 7.1.2, `ffprobe` (ffmpeg 9), `pdftotext` | Previews |
| Bloqueo/apagado/etc. | `omarchy system …`, `omarchy toggle …` | Acciones de sistema |
| Atajo actual | `SUPER+SPACE` → `omarchy.menu root` (`default/hypr/bindings/utilities.lua`) | **Conflicto a decidir** |

No hay launcher externo instalado: `rofi`, `fuzzel`, `walker`, `wofi`, `anyrun` no existen en el
sistema. Tampoco `chafa`, `viu` ni `glow`.

## 4. Análisis técnico de Omarchy Find

### 4.1 Forma

| Archivo | Líneas | Rol |
|---|---:|---|
| `Find.qml` | 1.928 | Overlay completo: ventana, input, lista, filtros, atajos, IA en línea |
| `FindBackend.js` | 670 | Argv de `fd`, catálogos de extensiones, filtros, ranking, i18n propia |
| `ai/AiAdapters.js` | 614 | Un adaptador por CLI (agy, opencode, claude, codex, pi) |
| `ai/AiBackend.js` | 508 | Ciclo de vida del proceso, streaming, handoff a terminal |
| `ai/AiConfig.js` | 173 | `~/.config/omarchy-find/ai.json` (nunca lo crea ni lo reescribe) |
| widget de barra + `bin/omarchy-find` | 67 + ~120 | Widget de barra y wrapper bash de IPC |
| `tests/*.js` | ~1.900 | Unitarios **node** sobre el JS de QML (`vm` + strip de `.pragma library`) |

Manifest: `kinds: ["overlay","bar-widget"]`, `keepLoaded: true`. Licencia MIT.

### 4.2 Búsqueda

- Un `fd --no-ignore -i --max-results 500` por consulta, con debounce de **200 ms**, exclusiones
  por defecto (`.git`, `node_modules`, `.cache`, `.venv`, caches de Electron…) y exclusiones de
  usuario (`~/.config/omarchy-find/config.json`, con `oneFileSystem`).
- Coincidencia por nombre **y** por ruta completa, multi-término, sin acentos (`ACCENT_MAP`),
  con fallback a subsecuencia; puntuación por posición en el nombre; penalización de rutas de
  sistema.
- `mtime` en un **solo lote** (`stat` con líneas `sec<TAB>path`) en vez de un proceso por archivo.
- Contador de generación (`searchGen`) para descartar resultados de consultas viejas.
- Filtros (todos, carpetas, sistema, documentos, multimedia, código) y orden (relevancia,
  reciente, antiguo, A-Z, Z-A); límite visible 15/30/60/100/200.

### 4.3 IA y web

- Detecta el agente en `~/.config/omarchy/defaults/agent`; permite override por `ai.json`
  (`agent`, `model`, `prefix`, `maxAnswerRows`); hot-reload en vivo.
- Streaming dentro del overlay con flush de 16 ms; `Enter` continúa en terminal; handoff con
  reintentos; comprueba que el binario exista antes de prometer nada.
- Web: un solo comando, `go <consulta>` → Google. Sin alias, sin proveedores configurables.

### 4.4 Lo que tomamos y lo que evitamos

**Tomamos**: el patrón `PluginWindow` + `Process` + generación de búsqueda + `stat` por lote;
los tests node sobre el JS de producción; el wrapper bash de IPC; la disciplina de no crear ni
reescribir config del usuario.

**Evitamos**: el monolito de 1.928 líneas; la ausencia de enrutado de intenciones (todo es "texto
a buscar"); que cada tecla dispare un `fd` sin caché intermedia; la falta de previews de
contenido; un único proveedor web; y una lista de extensiones de 200 entradas copiada a mano
cuando el sistema ya sabe qué es un `.png`.

## 5. Conflictos entre el brief y las convenciones de Omarchy

Estos conflictos son reales y cada uno cambia el plan. La resolución histórica
está en [`historial/01-arquitectura-y-plan.md`](historial/01-arquitectura-y-plan.md);
el plan vigente está en [`versionado.md`](versionado.md).

| # | El brief pide | La documentación/entorno impone | Resolución propuesta |
|---|---|---|---|
| 1 | Backend en Rust con IPC JSON | `omarchy plugin add` clona archivos y **no ejecuta hooks**: un binario no se puede distribuir así | UI/dominio en QML+JS; motor Rust **opcional** empaquetado aparte (PKGBUILD). Decisión pendiente (§7) |
| 2 | Launcher universal | `SUPER+SPACE` ya está tomado por `omarchy.menu` | Luma en `ALT+SPACE` (como Find) o rebind explícito de `SUPER+SPACE` |
| 3 | Accesos rápidos, dashboard | Filosofía del shell: la barra y el menú ya cubren eso | Luma abre vacío, sólo saludo + input + borde |
| 4 | Configuración propia (`config.json`) | "Settings are inline on the entry. No `config:` sub-object" | En 0.1.4 el tema se lee de la entrada de `shell.json` y los ajustes viven en `~/.config/luma/config.json`; F1 hace lo mismo; cachés en `$XDG_CACHE_HOME/luma` |
| 5 | Español e inglés | Omarchy ya trae 50 idiomas con fallback por catálogo | `i18n/es.json`, `i18n/es-MX.json`, `i18n/en.json` con la misma forma que `Commons.Translations`, leídos por Luma para poder caer al locale del sistema |
| 6 | Detectar agentes instalados | Ya hay `~/.config/omarchy/defaults/agent` y `omarchy-agent-*` | Leer lo oficial primero; alias propio sólo como capa |
| 7 | Reproducción multimedia en preview | Coste, superficie de ataque y ruido | Fuera de v1; metadatos y miniatura sí |
| 8 | `!n` navegación privada | `omarchy launch browser` no expone modo privado | Mapa por navegador (`--private`/`--incognito`) con allowlist, no adivinando |

## 6. Compatibilidad prevista

- **Omarchy 4.5.x** (probado aquí). El contrato de plugins es `schemaVersion: 1`; versiones
  futuras del shell pueden cambiar tokens. Luma no debe leer archivos de `/usr/share/omarchy/`
  salvo lo que ya es API estable (`OMARCHY_PATH/default/i18n/locales.json`, `defaults/agent`).
- **Quickshell 0.3.x** con Qt 6.12: `PanelWindow`, `WlrLayershell`, `Process`, `FileView`,
  `Socket`, `Quickshell.Services.*`.
- **Hyprland 0.56** con configuración Lua: `hl.layer_rule({match={namespace=…}, blur=true})`.
- Temas: cualquier tema de Omarchy, incluidos claros. Luma no fija "negro": parte del tema y
  oscurece su superficie; en `vantablack`/`matte black` se ve como se espera.
- RTL, movimiento reducido y 50 idiomas: gratis si se usan los tokens del shell.

## 7. Lo que no se puede afirmar todavía

- "Apertura en caliente < 100 ms" y "memoria < 50 MB": no medido. El plugin vive dentro de
  `omarchy-shell`, así que su coste es memoria de componentes QML en ese proceso; hay que
  medirlo con `keepLoaded` activado y sin él.
- "Búsqueda local < 50 ms": `fd` sobre `$HOME` depende del árbol y del disco. Se medirá con
  `hyperfine` sobre la consulta real y se documentará el método, no el número.
- La lista de agentes soportados: sólo se validará ejecutando `--help` de cada CLI presente.

## 8. "Liquid glass" en Wayland: qué es posible y qué se vende humo

Búsqueda hecha el 2026-12-01. Hallazgos que cambian el diseño:

| Proyecto | Qué hace | Licencia | ¿Aplicable a Luma? |
|---|---|---|---|
| `0xdilo/hyprland-liquid-glass` | Material de vidrio **en el compositor** (plugin de Hyprland), con `layer_namespaces` | - | No: exigiría instalar un plugin de compositor |
| `0-ss/MacShell` | Shell completo en Quickshell con `liquidglass.frag` + `.qsb` | **MIT** | Técnica sí; shader requiere compilar con `qsb` |
| `shayann07/liquidglass` (`ports/qt`) | `GlassSurface`, `ShaderEffect` que refracta **el ítem de detrás en la misma escena** | Apache-2.0 | No para el fondo: detrás de un layer-shell no hay escena Qt |
| `ekremx25/quickshell` | Vidrio construido **desde el wallpaper** (`awww`) | - | No: sobre ventanas se ve mal |

**Restricción dura:** un cliente Wayland no puede leer lo que hay detrás de su superficie. La
refracción real sólo la puede hacer el compositor (Hyprland) o copiando pantalla por frame
(caro y con olor a permiso de screencopy).

**Receta adoptada para Luma:**

1. **Fondo**: `blur` de Hyprland por `layer_rule` sobre el namespace `luma`, con
   `require("default.hypr.glass")()`: el preset de vidrio esmerilado de Omarchy, no valores
   inventados.
2. **Material**: se dibuja, no se refracta. Velo tintado al 30–36 % + especular en el borde
   superior + borde interior de acento + barrido de luz lento (`ui/GlassSurface.qml`).
3. **Borde animado**: anillo cónico y halo que recorren el perímetro real
   (incluidas las esquinas redondeadas) en `ui/GradientBorder.qml`, sobre el material de
   `ui/GlassSurface.qml`.
4. **Entrada del texto**: revelado carácter a carácter con una sola animación de progreso
   (`ui/RevealText.qml`), que es lo que hace que el saludo "entre" en vez de aparecer.

Si algún día se quiere refracción real, el camino es un plugin de compositor, no QML.

## 9. Notas de taller (para no tropezar dos veces)

- **Hot reload y symlinks**: la shell corre con `QS_DISABLE_FILE_WATCHER=1` y Omarchy recarga
  plugins por su cuenta. Con el plugin symlinkeado desde el repo, los cambios de QML **no** se
  recargan: hay que `omarchy restart shell`. Los cambios de `shell.json` sí recargan en vivo.
- **QML en subcarpetas**: `ui/Algo.qml` no existe como tipo hasta que el archivo raíz hace
  `import "ui"`. Sin ese import, el error es `Algo is not a type`.
- **Ids**: un `id: root` dentro de un componente pisa el `root` del archivo que lo instancia;
  usa nombres propios (`stringsRoot`) para no crear bindings circulares silenciosos.
- **`#` no es comentario** en la config Lua de Hyprland 0.56: los marcadores de Luma usan `--`.
- **`grep` y marcadores que empiezan por `--`**: `grep -qF "$MARCADOR"` interpreta el patrón como
  opción y falla con código 2; hay que usar `grep -qF -- "$MARCADOR"`. Sin eso, `remove-blur` y
  `remove-keybind` dicen "no había nada" y no borran.
- **Borrar por rango de `sed` es peligroso**: si falta el marcador de cierre, `sed '/inicio/,/fin/d'`
  borra hasta el final del archivo, que es la config del usuario. Se borra por número de línea
  tras validar que hay exactamente un inicio, un fin y en ese orden.
- **`XDG_CONFIG_HOME` gana sobre `HOME`** al probar el CLI con un `HOME` temporal: si está
  exportado, las pruebas escriben en la config real. Desexportarlo en los tests.
- Los catálogos i18n se leen de más específico a menos; leerlos al revés hace que el inglés
  tape siempre la traducción.

## 10. Deuda conocida (para no perderla)

- ~~Submenú tras búsqueda~~: **arreglado**. Mientras navegas, `menuNavigating` bloquea la
  reclasificación y el nivel lo manda `menuStack`; `setup` → Enter abre sus hijos.
- **Lección que costó dos commits**: un parche automático duplicó el cuerpo de `execute()` dentro
  de `providerIconSource()`/`previewSubtitle()`. Las previews *ejecutaban* la acción: `>` abría
  terminal y cerraba, y `5 km to miles` ni abría. Regla: los getters de preview no llaman nunca a
  `execDetached`; toda ejecución vive en `execute()`, y lo que toma la pantalla (picker, qr) se
  lanza después de cerrar con `runLater()`.
