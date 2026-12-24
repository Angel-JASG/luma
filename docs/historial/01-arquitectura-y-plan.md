# Arquitectura y plan de Luma (histórico)

Propuesta de la fase 0. Describe un plugin de `omarchy-shell`; el plan vigente
lleva Luma a aplicación independiente. No uses este mapa para programar.

- **Propósito**: registrar las decisiones iniciales y sus razones.
- **Estado**: histórico.
- **Última revisión**: 2026-12-24.
- **Verificación**: n/a (documento histórico).

> La implementación real vive en `Luma.qml`, `core/` y `ui/`. Los nombres de
> módulos de abajo no son un mapa actual. Los hechos del shell están en
> [`../00-investigacion.md`](../00-investigacion.md). El plan vigente está en
> [`../versionado.md`](../versionado.md) y el índice en [`../README.md`](../README.md).

## 1. Forma del proyecto: plugin de shell, no aplicación

**Decisión:** Luma es un **plugin de `omarchy-shell`** (repo git + `manifest.json`), no una
aplicación Quickshell independiente ni un binario en `$PATH`.

Por qué:

| Criterio | Plugin en `omarchy-shell` | App Quickshell propia (`qs -c luma`) |
|---|---|---|
| Apertura en caliente | La instancia vive cargada (`keepLoaded`); sólo se muestra | Nuevo proceso + carga de QML |
| App library oficial | Sí, declarando kind `menu` | No (hay que reimplementarla) |
| Tema, tipografía, i18n, movimiento reducido | Gratis, reactivo al tema | A mano, y se desincroniza |
| Distribución | `omarchy plugin add <url>` | PKGBUILD + `.desktop` + atajo |
| Memoria en reposo | Suma al proceso del shell | Proceso propio (~40–80 MB) |

Coste aceptado: el código corre sin sandbox dentro del shell; se compensa con las reglas de
seguridad de §6 y con tests.

## 2. Módulos

```
Luma.qml ── OverlayWindow (namespace "luma") ── scrim + tarjeta + borde animado
   │
   ├── ui/          presentación pura (saludo, input, lista, preview, acciones)
   ├── core/        lógica sin QML, testeable con node
   │     IntentRouter · Calc · Currency · Web · Files · Agents · System · Quicklinks · Config
   ├── preview/     clasificación + carga acotada de contenido
   └── i18n/        catálogos (en, es, es-MX)
```

Regla dura: **`core/*.js` no importa QML**. Recibe datos, devuelve datos. Así se prueba con node.

### 2.1 Flujo de una pulsación

1. `TextField.onTextChanged` → `IntentRouter.classify(text)` (síncrono, < 1 ms, sin I/O).
2. El router devuelve una `Intent` (tipo, confianza, parámetros normalizados).
3. Se pide al proveedor correspondiente; los lentos (archivos, red) trabajan con debounce,
   **generación** incremental y cancelación por `Process.signal()`.
4. La lista y el `CommandPreview` se actualizan desde el mismo objeto `Intent` +
   `resultados`. Nunca hay dos fuentes de verdad.
5. `Enter` ejecuta **una** acción declarada por la intent vigente, por argv, sin shell.

### 2.2 Normalización multilingüe

El parser no "entiende" idioma: normaliza a un vocabulario interno.

```
"10 MXN a USD"  → {kind:"currency", amount:10, from:"MXN", to:"USD"}
"10 MXN to USD" → ídem
"configurar pantalla" → {kind:"system", topic:"display"}
"display settings"    → {kind:"system", topic:"display"}
```

Cada idioma aporta sinónimos y preposiciones (`a|to|en|in`), no lógica. Añadir idioma = añadir
catálogo + lista de sinónimos.

## 3. Enrutado de intenciones

Prioridad estricta (gana la primera que casa). Sin ambigüedad no hay ejecución.

| # | Disparador | Intent | Notas |
|---:|---|---|---|
| 1 | `%o` `%c` `%x` `%g` `%p` `%ai` | AI | Sólo con alias explícito. Nunca por heurística de texto |
| 2 | `!b` `!g` `!bi` `!ddg` `!n` | Web | Prefijo obligatorio; sin prefijo no hay navegación |
| 3 | `<num> <ISO> (a\|to) <ISO>` | Currency | Exige dos códigos ISO válidos |
| 4 | Expresión matemática pura | Calc | Sólo si **todo** el texto es gramática matemática |
| 5 | App con coincidencia exacta/alias | Apps | Vía `appLibrary` |
| 6 | Ruta (`~`, `/`, `./`, `..`) o archivo existente | Files | Las rutas **no** pueden caer en 1 |
| 7 | `@alias` | Quicklink | Alias declarado por el usuario |
| 8 | Verbo de sistema conocido | System | `lock`, `sleep`, `wifi`, `bluetooth`, `theme`… |
| 9 | Texto libre | Apps+Files difusos | Dos secciones; no ejecuta nada |

Invariantes verificados con tests:

- `"main.py"` → Files (nunca AI).
- `"analiza este repositorio"` → Apps/Files difuso (nunca AI sin alias).
- `"10 + 10"` → Calc (nunca Files).
- `"10 MXN a USD"` → Currency (no Calc: `MXN` no es gramática).
- `"!b youtube"` → Web (no Apps).

### 3.1 Calculadora: semántica de `%` (documentada)

- `%` **postfijo** = porcentaje: `10%` → `0.1`; `200 * 10%` → `20`; `10% of 300` → `30`.
- **Módulo** se escribe `mod(a, b)` (explícito, sin ambigüedad con el porcentaje).
- `^` potencia, asociativa a la derecha; `sqrt`, `sin/cos/tan` con sufijo `deg`/`rad`; `log` base 10,
  `ln` natural.
- Límites: 512 caracteres, profundidad 64, `|x| ≤ 1e15`, 15 dígitos significativos; error legible
  en vez de `Infinity`/`NaN`.
- Implementación: descenso recursivo (precedencia por niveles), **sin `eval` ni `Function`**.

## 4. Command Preview

Un solo componente (`ui/CommandPreview.qml`) consume un contrato fijo:

```js
{ providerIcon, actionName, description, parameters: [{label, value}],
  context: {workingDir, browser, model, rateDate, …}, available: true|false,
  reason, primary: {label, key:"Enter"}, secondary: [{label, key:"Ctrl+Enter"}] }
```

Cada proveedor rellena el contrato, la vista no sabe de qué proveedor viene. Mientras no hay
datos (p. ej. la tasa), la preview muestra "Consultando…" y **no** inventa un resultado.

## 5. Proveedores

| Proveedor | Fuente real | Ejecución |
|---|---|---|
| Apps | `shell.appLibrary.sortedEntries/launch` | `launch(desktopId, name)` |
| Files | `fd` (10.5) + ranking JS + `stat` por lote | `xdg-open`, terminal, `wl-copy` |
| Calc | Parser propio | copiar resultado |
| Currency | **Frankfurter (BCE)**: `https://api.frankfurter.dev/v1/latest?base=MXN&symbols=USD` | HTTPS, 6 s timeout, caché |
| Web | URLs configurables (Brave, Google, Bing, DDG) | `xdg-open` |
| Agents | `~/.config/omarchy/defaults/agent` + `command -v` | `omarchy launch terminal <argv>` |
| System | Allowlist de `omarchy …` | argv, nunca shell |
| Quicklinks | Config del usuario | URL/ruta/app de la lista |

Verificado hoy: Frankfurter responde `200` en ~0,15 s con `87 B` y fecha (`2026-11-30`) para
`MXN→USD/EUR`. Es la única fuente de divisas de v1: una sola dependencia externa, sin clave,
sin CORS, con fecha de tasa publicada.

## 6. Seguridad

| Superficie | Regla |
|---|---|
| Texto mostrado | `textFormat: Text.PlainText` en **todo** texto que venga de archivos/red/IPC |
| Ejecución | Sólo argv separados (`Util.execArgv`); prohibido `sh -c`, `eval`, `Function`, `bash -c` |
| Acciones | Allowlist por intent; nada de "ejecutar lo que escribió el usuario" |
| Archivos | Preview de sólo lectura; tope 256 KB de texto; sin seguir symlinks fuera de `$HOME`; sin abrir URLs remotas embebidas |
| Previews | Sin ejecutar binarios/scripts; sin autoplay de vídeo en v1 |
| Red | HTTPS fijo, timeout 6 s, límite de cuerpo 64 KB, JSON validado; caché con fecha |
| Agentes | Sólo con alias explícito; sin `sudo`; sin permisos elevados; comando mostrado antes de lanzar |
| Historial | Las consultas `!n` (privado) no se guardan |
| Config | Luma nunca reescribe `~/.config/hypr/` ni `shell.json` sin confirmación explícita |

## 7. Motor Rust: tres opciones (decisión pendiente)

Hecho que manda: **`omarchy plugin add` no ejecuta hooks**; un binario no puede llegar por ahí.

| | A. QML+JS con motor Rust opcional (recomendada) | B. 100 % QML+JS | C. App propia + daemon Rust |
|---|---|---|---|
| Instalación | `plugin add` funciona; `luma-engine` por PKGBUILD | `plugin add`, nada más | PKGBUILD + `.desktop` + atajo |
| Arranque | Inmediato (sin motor) / +IPC si está | Inmediato | Proceso propio |
| Rendimiento en archivos/ranking | Mejor con motor | Suficiente (`fd` + JS, probado por Find) | Mejor |
| Previews pesadas | Motor (fuera del hilo del shell) | QML, riesgo de tirones | Motor |
| Complejidad | Dos rutas de código en los proveedores lentos | Una | Dos procesos + IPC |
| Riesgo de degradar | Alto si el motor no está | Ninguno | Integración con la barra y el tema |

Si se elige A, el contrato es un socket Unix (`$XDG_RUNTIME_DIR/luma.sock`) con JSON
delimitado por líneas y **sólo** cuatro verbos: `search`, `preview`, `rates`, `agents`.
Ausente el socket, Luma funciona en modo básico con JS y lo dice en la preview.

## 8. Configuración y estado

- Ajustes: **en la entrada de `angel-jasg.luma` dentro de `~/.config/omarchy/shell.json`**
  (convención del shell), con defaults en código.
- Cachés: `$XDG_CACHE_HOME/luma/{rates.json,icons/}`.
- Historial (opt-in): `$XDG_STATE_HOME/luma/history.json`, sin consultas privadas.
- Nada de `~/.config/luma/` en v1: menos superficie, menos divergencia con Omarchy.

## 9. Estructura del repositorio

```
luma/
├── manifest.json
├── Luma.qml                  # entrada overlay (kind menu + overlay)
├── [widget de barra]          # entrada bar-widget (retirado)
├── ui/
│   ├── GlassSurface.qml      # material de vidrio (filo, bisel, especular, barrido)
│   ├── AnimatedBorder.qml    # cometa que recorre el perímetro
│   ├── RevealText.qml        # revelado carácter a carácter del saludo
│   └── ResultList.qml
├── core/                     # JS puro, sin QML
│   ├── IntentRouter.js · Calc.js · Currency.js · Web.js
│   ├── Files.js · Agents.js · System.js · Quicklinks.js
│   ├── Ranking.js · Config.js · Providers.js
├── preview/
│   └── PreviewModel.js · CodePreview.qml · ImagePreview.qml · TextPreview.qml
├── i18n/{en,es,es-MX}.json
├── bin/luma                  # wrapper IPC: toggle/open/query/setup-blur/remove-blur
├── tests/                    # node, sin runners ni CI
│   ├── router.test.js · calc.test.js · ranking.test.js · currency.test.js
│   └── run-all.sh
├── docs/
└── LICENSE (MIT)
```

`bin/luma` replica el patrón probado de Omarchy Find (`omarchy-shell shell toggle angel-jasg.luma`),
con subcomandos de diagnóstico. No instala nada por su cuenta.

## 10. Diseño: negro moderno, vidrio y borde vivo

Principio: **oscuro por defecto, claro por herencia**. Luma no pinta "su" negro; oscurece la
superficie del tema y respeta acentos, para no romper temas claros ni `vantablack`.

- **Fondo**: `blur` de Hyprland (`require("default.hypr.glass")()` + `layer_rule` del namespace
  `luma`). Sin blur, la tarjeta sube a 0.94 de alfa y se ve igual de intencional.
- **Material de vidrio** (`ui/GlassSurface.qml`): velo tintado (alfa 0.36 con blur, 0.94 sin),
  especular en el borde superior, filo interior de acento y barrido de luz de 7,2 s.
- **Ventana**: superficie del tamaño de la tarjeta, no de la pantalla. Hyprland desenfoca sólo
  lo que hay detrás de ella, así que el escritorio no se atenúa ni se difumina. No hay scrim.
  La tarjeta cuelga de una línea fija (22 % de la altura): crece hacia abajo y el campo no se
  mueve mientras escribes.
- **Borde de vidrio** (`ui/GlassSurface.qml`): filo exterior iluminado de 1 px, bisel interior
  oscuro, filo de acento y especular en el borde superior; encima, un cometa recorre el perímetro
  Ya no hay cometa: el borde respira (una sola onda lenta sobre el filo de acento, sin
  dirección) y la banda de luz cruza el interior del vidrio. Sin movimiento reducido, nada se
  mueve.
- **Temas** (`core/Themes.js`): `glass` y `graphite` son el mismo árbol de QML con distintos
  números (alfa, tinte, oscurecido, especular, barrido, respiración, radio, borde y duración de
  entrada). `graphite` es negro sólido y sin efectos.
- **Configuración** (`core/Config.js`): `theme`, `preview` (`expand|fixed|off`), `animations` y
  siete interruptores de funcionalidad, en `~/.config/luma/config.json`.
- **Acciones de sistema** (`core/System.js`): lista blanca de comandos de Omarchy con palabras
  clave en español e inglés; se ejecutan por argv y se presentan como resultados.
- **Campo**: superficie propia dentro de la tarjeta (vidrio sobre vidrio), borde de 1 px.
- **Saludo**: es el *placeholder* del campo y entra carácter a carácter (`ui/RevealText.qml`),
  con una sola animación de progreso; al escribir se desvanece en 110 ms.
- **Movimiento** (todo por `Style.duration`, 0 con animaciones apagadas): tarjeta 180 ms
  (fade + escala 0.97→1), crecimiento 150 ms, cierre 120 ms, revelado del saludo
  `240 + 18·n` ms.
- **Composición**: tarjeta centrada en pantalla, 640 px (máx. 46 % del ancho), campo de 54 px,
  filas de 44 px, preview a la derecha cuando haya ancho útil. Tipografía `Style.font.*`.

Referencias de estructura tomadas de `docs/design/raycast.md` (escala de superficies, hairline,
ritmo), sin copiar identidad de marca.

## 11. Dependencias justificadas

| Dependencia | Estado | Para qué | Si falta |
|---|---|---|---|
| `fd` 10.5 | instalada | Búsqueda de archivos | Luma avisa y desactiva files |
| `rg` 15.2 | instalada | Preview de texto/grep opcional | Fallback a lectura directa |
| ImageMagick 7.1 | instalada | Miniatura + dimensiones | Preview de imagen degradada |
| `ffprobe` 9 | instalada | Metadatos de vídeo | Preview de vídeo omitida |
| `pdftotext` | instalada | Primera página de PDF | Portada/miniatura si existe |
| `wl-clipboard` 2.3 | instalada | Copiar | Acción oculta |
| `curl` | instalada | Divisas | Sólo caché |
| `node` 26 | instalada | Tests, temas de usuario y extensiones; los curados salen de `themes/index.json` | No se verifican tests ni temas de usuario; los curados siguen |
| Quickshell 0.3.2 · Qt 6.12 | del sistema | UI | - |

Ninguna dependencia nueva de runtime. No se añade parser matemático de terceros (se escribe y
se prueba), ni librería de divisas, ni framework de i18n.

## 12. Plan por fases

**Fase 1: Esqueleto, ventana, animaciones, saludo, apps.**
Tareas: manifest válido, overlay con namespace `luma`, saludo por hora/idioma, input, borde
animado, movimiento reducido, `appLibrary` conectado, `bin/luma` toggle, bar-widget mínimo.
Aceptación: `omarchy plugin validate .` pasa; `omarchy-shell shell toggle angel-jasg.luma` abre y
cierra; `journalctl --user -t omarchy-shell` sin errores QML; escribir filtra apps; `Esc` cierra;
`omarchy toggle animations off` deja todo estático.
Pruebas: carga real + inspección de journal.

**Fase 2: Intent router, calc, currency.** *Hecho:* `core/IntentRouter.js`, `core/Calc.js`,
`core/Currency.js`, preview de acción y ejecución (copiar resultado, abrir URL). Divisas con
Frankfurter (BCE), caché wrapper en `~/.cache/luma`, fecha de tasa visible, degradación a
"Consultando…/Sin conexión". *Pendiente:* alias de monedas por nombre, historial de
calculadora y moneda predeterminada.
Aceptación: los invariantes de §3 pasan como tests node; `mod`, `%`, `^`, `sqrt`, trigonometría,
errores; divisas con caché, fecha visible, sin red muestra última tasa con su fecha.
Pruebas: `./tests/run-all.sh`.

**Fase 3: Web + Command Preview.** *Hecho:* `!b !g !bi !ddg !n`, preview con proveedor,
consulta y navegador predeterminado real (`xdg-settings`); el agente reconoce `%o %c %x %g %p %ai`
y muestra sesión, directorio y si el binario existe (`which`). *Pendiente:* ventana privada real,
que es cosa de cada navegador.
Aceptación: `!b`, `!g`, `!bi`, `!ddg`, `!n`; preview completa; buscador y navegador configurables;
`!n` no escribe historial.

**Fase 4: Archivos + previews.** *Hecho:* panel sólo para archivos (las apps no lo abren); búsqueda con `fd` (argv saneado, `--fixed-strings`,
exclusiones), ranking con acentos y multi-término, resultados junto a las apps, panel de preview
con imagen, código con **resaltado de sintaxis** (`core/Highlight.js`, HTML escapado) y números
de línea, PDF (páginas), vídeo con miniatura (`ffmpeg`, cacheada) y metadatos, audio con
metadatos; Enter abre, Shift+Enter copia la ruta. *Descartado a propósito:* reproducir vídeo
dentro del launcher: QtMultimedia pintaba fuera de la superficie; se delega al reproductor del
usuario. *Pendiente:* revelar carpeta, terminal aquí y scroll del preview.

Aceptación: búsqueda multi-término, filtros, orden, límites; previews de imagen/código/texto/PDF
con topes y cancelación; abrir, revelar, copiar ruta, terminal aquí.

**Fase 5: Agentes IA.**
Aceptación: detección real por `command -v` + agent default de Omarchy; `%o` no arranca nada sin
confirmar; nunca hereda `sudo`; la preview muestra comando y directorio.

**Fase 6: Sistema/Omarchy.**
Aceptación: allowlist de acciones; bloqueo, suspensión, tema, audio, wifi, bluetooth reutilizando
`omarchy`; cambios sensibles muestran diff antes.

**Fase 7: Quicklinks y productividad (opcional).**
Aceptación: URLs, carpetas, proyectos, apps; sin clipboard/snippets hasta que haya demanda.

**Fase 8: Endurecimiento.**
Auditoría de `Text.PlainText`, argv, límites, symlinks; medición honesta de tiempos; documentación
de usuario e instalación; publicación.

Cada fase termina con: tests en verde, `plugin validate`, uso real, y una nota en `docs/`.

## 13. Verificación local (sin CI, por diseño)

```bash
./tests/run-all.sh              # lógica pura
omarchy plugin validate .          # contrato del manifest
omarchy plugin list | grep luma    # descubierto y habilitado
omarchy-shell shell ping           # shell viva
omarchy-shell shell toggle angel-jasg.luma
journalctl --user -t omarchy-shell -n 200 | grep -i "luma\|error"
```

`qmllint` existe en `/usr/lib/qt6/bin`, fuera de `PATH`, y `scripts/check.sh` lo usa. `shellcheck`
no está: el CLI se valida con `bash -n`. El QML se confirma cargándolo de verdad y leyendo el
journal. Los tiempos se medirán con `/usr/bin/time` y repetición manual; se publicará el método,
no sólo el número.

## 14. Decisiones que necesito antes de escribir la Fase 1

1. **Motor**: A (QML+JS con motor Rust opcional), B (100 % QML+JS) o C (app propia + daemon).
2. **Atajo**: `ALT+SPACE` conviviendo con `omarchy.menu` (como Omarchy Find) o rebind de
   `SUPER+SPACE` a Luma.
3. **Blur**: ¿añado `setup-blur` que toque `~/.config/hypr/` con confirmación, o lo dejo como
   snippet documentado y Luma se adapta?
