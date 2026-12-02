#!/usr/bin/env node
// node tests/settings.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Settings = loadLibrary("core/Settings.js")
const Config = loadLibrary("core/Config.js")

const strings = { t: function(key) { return key === "settings.on" ? "Sí" : "No" } }

test("un feature se muestra como on/off", () => {
  const spec = { field: "features.previews" }
  const config = { features: { previews: true } }
  eq(Settings.settingValue(spec, config, strings, function(c, key) { return c.features[key] }), "on")
  eq(Settings.settingValue(spec, config, strings, function() { return false }), "off")
})

test("booleanos y textos usan el catálogo", () => {
  eq(Settings.settingValue({ field: "blur" }, { blur: true }, strings, function() {}), "Sí")
  eq(Settings.settingValue({ field: "blur" }, { blur: false }, strings, function() {}), "No")
  eq(Settings.settingValue({ field: "size" }, { size: 12 }, strings, function() {}), "12")
})

test("sin spec devuelve vacío", () => {
  eq(Settings.settingValue(null, {}, strings, function() {}), "")
})

test("las tarjetas suman built-ins y presets", () => {
  eq(Settings.themeCardIds(["glass", "linear"], ["preset-1"]).length, 3)
  eq(Settings.themeCardIds(null, null).length, 0)
})

test("un preset con id de built-in no duplica la tarjeta", () => {
  eq(Settings.themeCardIds(["glass", "linear"], ["glass", "preset-1"]).length, 3)
})

test("toggleFeature cambia solo el feature pedido", () => {
  const config = Config.merge(JSON.stringify({ features: { previews: true, system: false } }))
  const next = Settings.toggleFeature(config, "previews", Config.merge, Config.enabled)
  eq(next.features.previews, false)
  eq(next.features.system, false)
  eq(config.features.previews, true)
  const back = Settings.toggleFeature(next, "previews", Config.merge, Config.enabled)
  eq(back.features.previews, true)
})

summary("settings.test.js")
