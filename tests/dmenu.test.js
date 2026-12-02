#!/usr/bin/env node
// node tests/dmenu.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Dmenu = loadLibrary("core/Dmenu.js")

test("una opción puede traer icono y subtexto", () => {
  const plain = Dmenu.parts("Firefox")
  eq(plain.icon, "")
  eq(plain.label, "Firefox")
  eq(plain.detail, "")
  eq(plain.value, "Firefox")

  const rich = Dmenu.parts("󰈹\tFirefox\tNavegador")
  eq(rich.icon, "󰈹")
  eq(rich.label, "Firefox")
  eq(rich.detail, "Navegador")
  eq(Dmenu.value("󰈹\tFirefox\tNavegador"), "Firefox\tNavegador")
})

test("el filtro busca en etiqueta y subtexto", () => {
  const options = ["Uno", "󰈹\tDos\tSegundo", "󰈹\tTres\tTercero"]
  eq(Dmenu.filter(options, "").map(item => item.label), ["Uno", "Dos", "Tres"])
  eq(Dmenu.filter(options, "seg").map(item => item.value), ["Dos\tSegundo"])
  eq(Dmenu.filter(options, "TER").map(item => item.label), ["Tres"])
  eq(Dmenu.filter(options, "nada"), [])
})

test("la selección descarta valores desconocidos y repetidos", () => {
  const options = ["a", "b", "c"]
  eq(Dmenu.selected(options, ["c", "x", "a", "c"], false), ["a", "c"])
  eq(Dmenu.selected(options, ["c", "a"], true), ["c", "a"])
  eq(Dmenu.selected(options, null, false), [])
})

test("alternar mantiene el orden de los valores elegidos", () => {
  eq(Dmenu.toggle(["a"], "b"), ["a", "b"])
  eq(Dmenu.toggle(["a", "b"], "a"), ["b"])
  eq(Dmenu.toggle(null, "a"), ["a"])
})

test("solo se aceptan rutas absolutas y sin control", () => {
  eq(Dmenu.filePath("/tmp/x"), "/tmp/x")
  eq(Dmenu.filePath(""), "")
  eq(Dmenu.filePath("tmp/x"), "")
  eq(Dmenu.filePath("/tmp/a\nb"), "")
  eq(Dmenu.filePath("/tmp/a\u0000b"), "")
  eq(Dmenu.filePath(5), "")
})

test("onChange es un argv de textos, no una cadena de shell", () => {
  eq(Dmenu.argv(["omarchy", "theme", "set"]), ["omarchy", "theme", "set"])
  eq(Dmenu.argv("omarchy theme set"), [])
  eq(Dmenu.argv(["omarchy", ""]), [])
  eq(Dmenu.argv(["omarchy", 5]), [])
  eq(Dmenu.argv([]), [])
})

test("la selección múltiple se devuelve como JSON", () => {
  eq(Dmenu.selection(["a", "b"]), '["a","b"]')
  eq(Dmenu.selection(null), "[]")
})

summary("dmenu.test.js")
