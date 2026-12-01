#!/usr/bin/env node
// node tests/themes.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Themes = loadLibrary("core/Themes.js")

test("resuelve por id y cae al tema por defecto", () => {
  eq(Themes.resolve("graphite").id, "graphite")
  eq(Themes.resolve("GLASS").id, "glass")
  eq(Themes.resolve("no-existe").id, "glass")
  eq(Themes.resolve("").id, "glass")
})

test("grafito es más opaco y sin efectos", () => {
  const glass = Themes.resolve("glass")
  const graphite = Themes.resolve("graphite")
  eq(graphite.surfaceAlpha > glass.surfaceAlpha, true)
  eq(graphite.sheen, false)
  eq(graphite.glow, false)
  eq(graphite.specularAlpha < glass.specularAlpha, true)
  eq(graphite.surfaceDarken > glass.surfaceDarken, true)
})

test("ids listados", () => {
  eq(Themes.ids().sort(), ["glass", "graphite"])
})

summary("themes.test.js")
