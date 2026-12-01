#!/usr/bin/env node
// node tests/menu.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Menu = loadLibrary("core/Menu.js")

test("raíz traducida", () => {
  const es = Menu.rowsFor([], "es")
  eq(es.length, 6)
  eq(es[0].name, "Aplicaciones")
  eq(Menu.rowsFor([], "en")[0].name, "Apps")
})

test("submenús con hijos y sin comandos propios", () => {
  const rows = Menu.rowsFor([], "es")
  const setup = rows.find((r) => r.id === "menu:setup")
  eq(setup.hasChildren, true)
  eq(setup.command, null)
  eq(setup.glyph.length > 0, true)
})

test("wifi está a dos niveles, con su comando", () => {
  const rows = Menu.rowsFor(["root", "setup"], "es")
  const wifi = rows.find((r) => r.id === "menu:wifi")
  eq(wifi.name, "Wi-Fi")
  eq(wifi.command.join(" "), "omarchy wifi menu")
})

test("acciones internas y enlaces", () => {
  const appearance = Menu.rowsFor(["root", "appearance"], "es")
  eq(appearance.find((r) => r.id === "menu:themes").action, "themes")
  const learn = Menu.rowsFor(["root", "learn"], "en")
  eq(learn[0].url.indexOf("omarchy.org") !== -1, true)
})

test("los comandos son argv, nunca cadenas de shell", () => {
  for (const id in Menu.NODES) {
    const node = Menu.NODES[id]
    if (!node.command) continue
    eq(Array.isArray(node.command), true)
  }
})

summary("menu.test.js")
