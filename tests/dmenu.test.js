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

const STR = {
  "dmenu.apply": "Aplicar",
  "dmenu.selectedCount": "%1 elegidos",
  "dmenu.selectPrompt": "Elige",
  "dmenu.inputPrompt": "Escribe"
}
const strings = { t: function(key) { return STR[key] || key } }

test("request valida rutas, token, modo y selección", () => {
  const prefix = "/run/user/1000/luma-menu-"
  const payload = {
    mode: "select",
    prompt: "Elige uno",
    options: ["a", "b"],
    selected: ["b", "x"],
    multiple: true,
    onChange: ["echo", "ok"],
    selectionFile: prefix + "abc123/selection",
    doneFile: prefix + "abc123/done"
  }
  const req = Dmenu.request(payload, [prefix], strings)
  eq(req.mode, "select")
  eq(req.prompt, "Elige uno")
  eq(req.multiple, true)
  eq(req.options.length, 2)
  eq(req.selected, ["b"])
  eq(req.saved, ["b"])
  eq(req.onChange[0], "echo")
  eq(req.selectionPath, prefix + "abc123/selection")
  eq(req.donePath, prefix + "abc123/done")
})

test("request rechaza token distinto o ruta inválida", () => {
  const prefix = "/run/user/1000/luma-menu-"
  const bad = {
    selectionFile: prefix + "abc123/selection",
    doneFile: prefix + "otro/done"
  }
  eq(Dmenu.request(bad, [prefix], strings), null)
  eq(Dmenu.request({ selectionFile: prefix + "abc123/selection" }, [prefix], strings), null)
  eq(Dmenu.request({ selectionFile: "/tmp/x/selection", doneFile: "/tmp/x/done" }, [prefix], strings), null)
})

test("request usa el prompt de entrada y fuerza select para multiple", () => {
  const prefix = "/run/user/1000/luma-menu-"
  const payload = {
    mode: "input",
    multiple: true,
    selectionFile: prefix + "abc123/selection",
    doneFile: prefix + "abc123/done"
  }
  const req = Dmenu.request(payload, [prefix], strings)
  eq(req.mode, "input")
  eq(req.multiple, false)
  eq(req.prompt, "Escribe")
})

test("rows añade aplicar y marca los elegidos", () => {
  const rows = Dmenu.rows(["a", "󰈹\tb\tSegundo"], "b", ["b\tSegundo"], true, strings)
  eq(rows[0].apply, true)
  eq(rows[0].name, "Aplicar")
  eq(rows[0].subtext, "1 elegidos")
  eq(rows.length, 2)
  eq(rows[1].name, "b")
  eq(rows[1].checked, true)
  eq(rows[1].glyph, "󰄬")
})

test("rows sin multiple conserva el icono de la opción", () => {
  const rows = Dmenu.rows(["󰈹\tFirefox\tNavegador"], "", [], false, strings)
  eq(rows[0].icon, "")
  eq(rows[0].glyph, "󰈹")
  eq(rows[0].subtext, "Navegador")
})

summary("dmenu.test.js")
