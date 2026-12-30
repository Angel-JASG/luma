<p align="center">
  <img src="preview.png" alt="Luma con cuatro temas: Hacker, Aurora Edge, Aurum y Pixel Art">
</p>

<h1 align="center">Luma</h1>

<p align="center"><strong>Lanzador de comandos para Linux Wayland.</strong><br>
Se abre con un atajo. Escribes y Luma muestra lo que hará Enter.</p>

<p align="center">MIT · <strong>0.1.4 publicada</strong> · <strong>luma-host 0.2.0-dev</strong> en desarrollo</p>

## Qué es Luma hoy

En este repositorio conviven **dos formas de ejecutar Luma**, para no romper la
instalación actual mientras se construye la aplicación independiente:

| | Plugin publicado (0.1.4) | Anfitrión independiente (F1, `0.2.0-dev`) |
|---|---|---|
| Qué es | Plugin de `omarchy-shell` (Quickshell/QML) | Binario C++ `luma-host` con Qt6 Quick y `layer-shell-qt` |
| Estado | Instalable y vigente en el marketplace | En desarrollo en `main`, **sin publicar** |
| Cómo se abre | `luma` o `omarchy-shell shell toggle angel-jasg.luma` | `luma-host` en Wayland (`--check-qml` sin Wayland) |
| Dependencias | `omarchy-shell`, Hyprland, Quickshell | Qt6, `layer-shell-qt`, Wayland; **sin Omarchy** |
| Funciones | Apps, archivos, intenciones, agentes, `>`, QR, color, captura, extensiones, Ajustes completos y menú de Omarchy | Búsqueda y preview, apps `.desktop`, calc/divisas/unidades/hora/quicklinks/web, temas y Ajustes; pendientes más abajo |
| Configuración | `~/.config/luma/config.json` y `shell.json` (tema) | El mismo `config.json`; `shell.json` solo aporta el tema |

**Si quieres instalar Luma**, sigue [«Instalar el plugin publicado»](#instalar-el-plugin-publicado-014).
**Si vienes a desarrollar o probar la app independiente**, compila `host/`
([«Anfitrión independiente»](#anfitrión-independiente-f1-en-desarrollo)).
El plan del corte está en [`docs/f1-plan.md`](docs/f1-plan.md), la estrategia
de versiones en [`docs/versionado.md`](docs/versionado.md) y el índice en
[`docs/README.md`](docs/README.md).

- **Propósito**: instalar y usar 0.1.4 hoy; compilar y verificar F1 desde el repo.
- **Estado**: 0.1.4 vigente; F1 en desarrollo, sin publicar.
- **Última revisión**: 2026-12-30.
- **Verificación**: `./scripts/check.sh` (cubre ambos caminos).

## Instalar el plugin publicado (0.1.4)

Añade el plugin desde su repositorio público de GitHub:

```bash
omarchy plugin add https://github.com/Angel-JASG/luma.git --enable
```

Revisa el repo antes de instalarlo. `--enable` lo activa sin preguntar; si lo quitas, Omarchy
te preguntará al terminar. El desarrollo vive en [git.alpyr.net](https://git.alpyr.net/Angel-JASG/luma)
y GitHub es un [espejo](https://github.com/Angel-JASG/luma) sincronizado, con el mismo id
(`angel-jasg.luma`) y la misma configuración.

Después, si quieres el CLI y los shims del menú en `~/.local/bin`:

```bash
~/.config/omarchy/plugins/angel-jasg.luma/bin/luma install
```

`install` copia `luma`, `luma-toggle`, `omarchy-menu-select` y `omarchy-menu-input`. No toca
tus keybindings ni tu configuración, y es idempotente: repetirlo solo refresca los binarios.
Necesitas `~/.local/bin` en el `PATH`. Luma no ocupa la barra: aparece solo cuando la abres.

### Tu atajo

Luma no te quita SUPER + SPACE. Elige cómo abrirla:

```bash
luma setup-keybind "ALT + SPACE"   # bloque marcado en ~/.config/hypr/bindings.lua
luma remove-keybind                # lo quita
```

El bloque es tuyo: edítalo o bórralo cuando quieras, también con Luma instalada. Otra opción
es añadir una fila en `~/.config/omarchy/extensions/omarchy-menu.jsonc` con
`"action": "omarchy-shell shell toggle angel-jasg.luma"` para que Luma aparezca en el menú
de Omarchy. Los shims `omarchy-menu-select` e `omarchy-menu-input` redirigen los scripts de
Omarchy a Luma y vuelven al binario original si el plugin no está cargado.

### Actualizar y desinstalar

```bash
omarchy plugin update angel-jasg.luma   # actualización de Omarchy
luma update                             # muestra los commits y pregunta antes
luma update --yes                       # sin pregunta, para scripts
luma uninstall                          # retira binarios y estado
luma rollback                           # restaura binarios y conserva el estado
```

`luma update` usa `omarchy plugin update --yes`, comprueba el commit aplicado y refresca los
binarios gestionados, sin tocar tus atajos ni tu config. Si no hay commits nuevos termina con
éxito y no pide confirmación. `uninstall` y `rollback` restauran los binarios desde backups con
hash. Tu `~/.config/luma/config.json` y tus keybindings quedan como estén. Si Ajustes no
muestra los temas nuevos tras actualizar: `omarchy restart shell`.

## Dependencias

`luma doctor` muestra las que tienes y las que faltan. Las básicas son `omarchy-shell`
(IPC con el shell; sin él Luma no abre), `xdg-open` (abrir archivos y URLs), `timeout`
(límite de búsquedas y procesos), `stat` y `head` (vistas previas). El resto habilita
funciones concretas: `omarchy` (instalar y validar el plugin), `node` (temas propios y
extensiones), `bwrap` (aislar extensiones), `fd` (búsqueda de archivos), `jq` (shims
del menú), `curl` (divisas del BCE), `qrencode` (QR), `ffprobe` y `ffmpeg` (vídeo),
`pdfinfo` (PDF) e `identify` de ImageMagick (dimensiones de imagen). Si falta una de
las básicas el uso diario se rompe; si falta una de las otras, esa función no aparece
o se degrada.

## Qué escribes y qué pasa (plugin 0.1.4)

| Escribes | Pasa |
|---|---|
| `firefox` | Abre la aplicación |
| `10 + 10`, `sqrt(144)`, `200 * 10%` | Calculadora; `%` es porcentaje y `mod(a, b)` el módulo |
| `10 MXN a USD` | Divisas con tasa del BCE; Enter copia el total |
| `5 km to miles`, `100 F to C` | Unidades; Enter copia el resultado |
| `time Tokyo`, `hora cdmx` | Hora de otra zona |
| `!g rust`, `!ddg arch` | Búsqueda web en el navegador predeterminado |
| `main.py`, `docs/investig` | Busca archivos y los previsualiza a la derecha |
| `%o analiza esto` | Abre OpenCode en una terminal con ese prompt (`%c`, `%x`, `%g`, `%p` para los otros agentes) |
| `@gh` | Abre un quicklink de tu config |
| `> neofetch` | Ejecuta el comando en una terminal flotante |
| `qr https://alpyr.net`, `color`, `captura` | QR, color de pantalla o captura al portapapeles |
| `tema`, `fondo`, `ajustes` | Temas de Omarchy, fondo de pantalla o ajustes de Luma |
| tu keyword de `commands.jsonc` | Ejecuta ese argv, sin shell |
| texto cualquiera | Pregunta a las extensiones instaladas, si las hay |

En los archivos, Enter abre y Shift+Enter copia la ruta. La vista previa es de solo lectura:
imágenes con dimensiones, código con números de línea, PDF con páginas, vídeo con miniatura,
audio con metadatos. Nunca ejecuta el archivo y corta el texto a 64 KB.

Luma también responde a `omarchy-menu-select` y `omarchy-menu-input`, así que los scripts de
Omarchy siguen funcionando. Si el plugin no está cargado, esos shims caen al binario original.
La comparación completa está en [`docs/parity.md`](docs/parity.md).

## Temas

La imagen de arriba muestra la misma interfaz con cuatro temas: Hacker, Aurora Edge, Aurum y
Pixel Art. Vienen con el plugin y están en Ajustes › Apariencia, junto a `glass` y `omarchy`.
En total hay trece temas curados: `minimal`, `paper`, `blueprint`, `hacker`, `aurora`,
`aurora-edge`, `aurum`, `liquid-prism`, `neon`, `nocturne`, `pixel-art`, `startwave-xp` y
`omarchy-ember`.

Puedes crear los tuyos en `~/.config/luma/themes/<id>/theme.jsonc`. El formato está en
[`docs/theme-spec.md`](docs/theme-spec.md), un ejemplo y un prompt en
[`docs/theme-guide.md`](docs/theme-guide.md). Para traer uno:

```bash
luma theme validate --all
luma theme import ~/ruta/al/tema
```

Escribe `tema` para cambiar el tema global de Omarchy. La tarjeta Omarchy usa ese mismo tema.
Los temas del plugin se leen de `themes/index.json`, así que la galería funciona sin Node.
Los temas que crees tú sí lo necesitan para aparecer.

## Ajustes

Todo es opcional y se guarda al instante en `~/.config/luma/config.json`:

```json
{
  "theme": "glass",
  "preview": "expand",
  "animations": true,
  "displayName": "Angel Flores",
  "features": { "files": true, "calc": true, "currency": true, "web": true }
}
```

- **theme**: el aspecto de la tarjeta. Cada tema define sus colores, bordes, radio y
  animaciones de entrada y salida.
- **preview**: `expand` ensancha la tarjeta al abrir un archivo, `fixed` la deja igual y `off`
  desactiva las vistas previas.
- **animations**: `false` apaga las transiciones de Luma sin tocar las de Omarchy.
- **displayName**: el nombre del saludo. Si está vacío, usa tu usuario.
- **features**: si pones una opción en `false`, ese proveedor no se clasifica ni aparece.
- **idioma**: sigue el de Omarchy, con catálogos propios en `i18n/` (`en`, `es`, `es-MX`).

Escribe `ajustes` para abrir la ventana de Ajustes: temas, vista previa, foco y funciones.

## Seguridad y extensiones

Luma corre sin sandbox dentro de `omarchy-shell` cuando está habilitado. Revisa su código,
los comandos que ejecuta y su acceso a archivos y red antes de instalarlo.

Las extensiones corren en otro proceso Node, dentro de `bwrap` sin red. Solo reciben los
permisos que declaran (`files` o `process`). Los comandos que añadas tú son datos: se pasan
como argv, sin shell. El permiso `process` puede ejecutar comandos y leer tu `$HOME`, así que
concédelo solo a extensiones tuyas o que hayas revisado. Los detalles están en
[`docs/extensions.md`](docs/extensions.md).

El desenfoque lo hace Hyprland. Luma solo cubre el área de la tarjeta, no desenfoca todo el
escritorio. `luma setup-blur` añade una regla reversible; sin blur la tarjeta sigue siendo
legible.

## Comandos

```bash
luma                      # abre o cierra
luma open '{"query":"cod"}'
luma doctor               # estado y dependencias
luma setup-keybind        # ALT + SPACE, por si usas dictación en Omarchy
luma setup-blur / remove-blur
```

`bin/luma` no compila nada: habla con `omarchy-shell` y solo edita bloques marcados en tus
archivos.

## Anfitrión independiente (F1, en desarrollo)

Esta es la columna derecha de [«Qué es Luma hoy»](#qué-es-luma-hoy): la app
independiente que se construye en `host/`, aún sin publicar y sin sustituir al
plugin 0.1.4. Compila un binario C++ con Qt6 Quick y `layer-shell-qt` que carga
`host/qml/` sin Quickshell ni imports de Omarchy.

Requiere `cmake`, `g++`, Qt6 (`Core`, `Gui`, `Qml`, `Quick`), `layer-shell-qt` y
una sesión Wayland:

```bash
cmake -S host -B /tmp/opencode/luma-host-build
cmake --build /tmp/opencode/luma-host-build
/tmp/opencode/luma-host-build/luma-host             # Esc cierra
/tmp/opencode/luma-host-build/luma-host --check-qml  # integración QML sin Wayland
/tmp/opencode/luma-host-build/luma-host --self-test  # 97 aserciones de HostBridge
```

Ya funcionan búsqueda de archivos y apps `.desktop`, preview de texto con
números de línea, imagen, PDF y metadatos de vídeo/audio, las intenciones puras
de `core/` (calc, divisas en caché, unidades, hora, quicklinks y web), los
trece temas curados y los de usuario con `background`, `borderKeyframes`,
`animations.actions` y `reduceMotion`, saludo reveal, lista con píldora
deslizante, hover, rueda y `PageUp/PageDown`, y Ajustes sobre `config.json`.

Todavía no están las miniaturas de vídeo, los GIF/WebP animados en el preview
de archivo, la galería de temas ni el idioma en Ajustes, ni `qr`, `color`,
`shell`, `agents`, `system`, `commands` o `extensions`, ni la apertura de URLs
de `web`/`quicklinks`, el blur sin Hyprland o el protocolo dmenu. El detalle y
los pendientes están en [`docs/f1-plan.md`](docs/f1-plan.md); el modelo de
seguridad del anfitrión está en
[`docs/decisiones-seguridad.md`](docs/decisiones-seguridad.md).

## Verificación

No hay CI. El gate local cubre el plugin y el anfitrión:

```bash
./scripts/check.sh   # suite Node y shell, 136 vectores, host, qmllint, JSON, bash,
                     # temas, índice, espacios, guiones y manifiesto
omarchy plugin validate .
omarchy-shell shell toggle angel-jasg.luma
journalctl --user -t omarchy-shell -n 100 | grep -i luma
```

Si desarrollas desde el repo, puedes enlazarlo sin clonar dos veces:

```bash
ln -sfn "$PWD" ~/.config/omarchy/plugins/angel-jasg.luma
omarchy plugin enable angel-jasg.luma
omarchy restart shell
```

## Más documentación

El índice de documentos está en [`docs/README.md`](docs/README.md). Para contribuir o
avisar de una vulnerabilidad, abre [`CONTRIBUTING.md`](CONTRIBUTING.md) y
[`SECURITY.md`](SECURITY.md). Las versiones están en [`CHANGELOG.md`](CHANGELOG.md).

## Licencia

MIT © 2026 Angel-JASG. El texto completo está en [`LICENSE`](LICENSE).
Las fuentes, logos y dependencias de terceros se listan en
[`THIRD-PARTY.md`](THIRD-PARTY.md).
