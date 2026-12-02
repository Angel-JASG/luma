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

test("solo se aceptan las rutas privadas del protocolo", () => {
  const prefix = "/run/user/1000/luma-menu-"
  eq(Dmenu.filePath(prefix + "abc123/selection", prefix), prefix + "abc123/selection")
  eq(Dmenu.filePath(prefix + "abc123/done", prefix), prefix + "abc123/done")
  eq(Dmenu.filePath("/tmp/tmp.x/selection", prefix), "")
  eq(Dmenu.filePath(prefix + "abc123/../.bashrc", prefix), "")
  eq(Dmenu.filePath(prefix + "abc123/otro", prefix), "")
  eq(Dmenu.filePath("", prefix), "")
  eq(Dmenu.filePath(prefix + "abc123/selection", ""), "")
})

test("selection y done deben compartir el token", () => {
  const prefix = "/run/user/1000/luma-menu-"
  eq(Dmenu.token(prefix + "abc123/selection"), "abc123")
  eq(Dmenu.token(prefix + "abc123/done"), "abc123")
  eq(Dmenu.token(prefix + "otro/selection"), "otro")
  eq(Dmenu.token("/tmp/tmp.x/selection"), "")
  eq(Dmenu.token(""), "")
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
