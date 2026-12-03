# Changelog

Todos los cambios relevantes de Luma. Formato basado en Keep a Changelog y versionado
semántico.

## [0.1.0] - 2026-12-02

### Añadido

- Launcher de una caja con tarjeta de vidrio, animaciones por tema y saludo como placeholder.
- Búsqueda de aplicaciones y archivos con preview de imagen, código con resaltado, PDF, vídeo,
  audio y texto, con topes y sin ejecutar el archivo.
- Calculadora, unidades, divisas con la tasa del BCE y caché, zonas horarias y búsqueda web con
  prefijos y ventana privada.
- Agentes por alias (`%o`, `%c`, `%x`, `%p`) con detección del binario y preview del comando.
- Menú de Omarchy, acciones de sistema, QR, selector de color y captura de pantalla.
- Protocolo `omarchy-menu-select`/`omarchy-menu-input` con shims y fallback al binario original.
- Temas JSONC declarativos, esquema, intérprete, tres ejemplos y `luma theme validate`.
- Extensiones en un proceso Node aparte con permisos `files`/`process`, `bwrap
  --unshare-net --unshare-pid` y `commands.jsonc` para argv del usuario.
- `luma install`, `uninstall`, `rollback` y `luma-toggle` con backups, hashes y bloque de
  keybind reversible.
- `luma doctor` con dependencias `core`/`extra` y salida `--json`.
- Suite local sin CI: lógica pura en Node, CLI en bash, `qmllint`, contrato del plugin y
  comprobaciones de espacios y guiones largos.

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
