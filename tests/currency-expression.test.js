#!/usr/bin/env node
// node tests/currency-expression.test.js

const { loadLibrary, test, eq, near, summary } = require("./harness")
const E = loadLibrary("core/CurrencyExpression.js")

test("parsea un término simple", () => {
  const r = E.parse("10 USD a MXN")
  eq(r.ok, true)
  eq(r.to, "MXN")
  eq(r.terms, [{ amount: 10, code: "USD", sign: 1 }])
})

test("parsea varios términos con + y -", () => {
  const r = E.parse("10 USD + 20 EUR - 5 USD to MXN")
  eq(r.ok, true)
  eq(r.terms.length, 3)
  eq(r.terms[1], { amount: 20, code: "EUR", sign: 1 })
  eq(r.terms[2], { amount: 5, code: "USD", sign: -1 })
})

test("normaliza ARG a ARS y acepta coma decimal", () => {
  const r = E.parse("50,5 ARG -> MXN")
  eq(r.ok, true)
  eq(r.terms[0].amount, 50.5)
  eq(r.terms[0].code, "ARS")
})

test("acepta flecha y preposiciones", () => {
  eq(E.parse("10 USD → MXN").to, "MXN")
  eq(E.parse("10 USD->MXN").to, "MXN")
  eq(E.parse("10 USD hacia MXN").to, "MXN")
  eq(E.parse("10 USD in MXN").to, "MXN")
})

test("rechaza términos vacíos y operadores dobles", () => {
  eq(E.parse("USD a MXN").ok, false)
  eq(E.parse("10 USD + + 20 EUR a MXN").ok, false)
  eq(E.parse("10 USD a").ok, false)
})

test("limita a seis términos", () => {
  const many = "1 USD + 2 USD + 3 USD + 4 USD + 5 USD + 6 USD + 7 USD a MXN"
  eq(E.parse(many).error, "limite")
})

test("codes incluye el destino y no duplica", () => {
  eq(E.codes([{ code: "USD" }, { code: "EUR" }], "MXN"), ["EUR", "MXN", "USD"])
  eq(E.codes([{ code: "MXN" }], "MXN"), ["MXN"])
})

test("convierte con tasas por unidad del destino", () => {
  const r = E.convert([
    { amount: 10, code: "USD", sign: 1 },
    { amount: 20, code: "EUR", sign: 1 }
  ], { USD: 0.05, EUR: 0.045 }, "MXN")
  eq(r.ok, true)
  near(r.total, 10 / 0.05 + 20 / 0.045, 1e-9)
  eq(r.lines.length, 2)
})

test("resta y permite total negativo", () => {
  const r = E.convert([
    { amount: 5, code: "USD", sign: -1 },
    { amount: 1, code: "USD", sign: 1 }
  ], { USD: 0.05 }, "MXN")
  eq(r.ok, true)
  near(r.total, -4 / 0.05, 1e-9)
})

test("error de tasa si falta una moneda", () => {
  const r = E.convert([{ amount: 10, code: "ARS", sign: 1 }], {}, "MXN")
  eq(r.ok, false)
  eq(r.error, "rate")
  eq(r.code, "ARS")
})

summary("currency-expression.test.js")
