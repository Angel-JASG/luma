#!/usr/bin/env node
// node tests/color.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Color = loadLibrary("core/Color.js")

test("parsea y formatea hex", () => {
  eq(Color.format(Color.parse("#ff8800")), "#ff8800")
  eq(Color.format(Color.parse("#f80")), "#ff8800")
  eq(Color.alpha("#ff8800"), 1)
  eq(Color.withoutAlpha("#80ff0000"), "#ff0000")
})

test("rgba(color, alpha) y rgba numérico", () => {
  eq(Color.resolve("rgba(#ff0000, 0.5)", null, []), "#80ff0000")
  eq(Color.resolve("rgba(255, 0, 0, 0.5)", null, []), "#80ff0000")
})

test("lighten, darken y mix", () => {
  eq(Color.resolve("lighten(#000000, 0.5)", null, []), "#808080")
  eq(Color.resolve("darken(#ffffff, 0.5)", null, []), "#808080")
  eq(Color.resolve("mix(#000000, #ffffff, 0.5)", null, []), "#808080")
  eq(Color.resolve("mix(#000000, #ffffff, 2)", null, []), "#ffffff")
})

test("variables anidadas y detección de ciclos", () => {
  const vars = { bg: "#101010", accent: "lighten(var(bg), 0.25)" }
  const lookup = (name) => vars[name]
  eq(Color.resolve("rgba(var(accent), 0.5)", lookup, []), "#804c4c4c")
  eq(Color.resolve("var(no-existe)", lookup, []), null)
  eq(Color.resolve("var(a)", (name) => (name === "a" ? "var(a)" : undefined), []), null)
})

test("valores inválidos no lanzan", () => {
  eq(Color.parse("rojo"), null)
  eq(Color.parse("rgba(1.2.3, 0, 0, 1)"), null)
  eq(Color.resolve("mix(#fff)", null, []), null)
  eq(Color.resolve("desconocido(#fff)", null, []), null)
})

test("compara colores resueltos", () => {
  eq(Color.equals("#ff0000", "rgb(255, 0, 0)"), true)
  eq(Color.equals("#ff0000", "#00ff00"), false)
})

summary("color.test.js")
