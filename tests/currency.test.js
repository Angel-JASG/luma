#!/usr/bin/env node
// node tests/currency.test.js

const { loadLibrary, test, eq, near, summary } = require("./harness")
const Currency = loadLibrary("core/Currency.js")

test("parsea el payload de Frankfurter", () => {
  const r = Currency.parsePayload('{"amount":1,"base":"MXN","date":"2026-11-30","rates":{"USD":0.05}}')
  eq(r.ok, true)
  eq(r.base, "MXN")
  eq(r.date, "2026-11-30")
  eq(r.rates.USD, 0.05)
})

test("rechaza payloads inválidos sin lanzar", () => {
  eq(Currency.parsePayload("no json").ok, false)
  eq(Currency.parsePayload('{"rates":{}}').ok, false)
  eq(Currency.parsePayload('{"base":"MXN"}').ok, false)
  eq(Currency.parsePayload("").ok, false)
})

test("descarta tasas no numéricas", () => {
  const r = Currency.parsePayload('{"base":"MXN","date":"d","rates":{"USD":0.05,"BAD":"x","ZERO":0}}')
  eq(Object.keys(r.rates), ["USD"])
})

test("conversión y formato", () => {
  near(Currency.convert(10, 0.050764), 0.50764, 1e-9)
  eq(Currency.formatAmount(0.5076), "0.5076")
  eq(Currency.formatAmount(20), "20")
  eq(Currency.formatAmount(0.000123), "0.000123")
})

test("frescura de caché", () => {
  const now = 1000000
  eq(Currency.isFresh(now - 1000, now), true)
  eq(Currency.isFresh(now - Currency.TTL_MS - 1, now), false)
  eq(Currency.isFresh(0, now), false)
  eq(Currency.isFresh(now + 1, now), false)
})

test("parsea open.er-api y normaliza la fecha", () => {
  const raw = '{"result":"success","base_code":"MXN","time_last_update_utc":"Fri, 04 Dec 2026 00:02:31 +0000","rates":{"USD":0.05,"ARS":4.94}}'
  const r = Currency.parseErApi(raw)
  eq(r.ok, true)
  eq(r.base, "MXN")
  eq(r.date, "2026-12-04")
  eq(r.source, "open.er-api")
  eq(r.rates.USD, 0.05)
})

test("elige proveedor según la canasta", () => {
  eq(Currency.providerFor(["USD", "MXN", "EUR"]), "frankfurter")
  eq(Currency.providerFor(["USD", "ARS"]), "erapi")
  eq(Currency.urlFor("frankfurter", "MXN", ["USD", "MXN"]),
    "https://api.frankfurter.dev/v1/latest?base=MXN&symbols=USD")
  eq(Currency.urlFor("erapi", "MXN", ["USD", "ARS"]),
    "https://open.er-api.com/v6/latest/MXN")
  eq(Currency.sourceName("frankfurter"), "BCE")
  eq(Currency.sourceName("erapi"), "open.er-api")
})

test("hasRates exige todos los códigos", () => {
  const parsed = { ok: true, base: "MXN", rates: { USD: 0.05 } }
  eq(Currency.hasRates(parsed, ["USD", "MXN"]), true)
  eq(Currency.hasRates(parsed, ["USD", "ARS"]), false)
})

test("parseAny acepta ambos formatos", () => {
  eq(Currency.parseAny('{"base":"MXN","date":"2026-12-04","rates":{"USD":0.05}}').source, "frankfurter")
  eq(Currency.parseAny('{"base_code":"MXN","time_last_update_utc":"Fri, 04 Dec 2026 00:02:31 +0000","rates":{"USD":0.05}}').source, "open.er-api")
  eq(Currency.parseAny("basura").ok, false)
})

test("formato con negativos", () => {
  eq(Currency.formatAmount(-1234.5), "-1234.5")
  eq(Currency.formatAmount(-20), "-20")
})

test("wrapper de caché va y vuelve", () => {
  const raw = Currency.wrap('{"base":"MXN"}', 123)
  const back = Currency.unwrap(raw)
  eq(back.savedAt, 123)
  eq(back.payload, '{"base":"MXN"}')
  eq(Currency.unwrap("basura").savedAt, 0)
})

summary("currency.test.js")
