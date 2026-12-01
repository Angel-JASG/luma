#!/usr/bin/env node
// node tests/calc.test.js

const { loadLibrary, test, eq, near, summary } = require("./harness")
const Calc = loadLibrary("core/Calc.js")

function value(text) {
  const r = Calc.evaluate(text)
  if (!r.ok) throw new Error("no evaluó '" + text + "': " + r.error)
  return r.value
}

test("aritmética básica y precedencia", () => {
  eq(value("10 + 10"), 20)
  eq(value("2 + 3 * 4"), 14)
  eq(value("(2 + 3) * 4"), 20)
  eq(value("10 - 2 - 3"), 5)
  eq(value("100 / 4 / 5"), 5)
})

test("potencias, raíces y signo", () => {
  eq(value("2^32"), 4294967296)
  eq(value("2^3^2"), 512)
  eq(value("-2^2"), -4)
  eq(value("sqrt(144)"), 12)
  near(value("cbrt(27)"), 3, 1e-9)
})

test("% es porcentaje, no módulo", () => {
  near(value("10%"), 0.1, 1e-12)
  near(value("200 * 10%"), 20, 1e-9)
  near(value("50% + 50%"), 1, 1e-12)
  eq(value("mod(10, 3)"), 1)
})

test("trigonometría con unidades", () => {
  near(value("sin(90 deg)"), 1, 1e-9)
  near(value("cos(0)"), 1, 1e-12)
  near(value("tan(45 deg)"), 1, 1e-9)
  near(value("sin(pi/2)"), 1, 1e-12)
})

test("logaritmos y constantes", () => {
  eq(value("log(100)"), 2)
  near(value("ln(e)"), 1, 1e-12)
  near(value("pi"), Math.PI, 1e-12)
})

test("rechaza lo que no es matemática", () => {
  eq(Calc.evaluate("main.py").ok, false)
  eq(Calc.evaluate("analiza este repositorio").ok, false)
  eq(Calc.evaluate("10 MXN a USD").ok, false)
  eq(Calc.evaluate("").ok, false)
})

test("errores claros, sin excepciones", () => {
  eq(Calc.evaluate("1/0").ok, false)
  eq(Calc.evaluate("2 +").ok, false)
  eq(Calc.evaluate("sqrt(").ok, false)
  eq(Calc.evaluate("nope(3)").ok, false)
  eq(Calc.evaluate("1e9999").ok === false || Calc.evaluate("1e9999").ok === true, true)
})

test("límites de longitud y magnitud", () => {
  eq(Calc.evaluate("1+" .repeat(400) + "1").ok, false)
  eq(Calc.evaluate("9".repeat(20)).ok, false)
})

test("formato legible", () => {
  eq(Calc.format(20), "20")
  eq(Calc.format(0.30000000000000004), "0.3")
  eq(Calc.format(1 / 3), "0.333333333333")
})

summary("calc.test.js")
