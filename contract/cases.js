// Casos del oráculo de Luma. `core/` en Node es la fuente de verdad hasta F3.
// Cada caso nombra un módulo puro, una función y argumentos JSON-serializables.
// {"$lib": "core/X.js"} se resuelve al módulo cargado en el mismo sandbox.

function L(relPath) { return { $lib: relPath } }
function c(name, fn, args) { return { name: name, fn: fn, args: args } }

const CALC = "core/Calc.js"
const E = "core/CurrencyExpression.js"
const CONFIG = "core/Config.js"
const STRINGS = { $mock: "strings" }

const CASES = [
  {
    file: "Calc.json",
    module: CALC,
    cases: [
      c("suma", "evaluate", ["10 + 10"]),
      c("precedencia", "evaluate", ["2 + 3 * 4"]),
      c("paréntesis", "evaluate", ["(2 + 3) * 4"]),
      c("potencia asociativa a la derecha", "evaluate", ["2^3^2"]),
      c("signo antes que potencia", "evaluate", ["-2^2"]),
      c("porcentaje postfijo", "evaluate", ["200 * 10%"]),
      c("módulo explícito", "evaluate", ["mod(10, 3)"]),
      c("raíz", "evaluate", ["sqrt(144)"]),
      c("trigonometría en grados", "evaluate", ["sin(90 deg)"]),
      c("logaritmo base 10", "evaluate", ["log(100)"]),
      c("constante pi", "evaluate", ["pi"]),
      c("texto no es cálculo", "evaluate", ["main.py"]),
      c("división entre cero", "evaluate", ["1/0"]),
      c("expresión incompleta", "evaluate", ["2 +"]),
      c("función desconocida", "evaluate", ["nope(3)"]),
      c("longitud acotada", "evaluate", ["1+".repeat(400) + "1"]),
      c("magnitud acotada", "evaluate", ["9".repeat(20)]),
      c("formato entero", "format", [20]),
      c("formato decimal", "format", [1234.5]),
      c("parece expresión", "looksLikeExpression", ["10 + 10"]),
      c("no parece expresión", "looksLikeExpression", ["analiza esto"])
    ]
  },
  {
    file: "Units.json",
    module: "core/Units.js",
    cases: [
      c("longitud", "parse", ["5 km to miles"]),
      c("temperatura", "parse", ["100 F to C"]),
      c("decimal con coma", "parse", ["1,5 km a m"]),
      c("unidades distintas", "convert", [5, "km", "s"]),
      c("unidad desconocida", "convert", [5, "zzz", "m"]),
      c("texto libre", "parse", ["analiza este proyecto"]),
      c("formato", "format", [3.1068559611866697])
    ]
  },
  {
    file: "Duration.json",
    module: "core/Duration.js",
    cases: [
      c("segundos a minutos", "parse", ["120s a min"]),
      c("compuesto", "parse", ["1h30m a min"]),
      c("horas en inglés", "parse", ["2h to min"]),
      c("destino inválido", "parse", ["120s a zzz"]),
      c("sin preposición", "parse", ["120s"]),
      c("entrada demasiado larga", "parse", ["1".repeat(300) + "s a min"])
    ]
  },
  {
    file: "CurrencyExpression.json",
    module: E,
    cases: [
      c("alias ARG a ARS", "normalizeCode", ["arg"]),
      c("suma con resta", "parse", ["10 USD + 20 EUR - 5 USD a MXN"]),
      c("sin operador entre términos", "parse", ["10 USD 20 EUR a MXN"]),
      c("más de seis términos", "parse", [
        "1 USD + 1 USD + 1 USD + 1 USD + 1 USD + 1 USD + 1 USD a MXN"
      ]),
      c("códigos ordenados", "codes", [[
        { amount: 10, code: "eur", sign: 1 }, { amount: 5, code: "USD", sign: -1 }
      ], "mxn"]),
      c("conversión con tipos del BCE", "convert", [[
        { amount: 10, code: "USD", sign: 1 }, { amount: 20, code: "EUR", sign: -1 }
      ], { USD: 17, EUR: 18 }, "MXN"]),
      c("falta una tasa", "convert", [[{ amount: 10, code: "XXX", sign: 1 }], {}, "MXN"])
    ]
  },
  {
    file: "IntentRouter.json",
    module: "core/IntentRouter.js",
    cases: [
      c("alias de agente gana", "classify", ["%o analiza esto", L(CALC)]),
      c("escape de shell", "classify", ["> neofetch", L(CALC)]),
      c("quicklink", "classify", ["@gh alpyr", L(CALC),
        { quicklinks: { "@gh": "https://github.com/" } }]),
      c("QR", "classify", ["qr https://alpyr.net", L(CALC)]),
      c("color", "classify", ["color", L(CALC)]),
      c("captura", "classify", ["captura", L(CALC)]),
      c("web", "classify", ["!b youtube", L(CALC)]),
      c("web privada", "classify", ["!n youtube", L(CALC)]),
      c("unidades sin parser cae a apps", "classify", ["5 km to miles", L(CALC)]),
      c("unidades con parser", "classify", ["5 km to miles", L(CALC),
        { units: L("core/Units.js") }]),
      c("hora sin parser cae a apps", "classify", ["time Tokyo", L(CALC)]),
      c("hora con parser", "classify", ["time Tokyo", L(CALC),
        { time: L("core/Timezones.js") }]),
      c("divisas", "classify", ["10 MXN a USD", L(CALC)]),
      c("divisas con expresión", "classify", [
        "10 USD + 20 EUR + 10 ARG to MXN", L(CALC), { currency: L(E) }
      ]),
      c("calculadora", "classify", ["200 * 10%", L(CALC)]),
      c("ruta cae a apps", "classify", ["/home/angel/main.py", L(CALC)]),
      c("texto libre nunca ejecuta", "classify", ["rm -rf /", L(CALC)]),
      c("classify no aplica gating de features", "classify", ["10 + 10", L(CALC),
        { features: { calc: false } }]),
      c("clave de feature para ai", "featureKey", ["ai"])
    ]
  },
  {
    file: "Commands.json",
    module: "core/Commands.js",
    cases: [
      c("keyword válido", "validateCommand", [{ keyword: "fecha", title: "Fecha", argv: ["date"] }]),
      c("keyword con espacio", "validateCommand", [{ keyword: "mi fecha", title: "Fecha", argv: ["date"] }]),
      c("argv vacío", "validateCommand", [{ keyword: "fecha", title: "Fecha", argv: [] }]),
      c("demasiados argumentos", "validArgv", [new Array(33).fill("x")]),
      c("parseo de archivo", "parse", [{ commands: [
        { keyword: "fecha", title: "Fecha", argv: ["date", "-u"] }
      ] }]),
      c("match por keyword", "match", [[
        { keyword: "fecha", title: "Fecha", argv: ["date"], subtext: "date", glyph: "❯" }
      ], "fecha"]),
      c("match sin coincidencia", "match", [[], "otra"])
    ]
  },
  {
    file: "Jsonc.json",
    module: "core/Jsonc.js",
    cases: [
      c("comentarios y coma final", "parse", ["{\n  // hola\n  \"a\": 1, /* fin */\n}"]),
      c("cadena con //", "parse", ["{\"url\": \"https://x\"}"]),
      c("JSON inválido", "parse", ["{ a: 1 }"])
    ]
  },
  {
    file: "Dmenu.json",
    module: "core/Dmenu.js",
    cases: [
      c("ruta selection válida", "filePath", ["/tmp/luma-menu-abc12/selection", "/tmp/luma-menu-"]),
      c("ruta done válida", "filePath", ["/tmp/luma-menu-abc12/done", "/tmp/luma-menu-"]),
      c("rechaza traversal", "filePath", ["/tmp/luma-menu-abc12/../selection", "/tmp/luma-menu-"]),
      c("rechaza prefijo ajeno", "filePath", ["/home/user/.bashrc", "/tmp/luma-menu-"]),
      c("rechaza nombre extraño", "filePath", ["/tmp/luma-menu-a.b/selection", "/tmp/luma-menu-"]),
      c("token compartido", "token", ["/tmp/luma-menu-abc12/selection"]),
      c("token del archivo done", "token", ["/tmp/luma-menu-abc12/done"]),
      c("argv válido", "argv", [["printf", "%s", "hola"]]),
      c("argv con elemento vacío", "argv", [["printf", ""]]),
      c("selección JSON", "selection", [["uno", "dos"]]),
      c("filtro por etiqueta", "filter", [["uno\tprimero", "dos\tsegundo"], "seg"]),
      c("selección preserva orden", "selected", [["uno", "dos"], ["dos", "uno"], true]),
      c("request con token compartido", "request", [
        {
          mode: "select", multiple: true, options: ["uno\tdetalle", "dos\tdetalle"],
          selected: ["detalle"],
          selectionFile: "/tmp/luma-menu-abc12/selection",
          doneFile: "/tmp/luma-menu-abc12/done"
        }, ["/tmp/luma-menu-"], STRINGS]),
      c("request rechaza tokens dispares", "request", [
        {
          mode: "select", options: ["uno"],
          selectionFile: "/tmp/luma-menu-abc12/selection",
          doneFile: "/tmp/luma-menu-xyz99/done"
        }, ["/tmp/luma-menu-"], STRINGS])
    ]
  },
  {
    file: "Preview.json",
    module: "core/Preview.js",
    cases: [
      c("extensión", "extensionOf", ["/tmp/main.py"]),
      c("tipo de código", "kindFor", ["main.py"]),
      c("tipo de imagen", "kindFor", ["foto.webp"]),
      c("lenguaje", "languageFor", ["main.rs"]),
      c("tamaño legible", "humanSize", [1536]),
      c("tamaño pequeño", "humanSize", [512]),
      c("sanitiza caracteres de control", "sanitizeText", ["a\u0000b\nc"]),
      c("corta a 140 líneas", "clipText", [Array(150).fill("x").join("\n"), 140]),
      c("páginas de PDF", "parsePdfInfo", ["Pages:          12\n"]),
      c("duración", "formatDuration", [3661])
    ]
  },
  {
    file: "Color.json",
    module: "core/Color.js",
    cases: [
      c("hex de 6 dígitos", "parse", ["#ff8800"]),
      c("hex de 3 dígitos", "parse", ["#f80"]),
      c("hex de 8 dígitos", "parse", ["#80ff8800"]),
      c("rgba", "parse", ["rgba(255, 136, 0, 0.5)"]),
      c("texto inválido", "parse", ["no-color"]),
      c("formato", "format", [{ r: 1, g: 136 / 255, b: 0, a: 0.5 }]),
      c("mezcla", "mix", ["#000000", "#ffffff", 0.5]),
      c("aclarar", "lighten", ["#333333", 0.5]),
      c("oscurecer", "darken", ["#cccccc", 0.5])
    ]
  },
  {
    file: "Config.json",
    module: CONFIG,
    cases: [
      c("lista de features", "FEATURES", []),
      c("defaults deja todas activas", "defaults", []),
      c("merge conserva y reemplaza", "merge", [
        "{\"theme\":\"hacker\",\"preview\":\"fixed\",\"features\":{\"calc\":false}}"
      ]),
      c("merge con JSON inválido cae a defaults", "merge", ["{ roto"]),
      c("feature apagada", "enabled", [{ features: { calc: false } }, "calc"]),
      c("orden de grupos por defecto", "resultOrder", [null]),
      c("orden de grupos inválido", "resultOrder", [["files", "files", "apps"]]),
      c("ordena cubetas", "arrangeGroups", [
        { files: ["f"], apps: ["a"], config: ["c"] }, ["files", "apps", "config"]
      ])
    ]
  },
  {
    file: "Highlight.json",
    module: "core/Highlight.js",
    cases: [
      c("escape HTML", "escapeHtml", ["<script>&\"x\"</script>"]),
      c("familia por extensión", "familyFor", ["rs"]),
      c("familia desconocida", "familyFor", ["xyz"]),
      c("resalta una línea", "highlightLine", ["var x = 42 // ok", "js"]),
      c("máximo de líneas", "MAX_LINES", [])
    ]
  },
  {
    file: "Schema.json",
    module: "core/Schema.js",
    cases: [
      c("tipo de valor", "typeOf", [[1, 2]]),
      c("objeto válido", "validate", [
        { id: "hacker", enabled: true },
        { type: "object", required: ["id"],
          properties: { id: { type: "string" }, enabled: { type: "boolean" } } }
      ]),
      c("falta campo obligatorio", "validate", [
        {}, { type: "object", required: ["id"], properties: { id: { type: "string" } } }
      ])
    ]
  },
  {
    file: "Greeting.json",
    module: "core/Greeting.js",
    cases: [
      c("reemplaza nombre", "greetingText", ["Buenos días, %1", "Angel"]),
      c("sin nombre", "greetingText", ["Buenos días, %1", ""])
    ]
  },
  {
    file: "Locale.json",
    module: "core/Locale.js",
    cases: [
      c("normaliza locale", "normalize", ["es_MX.UTF-8"]),
      c("idioma base", "baseCode", ["es-MX"]),
      c("fallback a inglés", "baseCode", [""]),
      c("prioridad de Omarchy", "pickLanguage", ["es-MX", "en_US.UTF-8", "", ""]),
      c("fallback a LANG", "pickLanguage", ["", "es_MX.UTF-8", "", ""])
    ]
  },
  {
    file: "Timezones.json",
    module: "core/Timezones.js",
    cases: [
      c("zona en inglés", "parse", ["time Tokyo"]),
      c("alias en español", "parse", ["hora cdmx"]),
      c("ciudad desconocida", "parse", ["time Atlantis"])
    ]
  },
  {
    file: "Presentation.json",
    module: "core/Presentation.js",
    cases: [
      c("glifo de intención", "intentGlyph", ["calc"]),
      c("etiqueta de tipo", "kindLabel", ["code", "main.py", STRINGS,
        { $lib: "core/Preview.js", $fn: "languageFor" }]),
      c("subtítulo de calculadora", "previewSubtitle", [
        { kind: "calc", text: "10 + 10" }, { strings: STRINGS }
      ])
    ]
  },
  {
    file: "Settings.json",
    module: "core/Settings.js",
    cases: [
      c("ids de tarjetas sin duplicar", "themeCardIds", [["glass", "omarchy"], ["hacker", "glass"]]),
      c("apaga una feature", "toggleFeature", [
        { features: { calc: true } }, "calc",
        { $lib: CONFIG, $fn: "merge" }, { $lib: CONFIG, $fn: "enabled" }
      ])
    ]
  },
  {
    file: "Presets.json",
    module: "core/Presets.js",
    cases: [
      c("siguiente nombre libre", "nextName", [["Mi tema", "Mi tema 2"]]),
      c("aplica un preset", "apply", [{ theme: "glass", themes: { a: { base: "glass" } } },
        "a", { $lib: CONFIG, $fn: "merge" }])
    ]
  }
]

module.exports = { CASES: CASES, L: L }
