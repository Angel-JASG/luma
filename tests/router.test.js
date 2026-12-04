#!/usr/bin/env node
// node tests/router.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Router = loadLibrary("core/IntentRouter.js")
const Calc = loadLibrary("core/Calc.js")

function kind(text) { return Router.classify(text, Calc).kind }

test("prefijos de agente ganan a todo", () => {
  eq(kind("%o analiza este repositorio"), "ai")
  eq(Router.classify("%c revisa este código", Calc).agent, "claude")
  eq(Router.classify("%ai explica esto", Calc).agent, "default")
  eq(Router.classify("%g explica esto", Calc).agent, "gemini")
  eq(kind("%z no existe"), "apps")
})

test("búsqueda web con proveedor", () => {
  const a = Router.classify("!b youtube", Calc)
  eq(a.kind, "web")
  eq(a.provider, "brave")
  eq(a.url, "https://search.brave.com/search?q=youtube")
  eq(Router.classify("!n youtube", Calc).private, true)
  eq(Router.classify("!zz consulta", Calc).kind, "apps")
})

test("divisas: cantidad, origen y destino", () => {
  const a = Router.classify("10 MXN a USD", Calc)
  eq({ kind: a.kind, amount: a.amount, from: a.from, to: a.to },
    { kind: "currency", amount: 10, from: "MXN", to: "USD" })
  eq(Router.classify("100 usd to mxn", Calc).to, "MXN")
  eq(Router.classify("50,5 EUR en MXN", Calc).amount, 50.5)
  eq(Router.classify("10 XXX a USD", Calc).kind, "apps")
  eq(Router.classify("10 MXN a MXN", Calc).kind, "apps")
})

test("divisas: varios términos y alias ARG", () => {
  const E = loadLibrary("core/CurrencyExpression.js")
  const opts = { currency: E }
  const a = Router.classify("10 USD + 20 EUR + 10 ARG to MXN", Calc, opts)
  eq(a.kind, "currency")
  eq(a.to, "MXN")
  eq(a.terms.length, 3)
  eq(a.terms[2].code, "ARS")
  eq(a.amount, undefined)
  eq(Router.classify("10 USD + 20 EUR - 5 USD a MXN", Calc, opts).terms[2].sign, -1)
  eq(Router.classify("10 USD + 20 XXX a MXN", Calc, opts).kind, "apps")
})

test("calculadora sólo con gramática matemática", () => {
  eq(kind("10 + 10"), "calc")
  eq(kind("sqrt(144)"), "calc")
  eq(kind("2^32"), "calc")
  eq(Router.classify("200 * 10%", Calc).text, "20")
})

test("una ruta o una frase nunca caen en IA", () => {
  eq(kind("main.py"), "apps")
  eq(kind("/home/angel/proyecto/main.py"), "apps")
  eq(kind("analiza este proyecto"), "apps")
  eq(kind("configurar pantalla"), "apps")
})

test("búsqueda nunca ejecuta comandos", () => {
  eq(kind("rm -rf /"), "apps")
  eq(kind("$(whoami)"), "apps")
})

test("prefijo de shell, quicklinks, qr y color", () => {
  eq(Router.classify("> neofetch", Calc).kind, "shell")
  eq(Router.classify("> neofetch", Calc).command, "neofetch")
  eq(Router.classify("@gh alpyr", Calc, { quicklinks: { "@gh": "https://github.com/" } }).kind, "quicklink")
  eq(Router.classify("@nada", Calc, { quicklinks: {} }).kind, "apps")
  eq(Router.classify("qr https://alpyr.net", Calc).payload, "https://alpyr.net")
  eq(Router.classify("color", Calc).kind, "color")
  eq(Router.classify("captura", Calc).kind, "screenshot")
  eq(Router.classify("screenshot", Calc).kind, "screenshot")
})

test("unidades y horas", () => {
  const Units = loadLibrary("core/Units.js")
  const Time = loadLibrary("core/Timezones.js")
  eq(Router.classify("5 km to miles", Calc, { units: Units }).kind, "units")
  eq(Router.classify("time Tokyo", Calc, { time: Time }).kind, "time")
  eq(Router.classify("setup.ts", Calc, { units: Units }).kind, "apps")
})

test("featureKey agrupa las intenciones especiales", () => {
  eq(Router.featureKey("ai"), "agents")
  eq(Router.featureKey("quicklink"), "quicklinks")
  eq(Router.featureKey("menu"), "system")
  eq(Router.featureKey("units"), "units")
  eq(Router.featureKey("apps"), "apps")
})

summary("router.test.js")
