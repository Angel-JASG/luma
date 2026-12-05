<p align="center">
  <picture>
    <source srcset="assets/luma.svg" type="image/svg+xml">
    <img src="assets/luma.png" width="128" alt="Luma">
  </picture>
</p>

<h1 align="center">Luma</h1>

<p align="center"><strong>Minimalist universal command launcher for Omarchy.</strong><br>
Un lanzador, una caja de texto; lo que escribes decide qué pasa.</p>

<p align="center"><strong>Omarchy plugin</strong> · MIT · 0.1.1</p>

Luma es un plugin del shell de Omarchy: se abre con un atajo, ocupa el centro de la pantalla y
tiene una sola caja de texto. Nada de dashboard. Lo que escribas decide qué pasa: aplicaciones,
archivos, matemáticas, divisas, búsqueda web, agentes o ajustes del sistema, con una preview de
lo que hará Enter antes de hacerlo.

Estado: **0.1.1, usable a diario**. Funcionan el launcher, archivos con preview, calculadora,
divisas, unidades, hora, búsqueda web, agentes, QR/color/captura, el menú de Omarchy, el
protocolo dmenu, temas JSONC, extensiones con permisos y comandos propios. No hay CI: la
verificación es local y está descrita en [Contribuir](#contribuir).

## Qué entiende

| Escribes | Pasa |
|---|---|
| `firefox` | Busca y lanza aplicaciones |
| `10 + 10`, `sqrt(144)`, `200 * 10%` | Calculadora (`%` es porcentaje; módulo es `mod(a, b)`); Enter copia |
| `10 MXN a USD`, `10 USD + 20 EUR + 10 ARS to MXN` | Divisas con tasa BCE u open.er-api, desglose por término y fecha; Enter copia el total |
| `!b youtube`, `!g rust`, `!ddg arch` | Búsqueda web (Brave, Google, Bing, DuckDuckGo) |
| `main.py`, `docs/investig` | Busca archivos; el panel derecho previsualiza sólo archivos (nunca apps) |
| `%o analiza esto` | Lanza OpenCode en una terminal con el prompt (antes comprueba que el binario exista). `%c`, `%x`, `%g` y `%p` para Claude, Codex, Gemini y Pi |
| `5 km to miles`, `100 F to C` | Unidades; Enter copia |
| `time Tokyo`, `hora cdmx` | Hora de otra zona, leída con `date` y `TZ` |
| `@gh`, `@luma` | Quicklinks de `config.quicklinks` |
| `> neofetch` | Abre el comando en una terminal flotante |
| `qr https://alpyr.net` | Genera el QR y lo abre |
| `color` | Toma un color de la pantalla y copia el HEX |
| `captura` | Captura de pantalla al portapapeles |
| tu keyword de `commands.jsonc` | Ejecuta ese argv, sin shell |
| cualquier texto | Consulta las extensiones instaladas, si hay |

En los archivos: **Enter** abre, **Shift+Enter** copia la ruta. Los previews son de sólo lectura:
imagen con tamaño y dimensiones, código con **resaltado y números de línea**, PDF con páginas,
vídeo con miniatura y metadatos (Enter lo abre en tu reproductor), audio con metadatos. Tope de
64 KB de texto y sin ejecutar nunca el archivo. En la búsqueda web se muestra el navegador
predeterminado real; en agentes, si el binario está instalado.

Luma también atiende el protocolo `omarchy-menu-select` y `omarchy-menu-input`: los scripts que
piden una lista o un texto pueden seguir llamando a esos comandos. `luma select` y `luma input`
implementan el mismo contrato. Los shims están en `bin/`; `luma install` los copia a
`~/.local/bin` junto al CLI. `install-cli` solo copia `bin/luma`. Si Luma no está cargado, los
shims caen al binario original de Omarchy. La tabla completa está en
[`docs/parity.md`](docs/parity.md).

Las extensiones y los comandos propios se documentan en
[`docs/extensions.md`](docs/extensions.md): extensiones en un proceso Node aparte con
`bwrap --unshare-net --unshare-pid`, permisos `files`/`process`, y `commands.jsonc` para argv
del usuario. Toda ejecución va por argv separado; no hay `sh -c`, `eval` ni red para las
extensiones.

## Repositorios

- **Canónico:** [git.alpyr.net/Angel-JASG/luma](https://git.alpyr.net/Angel-JASG/luma). Aquí
  vive el desarrollo, los tags y el release.
- **Espejo GitHub:** [github.com/Angel-JASG/luma](https://github.com/Angel-JASG/luma), para
  quien instala o sigue el proyecto desde GitHub. Se sincroniza desde el canónico y las
  releases se publican en ambas forjas. Si el espejo va por detrás, `luma update` no puede
  inventar los commits que faltan: la instalación canónica es la que recibe los temas nuevos
  primero.

El id del plugin (`angel-jasg.luma`) y la configuración no cambian según la URL desde la que
instales.

## Instalación

Elige una de las dos URLs:

```bash
# canónico
omarchy plugin add https://git.alpyr.net/Angel-JASG/luma.git --enable

# espejo GitHub
omarchy plugin add https://github.com/Angel-JASG/luma.git --enable

~/.config/omarchy/plugins/angel-jasg.luma/bin/luma install
omarchy restart shell
```

`luma install` copia el CLI, `luma-toggle` y los shims a `~/.local/bin`, y toma SUPER + SPACE
con un bloque reversible en `~/.config/hypr/bindings.lua`. El overlay no se mantiene cargado
(`keepLoaded: false`); se instancia al primer toggle. Luma no ocupa la barra de Omarchy: se abre
con el atajo o con `luma toggle`. El plugin se habilita en `plugins` sin icono; si vienes de la
versión que usaba el widget de barra, ejecuta `omarchy plugin enable angel-jasg.luma` una vez.
El atajo llama a la ruta absoluta `$HOME/.local/bin/luma-toggle`;
`~/.local/bin` debe estar en `PATH` para `luma` y para los shims.

```bash
luma update          # muestra los commits y pide confirmación antes de aplicar
luma update --yes    # omite la pregunta (para scripts sin TTY)
luma rollback        # restaura config, keybind y archivos; conserva el estado
luma uninstall       # restaura lo mismo y retira el estado
```

`luma update` consulta el remoto, congela el commit revisado, muestra los commits pendientes
respecto a él y pide confirmación. Sin terminal hay que pasar `--yes` expresamente. La descarga usa la URL ya
validada y se rechaza si el remoto cambia o si el commit aplicado no es el revisado; después
usa `omarchy plugin update --yes` (la confirmación ya se hizo), que avanza solo con
fast-forward, valida y revierte si el plugin nuevo no cumple el manifiesto. Si quieres revisar
el diff antes, ejecuta `omarchy plugin update` a mano. Después refresca `luma`, `luma-toggle`
y los shims solo si el estado de `luma install` sigue gestionándolos. Si Ajustes sigue
mostrando la galería vieja, `omarchy restart shell` recarga el QML.

`uninstall` y `rollback` restauran las rutas congeladas al instalar, con el snapshot de
`config.json` y `bindings.lua` anterior a la instalación. Los cambios hechos después se
archivan en `$XDG_STATE_HOME/luma/install/removed` antes de restaurar. En instalaciones
anteriores a ese congelado, los dotfiles enlazados (Stow/chezmoi) se restauran a mano desde
`$XDG_STATE_HOME/luma/install/backups`.

## Contrato del plugin

Luma cumple el manifiesto y las reglas del shell de Omarchy:

- `manifest.json` con `schemaVersion: 1`, `kinds: ["menu", "overlay"]` y un
  `entryPoints.menu`/`entryPoints.overlay` relativo que existe (`Luma.qml`).
- `keepLoaded: false`: el overlay se instancia al abrir, no queda corriendo oculto.
- Sin symlinks dentro de la carpeta del plugin; los assets y temas se leen con rutas
  confinadas.
- Texto de archivos, red, IPC y configuración con `Text.PlainText`. El único `RichText`
  es el resaltado de código, que escapa cada fragmento en `core/Highlight.js`.
- Movimiento con `Style.duration` y respeto a `config.animations`/`Style.reduceMotion`;
  las acciones duran 80–220 ms.
- Traducciones propias en `i18n/` (`en`, `es`, `es-MX`) con caída a inglés. El catálogo
  de Omarchy es de Omarchy; Luma no lo edita.

Verificación: `omarchy plugin validate .` y `./scripts/check.sh`.

Para desarrollarlo desde el repo, sin clonar dos veces:

```bash
ln -sfn "$PWD" ~/.config/omarchy/plugins/angel-jasg.luma
omarchy plugin enable angel-jasg.luma
omarchy restart shell   # los cambios de QML no se recargan solos con symlink
```

## Uso

```bash
luma                      # abre o cierra
luma open '{"query":"cod"}'
luma install              # CLI, wrapper, shims y SUPER + SPACE
luma rollback             # restaura el estado anterior
luma update               # actualiza el plugin y los binarios instalados
luma uninstall            # restaura y retira el estado
luma theme validate --all # valida los temas del repo y del usuario
luma theme import <ruta> # valida y copia un tema JSONC local al usuario
luma setup-keybind        # ALT + SPACE (si usas dictación en Omarchy, elige otro)
luma setup-blur           # añade la regla de blur de Hyprland (pide confirmación)
luma remove-blur
luma doctor
```

`bin/luma` no compila nada: habla con `omarchy-shell` y toca sólo bloques marcados. `luma
install` copia archivos a `~/.local/bin` con backup y hash previo.

`luma doctor` muestra el estado del plugin y qué binarios encuentra. Los marcados como
`core` (`omarchy-shell`, `timeout`, `stat`, `head`, `xdg-open`) hacen falta para el uso
diario; el resto habilita una función concreta (`fd` archivos, `bwrap` extensiones, `node`
temas de usuario y extensiones, `curl` divisas). Los trece temas curados se leen de
`themes/index.json` y no necesitan Node; sin Node solo se pierden los temas propios.
`luma doctor --json` devuelve `{tools, missing, ok}` para scripts y tests.

## Configuración

Todo es opcional. `~/.config/luma/config.json` (modelo en
[`docs/config.example.json`](docs/config.example.json)):

```json
{
  "theme": "glass",
  "preview": "expand",
  "animations": true,
  "displayName": "Angel Flores",
  "features": { "files": true, "previews": true, "calc": true, "currency": true,
                "web": true, "agents": true, "system": true }
}
```

- **theme**: ocho materiales con el mismo árbol de QML: `glass` (vidrio translúcido,
  especular y respiración del acento), `graphite` (negro sólido, sin efectos), `linear`
  (canvas casi negro, acento índigo, radio corto), `raycast` (carbón, filo rojo, selección con
  muelle), `vercel` (papel blanco, acento azul, hairline), `notion` (papel cálido, violeta,
  bordes suaves), `omarchy` (el menú de Omarchy: opaco, esquinas rectas, texto en acento sobre
  la selección, sin animación) y `omarchy-light` (lo mismo en papel). Cada tema declara todos
  sus tokens: radio y radio de fila, estilo y grosor de borde, transparencia, brillos,
  `entranceStyle`/`exitStyle` (fade, rise, scale, fall, shrink, none) con sus duraciones,
  deslizamiento de la selección y escalonado de filas. Se elige en Ajustes › Apariencia.

  El repo incluye trece temas con identidad propia: `minimal`, `paper`, `blueprint`,
  `hacker`, `aurora`, `aurora-edge`, `aurum`, `liquid-prism`, `neon`, `nocturne`,
  `pixel-art`, `startwave-xp` y `omarchy-ember`. Al instalar el plugin aparecen
  automáticamente en la galería, sin importarlos a mano; se leen del plugin y se
  actualizan con él. Los curados salen de `themes/index.json`, así que la galería
  funciona aunque no haya Node; los temas de usuario sí necesitan Node para listarse.
  La galería muestra `glass`, `omarchy`, esos trece y los temas de usuario. Los demás built-ins (`graphite`, `linear`, `raycast`, `vercel`, `notion`,
  `omarchy-light`) quedan como base de `extends` para no perderlos.
- **temas propios**: `~/.config/luma/themes/<id>/theme.jsonc`. El formato, las
  funciones de color, los parts y los shaders están en
  [`docs/theme-spec.md`](docs/theme-spec.md); la guía práctica con ejemplos y un prompt para GPT
  está en [`docs/theme-guide.md`](docs/theme-guide.md); `luma theme validate --all` los revisa.
  Para instalar uno: `luma theme import ~/ruta/al/tema` (carpeta o `theme.jsonc`). Valida el
  archivo, copia `assets/` y `shaders/` si vienen con la carpeta, y crea la tarjeta al volver a
  abrir Ajustes. `--force` reemplaza uno existente y deja el anterior en
  `$XDG_STATE_HOME/luma/theme-backups`.
- **tema de Omarchy**: escribe `temas` en el launcher para cambiar el tema global; la tarjeta
  **Omarchy** lo sigue.
- **preview**: `expand` (la tarjeta se ensancha al abrir un archivo), `fixed` (el ancho no cambia
  y la preview aparece dentro) u `off` (sin previews).
- **animations**: `false` apaga transiciones, fondos animados y acciones de tema sin tocar las
  de Omarchy. Un tema puede declarar `animations.actions` (`pulse`, `glow`, `flash`, `shake`)
  para teclear, resolver, ejecutar, copiar o fallar, y un `background` opcional con imagen o
  efecto `matrix`/`scanlines`.
- **displayName**: nombre que aparece en el saludo. Vacío usa `USER` y lo convierte de
  `angel-flores` a `Angel Flores`; se edita en Ajustes › Acerca de. El saludo cambia solo
  entre mañana, tarde y noche según la hora y el idioma de Omarchy.
- **idioma**: Luma lee el idioma de Omarchy y sus catálogos propios en `i18n/` (`en`, `es`,
  `es-MX`); una clave ausente cae a la base y luego a inglés. Para añadir un idioma, copia
  `i18n/en.json` a `<código>.json` y traduce solo las claves que quieras.
- **features**: desactiva un proveedor entero (no se clasifica, no aparece).

El `theme` también puede vivir en la entrada del plugin dentro de `shell.json`; el archivo de
Luma gana si existe.

## Acciones de sistema, sin menús ajenos

Luma no te manda al menú de Omarchy: hace la acción él mismo. Si un texto coincide con una app
y con una entrada del menú, gana la app; escribe `menu` para abrir el menú completo.

- `tema` lista los temas instalados y `tema cat` filtra; Enter aplica `omarchy theme set`.
- `fondo`, `bloquear`, `reiniciar`, `apagar`, `captura`, `notificaciones`: comandos directos.
- `actualizar`, `instalar`, `desinstalar`, `atajos`: herramientas interactivas que se abren en una
  terminal flotante, nunca dentro del launcher.
- `ajustes` (o `settings`, según el idioma) muestra la fila **Ajustes de Luma**; Enter abre su
  propia ventana (temas, preview, línea de foco y cada función) sin dejar el lanzador detrás.
  En el preview de código las líneas largas se recortan con elipsis; el audio apila tamaño,
  título y teclas. Los colores del código se regeneran al cambiar de tema.
  Todo se guarda en `~/.config/luma/config.json` al instante.

`!n` abre **ventana privada** en un navegador real: usa el predeterminado si es un binario conocido
y, si no, el primero disponible (Brave/Chromium/Chrome con `--incognito`, Firefox con
`--private-window`). Si no hay ninguno, cae a `xdg-open` y lo dice en la preview.

## Vidrio, no humo

El desenfoque de fondo lo hace Hyprland, porque un cliente Wayland no puede leer lo que hay
detrás de él. La ventana de Luma mide lo que mide la tarjeta, así que se desenfoca lo que queda
detrás del vidrio y no el escritorio entero. `luma setup-blur` añade a `~/.config/hypr/looknfeel.lua` un bloque reversible que
activa el vidrio esmerilado de Omarchy y una `layer_rule` para el namespace
`^(luma|luma-settings)$`. Sobre eso, Luma dibuja su material: velo tintado, especular, bisel
interior, filo de acento, barrido de luz y una respiración lenta del borde. El tema ajusta esos
efectos con `parts.panel` (`specular`, `bevel`, `volume`, `sheen`, `sweep`, `stripe`) y
`glow.opacity`. Sin blur, la tarjeta se vuelve opaca y se ve igual de intencional.

## Verificación

No hay CI ni runners: todo se comprueba en la máquina que tiene el plugin.

```bash
./scripts/check.sh                # tests, qmllint, JSON, bash, espacios y manifest
./tests/run-all.sh                # solo la suite
luma doctor                       # dependencias y estado de la instalación
omarchy plugin validate .
omarchy-shell shell toggle angel-jasg.luma
journalctl --user -t omarchy-shell -n 100 | grep -i luma
```

## Contribuir

Lee [`CONTRIBUTING.md`](CONTRIBUTING.md). No hay CI: un cambio está listo cuando
`./scripts/check.sh` pasa en local y la UI se probó con `omarchy restart shell`. Para
vulnerabilidades, usa [`SECURITY.md`](SECURITY.md), no un issue público.

## Documentación

- [`docs/00-investigacion.md`](docs/00-investigacion.md): cómo funciona el shell de Omarchy,
  qué exige un plugin, análisis de Omarchy Find y qué se puede y no se puede hacer con "vidrio".
- [`docs/01-arquitectura-y-plan.md`](docs/01-arquitectura-y-plan.md): arquitectura, módulos,
  enrutado de intenciones, seguridad, diseño y plan por fases.
- [`docs/parity.md`](docs/parity.md): comparación fila por fila con `omarchy.menu`, protocolo
  dmenu y decisiones sobre lo que Luma todavía no cubre.
- [`docs/theme-spec.md`](docs/theme-spec.md): formato JSONC de temas, funciones de color,
  parts, animaciones, shaders y validación.
- [`docs/theme-guide.md`](docs/theme-guide.md): guía práctica, ejemplo completo y prompt
  para generar temas con GPT.
- [`docs/extensions.md`](docs/extensions.md): extensiones con permisos, `commands.jsonc`,
  host Node y ejemplo funcional.
- [`CONTRIBUTING.md`](CONTRIBUTING.md): requisitos, verificación local y estilo.
- [`SECURITY.md`](SECURITY.md): cómo reportar y qué queda fuera de alcance.
- [`CHANGELOG.md`](CHANGELOG.md): cambios por versión.
- [`docs/release.md`](docs/release.md): lista de comprobación para publicar y espejar.

## Licencia

MIT © Angel-JASG
