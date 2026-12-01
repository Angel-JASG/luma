# Luma

Minimalist universal command launcher for Omarchy.

Luma es un plugin del shell de Omarchy: se abre con un atajo, ocupa el centro de la pantalla y
tiene una sola caja de texto. Nada de dashboard. Lo que escribas decide qué pasa: aplicaciones,
archivos, matemáticas, divisas, búsqueda web, agentes o ajustes del sistema, con una preview de
lo que hará Enter antes de hacerlo.

Estado: **fase 4 parcial**. Funcionan la ventana de vidrio, el saludo como placeholder, la
búsqueda de aplicaciones y archivos con preview de contenido, la calculadora, el conversor de
divisas (tasas del BCE, con fecha y caché) y la búsqueda web con prefijos. Agentes y control de
Omarchy llegan en las siguientes fases (ver `docs/01-arquitectura-y-plan.md`).

## Qué entiende

| Escribes | Pasa |
|---|---|
| `firefox` | Busca y lanza aplicaciones |
| `10 + 10`, `sqrt(144)`, `200 * 10%` | Calculadora (`%` es porcentaje; módulo es `mod(a, b)`); Enter copia |
| `10 MXN a USD`, `100 usd to mxn` | Divisas con la tasa del BCE y su fecha; Enter copia |
| `!b youtube`, `!g rust`, `!ddg arch` | Búsqueda web (Brave, Google, Bing, DuckDuckGo) |
| `main.py`, `docs/investig` | Busca archivos; el panel derecho previsualiza sólo archivos (nunca apps) |
| `%o analiza esto` | Muestra la sesión de OpenCode (directorio, modelo, si está instalado) |

En los archivos: **Enter** abre, **Shift+Enter** copia la ruta. Los previews son de sólo lectura:
imagen con tamaño y dimensiones, código con **resaltado y números de línea**, PDF con páginas,
vídeo con miniatura y metadatos (Enter lo abre en tu reproductor), audio con metadatos. Tope de
64 KB de texto y sin ejecutar nunca el archivo. En la búsqueda web se muestra el navegador
predeterminado real; en agentes, si el binario está instalado.

## Instalación

```bash
omarchy plugin add https://git.alpyr.net/Angel-JASG/luma.git --enable
omarchy restart shell
```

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
luma setup-keybind        # ALT + SPACE (si usas dictación en Omarchy, elige otro)
luma setup-blur           # añade la regla de blur de Hyprland (pide confirmación)
luma remove-blur
luma doctor
```

`bin/luma` no instala ni compila nada: habla con `omarchy-shell` y toca sólo bloques marcados
en tu configuración.

## Temas

Dos materiales, mismo layout. Se eligen en la entrada del plugin dentro de
`~/.config/omarchy/shell.json` (o en la entrada de la barra, si el icono vive ahí):

```json
{ "id": "angel-jasg.luma", "theme": "graphite" }
```

- `glass` (por defecto): vidrio translúcido, especular, barrido de luz y respiración del acento.
- `graphite`: negro sólido, sin barrido ni respiración, borde hairline. El minimalista.

Sin la clave `theme`, se usa `glass`.

## Vidrio, no humo

El desenfoque de fondo lo hace Hyprland, porque un cliente Wayland no puede leer lo que hay
detrás de él. La ventana de Luma mide lo que mide la tarjeta, así que se desenfoca lo que queda
detrás del vidrio y no el escritorio entero. `luma setup-blur` añade a `~/.config/hypr/looknfeel.lua` un bloque reversible que
activa el vidrio esmerilado de Omarchy y una `layer_rule` para el namespace `luma`. Sobre eso,
Luma dibuja su material: velo tintado, especular, filo de acento, barrido de luz y un cometa que
recorre el borde. Sin blur, la tarjeta se vuelve opaca y se ve igual de intencional.

## Verificación

No hay CI ni runners: todo se comprueba en la máquina que tiene el plugin.

```bash
./tests/run-all.sh          # lógica pura + contrato del manifest + sintaxis del CLI
omarchy plugin validate .
omarchy-shell shell toggle angel-jasg.luma
journalctl --user -t omarchy-shell -n 100 | grep -i luma
```

## Documentación

- [`docs/00-investigacion.md`](docs/00-investigacion.md) — cómo funciona el shell de Omarchy,
  qué exige un plugin, análisis de Omarchy Find y qué se puede y no se puede hacer con "vidrio".
- [`docs/01-arquitectura-y-plan.md`](docs/01-arquitectura-y-plan.md) — arquitectura, módulos,
  enrutado de intenciones, seguridad, diseño y plan por fases.

## Licencia

MIT © Angel-JASG
