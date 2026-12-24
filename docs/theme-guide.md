# Guía para crear temas de Luma

Flujo práctico para diseñar, probar e importar un tema. El formato técnico
completo está en [`theme-spec.md`](theme-spec.md); aquí hay un prompt listo.

- **Propósito**: guiar la creación y validación de temas de usuario.
- **Estado**: vigente.
- **Última revisión**: 2026-12-24.
- **Verificación**: `./scripts/check.sh`.

## 1. Qué es un tema

Un tema es una carpeta con un `theme.jsonc` declarativo, sin código ni red.
Luma lo valida, lo muestra como tarjeta en Ajustes y lo aplica al instante.
La definición de claves y límites está en [`theme-spec.md`](theme-spec.md).

```
mi-tema/
├── theme.jsonc
├── assets/        (opcional)
└── shaders/       (opcional)
```

El `id` del JSONC debe ser igual al nombre de la carpeta. El `id` solo va en
minúsculas, números, punto, guion y guion bajo:

```
mi-tema      -> válido
mi_tema      -> válido
mi-tema.v2   -> válido
-Mi-tema     -> inválido (empieza por guion)
Mi-tema      -> inválido (mayúsculas)
mi tema      -> inválido (espacio)
```

La carpeta debe llamarse igual que el `id` que devuelva el JSONC.

## 2. Flujo rápido

```bash
# 1. la carpeta debe llamarse como el id: ~/Descargas/<id>/theme.jsonc
luma theme validate ~/Descargas/mi-tema/theme.jsonc

# 2. importar al usuario
luma theme import ~/Descargas/mi-tema

# 3. abrir Ajustes > Apariencia y elegir la tarjeta
```

`luma theme import` copia a `~/.config/luma/themes/mi-tema/`. Si el tema ya
existe, falla; usa `--force` para reemplazarlo. El anterior queda en
`$XDG_STATE_HOME/luma/theme-backups`.

Para probar sin ensuciar la configuración real:

```bash
# desde la raíz del repo
TMP=$(mktemp -d)
mkdir -p "$TMP/omarchy/plugins"
ln -s "$PWD" "$TMP/omarchy/plugins/angel-jasg.luma"
XDG_CONFIG_HOME="$TMP" XDG_STATE_HOME="$TMP/state" \
  luma theme import ~/Descargas/mi-tema
```

## 3. Esqueleto mínimo

```jsonc
{
  "apiVersion": 1,
  "id": "mi-tema",
  "name": "Mi tema",
  "extends": "glass",
  "palette": {
    "canvas": "#101018",
    "ink": "#f0f0ff",
    "accent": "#7cf7d4"
  }
}
```

Con eso ya es válido: hereda el resto de `glass`. Los temas interesantes
cambian también `parts`, `geometry`, `typography` y `animations`.

`extends` solo acepta los built-ins: `glass`, `graphite`, `linear`, `raycast`,
`vercel`, `notion`, `omarchy`, `omarchy-light`. No hay herencia entre temas de
usuario.

## 4. Ejemplo completo

El archivo [`themes/aurora/theme.jsonc`](../themes/aurora/theme.jsonc) es un
ejemplo real y validado. Los temas curados del repo aparecen solos en Ajustes;
para usarlos como plantilla, copia la carpeta completa (con `assets/` y
`shaders/` si los tiene) a tu carpeta de usuario. Su estructura es la que
conviene copiar:

```jsonc
{
  "apiVersion": 1,
  "id": "aurora",
  "name": "Aurora",
  "extends": "graphite",
  "vars": {
    "bg": "#070b14",
    "fg": "#e8f0ff",
    "accent": "#7cf7d4",
    "violet": "#8b7cff"
  },
  "palette": {
    "canvas": "var(bg)",
    "ink": "var(fg)",
    "accent": "var(accent)",
    "muted": "mix(var(bg), var(fg), 0.55)",
    "selection": "rgba(var(accent), 0.16)",
    "danger": "#ff6b8a"
  },
  "typography": { "family": "mono", "size": 15, "rowSize": 14, "lineHeight": 1.25 },
  "geometry": { "radius": 18, "rowRadius": 10, "borderWidth": 1, "inset": 2, "spacing": 8 },
  "parts": {
    "panel": {
      "background": "rgba(var(bg), 0.92)",
      "border": {
        "color": "rgba(var(violet), 0.35)",
        "width": 1,
        "inset": 1,
        "style": "soft",
        "glow": { "color": "rgba(var(violet), 0.35)", "radius": 10, "opacity": 0.35 }
      },
      "text": "var(fg)"
    },
    "row": { "background": "rgba(var(fg), 0.04)", "text": "var(fg)" },
    "row.selected": {
      "background": "rgba(var(accent), 0.16)",
      "border": { "color": "rgba(var(accent), 0.55)", "width": 1 },
      "text": "var(fg)"
    },
    "preview": { "background": "rgba(#0b1220, 0.94)", "text": "var(fg)" },
    "settings": { "background": "rgba(#0b1220, 0.97)", "text": "var(fg)" }
  },
  "animations": {
    "entrance": "rise",
    "exit": "fade",
    "duration": 180,
    "selection": 120,
    "stagger": 16,
    "border": {
      "keyframes": [
        { "at": 0, "opacity": 0.25 },
        { "at": 50, "opacity": 0.80 },
        { "at": 100, "opacity": 0.25 }
      ],
      "loop": "infinite",
      "duration": 4200,
      "fallback": "static"
    },
    "actions": {
      "resolve": { "effect": "pulse", "duration": 180, "intensity": 0.18, "color": "var(accent)" },
      "execute": { "effect": "flash", "duration": 140, "intensity": 0.12 }
    }
  },
  "background": {
    "dim": 0.15,
    "effect": { "type": "matrix", "color": "var(accent)", "opacity": 0.14, "density": 26 }
  },
  "transitions": { "surface": 150, "row": 110 }
}
```

## 5. Campos y rangos

| Campo | Obligatorio | Qué hace |
|---|---|---|
| `apiVersion` | Sí | Debe ser `1`. |
| `id` | Sí | Igual que la carpeta; minúsculas, números, `.`, `-`, `_`. |
| `name` | No | Nombre visible en la tarjeta. |
| `extends` | No | Built-in del que hereda. |
| `vars` | No | Valores reutilizables: colores, números, booleanos o textos. |
| `palette` | Sí | `canvas`, `ink` y `accent`; opcionales `muted`, `selection`, `danger`. |
| `typography` | No | `family`, `size`, `rowSize`, `lineHeight`, `effect`, `effectColor`. |
| `geometry` | No | `radius`, `rowRadius`, `rowJoin`, `rowGap`, `borderWidth`, `inset`, `spacing`, `fieldRadius`, `fieldHeight`, `listRadius`, `listPadding`, `previewPadding`. |
| `parts` | No | `panel`, `list`, `field`, `row`, `row.selected`, `preview`, `settings`. |
| `animations` | No | Entrada, salida, selección, escalonado, borde y `actions`. |
| `background` | No | Imagen o efecto opcional para el fondo de la tarjeta. |
| `transitions` | No | `surface` y `row`, en milisegundos. |
| `shaders` | No | Archivos `.frag` dentro de `shaders/`. |

Rangos:

- `typography.size` y `rowSize`: 8 a 32.
- `typography.lineHeight`: 0.8 a 2.5.
- `typography.effect`: `none`, `outline`, `raised` o `sunken`.
- `typography.effectColor`: color del contorno o la sombra.
- `geometry.radius`: 0 a 64.
- `geometry.rowRadius`: 0 a 32.
- `geometry.rowJoin`: `separate` o `joined`; `rowGap`: 0 a 12.
- `geometry.borderWidth`: 0 a 8.
- `geometry.inset`: 0 a 16.
- `geometry.spacing`: 0 a 32.
- `geometry.fieldRadius`: 0 a 64.
- `geometry.listRadius`: 0 a 64; `listPadding`: 0 a 16.
- `geometry.previewPadding`: 0 a 32; aire interior de la preview (por defecto 12).
- `parts.panel.specular/bevel/volume`: 0 a 1; `sweep`: 0 a 0.25; `sheen`: booleano.
- `parts.panel.borderGradient.colors`: 2 a 4 colores; `speed`: 0 a 60000 ms; `glow`: 0 a 1.
- `geometry.fieldHeight`: 24 a 120.
- `animations.duration`: 0 a 1000 ms.
- `animations.selection`: 0 a 600 ms.
- `animations.stagger`: 0 a 200 ms.
- `animations.border.duration`: 0 a 60000 ms.
- `animations.border.keyframes`: 2 a 16 pasos `{ at, opacity }`; sin `loop`/`duration` se usa `pulse`/4200 ms.
- `animations.actions.<evento>.effect`: `none`, `pulse`, `glow`, `flash` o `shake`; `duration` 0..1000;
  `intensity` 0..1; `color` opcional.
- `background.image`: `assets/<archivo>` png/jpg/webp/avif/gif; sin symlinks, sin `..`, máximo 8 MB.
- `background.fit`: `cover`, `contain`, `tile` o `stretch`; `motion`: `none`, `fixed`, `parallax` o
  `kenburns`; `opacity` y `dim` 0..1; `tint` es un color; `blur` 0..32; `speed` 4000..120000.
- `background.effect.type`: `matrix` o `scanlines`; `density` 4..64. Un fondo puede ser solo
  efecto, sin imagen.

## 6. Vars y funciones de color

`vars` evita repetir colores. Los valores se pueden anidar con funciones:

| Función | Ejemplo | Resultado |
|---|---|---|
| `var(nombre)` | `var(accent)` | Valor de `vars` o `palette`. |
| `rgba(color, alpha)` | `rgba(var(bg), 0.92)` | El color con otro alfa, 0 a 1. |
| `lighten(color, amount)` | `lighten(var(bg), 0.20)` | Mezcla con blanco. |
| `darken(color, amount)` | `darken(var(accent), 0.25)` | Mezcla con negro. |
| `mix(a, b, amount)` | `mix(var(bg), var(fg), 0.55)` | Mezcla lineal. |

Los hex admiten `#rgb`, `#rrggbb` y `#aarrggbb` (alfa primero, como Qt).

## 7. Parts: qué pinta cada uno

| Part | Dónde se ve |
|---|---|
| `panel` | La tarjeta completa del launcher. |
| `list` | Panel interior opcional de los resultados. |
| `field` | El campo de texto: fondo, borde, texto y placeholder. |
| `row` | Cada fila normal de resultados. |
| `row.selected` | La fila seleccionada. |
| `preview` | El panel de preview de archivos. |
| `settings` | La ventana de Ajustes. |

Cada part acepta `background`, `text`, `muted` y `border`. El borde acepta
`color`, `width`, `inset`, `style` (`hairline`, `soft`, `double`, `dashed`, `dotted`, `none`) y,
solo en `panel`, `glow` con `color`, `radius` y `opacity`. Hoy `style`, `inset`
y `glow` se aplican en `panel`; en el resto de parts se aplican `color` y
`width`. `glow.color` tiñe el filo acentuado y `glow.opacity` su intensidad;
`glow.radius` queda como metadato.

`panel` acepta además los efectos de vidrio: `specular`, `bevel` y `volume`
(0 a 1), `sheen` (booleano), `sweep` (0 a 0.25) y `stripe` (color). Son el
brillo superior, el bisel interior, el volumen inferior, el reflejo que viaja y
la línea de luz del borde. `themes/liquid-prism` usa specular, bisel, volumen y
`sheen` para su glass.

`muted` se usa en `row` y `field` para el subtexto, en `preview` y `settings`
para el texto secundario, y en `list` para el texto de «sin resultados». `parts.list` crea un panel interior redondeado para
los resultados: fondo, borde, radio (`geometry.listRadius`) y margen
(`geometry.listPadding`).

El campo de texto se personaliza con `parts.field` y `geometry.fieldRadius` /
`geometry.fieldHeight`:

```jsonc
"geometry": { "fieldRadius": 0, "fieldHeight": 64 },
"parts": {
  "field": {
    "background": "#f2ead8",
    "border": { "color": "#ffb000", "width": 2 },
    "text": "#071521",
    "muted": "#5a5142"
  }
}
```

Para bordear el bloque de resultados sin tocar la tarjeta:

```jsonc
"geometry": { "listRadius": 14, "listPadding": 6 },
"parts": {
  "list": {
    "background": "rgba(#000000, 0.18)",
    "border": { "color": "rgba(#ffffff, 0.10)", "width": 1 },
    "muted": "#8a8f98"
  }
}
```

`themes/blueprint/theme.jsonc` es el ejemplo completo: campo crema cuadrado,
tarjeta azul marino, borde discontinuo, entrada `pop` y selección naranja.
`themes/hacker/theme.jsonc` es el otro extremo: negro y fósforo, lluvia matrix,
campo oscuro, borde punteado y entrada `slide-left`.

## 7.5 Efectos de texto

`typography.effect` añade contorno o sombra al texto de filas y preview:

```jsonc
"typography": {
  "family": "mono",
  "effect": "outline",
  "effectColor": "#071521"
}
```

Valores: `none`, `outline`, `raised` y `sunken`. El campo de texto no usa este
efecto; su color va en `parts.field.text`.

## 7.6 Borde degradado animado

`parts.panel.borderGradient` sustituye el borde sólido por un anillo con
degradado cónico que gira. Los colores se reparten alrededor del canto y dos
halos concéntricos hacen la aureola; `border.color` queda como respaldo para
un renderer antiguo.

```jsonc
"parts": {
  "panel": {
    "border": { "color": "rgba(var(cyan), 0.90)", "width": 2 },
    "borderGradient": {
      "colors": ["var(cyan)", "var(blue)", "var(violet)", "var(pink)"],
      "speed": 5200,
      "glow": 0.85
    }
  }
},
"geometry": { "inset": 16 }
```

- `colors`: 2 a 4 colores; con 4 el degradado recorre el anillo completo.
- `speed`: milisegundos por vuelta; `0` lo deja estático.
- `glow`: 0 a 1; sube el ancho y la opacidad de la aureola.
- Luma reserva automáticamente el margen de ventana solo cuando el tema tiene
  `borderGradient`; no hace falta subir `geometry.inset` para la aureola.
- Con `reduce-motion` el anillo queda fijo pero visible.
- `themes/aurora-edge` es el ejemplo completo.

## 8. Animaciones

`entrance` y `exit` aceptan `fade`, `rise`, `scale`, `fall`, `shrink`, `pop`, `slide-left`, `slide-right` y `none`.
El renderer aplica entrada, salida, duración, selección, escalonado,
`border.loop`/`border.duration` y los `keyframes` del borde: la opacidad del
borde se interpola entre los pasos. `pop` escala con un pequeño rebote;
`slide-left`/`slide-right` desplazan la tarjeta. Con `reduce-motion` el borde
queda estático y visible.

### Acciones cortas

`animations.actions` responde a eventos reales del launcher:

```jsonc
"actions": {
  "type":    { "effect": "glow",  "duration": 90,  "intensity": 0.12, "color": "var(accent)" },
  "resolve": { "effect": "pulse", "duration": 180, "intensity": 0.20 },
  "execute": { "effect": "flash", "duration": 140, "intensity": 0.12 },
  "error":   { "effect": "shake", "duration": 220, "intensity": 0.30 }
}
```

Eventos: `open`, `type`, `select`, `resolve`, `execute`, `copy`, `error` y
`close`. Efectos: `none`, `pulse`, `glow`, `flash` y `shake`. Si el tema no
declara `actions`, no hay efecto extra. `config.animations: false` los apaga
junto con el resto del movimiento.

### Fondos

```jsonc
"background": {
  "image": "assets/background.webp",
  "fit": "cover",
  "dim": 0.20,
  "blur": 8,
  "motion": "kenburns",
  "speed": 18000
}
```

También puede ser solo un efecto, sin imagen:

```jsonc
"background": {
  "dim": 0.14,
  "effect": {
    "type": "matrix",
    "color": "var(accent)",
    "opacity": 0.16,
    "speed": 9000,
    "density": 26
  }
}
```

La imagen debe vivir en `assets/`, ser raster, no ser symlink y no superar 8 MB.
`fit` acepta `cover`, `contain`, `tile` y `stretch`; `motion` acepta `none`,
`fixed`, `parallax` y `kenburns`. `effect.type` acepta `matrix` o `scanlines`.

## 9. Shaders

Un shader se declara así:

```jsonc
"shaders": {
  "border": {
    "file": "shaders/border.frag",
    "uniforms": { "uTime": "time", "uAccent": "accent" }
  }
}
```

El archivo debe estar dentro de `shaders/`, no puede ser symlink ni salir de la
carpeta del tema. El shader solo declara uniforms: no recibe rutas, archivos ni
red. El renderer QML actual lo valida y lo guarda, pero no lo ejecuta. Si buscas
un efecto visual hoy, usa `parts`, `border.glow` y animaciones.

## 10. Recetas

**Campo sin caja y lista fundida (estilo Omarchy)**

```jsonc
"geometry": {
  "rowJoin": "joined", "rowGap": 0,
  "fieldRadius": 0, "fieldHeight": 48
},
"parts": {
  "field": {
    "background": "rgba(#000000, 0)",
    "border": { "color": "rgba(#000000, 0)", "width": 0 }
  },
  "row": {
    "border": { "color": "rgba(#000000, 0)", "width": 0 }
  },
  "row.selected": {
    "background": "rgba(#ffffff, 0.10)",
    "border": { "color": "rgba(#ffffff, 0)", "width": 0 }
  }
}
```

No existe la palabra `transparent` en el formato: usa un color con alfa 0.

**Más oscuro y sobrio**

```jsonc
"extends": "graphite",
"palette": { "canvas": "#050507", "ink": "#e6e6ee", "accent": "#8ea1ff" },
"geometry": { "radius": 10, "rowRadius": 6, "borderWidth": 1, "inset": 0, "spacing": 6 }
```

**Papel claro**

```jsonc
"extends": "notion",
"palette": { "canvas": "#f7f2e8", "ink": "#26201a", "accent": "#7a4b8f" },
"parts": {
  "panel": { "background": "rgba(#fffdf8, 0.99)", "border": { "color": "rgba(#26201a, 0.12)", "width": 1, "style": "hairline" }, "text": "var(ink)" }
}
```

**Neón sin exagerar**

```jsonc
"extends": "glass",
"palette": { "canvas": "#080810", "ink": "#f0eaff", "accent": "#ff2bd6" },
"parts": {
  "row.selected": { "background": "rgba(var(accent), 0.18)", "border": { "color": "rgba(var(accent), 0.65)", "width": 1 } }
}
```

**Borde de neón que gira**

```jsonc
"extends": "graphite",
"palette": { "canvas": "#05060a", "ink": "#eafcff", "accent": "#2ee6ff" },
"geometry": { "radius": 20, "borderWidth": 2, "inset": 16, "spacing": 8 },
"parts": {
  "panel": {
    "background": "rgba(#080a12, 0.80)",
    "border": { "color": "rgba(#2ee6ff, 0.90)", "width": 2, "style": "hairline" },
    "borderGradient": {
      "colors": ["#2ee6ff", "#4d7cff", "#a855f7", "#ff5ccf"],
      "speed": 5200,
      "glow": 0.85
    }
  }
}
```

## 11. Errores frecuentes

| Error | Causa | Arreglo |
|---|---|---|
| `el id debe coincidir con el directorio` | La carpeta no se llama como el `id`. | Renombra la carpeta o cambia el `id`. |
| `esquema: ...` | Campo desconocido, tipo incorrecto o fuera de rango. | Revisa la tabla de rangos y no inventes campos. |
| `intérprete: ...` | Color irresoluble o `var` inexistente. | Define la variable o usa un hex válido. |
| `shaders... no existe` | El `.frag` no está en `shaders/`. | Copia el archivo o quita el bloque `shaders`. |
| El degradado no se ve | `borderGradient` va en `panel`, no en `border`; faltan colores o el tema no declara el bloque. | Usa `parts.panel.borderGradient` con 2 a 4 colores; Luma reserva solo el margen del halo. |
| La tarjeta no aparece | El tema no pasó la validación o no reabriste Ajustes. | Ejecuta `luma theme validate --all` y vuelve a abrir Ajustes. |

## 12. Prompt para GPT

Copia esto y cambia solo el estilo que quieras:

```
Actúa como diseñador de temas para Luma, un launcher de Omarchy.
Genera SOLO un archivo theme.jsonc válido, sin texto fuera del JSONC.

Contrato obligatorio:
- apiVersion: 1
- id: <id-en-minusculas-con-guiones>
- name: <nombre visible>
- extends: uno de glass, graphite, linear, raycast, vercel, notion, omarchy, omarchy-light
- palette con canvas, ink y accent; opcionales muted, selection, danger
- usa vars para no repetir colores
- colores solo con hex #rgb/#rrggbb/#aarrggbb o funciones rgba, lighten, darken, mix, var
- typography: family <= 40 caracteres ("pixel" usa Silkscreen; el resto conserva la del shell);
  size y rowSize 8..32; lineHeight 0.8..2.5;
  effect none|outline|raised|sunken; effectColor es un color
- geometry: radius 0..64; rowRadius 0..32; rowJoin separate|joined; rowGap 0..12;
  borderWidth 0..8; inset 0..16; spacing 0..32; listRadius 0..64; listPadding 0..16;
  previewPadding 0..32
- parts permitidos: panel, list, field, row, row.selected, preview, settings
- field acepta background, border, text y muted; geometry.fieldRadius 0..64 y fieldHeight 24..120
- list (opcional) acepta background, border y muted; usa listRadius para su radio y listPadding
  para separar las filas del borde
- border: color, width 0..8, inset 0..16, style hairline|soft|double|dashed|dotted|none
- glow solo en panel: color, radius 0..32 (metadato), opacity 0..1 (intensidad del filo)
- panel acepta specular/bevel/volume 0..1, sheen booleano, sweep 0..0.25 y stripe color
- borderGradient solo en panel: colors 2..4 colores, speed 0..60000, glow 0..1;
  sustituye el borde sólido por un degradado cónico animado; deja inset 10..16
- animations: entrance/exit fade|rise|scale|fall|shrink|pop|slide-left|slide-right|none; duration 0..1000;
  actions permiten pulse|glow|flash|shake; background permite image assets/... y effect matrix|scanlines;
  selection 0..600; stagger 0..200; border.keyframes 2..16 pasos {at 0..100, opacity 0..1};
  loop once|pulse|infinite; duration 0..60000; fallback none|static
- transitions: surface y row 0..1000
- no incluyas claves desconocidas; no uses shaders salvo que te los pida
- el resultado debe pasar `luma theme validate theme.jsonc`

Estilo: <describe aquí el estilo, referencias, colores y sensación>
Requisitos de contraste: texto legible sobre panel y fila seleccionada.
Entrega también un nombre y una descripción de una línea para el tema, fuera del JSONC.
```

Después de recibirlo:

```bash
mkdir -p ~/Descargas/mi-tema
# guarda el JSONC como ~/Descargas/<id>/theme.jsonc
luma theme validate ~/Descargas/mi-tema/theme.jsonc
luma theme import ~/Descargas/mi-tema
```

## 13. Checklist de calidad

- [ ] `id` igual al nombre de la carpeta.
- [ ] `luma theme validate theme.jsonc` sin errores.
- [ ] Texto legible sobre `panel`, `row` y `row.selected`.
- [ ] El acento no se usa en más de dos o tres elementos por pantalla.
- [ ] `radius`, `borderWidth` y `spacing` forman un sistema coherente.
- [ ] `animations.duration` y `selection` no marean.
- [ ] Si hay `shaders`, sabes que hoy se validan pero no se renderizan.
- [ ] Si usas `borderGradient`, `border.color` sigue siendo un respaldo válido y el halo se ve disperso en el launcher.
- [ ] Probado en Ajustes › Apariencia y en el launcher real.
