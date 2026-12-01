#!/usr/bin/env node
// node tests/locale.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Locale = loadLibrary("core/Locale.js")

test("normaliza códigos de locale", () => {
  eq(Locale.normalize("es_MX.UTF-8"), "es-MX")
  eq(Locale.normalize("es_MX"), "es-MX")
  eq(Locale.normalize("ES-mx"), "es-MX")
  eq(Locale.normalize("en_US.utf8@euro"), "en-US")
  eq(Locale.normalize("es"), "es")
  eq(Locale.normalize(""), "")
  eq(Locale.normalize("C.UTF-8"), "")
})

test("Omarchy manda cuando eligió idioma", () => {
  eq(Locale.pickLanguage("es-MX", "en_US.UTF-8"), "es-MX")
  eq(Locale.pickLanguage("de", "es_MX.UTF-8"), "de")
})

test("sin idioma de Omarchy, cae al locale del sistema", () => {
  eq(Locale.pickLanguage("", "es_MX.UTF-8"), "es-MX")
  eq(Locale.pickLanguage("", "es_MX.UTF-8", "en_US.UTF-8"), "en-US")
  eq(Locale.pickLanguage("", "es_MX.UTF-8", "", "es_AR.UTF-8"), "es-AR")
})

test("sin nada, inglés", () => {
  eq(Locale.pickLanguage("", "", "", ""), "en")
  eq(Locale.pickLanguage(undefined), "en")
})

test("orden de catálogos", () => {
  eq(Locale.catalogCodes("es-MX"), ["en", "es", "es-MX"])
  eq(Locale.catalogCodes("es"), ["en", "es"])
  eq(Locale.catalogCodes("en"), ["en"])
  eq(Locale.catalogCodes(""), ["en"])
})


test("la traducción más específica gana", () => {
  const en = { "greeting.night": "Good night, %1", "only.en": "English only" }
  const es = { "greeting.night": "Buenas noches, %1" }
  const mx = { "greeting.night": "Buenas noches, %1" }
  eq(Locale.translate([mx, es, en], "greeting.night"), "Buenas noches, %1")
  eq(Locale.translate([mx, es, en], "only.en"), "English only")
  eq(Locale.translate([mx, es, en], "missing.key", "fallback"), "fallback")
})

test("las entradas plurales usan su forma 'other'", () => {
  eq(Locale.translate([{ "results.count": { one: "%1 resultado", other: "%1 resultados" } }], "results.count"), "%1 resultados")
})

summary("locale.test.js")
