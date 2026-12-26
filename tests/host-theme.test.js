#!/usr/bin/env node
// node tests/host-theme.test.js

const assert = require("assert")
const { test, eq, summary } = require("./harness")
const Theme = require("../host/Theme")
const Color = require("../core/Color")
const Jsonc = require("../core/Jsonc")
const ThemeSpec = require("../core/ThemeSpec")
const Themes = require("../core/Themes")

const mods = { Color, Jsonc, ThemeSpec, Themes }
const index = JSON.parse(require("fs").readFileSync("themes/index.json", "utf8"))
const catalog = {}
for (const item of index.themes) catalog[item.id] = item.theme

const data = (extra = {}) => ({
  requested: "pixel-art",
  catalog,
  custom: {},
  spec: "",
  ...extra
})

test("resuelve un tema curado del catalogo", () => {
  const t = Theme.resolve(data(), mods)
  eq(t.palette.accent, "#4de2ff")
  eq(t.typography.family, "pixel")
})

test("resuelve un JSONC de usuario con extends y vars", () => {
  const spec = require("fs").readFileSync("themes/pixel-art/theme.jsonc", "utf8")
  const t = Theme.resolve(data({ requested: "pixel-art", spec }), mods)
  eq(t.palette.canvas, "#11111c")
  eq(t.palette.accent, "#4de2ff")
  eq(t.typography.family, "pixel")
})

test("un JSONC invalido cae al catalogo", () => {
  const t = Theme.resolve(data({ spec: "{ roto" }), mods)
  eq(t.palette.accent, "#4de2ff")
})

test("un JSONC con id ajeno se descarta", () => {
  const t = Theme.resolve(data({ spec: '{"id":"otro"}' }), mods)
  eq(t.palette.accent, "#4de2ff")
})

test("resuelve un preset base + overrides", () => {
  const t = Theme.resolve(data({
    requested: "mi-preset",
    custom: { "mi-preset": { base: "glass", overrides: { canvasTint: "#101820", radius: 14 } } }
  }), mods)
  eq(t.id, "mi-preset")
  eq(t.palette.canvas, "#101820")
  eq(t.radius, 14)
  assert.ok(t.parts.panel.background.startsWith("#"))
})

test("resuelve un built-in sin catalogo", () => {
  const t = Theme.resolve(data({ requested: "glass", catalog: {} }), mods)
  eq(t.id, "glass")
  assert.ok(t.parts.panel.background.startsWith("#"))
})

test("un alpha invalido no rompe los colores", () => {
  const t = Theme.resolve(data({
    requested: "mi-preset",
    custom: { "mi-preset": { base: "glass", overrides: { opaqueAlpha: "x" } } }
  }), mods)
  assert.ok(/^#[0-9a-f]{6}([0-9a-f]{2})?$/.test(t.parts.panel.background))
})

test("acota rangos y descarta enums invalidos del catalogo", () => {
  const bad = Object.assign({}, catalog["pixel-art"], { inset: 2000000000, spacing: 1000000000 })
  bad.parts = Object.assign({}, bad.parts, {
    panel: Object.assign({}, bad.parts.panel, {
      border: { color: "#4de2ff", width: 999, style: "invalido" }
    })
  })
  const t = Theme.resolve(data({
    catalog: Object.assign({}, catalog, { "pixel-art": bad })
  }), mods)
  eq(t.inset, 40)
  eq(t.spacing, 40)
  eq(t.parts.panel.border.width, 8)
  eq(t.parts.panel.border.style, undefined)
})

test("conserva keyframes, fondo y acciones del tema curado", () => {
  const t = Theme.resolve(data({ requested: "hacker" }), mods)
  assert.ok(Array.isArray(t.borderKeyframes) && t.borderKeyframes.length >= 2)
  eq(t.borderLoop, "infinite")
  eq(t.background.effect.type, "matrix")
  eq(t.actions.type.effect, "glow")
})

test("acota fotogramas de borde fuera de rango", () => {
  const bad = Object.assign({}, catalog["hacker"], {
    borderKeyframes: [{ at: -10, opacity: 4 }, { at: 500, opacity: -1 }]
  })
  const t = Theme.resolve(data({
    requested: "hacker",
    catalog: Object.assign({}, catalog, { hacker: bad })
  }), mods)
  eq(t.borderKeyframes[0].at, 0)
  eq(t.borderKeyframes[0].opacity, 1)
  eq(t.borderKeyframes[1].at, 100)
  eq(t.borderKeyframes[1].opacity, 0)
})

test("acota background y effect segun su ruta", () => {
  const hacker = catalog["hacker"]
  const bg = Object.assign({}, hacker.background, {
    speed: 1000,
    effect: Object.assign({}, hacker.background.effect, { speed: 2000, density: 200 })
  })
  const t = Theme.resolve(data({
    requested: "hacker",
    catalog: Object.assign({}, catalog, {
      hacker: Object.assign({}, hacker, { background: bg })
    })
  }), mods)
  eq(t.background.speed, 4000)
  eq(t.background.effect.speed, 2000)
  eq(t.background.effect.density, 64)
})

test("un preset conserva identidad material de su base", () => {
  const t = Theme.resolve(data({ requested: "glass", catalog: {} }), mods)
  eq(t.sheen, true)
  eq(t.glow, true)
  eq(t.exitStyle, "fall")
  eq(t.borderLoop, "pulse")
  assert.ok(t.actions && typeof t.actions === "object" && !Array.isArray(t.actions))
  eq(t.background, null)
})

test("sin modulo devuelve vacio", () => {
  eq(Theme.resolve(data()), {})
})

summary("tema del anfitrion")
