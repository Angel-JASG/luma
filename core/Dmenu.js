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

// Los archivos del protocolo los crea `luma select/input` en un directorio
// privado con un token aleatorio. Solo se acepta esa forma exacta:
// <prefijo><token>/selection y <prefijo><token>/done. Así un payload no puede
// pedir que se escriba en ~/.bashrc ni en un archivo cualquiera.
function filePath(candidate, prefix) {
  if (typeof candidate !== "string") return ""
  if (candidate.length === 0 || candidate.charAt(0) !== "/") return ""
  if (candidate.indexOf("\u0000") !== -1) return ""
  if (candidate.indexOf("\n") !== -1 || candidate.indexOf("\r") !== -1) return ""
  if (typeof prefix !== "string" || prefix.length === 0) return ""
  if (candidate.indexOf(prefix) !== 0) return ""

  var rest = candidate.slice(prefix.length)
  var parts = rest.split("/")
  if (parts.length !== 2) return ""
  if (!/^[A-Za-z0-9]+$/.test(parts[0])) return ""
  if (parts[1] !== "selection" && parts[1] !== "done") return ""

  return candidate
}

// `onChange` es un argv, nunca una cadena de shell. Un elemento vacío o que no
// sea texto invalida la lista completa: es mejor no ejecutar nada.
// Token aleatorio del directorio. selection y done tienen que compartirlo:
// dos rutas válidas de peticiones distintas no forman un request.
function token(candidate) {
  if (typeof candidate !== "string") return ""
  var marker = "/luma-menu-"
  var at = candidate.lastIndexOf(marker)
  if (at === -1) return ""
  var rest = candidate.slice(at + marker.length)
  var parts = rest.split("/")
  if (parts.length !== 2) return ""
  return /^[A-Za-z0-9]+$/.test(parts[0]) ? parts[0] : ""
}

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
    token: token,
    argv: argv,
    selection: selection
  }
}
