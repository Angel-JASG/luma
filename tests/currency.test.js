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

test("wrapper de caché va y vuelve", () => {
  const raw = Currency.wrap('{"base":"MXN"}', 123)
  const back = Currency.unwrap(raw)
  eq(back.savedAt, 123)
  eq(back.payload, '{"base":"MXN"}')
  eq(Currency.unwrap("basura").savedAt, 0)
})

summary("currency.test.js")
