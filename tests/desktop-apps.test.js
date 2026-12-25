#!/usr/bin/env node
// node tests/desktop-apps.test.js

const { test, eq, summary } = require("./harness")
const Apps = require("../host/DesktopApps")

const catalog = [
  { id: "firefox.desktop", name: "Firefox", exec: "firefox %u", icon: "firefox" },
  { id: "org.gnome.Files.desktop", name: "Archivos", exec: "nautilus %U", icon: "folder" },
  { id: "code.desktop", name: "Visual Studio Code", exec: "code %F", icon: "code" }
]

test("lista completa sin consulta", () => {
  eq(Apps.toRows(catalog, "").length, 3)
})

test("coincidencia por prefijo gana", () => {
  eq(Apps.toRows(catalog, "fire").map(r => r.id), ["firefox.desktop"])
})

test("coincidencia por id", () => {
  eq(Apps.toRows(catalog, "org.gnome").map(r => r.id), ["org.gnome.Files.desktop"])
})

test("sin coincidencias", () => {
  eq(Apps.toRows(catalog, "zzz"), [])
})

test("tope de resultados", () => {
  eq(Apps.toRows(catalog, "", 2).length, 2)
})

test("entradas inválidas se descartan", () => {
  eq(Apps.toRows([null, {}, { id: "a.desktop", name: "A" }], "a").length, 1)
})

test("limpia bidi y controles en nombre", () => {
  const rows = Apps.toRows([{ id: "x.desktop", name: "\u202Etxt.exe.txt" }], "txt", 5)
  eq(rows[0].name, "txt.exe.txt")
})

test("no expone Exec y respeta limite 0", () => {
  const rows = Apps.toRows(catalog, "", 0)
  eq(rows, [])
  eq(Apps.toRows(catalog, "")[0].exec, undefined)
})

summary("desktop apps")
