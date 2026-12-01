#!/usr/bin/env node
// node tests/units.test.js

const { loadLibrary, test, eq, near, summary } = require("./harness")
const Units = loadLibrary("core/Units.js")

test("longitud en inglés y español", () => {
  near(Units.parse("5 km to miles").value, 3.10685596, 1e-6)
  near(Units.parse("5 km a millas").value, 3.10685596, 1e-6)
  near(Units.parse("2 m en pies").value, 6.56168, 1e-4)
})

test("masa, volumen y datos", () => {
  near(Units.parse("10 lb to kg").value, 4.5359237, 1e-7)
  near(Units.parse("2 l a ml").value, 2000, 1e-9)
  eq(Math.round(Units.parse("1 gb to mb").value), 1024)
})

test("velocidad", () => {
  near(Units.parse("100 kmh to mph").value, 62.1371, 1e-3)
})

test("temperaturas", () => {
  near(Units.parse("100 F to C").value, 37.777, 1e-3)
  near(Units.parse("0 C a F").value, 32, 1e-9)
  near(Units.parse("0 c to k").value, 273.15, 1e-9)
})

test("no confunde familias ni textos", () => {
  eq(Units.parse("5 kg to miles"), null)
  eq(Units.parse("main.py"), null)
  eq(Units.parse("10 MXN a USD"), null)
})

test("formato limpio", () => {
  eq(Units.format(2000), "2000")
  eq(Units.format(3.10685596), "3.10686")
})

summary("units.test.js")
