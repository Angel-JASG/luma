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

test("preset propio hereda la base y aplica overrides", () => {
  const custom = { "mi-vidrio": { base: "graphite", name: "Mi vidrio", overrides: { radius: 14, glow: true } } }
  const theme = Themes.resolve("mi-vidrio", custom)
  eq(theme.id, "mi-vidrio")
  eq(theme.name, "Mi vidrio")
  eq(theme.radius, 14)
  eq(theme.glow, true)
  eq(theme.surfaceAlpha, Themes.resolve("graphite").surfaceAlpha)
  eq(Themes.resolve("no-existe", custom).id, "glass")
})

test("snapshot quita identidad", () => {
  const snap = Themes.snapshot(Themes.resolve("glass"))
  eq(snap.id, undefined)
  eq(typeof snap.surfaceAlpha, "number")
})

summary("themes.test.js")
