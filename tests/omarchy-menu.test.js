#!/usr/bin/env node
// node tests/omarchy-menu.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const OmarchyMenu = loadLibrary("core/OmarchyMenu.js")

const JSONC = `{
  // comentario con // dentro de una url http://x
  "root": {"label": "Go"},
  "apps": {"icon":"A","label":"Apps","provider":"apps"},
  "system": {"icon":"S","label":"System"},
  "system.shutdown": {"icon":"T","label":"Shutdown","action":"omarchy system shutdown"},
  "system.lock": {"icon":"L","label":"Lock","action":"omarchy system lock"},
}`

test("quita comentarios y comas finales sin romper URLs", () => {
  const parsed = OmarchyMenu.parseDefinition(JSONC)
  eq(parsed.root.label, "Go")
  eq(JSON.stringify(parsed).indexOf("//") , -1)
  eq(Object.keys(parsed).length, 5)
})

test("las etiquetas salen de la traducción de Omarchy", () => {
  const parsed = OmarchyMenu.parseDefinition(JSONC)
  const es = { "system": { label: "Sistema" }, "system.shutdown": { label: "Apagar" } }
  const rows = OmarchyMenu.rowsFor(parsed, es, ["root"], "es", ["apps"])
  const system = rows.find((r) => r.id === "menu:system")
  eq(system.name, "Sistema")
  eq(system.hasChildren, true)
  const sub = OmarchyMenu.rowsFor(parsed, es, ["root", "system"], "es", ["apps"])
  eq(sub.find((r) => r.id === "menu:system.shutdown").name, "Apagar")
  eq(sub.find((r) => r.id === "menu:system.shutdown").action, "omarchy system shutdown")
})

test("sin traducción cae a la etiqueta del menú", () => {
  const parsed = OmarchyMenu.parseDefinition(JSONC)
  const rows = OmarchyMenu.rowsFor(parsed, {}, ["root", "system"], "en", ["apps"])
  eq(rows.find((r) => r.id === "menu:system.lock").name, "Lock")
})

test("apps se puede omitir", () => {
  const parsed = OmarchyMenu.parseDefinition(JSONC)
  const rows = OmarchyMenu.rowsFor(parsed, {}, ["root"], "es", ["apps"])
  eq(rows.some((r) => r.id === "menu:apps"), false)
  eq(rows.some((r) => r.id === "menu:system"), true)
})

test("json roto no revienta", () => {
  eq(JSON.stringify(OmarchyMenu.parseDefinition("{{{")), "{}")
})

test("buscar por etiqueta traducida", () => {
  const parsed = OmarchyMenu.parseDefinition(JSONC)
  const es = { "system": { label: "Sistema" }, "system.shutdown": { label: "Apagar" } }
  eq(OmarchyMenu.search(parsed, es, "apagar", "es", ["apps"])[0].name, "Sistema › Apagar")
  // La etiqueta base (en inglés) también encuentra la fila: eso es lo que hace
  // que "setup" siga funcionando con la interfaz en español.
  eq(OmarchyMenu.search(parsed, es, "shutdown", "es", ["apps"])[0].name.indexOf("Apagar") !== -1, true)
  eq(OmarchyMenu.search(parsed, {}, "shutdown", "en", ["apps"])[0].name, "System › Shutdown")
  eq(OmarchyMenu.search(parsed, es, "apa", "es", ["apps"]).length, 1)
})

test("los alias del menú también encuentran la fila", () => {
  const parsed = OmarchyMenu.parseDefinition('{"setup":{"icon":"S","label":"Setup","aliases":["settings"]},"setup.wifi":{"label":"Wi-Fi","action":"x"}}')
  const es = { "setup": { label: "Configurar" }, "setup.wifi": { label: "Wi-Fi" } }
  eq(OmarchyMenu.search(parsed, es, "setup", "es", ["apps"]).length, 1)
  eq(OmarchyMenu.search(parsed, es, "wifi", "es", ["apps"])[0].name, "Configurar › Wi-Fi")
})

test("buscar una sección devuelve el submenú", () => {
  const parsed = OmarchyMenu.parseDefinition(JSONC)
  const rows = OmarchyMenu.search(parsed, {}, "system", "en", ["apps"])
  eq(rows.length, 1)
  eq(rows[0].hasChildren, true)
})

test("el prefijo gana al texto contenido", () => {
  const parsed = OmarchyMenu.parseDefinition('{"a":{"label":"Activar captura de fallos","action":"x"},"b":{"label":"Capturar","action":"y"}}')
  eq(OmarchyMenu.search(parsed, {}, "captura", "es", [])[0].name, "Capturar")
})

test("una ruta no busca en el menú", () => {
  const parsed = OmarchyMenu.parseDefinition(JSONC)
  eq(OmarchyMenu.search(parsed, {}, "main.py", "es", []).length, 0)
})

test("los submenús profundos usan el último id del stack", () => {
  const def = {
    root: {},
    setup: { label: "Configurar" },
    "setup.default": { label: "Predeterminados" },
    "setup.default.terminal": { label: "Terminal", action: "omarchy terminal" },
    "setup.default.editor": { label: "Editor", action: "omarchy editor" }
  }
  const rows = OmarchyMenu.rowsFor(def, {}, ["root", "setup", "setup.default"], "es", [])
  eq(rows.map(row => row.id).sort(), ["menu:setup.default.editor", "menu:setup.default.terminal"])
  eq(OmarchyMenu.rowsFor(def, {}, ["root", "setup"], "es", [])[0].id, "menu:setup.default")
})

test("un grupo con un solo nieto sigue contando como padre", () => {
  const def = {
    root: {},
    alfa: { label: "Alfa" },
    "alfa.beta.gamma": { label: "Gamma", action: "true" }
  }
  const rows = OmarchyMenu.search(def, {}, "alfa", "es")
  eq(rows.length, 1)
  eq(rows[0].hasChildren, true)
})

test("una fila de proveedor sin acción no se muestra muerta", () => {
  const def = {
    root: {},
    apps: { label: "Apps", provider: "apps" },
    fonts: { label: "Fonts", provider: "fonts" },
    system: { label: "System" }
  }
  eq(OmarchyMenu.rowsFor(def, {}, ["root"], "es", []).map(row => row.id), ["menu:system"])
})

summary("omarchy-menu.test.js")