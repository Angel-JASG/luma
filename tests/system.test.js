#!/usr/bin/env node
// node tests/system.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const System = loadLibrary("core/System.js")

test("acciones directas traducidas", () => {
  eq(System.toRows("bloquear", "es")[0].name, "Bloquear la pantalla")
  eq(System.toRows("reboot", "en")[0].name, "Reboot")
  eq(System.toRows("apagar", "es")[0].command.join(" "), "omarchy system shutdown")
})

test("nada llama al menú de Omarchy", () => {
  const all = System.DIRECT.concat(System.TERMINAL)
  for (let i = 0; i < all.length; i++) {
    eq(all[i].command.indexOf("omarchy-menu"), -1)
  }
})

test("lo interactivo se abre en terminal", () => {
  const rows = System.toRows("actualizar", "es")
  eq(rows[0].command[0], "omarchy-launch-terminal")
  eq(rows[0].command[1], "omarchy")
})

test("temas instalados generan filas propias", () => {
  const context = { themes: ["catppuccin", "nord"], currentTheme: "nord" }
  const rows = System.toRows("tema", "es", context)
  eq(rows.length, 2)
  eq(rows[0].command.join(" "), "omarchy theme set catppuccin")
  eq(rows[1].subtext, "actual")

  const narrowed = System.toRows("tema cat", "es", context)
  eq(narrowed.length, 1)
  eq(narrowed[0].name, "Aplicar tema catppuccin")
})

test("ajustes de Luma es una acción aparte", () => {
  const rows = System.toRows("ajustes", "es", { themes: [] })
  eq(rows[0].id, "system:luma-settings")
  eq(rows[0].settings, true)
})

test("una ruta o un archivo nunca son acciones", () => {
  eq(System.toRows("main.py", "es", {}).length, 0)
  eq(System.toRows("/tmp/x", "es", {}).length, 0)
})

summary("system.test.js")
