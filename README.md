<p align="center">
  <img src="assets/luma%20themes.png" alt="Luma con cuatro temas: Hacker, Aurora Edge, Aurum y Pixel Art">
</p>

<h1 align="center">Luma</h1>

<p align="center"><strong>Lanzador de comandos para Omarchy.</strong><br>
Se abre con un atajo. Escribes y Luma muestra lo que hará Enter.</p>

<p align="center"><strong>Plugin de Omarchy</strong> · MIT · 0.1.1</p>

Luma se abre en el centro de la pantalla con un atajo. La ventana es una caja de texto:
escribes y aparece una vista previa de lo que hará Enter. Sirve para abrir aplicaciones y
archivos, calcular, convertir divisas y unidades, ver la hora, buscar en la web, lanzar agentes
y abrir los ajustes.

## Instalar

Usa una de estas dos URLs:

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

`update` te muestra los commits nuevos y espera a que confirmes. Después comprueba que se aplicó
lo que viste. No toca tu config ni tu atajo. `uninstall` y `rollback` restauran los archivos
desde backups con hash, incluidos los cambios que hiciste después de instalar.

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

## Verificación

No hay CI. Las pruebas se corren en la máquina donde está el plugin:

```bash
./scripts/check.sh                # suite, qmllint, JSON, bash y manifiesto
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

- [`docs/00-investigacion.md`](docs/00-investigacion.md): cómo funciona el shell de Omarchy.
- [`docs/parity.md`](docs/parity.md): comparación con el menú de Omarchy y el protocolo dmenu.
- [`docs/theme-spec.md`](docs/theme-spec.md) y [`docs/theme-guide.md`](docs/theme-guide.md): temas.
- [`docs/extensions.md`](docs/extensions.md): extensiones y comandos propios.
- [`CONTRIBUTING.md`](CONTRIBUTING.md) y [`SECURITY.md`](SECURITY.md): cómo contribuir y cómo
  avisar de vulnerabilidades (mejor ahí que en un issue público).
- [`CHANGELOG.md`](CHANGELOG.md) y [`docs/release.md`](docs/release.md): versiones y publicación.

MIT © Angel-JASG
