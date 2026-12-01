#!/usr/bin/env node
// node tests/apps.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Apps = loadLibrary("core/Apps.js")

function fakeLibrary() {
  return {
    entryName: (entry) => String(entry.name || entry.id),
    entrySubtext: (entry) => String(entry.genericName || ""),
    iconSource: (icon) => "file:///icons/" + String(icon || "fallback") + ".svg"
  }
}

test("mapea filas de la app library al shape plano", () => {
  const lib = fakeLibrary()
  const rows = Apps.toRows(
    [{ entry: { id: "firefox.desktop", name: "Firefox", genericName: "Web Browser", icon: "firefox" } }],
    lib.entryName, lib.entrySubtext, lib.iconSource)
  eq(rows, [{
    kind: "app",
    id: "firefox.desktop",
    name: "Firefox",
    subtext: "Web Browser",
    icon: "file:///icons/firefox.svg"
  }])
})

test("descarta filas sin entrada o sin id", () => {
  const lib = fakeLibrary()
  const rows = Apps.toRows(
    [{ entry: null }, { entry: { name: "sin id" } }, { entry: { id: "ok.desktop", name: "Ok" } }],
    lib.entryName, lib.entrySubtext, lib.iconSource)
  eq(rows.length, 1)
  eq(rows[0].id, "ok.desktop")
})

test("tolera entradas que no son array", () => {
  const lib = fakeLibrary()
  eq(Apps.toRows(null, lib.entryName, lib.entrySubtext, lib.iconSource), [])
  eq(Apps.toRows(undefined, lib.entryName, lib.entrySubtext, lib.iconSource), [])
})

test("índice de selección siempre dentro del rango", () => {
  eq(Apps.clampIndex(-4, 3), 0)
  eq(Apps.clampIndex(0, 3), 0)
  eq(Apps.clampIndex(2, 3), 2)
  eq(Apps.clampIndex(9, 3), 2)
  eq(Apps.clampIndex(4, 0), 0)
})

summary("apps.test.js")
