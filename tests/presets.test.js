#!/usr/bin/env node
// node tests/presets.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Presets = loadLibrary("core/Presets.js")
const Config = loadLibrary("core/Config.js")

function merge(raw) { return JSON.parse(raw) }

function base() {
  return { theme: "glass", themes: { "preset-1": { base: "glass" } } }
}

test("aplicar tema no muta el config original", () => {
  const config = base()
  const next = Presets.apply(config, "neon", merge)
  eq(next.theme, "neon")
  eq(config.theme, "glass")
})

test("duplicar crea preset-N y activa el nuevo", () => {
  const config = base()
  const next = Presets.duplicate(config, "glass", { accent: "#fff" }, merge)
  eq(next.theme, "preset-2")
  eq(next.themes["preset-2"].base, "glass")
  eq(next.themes["preset-2"].name, "preset-2")
  eq(next.themes["preset-2"].overrides.accent, "#fff")
  eq(config.theme, "glass")
})

test("duplicar no pisa un preset tras borrar uno intermedio", () => {
  const config = {
    theme: "neon",
    themes: { "preset-1": { base: "glass" }, "preset-2": { base: "neon" } }
  }
  const next = Presets.duplicate(config, "neon", {}, merge)
  eq(next.theme, "preset-3")
  eq(next.themes["preset-2"].base, "neon")
  eq(Object.keys(next.themes).length, 3)
})

test("borrar activo vuelve a glass", () => {
  const config = { theme: "preset-1", themes: { "preset-1": { base: "glass" } } }
  const next = Presets.remove(config, "preset-1", merge)
  eq(next.theme, "glass")
  eq(next.themes["preset-1"], undefined)
  eq(config.themes["preset-1"].base, "glass")
})

test("borrar un preset inactivo no cambia el tema", () => {
  const config = { theme: "neon", themes: { "preset-1": { base: "neon" } } }
  const next = Presets.remove(config, "preset-1", merge)
  eq(next.theme, "neon")
  eq(next.themes["preset-1"], undefined)
})

test("borrar un id inexistente devuelve null", () => {
  eq(Presets.remove(base(), "nope", merge), null)
})

test("Config.merge conserva features y quicklinks al aplicar", () => {
  const config = Config.merge(JSON.stringify({
    theme: "glass",
    features: { previews: false },
    quicklinks: { "@gh": "https://github.com" }
  }))
  const next = Presets.apply(config, "neon", Config.merge)
  eq(next.features.previews, false)
  eq(next.quicklinks["@gh"], "https://github.com")
  eq(next.theme, "neon")
})

test("Config.merge normaliza el id del preset y se conserva al duplicar", () => {
  const config = Config.merge(JSON.stringify({
    theme: "neon",
    themes: { "Oscuro": { base: "neon" } }
  }))
  eq(Object.keys(config.themes)[0], "oscuro")
  const next = Presets.duplicate(config, "neon", {}, Config.merge)
  eq(next.themes["preset-2"].base, "neon")
  eq(next.themes["oscuro"].base, "neon")
})

summary("presets.test.js")
