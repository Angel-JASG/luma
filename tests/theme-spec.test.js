#!/usr/bin/env node
// node tests/theme-spec.test.js

const fs = require("fs")
const path = require("path")
const { loadLibrary, test, eq, summary } = require("./harness")

const ThemeSpec = loadLibrary("core/ThemeSpec.js")
const Themes = loadLibrary("core/Themes.js")
const Color = loadLibrary("core/Color.js")
const Jsonc = loadLibrary("core/Jsonc.js")

function example(id) {
  const file = path.join(__dirname, "..", "themes", id, "theme.jsonc")
  return Jsonc.parse(fs.readFileSync(file, "utf8")).value
}

function resolve(id) {
  return ThemeSpec.resolve(example(id), Themes.THEMES, Color)
}

test("resuelve los tres ejemplos", () => {
  for (const id of ["nocturne", "neon", "paper"]) {
    const result = resolve(id)
    eq(result.ok, true, id)
    eq(result.theme.id, id)
  }
})

test("nocturne mapea paleta, geometría y filas", () => {
  const t = resolve("nocturne").theme
  eq(t.canvasTint, "#11141a")
  eq(t.inkTint, "#e6e9ef")
  eq(t.accentTint, "#7aa2d6")
  eq(t.radius, 12)
  eq(t.rowRadius, 7)
  eq(t.rowText, "foreground")
  eq(t.selectedBackground, "#2e7aa2d6")
  eq(t.glow, false)
})

test("neon activa borde animado y shader", () => {
  const t = resolve("neon").theme
  eq(t.glow, true)
  eq(t.glowMs, 4200)
  eq(t.borderStyle, "double")
  eq(t.borderKeyframes.length, 3)
  eq(t.shaders.border.file, "shaders/border.frag")
  eq(t.selectedText, "#f0eaff")
})

test("paper es claro y conserva su tinta", () => {
  const t = resolve("paper").theme
  eq(t.canvasTint, "#fffdf8")
  eq(t.inkTint, "#26201a")
  eq(t.accentTint, "#7a4b8f")
  eq(t.surfaceAlpha > 0.9, true)
  eq(t.opaqueAlpha > 0.97, true)
})

test("extends usa el tema base y rechaza desconocidos", () => {
  const spec = example("nocturne")
  spec.extends = "vercel"
  const result = ThemeSpec.resolve(spec, Themes.THEMES, Color)
  eq(result.ok, true)

  spec.extends = "no-existe"
  eq(ThemeSpec.resolve(spec, Themes.THEMES, Color).ok, false)
})

test("rechaza colores irresolubles y vars cíclicas", () => {
  const bad = example("nocturne")
  bad.palette.accent = "var(no-existe)"
  eq(ThemeSpec.resolve(bad, Themes.THEMES, Color).ok, false)

  const cycle = example("nocturne")
  cycle.vars.a = "var(b)"
  cycle.vars.b = "var(a)"
  cycle.palette.accent = "var(a)"
  eq(ThemeSpec.resolve(cycle, Themes.THEMES, Color).ok, false)
})

test("rechaza tipografía con claves reservadas", () => {
  const bad = example("nocturne")
  bad.typography = JSON.parse('{"__proto__": {"size": 999999}}')
  eq(ThemeSpec.resolve(bad, Themes.THEMES, Color).ok, false)
})

test("una expresión de color muy profunda no lanza", () => {
  const deep = "lighten(".repeat(200) + "#ffffff" + ")".repeat(200)
  const bad = example("nocturne")
  bad.palette.canvas = deep
  const result = ThemeSpec.resolve(bad, Themes.THEMES, Color)
  eq(result.ok, false)
})

test("rechaza claves reservadas en vars", () => {
  const bad = example("nocturne")
  bad.vars = JSON.parse('{"__proto__": "#fff"}')
  eq(ThemeSpec.resolve(bad, Themes.THEMES, Color).ok, false)
})

test("una spec inválida no lanza", () => {
  eq(ThemeSpec.resolve(null, Themes.THEMES, Color).ok, false)
  eq(ThemeSpec.resolve({ apiVersion: 1, id: "x" }, Themes.THEMES, Color).ok, false)
})

summary("theme-spec.test.js")
