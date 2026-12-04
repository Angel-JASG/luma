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
  // Grafito ya no oscurece la paleta del escritorio: trae su propio negro.
  eq(Themes.isOwnCanvas(graphite), true)
  eq(graphite.surfaceDarken, 0)
})

test("ids listados", () => {
  eq(Themes.ids().sort(), ["glass", "graphite", "linear", "notion", "omarchy", "omarchy-light", "raycast", "vercel"])
})

test("los temas con canvas propio traen tinta y acento", () => {
  for (const id of ["linear", "raycast", "vercel", "notion", "omarchy-light"]) {
    const t = Themes.resolve(id)
    eq(Themes.isOwnCanvas(t), true)
    eq(t.inkTint.length > 0, true)
  }
  // Omarchy usa la paleta del escritorio tal cual: es su tema, no una marca.
  eq(Themes.isOwnCanvas(Themes.resolve("omarchy")), false)
  eq(Themes.resolve("omarchy").accentTint, "")
  for (const id of ["linear", "raycast", "vercel", "notion"])
    eq(Themes.resolve(id).accentTint.length > 0, true)
  eq(Themes.isOwnCanvas(Themes.resolve("glass")), false)
})

test("cada tema define todos los tokens (un preset viejo no queda a medias)", () => {
  for (const id of Themes.ids()) {
    const t = Themes.resolve(id)
    for (const token of Themes.TOKENS) {
      eq(Object.prototype.hasOwnProperty.call(t, token), true)
    }
  }
  // Built-in themes are written whole in the file: no token may come from a
  // neighbour by accident.
  for (const id of Themes.ids()) {
    eq(Object.keys(Themes.THEMES[id]).sort(), ["id", "name"].concat(Themes.TOKENS).sort())
  }
  const legacy = { viejo: { base: "graphite", name: "Viejo", overrides: { radius: 20 } } }
  eq(Themes.resolve("viejo", legacy).rowStaggerMs, 0)
  eq(Themes.resolve("viejo", legacy).radius, 20)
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

test("un preset conserva un borde de 5 px", () => {
  const custom = { grueso: { base: "graphite", name: "Grueso", overrides: { borderWidth: 5 } } }
  eq(Themes.resolve("grueso", custom).borderWidth, 5)
})

test("un tema JSONC resuelto gana por id", () => {
  const spec = { id: "glass", radius: 3 }
  eq(Themes.resolve("glass", null, spec), spec)
})

test("snapshot descarta partes y paleta", () => {
  const theme = Themes.resolve("glass")
  theme.parts = { panel: {} }
  theme.palette = { canvas: "#000000" }
  const snap = Themes.snapshot(theme)
  eq(snap.parts, undefined)
  eq(snap.palette, undefined)
  eq(snap.radius, theme.radius)
})

test("snapshot quita identidad", () => {
  const snap = Themes.snapshot(Themes.resolve("glass"))
  eq(snap.id, undefined)
  eq(typeof snap.surfaceAlpha, "number")
})

test("un config hostil no rompe el tema", () => {
  eq(Themes.resolve("__proto__").id, "glass")
  eq(Themes.resolve("constructor").id, "glass")
  const roto = { x: { base: "no-existe", name: "X", overrides: { radius: 12 } } }
  eq(Themes.resolve("x", roto).id, "x")
  eq(Themes.resolve("x", roto).surfaceAlpha, Themes.resolve("glass").surfaceAlpha)
  const nulo = { y: { base: "glass", overrides: { rimTint: null, radius: "x", sheen: "sí" } } }
  const t = Themes.resolve("y", nulo)
  eq(t.rimTint, "")
  eq(typeof t.radius, "number")
  eq(t.sheen, true)
})

test("los tokens numéricos se recortan a un rango usable", () => {
  const custom = { z: { base: "glass", name: "Z", overrides: { surfaceAlpha: 1e9, rowAlpha: -5, radius: 999 } } }
  eq(Themes.resolve("z", custom).surfaceAlpha, 1)
  eq(Themes.resolve("z", custom).rowAlpha, 0)
  eq(Themes.resolve("z", custom).radius, 64)
})

test("cada tema elige borde y entrada/salida", () => {
  const estilos = ["hairline", "soft", "double", "none"]
  const entradas = ["fade", "rise", "scale", "none", "fall", "shrink"]
  for (const id of Themes.ids()) {
    const t = Themes.resolve(id)
    eq(estilos.includes(t.borderStyle), true)
    eq(entradas.includes(t.entranceStyle), true)
    eq(entradas.includes(t.exitStyle), true)
    eq(t.exitMs >= 0, true)
  }
})

test("los built-in también se validan: mismo tipo que glass", () => {
  for (const id of Themes.ids()) {
    const t = Themes.resolve(id)
    for (const token of Themes.TOKENS) {
      eq(typeof t[token], typeof Themes.resolve("glass")[token])
    }
  }
})

test("rowText sólo admite acento o primer plano", () => {
  for (const id of Themes.ids())
    eq(["accent", "foreground"].includes(Themes.resolve(id).rowText), true)
})

test("Omarchy es instantáneo y sin anillo en la selección", () => {
  for (const id of ["omarchy", "omarchy-light"]) {
    const t = Themes.resolve(id)
    eq(t.entranceStyle, "none")
    eq(t.exitStyle, "none")
    eq(t.entranceMs, 0)
    eq(t.exitMs, 0)
    eq(t.rowBorderAlpha, 0)
    eq(t.rowRadius, 0)
    eq(t.rowText, "accent")
  }
})

summary("themes.test.js")
