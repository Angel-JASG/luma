# Formato de temas de Luma

Contrato del `theme.jsonc`: claves, tokens, assets y validación. Para el flujo
práctico y el prompt, abre [`theme-guide.md`](theme-guide.md).

- **Propósito**: fijar el esquema que interpretan `core/ThemeSpec.js` y `theme.schema.json`.
- **Estado**: vigente.
- **Última revisión**: 2026-12-28.
- **Verificación**: `./bin/luma theme validate --repo`.

Un tema es un archivo `theme.jsonc` declarativo. No ejecuta código, no abre
archivos por su cuenta y no toca la red. Si el archivo es inválido, Luma lo
descarta y arranca con el tema built-in que corresponda.

## Ubicación

```
~/.config/luma/themes/<id>/theme.jsonc
~/.config/luma/themes/<id>/assets/        (opcional)
~/.config/luma/themes/<id>/shaders/       (opcional)
```

El `id` del archivo debe coincidir con el nombre del directorio. Es el valor
que se pone en `theme` de `~/.config/luma/config.json` solo cuando el tema está
activo. Los temas de usuario aparecen como tarjetas en Ajustes › Apariencia.
Los temas curados del plugin viven en `themes/` y aparecen automáticamente en la
galería; `luma theme import` se reserva para temas de terceros.

## Importar un tema

```bash
luma theme import ~/Descargas/mi-tema          # carpeta con theme.jsonc
luma theme import ~/Descargas/mi-tema/theme.jsonc
luma theme import ~/Descargas/mi-tema --force  # reemplaza y deja backup
```

La importación valida el JSONC contra `theme.schema.json`, comprueba el id y
los shaders, y copia el tema a `~/.config/luma/themes/<id>/`. Si la ruta es una
carpeta, también copia `assets/` y `shaders/`; si es un `theme.jsonc` suelto,
los toma de su misma carpeta. No sigue ni copia symlinks. Sin `--force` no pisa
un tema existente; con `--force` deja el anterior en
`$XDG_STATE_HOME/luma/theme-backups` (normalmente `~/.local/state`). No hay red:
solo rutas locales. El tema aparece como tarjeta al volver a abrir Ajustes.

## Estructura

```jsonc
{
  "apiVersion": 1,
  "id": "neon",
  "name": "Neon",
  "extends": "glass",
  "vars": {
    "bg": "#080810",
    "fg": "#f0eaff",
    "accent": "#ff2bd6"
  },
  "palette": {
    "canvas": "var(bg)",
    "ink": "var(fg)",
    "accent": "var(accent)"
  },
  "typography": { "family": "mono", "size": 15, "rowSize": 14, "lineHeight": 1.2 },
  "geometry": { "radius": 18, "rowRadius": 9, "borderWidth": 2, "inset": 2, "spacing": 8 },
  "parts": {
    "panel": {
      "background": "rgba(var(bg), 0.92)",
      "border": {
        "color": "rgba(var(accent), 0.65)",
        "width": 2,
        "inset": 1,
        "style": "double",
        "glow": { "color": "rgba(#27e8ff, 0.55)", "radius": 12, "opacity": 0.55 }
      },
      "text": "var(fg)"
    },
    "row": { "background": "rgba(var(fg), 0.05)", "text": "var(fg)" },
    "row.selected": {
      "background": "rgba(var(accent), 0.22)",
      "border": { "color": "rgba(var(accent), 0.85)", "width": 1 },
      "text": "var(fg)"
    },
    "preview": { "background": "rgba(var(bg), 0.94)", "text": "var(fg)" },
    "settings": { "background": "rgba(var(bg), 0.96)", "text": "var(fg)" }
  },
  "animations": {
    "entrance": "rise",
    "exit": "fall",
    "duration": 180,
    "selection": 120,
    "stagger": 18,
    "border": {
      "keyframes": [
        { "at": 0, "opacity": 0.35 },
        { "at": 50, "opacity": 0.95 },
        { "at": 100, "opacity": 0.35 }
      ],
      "loop": "infinite",
      "duration": 4200,
      "fallback": "static"
    },
    "actions": {
      "type":    { "effect": "pulse", "duration": 90,  "intensity": 0.12, "color": "var(accent)" },
      "execute": { "effect": "flash", "duration": 140, "intensity": 0.12 }
    }
  },
  "background": {
    "dim": 0.15,
    "effect": { "type": "matrix", "color": "var(accent)", "opacity": 0.16, "density": 26 }
  },
  "transitions": { "surface": 150, "row": 110 },
  "shaders": {
    "border": { "file": "shaders/border.frag", "uniforms": { "uTime": "time", "uAccent": "accent" } }
  }
}
```

## Campos

| Campo | Obligatorio | Contenido |
|---|---|---|
| `apiVersion` | Sí | Debe ser `1`. |
| `id` | Sí | Minúsculas, números, punto, guion y guion bajo. |
| `name` | No | Nombre visible. |
| `extends` | No | Id de un tema built-in. Base de la que se heredan los tokens. |
| `vars` | No | Valores reutilizables: textos, números o booleanos. |
| `palette` | Sí | `canvas`, `ink`, `accent`; opcionales `muted`, `selection`, `danger`. |
| `typography` | No | `family`, `size`, `rowSize`, `lineHeight`, `effect`, `effectColor`. |
| `geometry` | No | `radius`, `rowRadius`, `rowJoin`, `rowGap`, `borderWidth`, `inset`, `spacing`, `fieldRadius`, `fieldHeight`, `listRadius`, `listPadding`, `previewPadding`. |
| `parts` | No | `panel`, `list`, `field`, `row`, `row.selected`, `preview`, `settings`. |
| `animations` | No | Entrada, salida, selección, escalonado, borde y `actions`. |
| `background` | No | Imagen o efecto opcional: `image`, `fit`, `position`, `opacity`, `blur`, `dim`, `tint`, `motion`, `speed`, `animated`, `effect`. |
| `transitions` | No | Duraciones de superficie y fila. |
| `shaders` | No | Archivos `.frag` y sus uniforms declarados. |

`extends` solo acepta temas built-in (`glass`, `graphite`, `linear`, `raycast`,
`vercel`, `notion`, `omarchy`, `omarchy-light`). No hay herencia entre archivos
de usuario, para evitar ciclos y dependencias ocultas.

## Funciones de color

Los valores de color aceptan hex (`#rgb`, `#rrggbb`, `#aarrggbb` con alfa
primero, como Qt) y estas funciones, que se pueden anidar:

| Función | Resultado |
|---|---|
| `rgba(color, alpha)` | El color con otro alfa, de 0 a 1. |
| `lighten(color, amount)` | Mezcla con blanco. |
| `darken(color, amount)` | Mezcla con negro. |
| `mix(a, b, amount)` | Mezcla lineal entre dos colores. |
| `var(name)` | Valor de `vars` o de `palette`. |

Ejemplos válidos:

```jsonc
"accent": "lighten(var(bg), 0.45)"
"selection": "rgba(var(accent), 0.18)"
"muted": "mix(var(bg), var(fg), 0.52)"
```

## Parts y bordes

Cada part puede declarar `background`, `text`, `muted` y `border`. El campo de
texto tiene además `parts.field`, que cambia su fondo, borde y texto sin tocar
la tarjeta:

```jsonc
"parts": {
  "field": {
    "background": "#f2ead8",
    "border": { "color": "#ffb000", "width": 2 },
    "text": "#071521",
    "muted": "#5a5142"
  }
},
"geometry": { "fieldRadius": 0, "fieldHeight": 64 }
```

`fieldRadius` y `fieldHeight` van en `geometry`; el borde del campo usa su
propio `border` (color y width). El borde es un objeto:

```jsonc
"border": {
  "color": "rgba(var(fg), 0.14)",
  "width": 1,
  "inset": 0,
  "style": "hairline",
  "glow": { "color": "rgba(var(accent), 0.4)", "radius": 10, "opacity": 0.4 }
}
```

`style` acepta `hairline`, `soft`, `double`, `dashed`, `dotted` y `none`. En el
renderer actual `style`/`inset`/`glow` se aplican al `panel`; el resto de parts
aplican `color` y `width`. En `panel`, `glow.color` tiñe el filo acentuado y
`glow.opacity` controla su intensidad; `glow.radius` queda como metadato.
`panel` acepta además `specular`, `bevel` y `volume` (0 a 1), `sheen`
(booleano), `sweep` (0 a 0.25) y `stripe` (color): brillo superior, bisel
interior, volumen inferior, reflejo viajero y línea de luz. `parts.list` es el panel interior opcional de los
resultados: fondo, borde, `muted` del texto vacío, `geometry.listRadius` y
`listPadding`. Sin `parts.list` las filas se pintan directamente sobre la
tarjeta.

`parts.panel.borderGradient` sustituye el borde sólido por un anillo con
degradado cónico que gira. Acepta `colors` (2 a 4 colores), `speed` (0 a 60000
ms por vuelta; 0 lo deja quieto) y `glow` (0 a 1, intensidad y ancho de la
aureola). El anillo se pinta con dos halos concéntricos difuminados por GPU y un
filo nítido; `border.color` se conserva como respaldo si el tema se abre con un
renderer antiguo. Luma reserva margen de ventana solo para temas con degradado,
así el halo se dispersa sin cortarse. `themes/aurora-edge` lo usa.

`geometry.rowJoin` acepta `separate` (cada fila con su propio fondo redondeado,
lo de siempre) o `joined` (una sola superficie: las esquinas se redondean solo en
el borde de la lista y `row.border` pasa a ser la línea entre filas). `rowGap`
(0 a 12) controla la separación entre items; con `joined` el hueco muestra la
superficie, no la tarjeta. `glow` solo tiene sentido en `panel`. `inset` separa el
borde del filo exterior en el panel y en los bordes discontinuos.

## Animaciones

| Campo | Valores |
|---|---|
| `entrance` / `exit` | `fade`, `rise`, `scale`, `fall`, `shrink`, `pop`, `slide-left`, `slide-right`, `none`. |
| `duration` | 0 a 1000 ms. |
| `selection` | 0 a 600 ms. |
| `stagger` | 0 a 200 ms. |
| `border.loop` | `once`, `pulse`, `infinite`. |
| `border.duration` | 0 a 60000 ms. |
| `border.fallback` | `none` o `static`; se usa si el compositor no anima. |
| `border.keyframes` | Entre 2 y 16 pasos `{ at, opacity }`, `at` de 0 a 100. Si hay keyframes y no indicas `loop`/`duration`, se usan `pulse` y 4200 ms. |
| `typography.effect` | `none`, `outline`, `raised` o `sunken`; se aplica a filas y preview. |
| `typography.effectColor` | Color del contorno o sombra de texto. |

El renderer actual aplica `entrance`, `exit`, `duration`, `selection`,
`stagger`, `border.loop`, `border.duration` y los `keyframes` del borde: el
borde exterior interpola la opacidad de cada paso. Con `reduce-motion` el borde
queda estático y visible. `border.fallback` se acepta como metadato.

## Shaders

Un shader se declara por archivo, siempre dentro de `shaders/` del tema:

```jsonc
"shaders": {
  "border": {
    "file": "shaders/border.frag",
    "uniforms": { "uTime": "time", "uAccent": "accent" }
  }
}
```

El validador exige que el archivo exista, no sea symlink y no salga del
directorio del tema. El shader solo declara uniforms: no recibe rutas, archivos
ni red. El renderer QML actual valida y guarda el shader; ejecutarlo queda en
manos del backend GPU para no abrir una superficie de shader sin revisión.

## Validación

```bash
luma theme validate --all
luma theme validate --repo
luma theme validate themes/neon/theme.jsonc
```

`--all` revisa `themes/` del plugin y `~/.config/luma/themes/`; `--repo` solo
los del plugin, que es lo que usa `scripts/check.sh`. Salida esperada:

```
ok   aurora themes/aurora/theme.jsonc
ok   aurora-edge themes/aurora-edge/theme.jsonc
ok   aurum themes/aurum/theme.jsonc
ok   blueprint themes/blueprint/theme.jsonc
ok   liquid-prism themes/liquid-prism/theme.jsonc
ok   minimal themes/minimal/theme.jsonc
ok   neon themes/neon/theme.jsonc
ok   nocturne themes/nocturne/theme.jsonc
ok   omarchy-ember themes/omarchy-ember/theme.jsonc
ok   paper themes/paper/theme.jsonc
ok   pixel-art themes/pixel-art/theme.jsonc
ok   startwave-xp themes/startwave-xp/theme.jsonc
ok   hacker themes/hacker/theme.jsonc
theme validate: 13 tema(s) válido(s)
```

La validación usa `theme.schema.json` y después el intérprete real
(`core/ThemeSpec.js`). Un tema que pase el esquema pero use un color irresoluble
también se rechaza.

Si copias un ejemplo a `~/.config/luma/themes/` y ejecutas `--all`, el tema de
usuario reemplaza al del repo con el mismo id; no es un duplicado y se informa
con una línea `nota <id>`.

## Temas curados

| Id | Carácter |
|---|---|
| `aurora` | Grafito, menta y violeta; glow tenue, filas sueltas y borde que respira. |
| `aurora-edge` | Casi negro y cian; borde degradado cónico que gira con aureola. |
| `aurum` | Laca cálida y oro fundido; el mismo borde cónico, en ámbar y brasa. |
| `blueprint` | Azul marino, campo crema cuadrado, lista unida, borde discontinuo y entrada `pop`. |
| `liquid-prism` | Vidrio azul noche con cian; specular, bisel y filo animado. |
| `minimal` | Blanco neutro y tinta negra; campo sin caja, lista fundida y sin glow. |
| `neon` | Azul noche y magenta; borde doble, glow fuerte, alto contraste y entrada `scale`. |
| `nocturne` | Grafito cálido y acero; campo sin caja, lista fundida y fade corto. |
| `omarchy-ember` | Carbón cálido y brasa; glow ámbar contenido, mono y entrada `fall`. |
| `paper` | Crema y ciruela; campo sin caja, lista fundida y fade corto. |
| `pixel-art` | Consola de 16 bits; esquinas duras, borde doble, paleta de cuatro luces y texto con contorno. |
| `startwave-xp` | Plata y azul Luna; campo blanco, lista Explorer y verde de Inicio. |
| `hacker` | Negro y fósforo; lluvia matrix, campo oscuro, borde punteado, entrada lateral y texto raised. |

## Lo que aplica el renderer

- `palette` define canvas, tinta y acento.
- `geometry` define radio, radio de fila, `rowJoin`/`rowGap`, grosor de borde,
  separación interior (`spacing`), margen de ventana (`inset`), radio y alto del
  campo (`fieldRadius`/`fieldHeight`), el panel interior de resultados
  (`listRadius`/`listPadding`) y el aire interior de la preview
  (`previewPadding`, 0 a 32; por defecto 12).
- `parts.panel` define el fondo, el borde (color, grosor, inset y estilo),
  `glow.color` (filo animado) y `glow.opacity` (su intensidad). Acepta además
  `specular`, `bevel` y `volume` (0 a 1), `sheen`, `sweep` y `stripe` para el
  material de vidrio.
- `parts.panel.borderGradient` cambia el borde sólido por un degradado cónico
  (`colors`, `speed`, `glow`) que gira y sangra hacia fuera con halos. Con
  `reduce-motion` el degradado queda quieto pero visible.
- `animations.actions` declara efectos cortos por evento: `type`, `select`,
  `resolve`, `execute`, `copy`, `error`, `open` y `close`. Cada acción acepta
  `effect` (`none`, `pulse`, `glow`, `flash`, `shake`), `duration` (0 a 1000),
  `intensity` (0 a 1) y `color` opcional. Un tema sin `actions` no cambia nada.
- `background` es opcional. `image` debe vivir en `assets/` del tema y ser raster
  (png, jpg, webp, avif o gif); `fit` es `cover`, `contain`, `tile` o `stretch`;
  `position` es `center`, `top`, `bottom`, `left` o `right`; `motion` es `none`,
  `fixed`, `parallax` o `kenburns`; `dim`, `tint` y `blur` controlan el velo.
  `effect.type` permite `matrix` o `scanlines` sin imagen. `animated: true`
  reproduce GIF/WebP animados en el fondo del tema. `speed` va de 4000 a
  120000 ms, `effect.speed` de 1000 a 60000 ms y `effect.density` de 4 a 64
  columnas.
- `parts.list` define la superficie interior opcional de los resultados:
  fondo, borde y `muted` del texto vacío.
- `parts.row` y `parts.row.selected` definen fondos, bordes, texto y `muted`
  (el subtexto). Con `rowJoin: "joined"` el fondo se pinta una vez en
  `parts.list` (o en `row.background`) y `row.border` separa las filas.
- `parts.field` y `geometry.fieldRadius`/`fieldHeight` definen el campo de
  texto: fondo, borde, texto y alto.
- `parts.preview` y `parts.settings` definen sus fondos, bordes y `muted`
  (el texto secundario).
- `animations` define entrada, salida, duración, selección, escalonado, el
  pulso del borde y las acciones cortas. `transitions.surface` ajusta la salida
  y `transitions.row` actúa como respaldo de `animations.selection`.
- `typography.size` y `typography.rowSize` ajustan campo y filas.
- `typography.effect` (`outline`, `raised`, `sunken`) y `effectColor` se aplican
  a filas y preview.
- `typography.family`: `"pixel"` usa la fuente Silkscreen incluida en el repo;
  `"sans"` y cualquier otro valor conservan la familia del shell en 0.1.4 y la
  del sistema en F1 (sin Omarchy), para no romper Nerd Font.
- Guardados para el motor, sin efecto en el renderer QML actual: los shaders,
  `borderFallback`, `glow.radius` y el `inset` de bordes que no sean `panel`.

## Límites

- Un tema inválido nunca impide abrir Luma: se descarta y se usa el built-in.
- Un `id` que no coincide con el directorio no se carga; el validador lo
  rechaza.
- Los shaders no pueden ser symlinks ni salir de `shaders/`.
- `background.image` tampoco puede ser symlink, salir de `assets/` ni superar
  8 MB; el validador lo rechaza antes de cargar el tema.
- No hay herencia entre archivos de usuario en esta versión.
