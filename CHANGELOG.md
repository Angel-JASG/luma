# Changelog

Todos los cambios relevantes de Luma. Formato basado en Keep a Changelog y versionado
semántico.

## [0.1.4] - 2026-12-12

### Seguridad

- El runner de extensiones ya no recibe direcciones de sesión (`XDG_RUNTIME_DIR`, D-Bus,
  Wayland, Hyprland) y **no monta `$HOME` ni con `process`**: antes podía leer archivos
  del usuario y conectarse a sockets del escritorio bajo `$HOME`. Cambio de modelo de
  permisos documentado en `docs/extensions.md`. Aviso privado de sandbox resuelto.

## [0.1.3] - 2026-12-12

### Cambiado

- `luma install` es idempotente y solo instala binarios en `~/.local/bin`: ya no escribe
  atajos ni `config.json`. El atajo se pone con `luma setup-keybind` o a mano en Hyprland.
- Los estados de 0.1.1 se podan solos y `uninstall`/`rollback` no restauran archivos del
  usuario.

### Corregido

- `luma update` termina con éxito si no hay commits nuevos, falla si `git log` no puede
  leerlos y copia los binarios desde el commit revisado, nunca desde cambios sin commitear.
- README y documentación alineados con Omarchy 4.5/4.6+ y con la checklist del marketplace.

## [0.1.2] - 2026-12-11

### Añadido

- Convertidor de duraciones en texto: `120s a min`, `2h to min`, `1h30m a min`, con alias en español e inglés. Comparte la intención de unidades: Enter copia el resultado.
- Orden de resultados configurable en Ajustes › Apariencia: Aplicaciones, Configuración y Archivos. Por defecto va en ese orden y las coincidencias exactas aparecen primero.
- Control para elegir qué grupo encabeza la lista; los otros dos conservan su orden relativo.

### Corregido

- Buscar `configurar` vuelve a mostrar la entrada exacta del menú en lugar de solo aplicaciones parecidas.
- El ratón quieto sobre una fila ya no cambia la selección al escribir: el hover se ignora hasta que el cursor se mueve de verdad.
- Los submenús profundos de Configurar (por ejemplo Predeterminados › Terminal) ya no salen vacíos.
- El icono de Codex vuelve a verse al usar `%x`: Qt no interpretaba las variables CSS del SVG.
- `luma install` ya no escribe atajos ni `config.json`: es idempotente y solo gestiona los
  binarios; el atajo se pone con `luma setup-keybind`. Los estados de 0.1.1 se podan solos y
  `uninstall` no restaura archivos del usuario.
- `luma update` termina con éxito si no hay commits nuevos, falla si `git log` no puede
  leerlos y copia los binarios desde el commit revisado, nunca desde cambios sin commitear.

## [0.1.1] - 2026-12-05

### Añadido

- Los trece temas curados del plugin aparecen solos en Ajustes; ya no hay que importarlos a mano.
  Un tema de usuario con el mismo id gana sobre el curado.
- Tema `pixel-art` (PixelArt): consola de 16 bits con esquinas duras, borde doble, paleta de
  cuatro luces y texto con contorno.
- `geometry.previewPadding`: aire interior configurable para la preview, con 12 por defecto.
- Preview de audio con duración y dimensiones cuando `ffprobe` puede leerlas.
- GIF y WebP animados con `AnimatedImage` cuando las animaciones están activas.
- `parts.panel.borderGradient`: borde degradado cónico animado con `colors`,
  `speed` y `glow`; dos halos difuminados hacen la aureola.
- Temas `aurora-edge` y `aurum` con el filo en movimiento.
- Divisas de varios términos (`10 USD + 20 EUR + 10 ARS to MXN`), con desglose por término,
  total, fuente y fecha. `ARG` se normaliza a `ARS`.
- Proveedor híbrido: Frankfurter/BCE cuando toda la canasta está en el BCE y
  open.er-api cuando falta una moneda como ARS.
- `animations.actions`: efectos cortos por evento (`type`, `select`, `resolve`, `execute`,
  `copy`, `error`, `open`, `close`) con `pulse`, `glow`, `flash` o `shake`.
- `background` opcional por tema: imagen raster en `assets/`, `cover`/`contain`/`tile`/
  `stretch`, `dim`, `tint`, `blur`, `parallax`, `kenburns` y efectos `matrix`/`scanlines`.
- Iconos de agentes en `assets/agents/` con aviso de marcas, alias `%g` para Gemini y
  respaldo al glifo si el SVG no carga.
- Tema `hacker` con lluvia matrix, acciones verdes y el mismo contrato JSONC.
- `luma update`: actualiza el plugin con `omarchy plugin update --yes` y refresca `luma`,
  `luma-toggle` y los shims si `luma install` los gestiona, sin tocar keybind ni config.
- `themes/index.json`: catálogo curado ya resuelto para que la galería funcione sin Node;
  `scripts/themes-index.js --check` falla si se desfasa.

### Cambiado

- La preview de imagen, vídeo, audio, PDF y código vive dentro de un inset: ya no toca los
  bordes de la tarjeta. La imagen respeta el radio y el pie multimedia calcula su altura.
- `preview: "expand"` ensancha la tarjeta solo con la preview abierta; `"fixed"` mantiene el
  ancho. La columna de preview se adapta en pantallas estrechas.
- La miniatura de vídeo se reutiliza si ya existe y los metadatos se leen una vez por archivo.
- `luma theme validate --repo` permite validar solo los temas del plugin; `check.sh` lo usa para
  no depender de `~/.config/luma/themes`.
- Se retiraron `System.js`, `Menu.js`, `BorderPath.js`, `Quicklinks.js` y sus tests: no se usaban
  en producción y daban cobertura falsa.
- `PixelArt` usa la fuente pixel Silkscreen incluida en `assets/fonts/`; `typography.family:
  "pixel"` la activa en toda la interfaz sin cambiar la fuente de los demás temas.
- `Liquid Prism` se acerca al vidrio de Apple: más transparencia, bisel y especular contenidos,
  sin la línea blanca del borde superior.
- `Aurora Edge` y `Aurum` suben el borde a 5 px y bajan el halo para que el degradado y su giro
  se lean mejor.
- `terminal` se reemplaza por `hacker`: mismo fósforo, más fondo matrix y acciones de teclado.
  Los temas curados siguen siendo trece. Si no hay una copia de usuario con id `terminal`, el
  config se migra a `hacker`; una copia propia de `terminal` sigue ganando.
- El saludo toma `USER` (`angel-flores` -> `Angel Flores`) o `displayName`, y cambia de
  mañana/tarde/noche según la hora y el idioma de Omarchy.
- `PixelArt` responde a todas las acciones: abrir, teclear, seleccionar, resolver, ejecutar,
  copiar, error y cerrar.
- `luma update` muestra los commits pendientes y pide confirmación antes de aplicarlos;
  `--yes` la omite para scripts. La descarga usa la URL validada y se rechaza si el commit
  aplicado no es el que se revisó.
- `uninstall` y `rollback` solo restauran las rutas congeladas al instalar.

### Corregido

- La aureola de los temas con degradado ya no se recorta contra la ventana: Ajustes y el launcher reservan margen y el halo va detrás del tinte.
- Las filas de tema ya no llevan una acción shell muerta; el cambio de tema sigue yendo por argv.
- Liquid Prism ya no reserva el margen del halo cuando no tiene borde degradado: desaparece
  la línea clara que quedaba sobre la tarjeta.
- Aurora Edge y Aurum usan dos halos concéntricos con más blur y menos opacidad: el brillo se
  dispersa en vez de cortarse contra la ventana.
- `scripts/check.sh` usa el `qmllint` de Qt6 aunque haya uno de Qt5 en el PATH.
- `scripts/check.sh` revisa también el diff preparado.
- `luma-toggle` consulta si el plugin está habilitado antes de esperar la capa de Luma: al
  desactivarlo o eliminarlo, `SUPER + SPACE` abre `omarchy-menu` al instante en vez de tardar
  la gracia completa del fallback.
- La galería de Ajustes ya no depende de Node para enseñar los temas curados; sin Node solo
  faltan los temas de usuario.
- El README está reescrito en lenguaje llano y muestra los cuatro temas en la cabecera.

### Seguridad

- `process` en extensiones puede leer todo `$HOME` en solo lectura; queda documentado como parte
  del permiso, no como un escape del aislamiento.
- `background.image` solo puede vivir en `assets/` del tema, sin symlinks, sin `..`, con extensión
  raster y máximo 8 MB. El validador lo comprueba antes de cargar el tema.
- El manifiesto de instalación solo acepta rutas gestionadas y backups con hash, sin symlinks.
- El runner de extensiones impide que una extensión redefina `JSON.stringify` o
  `process.stdout.write`, rechaza respuestas con más de un marcador y no pasa `SSH_AUTH_SOCK`.
- Los subjects del log mostrados antes de actualizar se saneen para evitar secuencias de control.

## [0.1.0] - 2026-12-03

### Añadido

- Launcher de una caja con tarjeta de vidrio, animaciones por tema y saludo como placeholder.
- Búsqueda de aplicaciones y archivos con preview de imagen, código con resaltado, PDF, vídeo,
  audio y texto, con topes y sin ejecutar el archivo.
- Calculadora, unidades, divisas con la tasa del BCE y caché, zonas horarias y búsqueda web con
  prefijos y ventana privada.
- Agentes por alias (`%o`, `%c`, `%x`, `%p`) con detección del binario y preview del comando.
- Menú de Omarchy, acciones de sistema, QR, selector de color y captura de pantalla.
- Protocolo `omarchy-menu-select`/`omarchy-menu-input` con shims y fallback al binario original.
- Temas JSONC declarativos, esquema, intérprete y `luma theme validate`.
- Extensiones en un proceso Node aparte con permisos `files`/`process`, `bwrap
  --unshare-net --unshare-pid` y `commands.jsonc` para argv del usuario.
- `luma install`, `uninstall`, `rollback` y `luma-toggle` con backups, hashes y bloque de
  keybind reversible.
- `luma doctor` con dependencias `core`/`extra` y salida `--json`.
- Suite local sin CI: lógica pura en Node, CLI en bash, `qmllint`, contrato del plugin y
  comprobaciones de espacios y guiones largos.
- Motor de temas: `parts.list`, `geometry.rowJoin`/`rowGap`/`listRadius`/`listPadding`,
  efectos de panel (`specular`, `bevel`, `volume`, `sheen`, `sweep`, `stripe`) y
  `glow.opacity` para la intensidad del filo.
- Diez temas con identidad propia: `minimal`, `paper`, `blueprint`, `terminal`, `aurora`,
  `liquid-prism`, `neon`, `nocturne`, `startwave-xp` y `omarchy-ember`.
- Galería curada: `glass`, `omarchy` y los temas de usuario; el resto de built-ins queda
  como base de `extends`.
- Preview de código con elipsis para líneas largas y preview de audio con tamaño, título y
  teclas en una columna.
- Los colores del código del preview se regeneran al cambiar de tema.

### Cambiado

- El plugin ya no expone widget de barra: se habilita en `plugins` y no añade icono. Si vienes
  de la versión con widget, `omarchy plugin enable angel-jasg.luma` lo reactiva sin icono.
- `nocturne`, `minimal` y `paper` usan campo sin caja y lista fundida con la búsqueda.
- `liquid-prism` pasa a vidrio con specular, bisel, volumen, reflejo viajero y línea de luz.

### Corregido

- Las filas respetan `rowRadius` y los anchos de borde; `rowGap` separa de verdad.
- El bloque interior de resultados no rompe las esquinas de la tarjeta.
- El preview de audio ya no amontona tamaño, título y teclas.
- El preview no conserva la paleta del tema anterior.

### Seguridad

- Ejecución solo por argv separado; prohibido `sh -c`, `eval` y `Function`, salvo el escape `>`
  que el usuario teclea y confirma en la preview, y las acciones del menú de Omarchy, que son
  shell de su propio archivo y se ejecutan con `bash -lc`.
- Texto de archivos, red e IPC con `Text.PlainText`.
- Extensiones sin red, sin escritura en `$HOME` y sin bus de sesión; `process` monta `$HOME` en
  solo lectura.
- Sin `bwrap` no se ejecuta ninguna extensión.
- Quicklinks solo `http(s)`; divisas por HTTPS fijo.

[0.1.4]: https://git.alpyr.net/Angel-JASG/luma
[0.1.3]: https://git.alpyr.net/Angel-JASG/luma
[0.1.2]: https://git.alpyr.net/Angel-JASG/luma
[0.1.1]: https://git.alpyr.net/Angel-JASG/luma
[0.1.0]: https://git.alpyr.net/Angel-JASG/luma
