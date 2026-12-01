#!/usr/bin/env node
// node tests/files.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Files = loadLibrary("core/Files.js")

test("el patrón va escapado y con límites", () => {
  const argv = Files.buildArgv("a(b).txt", "/home/x")
  eq(argv.indexOf("--fixed-strings") !== -1, true)
  const at = argv.indexOf("--")
  eq(argv[at + 1], "a(b).txt")
  eq(argv[argv.length - 1], "/home/x")
  eq(argv.includes("--max-results"), true)
})

test("un patrón que empieza por guion no es una opción de fd", () => {
  const argv = Files.buildArgv("--exec=rm", "/home/x")
  const at = argv.indexOf("--")
  eq(at > argv.indexOf("--fixed-strings"), true)
  eq(argv[at + 1], "--exec=rm")
})

test("exclusiones de ruido", () => {
  const argv = Files.buildArgv("main", "/home/x")
  eq(argv.includes("node_modules"), true)
  eq(argv.includes(".git"), true)
})

test("parseo de rutas relative al home", () => {
  const rows = Files.parseOutput("/home/x/proyecto/main.py\n/home/x/notas.md\n", "/home/x")
  eq(rows.length, 2)
  eq(rows[0].relative, "proyecto/main.py")
  eq(rows[0].name, "main.py")
  eq(rows[0].dir, "proyecto")
  eq(rows[0].ext, "py")
})

test("el nombre pesa más que la ruta y el orden es estable", () => {
  const items = Files.parseOutput(
    "/h/src/main.py\n/h/docs/main-notes.md\n/h/main.rs\n/h/otro/main.txt\n", "/h")
  const ranked = Files.rank(items, "main", 3)
  eq(ranked.length, 3)
  eq(ranked[0].name, "main.rs")
})

test("todos los términos deben aparecer", () => {
  const items = Files.parseOutput("/h/conf/hypr/land.lua\n/h/conf/otro.lua\n", "/h")
  eq(Files.rank(items, "conf hypr", 5).length, 1)
})

test("acentos y mayúsculas no rompen la búsqueda", () => {
  const items = Files.parseOutput("/h/Documentos/Configuración.md\n", "/h")
  eq(Files.rank(items, "configuracion", 5).length, 1)
  eq(Files.rank(items, "CONFIGURACIÓN", 5).length, 1)
})

test("toRows produce filas planas con path", () => {
  const rows = Files.toRows(Files.parseOutput("/h/a/b.png\n", "/h"))
  eq(rows[0].kind, "file")
  eq(rows[0].path, "/h/a/b.png")
  eq(rows[0].subtext, "a")
})

summary("files.test.js")
