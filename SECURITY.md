# Seguridad

Luma es un lanzador local. No tiene telemetría y no abre puertos. Luma no hace peticiones de red
propias salvo la consulta HTTPS a Frankfurter para las divisas; los binarios y comandos que
delegas (agentes, `omarchy update/install`, `commands.jsonc`) sí pueden usar red. Las
extensiones corren en un proceso Node aparte, sin red, y los comandos del usuario se ejecutan
por argv separado.

## Versiones soportadas

La rama `main` y la última versión `0.1.x`.

## Cómo reportar

No abras un issue público con el detalle. Si el forge ofrece avisos privados, úsalo; si no,
abre un issue breve pidiendo contacto privado, sin detalles, y espera respuesta antes de
publicar nada. Incluye versión de Luma, de Omarchy y de Node, pasos para reproducir y el impacto
que ves. Si el fallo afecta a datos del usuario, no adjuntes esos datos: describe la forma.

## En alcance

- Inyección de comandos o de opciones en `fd`, `stat`, `ffprobe`, `xdg-open`, terminal o
  cualquier `Process`.
- Lectura de archivos fuera de las rutas permitidas: `$HOME` completo, `~/.ssh`, `~/.config`,
  traversal con `..`, symlinks y el directorio de otra extensión.
- Escape del aislamiento de extensiones: red, escritura en `$HOME`, `child_process` sin permiso
  `process`, cruce de permisos entre extensiones y conexión a sockets de sesión bajo `$HOME`.
  `process` no monta `$HOME`: dentro del sandbox es un directorio vacío, sin archivos del
  usuario ni sockets de la sesión. Solo ve el directorio de la extensión y las roots permitidas.
- Inyección de HTML o texto en la preview y en las filas.
- Rutas de `commands.jsonc` o del protocolo dmenu que permitan escribir fuera del directorio
  privado del request.
- Escalada de privilegios o ejecución de un texto libre sin que el usuario lo pida.

## Fuera de alcance

- `commands.jsonc` y las extensiones que el propio usuario instala: se ejecutan con sus
  permisos por diseño. Instala solo lo que hayas revisado.
- Los temas JSONC son datos, no código; un tema inválido se descarta.
- Vulnerabilidades de `fd`, `ffmpeg`, `node`, `bwrap`, `curl` o de Omarchy. Repórtalas a su
  proyecto.
- Ajustes que requieren que el usuario apruebe el cambio, como instalar un keybind o el blur.

## Prácticas del proyecto

- Ejecución por argv separado; nunca `sh -c`, `eval` ni `Function`. Hay dos excepciones
  deliberadas: el escape `>`, que el usuario teclea y confirma en la preview, y las acciones
  del menú de Omarchy, que son fragmentos de shell de su propio archivo y se ejecutan con
  `bash -lc`, igual que su menú.
- Texto de archivos, red e IPC con `Text.PlainText`.
- Preview de solo lectura, tope de 64 KB y sin ejecutar el archivo.
- Extensiones con `node --permission` y `bwrap --unshare-net --unshare-pid`; sin `bwrap` no se
  ejecuta ninguna.
- Quicklinks solo `http(s)`. Divisas solo por HTTPS fijo: Frankfurter/BCE cuando toda la
  canasta está en el BCE y open.er-api cuando falta una moneda. La consulta envía solo los
  códigos elegidos, se cachea con hash en `~/.cache/luma` y se muestra la fuente en la preview.
- Los fondos de tema solo cargan imágenes raster dentro de `assets/`, sin symlinks, sin `..`
  y con tope de 8 MB; el intérprete las limita además a 1920×1080 al decodificar.
- Instalación con backup y hash; `uninstall`/`rollback` restauran el estado exacto.

No hay recompensa económica. Se responde en lo posible y se acredita el reporte si el autor lo
acepta.
