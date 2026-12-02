# Extensiones y comandos propios

Luma acepta dos formas de ampliar el lanzador sin tocar su QML:

- `commands.jsonc`: comandos declarativos, sin código.
- `extensions/<id>/`: código JavaScript con un manifiesto y permisos.

Las dos viven en `~/.config/luma/`. El proceso del shell nunca evalúa el
`index.js` de una extensión: lo hace un host Node aparte, con permisos
declarados.

## Comandos propios

Archivo: `~/.config/luma/commands.jsonc`

```jsonc
{
  "commands": [
    {
      "keyword": "fecha",
      "title": "Fecha y hora",
      "argv": ["date"]
    },
    {
      "keyword": "ip",
      "title": "IP pública",
      "argv": ["curl", "-s", "ifconfig.me"]
    }
  ]
}
```

Al escribir el keyword exacto, Luma muestra el comando. Enter ejecuta `argv`
por separado, sin shell. `keyword` acepta letras, números, punto, guion y guion
bajo. `argv` acepta entre 1 y 32 textos no vacíos.

El archivo se recarga solo. Un archivo inválido deja la lista vacía y no impide
usar el lanzador.

## Extensión

```
~/.config/luma/extensions/<id>/
  extension.json
  index.js
```

`extension.json`:

```json
{
  "apiVersion": 1,
  "id": "hello",
  "title": "Hello",
  "permissions": ["files"]
}
```

`id` debe coincidir con el nombre del directorio. Permisos posibles:

| Permiso | Efecto |
|---|---|
| `files` | Expone `api.readText(path)` y `api.list(path)`, solo en el directorio de la extensión y en `Documents`, `Downloads`, `Pictures`, `Videos` y `Desktop` de `$HOME`. |
| `process` | Expone `api.run(argv)`, sin shell, con timeout de 5 s y salida máxima de 64 KB. Node solo permite `child_process` con este permiso. |

`network` no se concede nunca. Node corre con `--permission` sin `--allow-net`,
y el runner quita `fetch`, `WebSocket` y `XMLHttpRequest` del global. Sin
`process`, incluso un `require("child_process")` directo es denegado por Node.

`index.js` exporta los ganchos:

```js
module.exports = {
  onQuery: function(text, api) {
    if (text.toLowerCase().indexOf("hello") !== 0) return []
    return [{
      title: "Hello, " + text,
      subtitle: "extensión de ejemplo",
      value: "hello",
      item: { text: text }
    }]
  },

  onActivate: function(item, api) {
    api.log("Hello activate", item.item && item.item.text)
  },

  commands: [
    { keyword: "hello-echo", title: "Hello echo", argv: ["/bin/echo", "hola"] }
  ]
}
```

- `onQuery(text, api)` devuelve hasta 32 resultados `{ title, subtitle?, value?, item? }`.
- `onActivate(item, api)` recibe el resultado completo elegido (`title`,
  `subtitle`, `value`, `item`). El payload propio suele estar en `item.item`.
- `commands` es una lista estática con `keyword`, `title` y `argv`. Si el
  keyword coincide, Enter ejecuta el comando, pero **solo con permiso
  `process`**.

Una extensión sin `process` puede consultar y mostrar resultados, pero
`api.run` lanza `permiso process no concedido`. Una extensión sin `files` no
puede leer ni listar archivos.

## Host

Luma lanza el host por consulta y por activación:

```bash
node scripts/extensions-host.js query "texto"
node scripts/extensions-host.js activate /ruta/a/extension '{"title":"..."}'
```

El host requiere `node` en `PATH` y:

- Escanea `~/.config/luma/extensions/`.
- Valida cada manifiesto y salta las extensiones rotas sin romper la consulta.
- Carga `index.js` en un contexto `vm` con `module`, `exports`, `api` y un
  `console` que escribe en stderr.
- Devuelve JSON por stdout. Los errores de una extensión van en `errors` y no
  tumban a las demás.
- Tiene timeout externo de 5 s por consulta.

`api` incluye `permissions` y `log(...)`. `log` escribe en stderr, nunca en el
JSON de stdout.

## Límites y seguridad

- El aislamiento es el modelo de permisos de Node, no `vm`: sin `--allow-net`
  no hay red, sin `--allow-child-process` no hay procesos y sin
  `--allow-fs-write` no hay escritura. No es un contenedor del sistema
  operativo; instala extensiones que hayas revisado.
- `files` resuelve rutas reales y rechaza symlinks que salgan de sus carpetas,
  archivos de más de 64 KB y listados de más de 256 entradas. No permite
  `~/.ssh`, `~/.config` ni otros dotfiles.
- `process` usa argv separado, `shell: false`, `cwd: $HOME`, timeout de 5 s y
  salida máxima de 64 KB. Concede ejecución como tu usuario: un comando lanzado
  por una extensión no hereda las restricciones de `files`.
- `extension.json` e `index.js` no pueden ser symlinks, y el directorio debe
  estar bajo `~/.config/luma/extensions/`.
- Un manifiesto inválido, un `index.js` roto o una consulta lenta no impiden
  abrir Luma: esa extensión no aporta resultados y el resto sigue.

## Ejemplo funcional

En el repositorio:

- `examples/extensions/hello/extension.json`
- `examples/extensions/hello/index.js`
- `examples/commands.jsonc`

Para probarlo:

```bash
mkdir -p ~/.config/luma/extensions
cp -a examples/extensions/hello ~/.config/luma/extensions/hello
cp examples/commands.jsonc ~/.config/luma/commands.jsonc
```

Después escribe `hello` o `fecha` en Luma.

## Desactivar

Las funciones `extensions` y `commands` se pueden apagar en Ajustes. También se
pueden quitar del archivo `features` de `~/.config/luma/config.json`.
