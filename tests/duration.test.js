#!/usr/bin/env node
// node tests/duration.test.js

const { loadLibrary, test, eq, near, summary } = require("./harness")
const Duration = loadLibrary("core/Duration.js")
const Units = loadLibrary("core/Units.js")
const Router = loadLibrary("core/IntentRouter.js")
const Calc = loadLibrary("core/Calc.js")

function parser(text) {
  return Units.parse(text) || Duration.parse(text)
}

test("segundos a minutos en los dos idiomas", () => {
  const row = Duration.parse("120s to min")
  eq(row.kind, "units")
  eq(row.amount, 120)
  eq(row.from, "s")
  eq(row.to, "min")
  near(row.value, 2, 1e-9)
  near(Duration.parse("120 s a minutos").value, 2, 1e-9)
  near(Duration.parse("90 seg en min").value, 1.5, 1e-9)
})

test("horas, días y decimales", () => {
  near(Duration.parse("2h to min").value, 120, 1e-9)
  near(Duration.parse("1.5 h a s").value, 5400, 1e-9)
  near(Duration.parse("1 d to hours").value, 24, 1e-9)
  near(Duration.parse("120 min to h").value, 2, 1e-9)
})

test("duraciones compuestas con destino", () => {
  near(Duration.parse("1h30m to min").value, 90, 1e-9)
  near(Duration.parse("2h 30min a s").value, 9000, 1e-9)
})

test("no roba otras conversiones ni textos", () => {
  eq(Duration.parse("5 km to miles"), null)
  eq(Duration.parse("100 F to C"), null)
  eq(Duration.parse("main.py"), null)
  eq(Duration.parse("120s"), null)
  eq(Duration.parse("120s a tonterías"), null)
  eq(Duration.parse("120s to constructor"), null)
  eq(Duration.parse("120s to toString"), null)
  eq(Duration.parse("x".repeat(300) + " to min"), null)
})

test("el router prioriza unidades y no deja caer la duración en apps", () => {
  eq(Router.classify("120s to min", Calc, { units: { parse: parser } }).kind, "units")
  eq(Router.classify("5 km to miles", Calc, { units: { parse: parser } }).kind, "units")
  eq(Router.classify("time Tokyo", Calc, { units: { parse: parser } }).kind, "apps")
})

summary("duration.test.js")
