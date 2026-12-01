#!/usr/bin/env node
// node tests/system.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const System = loadLibrary("core/System.js")

test("encuentra por palabra en español y en inglés", () => {
  eq(System.toRows("tema", "es")[0].id, "system:theme")
  eq(System.toRows("theme", "en")[0].id, "system:theme")
  eq(System.toRows("apagar", "es")[0].id, "system:shutdown")
  eq(System.toRows("screenshot", "en")[0].id, "system:screenshot")
})

test("catálogo traducido", () => {
  eq(System.toRows("reiniciar", "es")[0].name, "Reiniciar")
  eq(System.toRows("reboot", "en")[0].name, "Reboot")
})

test("una ruta o un archivo nunca son acciones", () => {
  eq(System.search("main.py", "es").length, 0)
  eq(System.search("/tmp/x", "es").length, 0)
  eq(System.search("informe.pdf", "es").length, 0)
})

test("los comandos son argv de la lista blanca", () => {
  const rows = System.toRows("bloquear", "es")
  eq(Array.isArray(rows[0].command), true)
  eq(rows[0].command[0], "omarchy")
  for (let i = 0; i < System.ACTIONS.length; i++)
    eq(Array.isArray(System.ACTIONS[i].command), true)
})

test("consultas cortas no disparan nada", () => {
  eq(System.search("a", "es").length, 0)
})

summary("system.test.js")
