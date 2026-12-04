# Changelog

Todos los cambios relevantes de Luma. Formato basado en Keep a Changelog y versionado
semántico.

## [Unreleased]

### Añadido

- `parts.panel.borderGradient`: borde degradado cónico animado con `colors`,
  `speed` y `glow`; un halo difuminado hacen la aureola sin depender de blur.
- Tema `aurora-edge`: casi negro, cian, azul, violeta y rosa, con el filo en movimiento.
- Tema `aurum`: laca cálida y oro fundido, con el borde en ámbar y brasa.

### Corregido

- La aureola de los temas con degradado ya no se recorta contra la ventana: Ajustes y el launcher reservan margen y el halo va detrás del tinte.
- `scripts/check.sh` usa el `qmllint` de Qt6 aunque haya uno de Qt5 en el PATH.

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

[0.1.0]: https://git.alpyr.net/Angel-JASG/luma
