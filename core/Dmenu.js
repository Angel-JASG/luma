// Protocolo dmenu de Omarchy: opciones con icono y subtexto, selección simple
// o múltiple y reconciliación de `onChange`. Es lógica pura para poder probarla
// sin abrir el lanzador.
//
// Una opción llega como "<etiqueta>", "<icono>\t<etiqueta>" o
// "<icono>\t<etiqueta>\t<subtexto>". El icono nunca vuelve al llamador; el
// subtexto sí, como parte del valor estable.

function parts(option) {
  var list = String(option === undefined || option === null ? "" : option).split("\t")
  var icon = list.length > 1 ? list.shift() : ""
  var label = list.shift() || ""
  return {
    icon: icon,
    label: label,
    detail: list.join("\t"),
    value: value(option)
  }
}

// Valor que se devuelve al script: etiqueta, o etiqueta y subtexto.
function value(option) {
  var list = String(option === undefined || option === null ? "" : option).split("\t")
  if (list.length > 1) list.shift()
  return list.join("\t")
}

function filter(options, query) {
  var list = Array.isArray(options) ? options : []
  var text = String(query || "").trim().toLowerCase()
  var out = []

  for (var i = 0; i < list.length; i++) {
    var item = parts(list[i])
    if (text.length > 0
      && item.label.toLowerCase().indexOf(text) === -1
      && item.detail.toLowerCase().indexOf(text) === -1) continue
    item.index = i
    item.value = value(list[i])
    out.push(item)
  }

  return out
}

// Solo valores que existen en las opciones y que el llamador pidió. Con
// preserveOrder se respeta el orden pedido; sin él, el orden de las opciones.
function selected(options, values, preserveOrder) {
  var list = Array.isArray(options) ? options : []
  var wanted = Array.isArray(values) ? values : []
  var available = []
  var out = []

  for (var i = 0; i < list.length; i++) available.push(value(list[i]))

  var source = preserveOrder ? wanted : available
  for (var j = 0; j < source.length; j++) {
    var candidate = source[j]
    if (available.indexOf(candidate) === -1) continue
    if (wanted.indexOf(candidate) === -1) continue
    if (out.indexOf(candidate) !== -1) continue
    out.push(candidate)
  }

  return out
}

function toggle(values, candidate) {
  var list = Array.isArray(values) ? values.slice() : []
  var index = list.indexOf(candidate)
  if (index === -1) list.push(candidate)
  else list.splice(index, 1)
  return list
}

// Los archivos del protocolo los crea el llamador con mktemp. Solo se aceptan
// rutas absolutas: una ruta relativa o vacía dejaría el resultado en el
// directorio de trabajo del shell.
function filePath(candidate) {
  if (typeof candidate !== "string") return ""
  if (candidate.length === 0 || candidate.charAt(0) !== "/") return ""
  if (candidate.indexOf("\u0000") !== -1) return ""
  if (candidate.indexOf("\n") !== -1 || candidate.indexOf("\r") !== -1) return ""
  return candidate
}

// `onChange` es un argv, nunca una cadena de shell. Un elemento vacío o que no
// sea texto invalida la lista completa: es mejor no ejecutar nada.
function argv(candidate) {
  if (!Array.isArray(candidate)) return []
  if (candidate.length === 0 || candidate.length > 32) return []

  var out = []
  for (var i = 0; i < candidate.length; i++) {
    if (typeof candidate[i] !== "string") return []
    if (candidate[i].length === 0 || candidate[i].length > 4096) return []
    out.push(candidate[i])
  }
  return out
}

function selection(values) {
  return JSON.stringify(Array.isArray(values) ? values : [])
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    parts: parts,
    value: value,
    filter: filter,
    selected: selected,
    toggle: toggle,
    filePath: filePath,
    argv: argv,
    selection: selection
  }
}
