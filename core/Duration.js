// Duraciones en texto: "120s to min", "2 h a minutos", "1h30m to min".
// Devuelve una intención "units" para reutilizar el preview, el glifo, la
// copia al portapapeles y el interruptor de unidades ya existentes.
// Módulo puro ES5: lo carga tests/harness.js en un vm.

var UNITS = {
  s: { factor: 1, aliases: ["s", "sec", "secs", "seg", "segs", "segundo", "segundos",
    "second", "seconds"] },
  min: { factor: 60, aliases: ["m", "min", "mins", "minuto", "minutos", "minute", "minutes"] },
  h: { factor: 3600, aliases: ["h", "hr", "hrs", "hora", "horas", "hour", "hours"] },
  d: { factor: 86400, aliases: ["d", "dia", "dias", "día", "días", "day", "days"] }
}

var INDEX = {}
for (var key in UNITS) {
  var aliases = UNITS[key].aliases
  for (var i = 0; i < aliases.length; i++) INDEX[aliases[i]] = key
}

function find(alias) {
  var value = String(alias || "").toLowerCase()
  // INDEX es un objeto normal: sin hasOwnProperty, "constructor" o
  // "toString" devuelven un método heredado y rompen la conversión.
  return Object.prototype.hasOwnProperty.call(INDEX, value) ? INDEX[value] : ""
}

function amount(text) {
  var value = Number(String(text).replace(",", "."))
  return isFinite(value) ? value : null
}

// "1h30m" -> total en segundos. null si sobra cualquier carácter.
function compoundSeconds(text) {
  var tokens = String(text).match(/[0-9]+(?:[.,][0-9]+)?\s*[A-Za-zÁÉÍÓÚáéíóú]+/g)
  if (!tokens) return null
  var compact = String(text).replace(/\s+/g, "")
  var joined = tokens.join("").replace(/\s+/g, "")
  if (joined !== compact) return null

  var total = 0
  for (var i = 0; i < tokens.length; i++) {
    var part = tokens[i].match(/^([0-9]+(?:[.,][0-9]+)?)\s*([A-Za-zÁÉÍÓÚáéíóú]+)$/)
    if (!part) return null
    var unit = find(part[2])
    var value = amount(part[1])
    if (!unit || value === null) return null
    total += value * UNITS[unit].factor
  }
  return total
}

function parse(text) {
  var source = String(text || "").trim()
  // El texto viene del campo de búsqueda, sin límite de longitud. Cortar aquí
  // evita que un pegado enorme haga trabajar al tokenizer de compuestos.
  if (source.length > 256) return null
  // Preposición con espacios a cada lado: "120s to min", "2h a minutos".
  var parts = source.split(/\s+(?:a|al|to|en|in)\s+/i)
  if (parts.length !== 2) return null

  var left = parts[0].trim()
  var right = parts[1].trim()
  if (!/^[A-Za-zÁÉÍÓÚáéíóú]+$/.test(right)) return null
  var to = find(right)
  if (!to) return null

  var simple = left.match(/^(-?[0-9]+(?:[.,][0-9]+)?)\s*([A-Za-zÁÉÍÓÚáéíóú]+)$/)
  if (simple) {
    var from = find(simple[2])
    var value = amount(simple[1])
    if (!from || value === null) return null
    return { kind: "units", amount: value, from: simple[2].toLowerCase(),
      to: right.toLowerCase(), value: value * UNITS[from].factor / UNITS[to].factor }
  }

  var seconds = compoundSeconds(left)
  if (seconds === null) return null
  return { kind: "units", amount: seconds, from: "s", to: right.toLowerCase(),
    value: seconds / UNITS[to].factor }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { parse: parse, UNITS: UNITS }
}
