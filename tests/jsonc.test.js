#!/usr/bin/env node
// node tests/jsonc.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Jsonc = loadLibrary("core/Jsonc.js")

test("quita comentarios de línea y bloque", () => {
  const raw = `{
    // comentario
    "a": 1, /* bloque */
    "b": "http://ejemplo/x"
  }`
  const parsed = Jsonc.parse(raw)
  eq(parsed.ok, true)
  eq(parsed.value.a, 1)
  eq(parsed.value.b, "http://ejemplo/x")
})

test("acepta comas finales", () => {
  const parsed = Jsonc.parse('{"a": [1, 2,], "b": 3,}')
  eq(parsed.ok, true)
  eq(parsed.value.a, [1, 2])
})

test("no toca // dentro de una cadena", () => {
  const parsed = Jsonc.parse('{"url": "https://x.dev//a"}')
  eq(parsed.ok, true)
  eq(parsed.value.url, "https://x.dev//a")
})

test("una coma final dentro de una cadena no se toca", () => {
  const parsed = Jsonc.parse('{"texto": "a,}"}')
  eq(parsed.ok, true)
  eq(parsed.value.texto, "a,}")
})

test("rechaza JSON roto y raíces que no son objeto", () => {
  eq(Jsonc.parse("{").ok, false)
  eq(Jsonc.parse("[1, 2]").ok, false)
  eq(Jsonc.parse("").ok, false)
})

summary("jsonc.test.js")
