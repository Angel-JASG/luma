#!/usr/bin/env node
// node tests/presentation.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const P = loadLibrary("core/Presentation.js")

const STR = {
  "intent.colorPicker": "Color",
  "intent.screenshot": "Captura",
  "intent.units": "Unidades",
  "intent.enterCopies": "Enter copia",
  "intent.opensTerminal": "Abre terminal",
  "intent.qrHint": "Pista QR",
  "intent.colorHint": "Pista color",
  "intent.screenshotHint": "Pista captura",
  "intent.calculator": "Calculadora",
  "intent.rate": "Tasa %1",
  "intent.rateUnavailable": "Sin tasa para %1",
  "intent.defaultBrowser": "Navegador",
  "intent.privateWindow": "Ventana privada %1",
  "intent.newSession": "Nueva sesión",
  "intent.notInstalled": "No instalado",
  "intent.modelDefault": "Modelo por defecto",
  "intent.defaultAgent": "Agente",
  "preview.code": "Código",
  "preview.image": "Imagen",
  "preview.text": "Texto",
  "preview.video": "Vídeo",
  "preview.audio": "Audio",
  "preview.other": "Otro",
  "results.unavailable": "No disponible",
  "results.empty": "Sin resultados"
}

const strings = { t: function(key) { return STR[key] || key } }

function context(overrides) {
  const ctx = {
    strings: strings,
    formatAmount: function(value) { return String(value) },
    formatUnits: function(value) { return String(value) },
    ratesDate: "",
    timeNow: "12:30",
    converted: 100,
    ratesError: "",
    browserName: "Firefox",
    privateCommand: function() { return ["brave", "--incognito"] },
    agentAvailable: function() { return true },
    homeName: "angel"
  }
  Object.assign(ctx, overrides || {})
  return ctx
}

test("glifos de intención, archivo y ajustes", () => {
  eq(P.intentGlyph("units"), "󰇜")
  eq(P.intentGlyph("time"), "󰥔")
  eq(P.intentGlyph("quicklink"), "󰌷")
  eq(P.intentGlyph("shell"), "❯")
  eq(P.intentGlyph("qr"), "▦")
  eq(P.intentGlyph("color"), "󰃉")
  eq(P.intentGlyph("calc"), "󰃬")
  eq(P.intentGlyph("currency"), "$")
  eq(P.intentGlyph("web"), "󰖟")
  eq(P.intentGlyph("ai"), "󰚩")
  eq(P.intentGlyph("desconocido"), "")
  eq(P.fileGlyph("image"), "󰋩")
  eq(P.fileGlyph("video"), "󰕧")
  eq(P.fileGlyph("audio"), "󰝚")
  eq(P.fileGlyph("pdf"), "󰈦")
  eq(P.fileGlyph("code"), "󰅩")
  eq(P.fileGlyph("text"), "󰈙")
  eq(P.fileGlyph("otro"), "󰈔")
  eq(P.settingsGlyph("appearance"), "󰏘")
  eq(P.settingsGlyph("features"), "󰒓")
  eq(P.settingsGlyph("providers"), "󰈀")
  eq(P.settingsGlyph("otro"), "󰋽")
  eq(P.valueIcon("web"), "󰖟")
  eq(P.valueIcon("time"), "")
})

test("nombre de agente con fallback traducido", () => {
  eq(P.agentLabel("opencode", strings), "OpenCode")
  eq(P.agentLabel("claude", strings), "Claude Code")
  eq(P.agentLabel("codex", strings), "Codex")
  eq(P.agentLabel("pi", strings), "Pi")
  eq(P.agentLabel("gemini", strings), "Gemini")
  eq(P.agentLabel("otro", strings), "Agente")
})

test("etiqueta de tipo de archivo", () => {
  eq(P.kindLabel("code", "/a.rs", strings, function() { return "rust" }), "Código · rust")
  eq(P.kindLabel("code", "/a.txt", strings, function() { return "" }), "Código")
  eq(P.kindLabel("pdf", "/a.pdf", strings, function() { return "" }), "PDF")
  eq(P.kindLabel("image", "/a.png", strings, function() { return "" }), "Imagen")
  eq(P.kindLabel("otro", "/a.bin", strings, function() { return "" }), "Otro")
})

test("título según intención", () => {
  const ctx = context()
  eq(P.previewTitle({ kind: "units", amount: 2, from: "m", to: "km" }, ctx), "2 m → km")
  eq(P.previewTitle({ kind: "time", city: "Madrid" }, ctx), "Madrid")
  eq(P.previewTitle({ kind: "quicklink", alias: "gh" }, ctx), "gh")
  eq(P.previewTitle({ kind: "shell", command: "htop" }, ctx), "> htop")
  eq(P.previewTitle({ kind: "qr", payload: "hola" }, ctx), "hola")
  eq(P.previewTitle({ kind: "color" }, ctx), "Color")
  eq(P.previewTitle({ kind: "screenshot" }, ctx), "Captura")
  eq(P.previewTitle({ kind: "calc", expression: "2+2" }, ctx), "2+2")
  eq(P.previewTitle({ kind: "currency", amount: 10, from: "MXN" }, ctx), "10 MXN")
  eq(P.previewTitle({
    kind: "currency",
    terms: [{ amount: 5, code: "USD", sign: -1 }],
    amount: 5,
    from: "USD",
    to: "MXN"
  }, ctx), "- 5 USD")
  eq(P.previewTitle({
    kind: "currency",
    terms: [
      { amount: 10, code: "USD", sign: 1 },
      { amount: 20, code: "EUR", sign: 1 },
      { amount: 5, code: "USD", sign: -1 }
    ],
    to: "MXN"
  }, ctx), "10 USD + 20 EUR - 5 USD")
  eq(P.previewTitle({
    kind: "currency",
    terms: [
      { amount: 5, code: "USD", sign: -1 },
      { amount: 10, code: "EUR", sign: 1 }
    ],
    to: "MXN"
  }, ctx), "- 5 USD + 10 EUR")
  eq(P.previewTitle({ kind: "web", query: "rust" }, ctx), "rust")
  eq(P.previewTitle({ kind: "ai", prompt: "hola" }, ctx), "hola")
  eq(P.previewTitle({ kind: "otro" }, ctx), "")
})

test("subtítulo según intención", () => {
  eq(P.previewSubtitle({ kind: "units" }, context()), "Unidades · Enter copia")
  eq(P.previewSubtitle({ kind: "time", zone: "Europe/Madrid" }, context()), "Europe/Madrid")
  eq(P.previewSubtitle({ kind: "quicklink", url: "https://x.dev" }, context()), "https://x.dev")
  eq(P.previewSubtitle({ kind: "shell" }, context()), "Abre terminal")
  eq(P.previewSubtitle({ kind: "qr" }, context()), "Pista QR")
  eq(P.previewSubtitle({ kind: "color" }, context()), "Pista color")
  eq(P.previewSubtitle({ kind: "screenshot" }, context()), "Pista captura")
  eq(P.previewSubtitle({ kind: "calc" }, context()), "Calculadora · Enter copia")
  eq(P.previewSubtitle({ kind: "currency", to: "USD" }, context()), "→ USD")
  eq(P.previewSubtitle({ kind: "currency", to: "USD" }, context({ ratesDate: "2026-12-02" })),
    "→ USD · Tasa 2026-12-02")
  eq(P.previewSubtitle({ kind: "currency", to: "MXN" },
    context({ ratesDate: "2026-12-02", ratesSource: "BCE" })),
    "→ MXN · BCE · Tasa 2026-12-02")
  eq(P.previewSubtitle({ kind: "web", providerName: "Brave" }, context()), "Brave · Firefox")
  eq(P.previewSubtitle({ kind: "web", providerName: "Brave" }, context({ browserName: "" })),
    "Brave · Navegador")
  eq(P.previewSubtitle({ kind: "web", providerName: "Brave", private: true }, context()),
    "Brave · Ventana privada brave")
  eq(P.previewSubtitle({ kind: "web", providerName: "Brave", private: true },
    context({ privateCommand: function() { return null } })), "Brave · Ventana privada Navegador")
  eq(P.previewSubtitle({ kind: "ai", agent: "claude" }, context()), "Claude Code · Nueva sesión · angel")
  eq(P.previewSubtitle({ kind: "ai", agent: "claude" },
    context({ agentAvailable: function() { return false } })), "Claude Code · No instalado · angel")
  eq(P.previewSubtitle({ kind: "otro" }, context()), "")
})

test("valor según intención", () => {
  eq(P.previewValue({ kind: "units", value: 2, to: "km" }, context()), "2 km")
  eq(P.previewValue({ kind: "time" }, context()), "12:30")
  eq(P.previewValue({ kind: "time" }, context({ timeNow: "" })), "…")
  eq(P.previewValue({ kind: "quicklink", url: "https://example.com/x" }, context()), "example.com")
  eq(P.previewValue({ kind: "quicklink", url: "nada" }, context()), "")
  eq(P.previewValue({ kind: "calc", text: "4" }, context()), "= 4")
  eq(P.previewValue({ kind: "currency", to: "USD" }, context()), "100 USD")
  eq(P.previewValue({ kind: "currency", to: "MXN" },
    context({ conversion: { ok: true, total: 42 } })), "42 MXN")
  eq(P.previewValue({ kind: "currency", to: "MXN" },
    context({ conversion: { ok: false, error: "rate", code: "ARS" } })), "Sin tasa para ARS")
  eq(P.previewValue({ kind: "currency", to: "USD" }, context({ converted: NaN })), "…")
  eq(P.previewValue({ kind: "currency", to: "USD" },
    context({ converted: NaN, ratesError: "sin red" })), "sin red")
  eq(P.previewValue({ kind: "web", url: "https://x.dev/a" }, context()), "x.dev")
  eq(P.previewValue({ kind: "ai" }, context()), "Modelo por defecto")
  eq(P.previewValue({ kind: "otro" }, context()), "")
})

test("estado de la preview", () => {
  eq(P.previewState({ kind: "ai", agent: "claude" }, context()), "ok")
  eq(P.previewState({ kind: "ai", agent: "claude" },
    context({ agentAvailable: function() { return false } })), "error")
  eq(P.previewState({ kind: "currency" }, context({ converted: NaN })), "loading")
  eq(P.previewState({ kind: "currency" }, context({ converted: NaN, ratesError: "sin red" })), "error")
  eq(P.previewState({ kind: "currency" }, context()), "ok")
  eq(P.previewState({ kind: "currency" }, context({ conversion: { ok: true } })), "ok")
  eq(P.previewState({ kind: "currency" }, context({ conversion: { ok: false, error: "rate" } })), "error")
  eq(P.previewState({ kind: "calc" }, context()), "ok")
})

test("texto vacío según la biblioteca", () => {
  eq(P.emptyLabel(false, strings), "No disponible")
  eq(P.emptyLabel(undefined, strings), "No disponible")
  eq(P.emptyLabel(true, strings), "Sin resultados")
})

summary("presentation.test.js")
