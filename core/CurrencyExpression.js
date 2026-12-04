// Expresiones de divisas: "10 USD + 20 EUR + 10 ARS to MXN". Puro y síncrono;
// el router valida los códigos contra su lista y aquí sólo se analiza la forma.
//
// Reglas deliberadas: máximo 6 términos, sin paréntesis ni anidación, sólo + y
// - entre términos y un único destino al final. Si el texto no cumple, el
// llamador debe caer a apps o calc, nunca inventar una conversión.

var MAX_TERMS = 6
var ALIASES = { ARG: "ARS" }
var DESTINATION = /\s*(?:->|→|al|a|to|en|in|hacia|into)\s*([A-Za-z]{3})\s*$/

function normalizeCode(raw) {
  var code = String(raw === undefined || raw === null ? "" : raw).trim().toUpperCase()
  if (Object.prototype.hasOwnProperty.call(ALIASES, code)) return ALIASES[code]
  return code
}

function normalizeAmount(raw) {
  var value = String(raw || "").replace(",", ".")
  var number = Number(value)
  return isFinite(number) && number >= 0 ? number : NaN
}

function parse(text) {
  var source = String(text === undefined || text === null ? "" : text).trim()
  if (source.length === 0) return { ok: false, error: "vacio" }

  var destination = source.match(DESTINATION)
  if (!destination) return { ok: false, error: "destino" }
  var to = normalizeCode(destination[1])
  if (to.length !== 3) return { ok: false, error: "destino" }

  var head = source.slice(0, destination.index).trim()
  if (head.length === 0) return { ok: false, error: "terminos" }

  var terms = []
  var rest = head
  while (rest.length > 0) {
    var match = rest.match(/^\s*([+-])?\s*([0-9]+(?:[.,][0-9]+)?)\s*([A-Za-z]{3})/)
    if (!match) return { ok: false, error: "termino" }
    if (terms.length > 0 && match[1] === undefined) return { ok: false, error: "operador" }
    if (terms.length >= MAX_TERMS) return { ok: false, error: "limite" }

    var amount = normalizeAmount(match[2])
    if (!isFinite(amount)) return { ok: false, error: "cantidad" }
    terms.push({
      amount: amount,
      code: normalizeCode(match[3]),
      sign: match[1] === "-" ? -1 : 1
    })

    rest = rest.slice(match[0].length)
  }

  if (terms.length === 0) return { ok: false, error: "terminos" }
  if (terms.length > MAX_TERMS) return { ok: false, error: "limite" }

  return { ok: true, terms: terms, to: to, text: source }
}

function codes(terms, to) {
  var seen = {}
  var out = []
  var list = Array.isArray(terms) ? terms : []
  for (var i = 0; i < list.length; i++) {
    var code = list[i] && list[i].code ? normalizeCode(list[i].code) : ""
    if (code.length === 0 || seen[code]) continue
    seen[code] = true
    out.push(code)
  }
  var target = normalizeCode(to)
  if (target.length > 0 && !seen[target]) out.push(target)
  out.sort()
  return out
}

// `rates` son unidades de cada código por 1 unidad del destino; el proveedor se
// consulta con base = destino. Un código ausente no se inventa.
function convert(terms, rates, to) {
  var list = Array.isArray(terms) ? terms : []
  var table = rates && typeof rates === "object" ? rates : {}
  var target = normalizeCode(to)
  if (target.length === 0 && list.length > 0) target = normalizeCode(list[0] && list[0].code)

  var lines = []
  var total = 0
  for (var i = 0; i < list.length; i++) {
    var term = list[i] || {}
    var code = normalizeCode(term.code)
    var amount = Number(term.amount)
    if (!isFinite(amount)) return { ok: false, error: "cantidad", code: code }
    // `table[code]` son unidades de `code` por 1 unidad del destino (MXN),
    // así que para ir de `code` a MXN se divide, no se multiplica.
    var rate = code === target ? 1 : Number(table[code])
    if (!isFinite(rate) || rate <= 0) return { ok: false, error: "rate", code: code }

    var value = amount / rate
    total += (Number(term.sign) < 0 ? -1 : 1) * value
    lines.push({
      amount: amount,
      code: code,
      sign: Number(term.sign) < 0 ? -1 : 1,
      value: value
    })
  }

  return { ok: true, total: total, lines: lines, to: target }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    parse: parse,
    normalizeCode: normalizeCode,
    codes: codes,
    convert: convert,
    MAX_TERMS: MAX_TERMS
  }
}
