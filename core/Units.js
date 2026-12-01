// Unit conversion from text: "5 km to miles", "100 F to C", "2 kg a lb".
// Pure table + parser, no external service.

var UNITS = {
  // length, base metre
  m: { family: "length", factor: 1, aliases: ["m", "metro", "metros", "meter", "meters"] },
  km: { family: "length", factor: 1000, aliases: ["km", "kilometro", "kilometros", "kilometer", "kilometers"] },
  cm: { family: "length", factor: 0.01, aliases: ["cm", "centimetro", "centimetros"] },
  mm: { family: "length", factor: 0.001, aliases: ["mm", "milimetro", "milimetros"] },
  mi: { family: "length", factor: 1609.344, aliases: ["mi", "milla", "millas", "mile", "miles"] },
  ft: { family: "length", factor: 0.3048, aliases: ["ft", "pie", "pies", "foot", "feet"] },
  in: { family: "length", factor: 0.0254, aliases: ["in", "pulgada", "pulgadas", "inch"] },
  yd: { family: "length", factor: 0.9144, aliases: ["yd", "yarda", "yardas", "yard"] },

  // mass, base kilogram
  kg: { family: "mass", factor: 1, aliases: ["kg", "kilo", "kilos", "kilogramo", "kilogramos"] },
  g: { family: "mass", factor: 0.001, aliases: ["g", "gramo", "gramos", "gram"] },
  lb: { family: "mass", factor: 0.45359237, aliases: ["lb", "lbs", "libra", "libras", "pound", "pounds"] },
  oz: { family: "mass", factor: 0.028349523125, aliases: ["oz", "onza", "onzas", "ounce"] },

  // volume, base litre
  l: { family: "volume", factor: 1, aliases: ["l", "litro", "litros", "liter", "liters"] },
  ml: { family: "volume", factor: 0.001, aliases: ["ml", "mililitro", "mililitros"] },
  gal: { family: "volume", factor: 3.785411784, aliases: ["gal", "galon", "galones", "gallon", "gallons"] },

  // data, base byte
  b: { family: "data", factor: 1, aliases: ["b", "byte", "bytes"] },
  kb: { family: "data", factor: 1024, aliases: ["kb", "kib"] },
  mb: { family: "data", factor: 1024 * 1024, aliases: ["mb", "mib"] },
  gb: { family: "data", factor: 1024 * 1024 * 1024, aliases: ["gb", "gib"] },

  // speed, base m/s
  "km/h": { family: "speed", factor: 1 / 3.6, aliases: ["kmh", "kph", "km/h"] },
  mph: { family: "speed", factor: 0.44704, aliases: ["mph"] },
  "m/s": { family: "speed", factor: 1, aliases: ["m/s", "mps"] }
}

// Temperatures need offsets, not factors.
var TEMPERATURES = { c: "c", celsius: "c", f: "f", fahrenheit: "f", k: "k", kelvin: "k" }

var INDEX = {}
for (var key in UNITS) {
  var unit = UNITS[key]
  for (var i = 0; i < unit.aliases.length; i++) {
    if (!INDEX[unit.aliases[i]]) INDEX[unit.aliases[i]] = key
  }
}

function find(alias) {
  var value = String(alias || "").toLowerCase()
  return INDEX[value] || (UNITS[value] ? value : "")
}

function temperatureKey(alias) {
  var value = String(alias || "").toLowerCase()
  return TEMPERATURES[value] || ""
}

function toKelvin(value, scale) {
  if (scale === "c") return value + 273.15
  if (scale === "f") return (value - 32) * 5 / 9 + 273.15
  return value
}

function fromKelvin(value, scale) {
  if (scale === "c") return value - 273.15
  if (scale === "f") return (value - 273.15) * 9 / 5 + 32
  return value
}

function convert(amount, from, to) {
  var source = find(from)
  var target = find(to)

  if (source && target) {
    if (UNITS[source].family !== UNITS[target].family) return { ok: false, error: "familias distintas" }
    return { ok: true, value: Number(amount) * UNITS[source].factor / UNITS[target].factor }
  }

  var fromTemp = temperatureKey(from)
  var toTemp = temperatureKey(to)
  if (fromTemp && toTemp) {
    return { ok: true, value: fromKelvin(toKelvin(Number(amount), fromTemp), toTemp) }
  }

  return { ok: false, error: "unidad desconocida" }
}

// "5 km to miles" -> { amount, from, to }. Accepts a/to/en.
function parse(text) {
  var match = String(text || "").trim().match(
    /^(-?[0-9]+(?:[.,][0-9]+)?)\s*([A-Za-z°\/]+)\s+(?:a|al|to|en|in)\s+([A-Za-z°\/]+)$/i)
  if (!match) return null

  var from = match[2].toLowerCase().replace("°", "")
  var to = match[3].toLowerCase().replace("°", "")
  var amount = Number(String(match[1]).replace(",", "."))
  if (!isFinite(amount)) return null

  var result = convert(amount, from, to)
  if (!result.ok) return null

  return { kind: "units", amount: amount, from: from, to: to, value: result.value }
}

function format(value) {
  var number = Number(value)
  if (!isFinite(number)) return ""
  if (Number.isInteger(number)) return String(number)
  var text = number.toPrecision(6)
  return text.replace(/(\.\d*?)0+$/, "$1").replace(/\.$/, "")
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { parse: parse, convert: convert, format: format, UNITS: UNITS }
}
