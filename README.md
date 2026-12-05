<p align="center">
  <img src="assets/luma%20themes.png" alt="Luma con cuatro temas: Hacker, Aurora Edge, Aurum y Pixel Art">
</p>

<h1 align="center">Luma</h1>

<p align="center"><strong>Un lanzador para Omarchy.</strong><br>
Abres una caja, escribes y Enter hace lo que pediste.</p>

<p align="center"><strong>Plugin de Omarchy</strong> · MIT · 0.1.1</p>

Luma se abre en el centro de la pantalla con un atajo. No hay dashboard ni menús que recorrer:
una sola caja de texto y una preview de lo que va a ocurrir antes de confirmar. Busca apps y
archivos, calcula, convierte divisas y unidades, da la hora, busca en la web, lanza agentes y
abre tus ajustes.

## Instalar

Elige la forja que prefieras:

```bash
# canónico
omarchy plugin add https://git.alpyr.net/Angel-JASG/luma.git --enable

# espejo en GitHub
omarchy plugin add https://github.com/Angel-JASG/luma.git --enable
```

Después instalas el CLI y el atajo:

```bash
~/.config/omarchy/plugins/angel-jasg.luma/bin/luma install
omarchy restart shell
```

`install` copia `luma`, `luma-toggle` y los shims del menú en `~/.local/bin` y añade
SUPER + SPACE a `~/.config/hypr/bindings.lua`. El bloque lleva marcas y se puede quitar.
Luma no ocupa la barra: solo aparece cuando lo abres. Necesitas `~/.local/bin` en el `PATH`.
Si vienes de una versión que usaba widget de barra, habilita el plugin una vez:
`omarchy plugin enable angel-jasg.luma`.

Para actualizar, deshacer o retirar:

```bash
luma update           # muestra los commits y pregunta antes de aplicar
luma update --yes     # sin pregunta, para scripts
luma rollback         # vuelve al estado anterior y guarda el estado para auditar
luma uninstall        # lo mismo y borra el estado
```

`update` congela el commit que revisaste, comprueba que es el que se aplica y no toca tu
config ni tu atajo. `uninstall` y `rollback` restauran los archivos desde backups con hash,
incluidos los cambios que hiciste después de instalar.

El desarrollo vive en [git.alpyr.net](https://git.alpyr.net/Angel-JASG/luma); GitHub es un
[espejo](https://github.com/Angel-JASG/luma). El id del plugin (`angel-jasg.luma`) y tu
configuración son los mismos en ambos.

## Qué escribes y qué pasa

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

En los archivos, Enter abre y Shift+Enter copia la ruta. La preview es de solo lectura:
imágenes con dimensiones, código con números de línea, PDF con páginas, vídeo con miniatura,
audio con metadatos. Nunca ejecuta el archivo y corta el texto a 64 KB.

Luma también responde a `omarchy-menu-select` y `omarchy-menu-input`, así que los scripts de
Omarchy siguen funcionando. Si el plugin no está cargado, esos shims caen al binario original.
La comparación completa está en [`docs/parity.md`](docs/parity.md).

## Temas

La imagen de arriba muestra la misma interfaz con cuatro temas: Hacker, Aurora Edge, Aurum y
Pixel Art. Vienen con el plugin y aparecen solos en Ajustes › Apariencia, junto a `glass` y
`omarchy`. En total hay trece temas curados: `minimal`, `paper`, `blueprint`, `hacker`,
`aurora`, `aurora-edge`, `aurum`, `liquid-prism`, `neon`, `nocturne`, `pixel-art`,
`startwave-xp` y `omarchy-ember`.

Puedes crear los tuyos en `~/.config/luma/themes/<id>/theme.jsonc`. El formato está en
[`docs/theme-spec.md`](docs/theme-spec.md), un ejemplo y un prompt en
[`docs/theme-guide.md`](docs/theme-guide.md). Para traer uno:

```bash
luma theme validate --all
luma theme import ~/ruta/al/tema
```

Escribes `tema` en el launcher para cambiar el tema global de Omarchy; la tarjeta Omarchy lo
sigue. Los temas del plugin se leen de `themes/index.json`, así que la galería funciona sin
Node. Los tuyos sí lo necesitan para aparecer.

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

- **theme**: el material de la tarjeta. Cada tema define sus propios colores, bordes, radio y
  animaciones de entrada y salida.
- **preview**: `expand` ensancha la tarjeta al abrir un archivo, `fixed` la deja igual y `off`
  desactiva las previews.
- **animations**: `false` apaga las transiciones de Luma sin tocar las de Omarchy.
- **displayName**: el nombre del saludo. Si está vacío, usa tu usuario.
- **features**: apaga un proveedor entero si no quieres que se clasifique ni aparezca.
- **idioma**: sigue el de Omarchy, con catálogos propios en `i18n/` (`en`, `es`, `es-MX`).

También puedes escribir `ajustes` en el launcher y abrir la ventana de Ajustes: temas, preview,
foco y funciones, sin dejar el lanzador detrás.

## Seguridad y extensiones

Las extensiones corren en otro proceso Node, dentro de `bwrap` sin red y sin PID del sistema.
Solo reciben los permisos que declaran (`files` o `process`). Los comandos propios son datos:
argv separado, sin `sh -c`, sin `eval` y sin red. El permiso `process` puede ejecutar comandos
y leer tu `$HOME`, así que solo dáselo a extensiones en las que confíes. Los detalles están en
[`docs/extensions.md`](docs/extensions.md).

El blur lo hace Hyprland: Luma solo dibuja sobre la tarjeta, no desenfoca el escritorio entero.
`luma setup-blur` añade una regla reversible; sin blur la tarjeta se ve igual de bien.

## Comandos

```bash
luma                      # abre o cierra
luma open '{"query":"cod"}'
luma doctor               # estado y dependencias
luma setup-keybind        # ALT + SPACE, por si usas dictación en Omarchy
luma setup-blur / remove-blur
```

`bin/luma` no compila nada: habla con `omarchy-shell` y edita solo bloques marcados.

## Verificación

No hay CI. Todo se comprueba en la máquina que tiene el plugin:

```bash
./scripts/check.sh                # suite, qmllint, JSON, bash y manifiesto
omarchy plugin validate .
omarchy-shell shell toggle angel-jasg.luma
journalctl --user -t omarchy-shell -n 100 | grep -i luma
```

Para desarrollar desde el repo sin clonar dos veces:

```bash
ln -sfn "$PWD" ~/.config/omarchy/plugins/angel-jasg.luma
omarchy plugin enable angel-jasg.luma
omarchy restart shell
```

## Más documentación

- [`docs/00-investigacion.md`](docs/00-investigacion.md): cómo funciona el shell de Omarchy.
- [`docs/parity.md`](docs/parity.md): comparación con el menú de Omarchy y el protocolo dmenu.
- [`docs/theme-spec.md`](docs/theme-spec.md) y [`docs/theme-guide.md`](docs/theme-guide.md): temas.
- [`docs/extensions.md`](docs/extensions.md): extensiones y comandos propios.
- [`CONTRIBUTING.md`](CONTRIBUTING.md) y [`SECURITY.md`](SECURITY.md): cómo contribuir y cómo
  reportar vulnerabilidades (mejor ahí que en un issue público).
- [`CHANGELOG.md`](CHANGELOG.md) y [`docs/release.md`](docs/release.md): versiones y publicación.

MIT © Angel-JASG
