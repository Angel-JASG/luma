// Currency helpers: parse the Frankfurter (ECB) payload, convert, format and
// decide whether a cached rate is still fresh. Pure JS, tested in node.
//
// Rates are daily reference rates published by the European Central Bank; the
// payload carries the date they belong to, and that date is what the UI shows.
// Nothing here invents a rate.

var TTL_MS = 6 * 60 * 60 * 1000

// Monedas que publica el BCE. ARS, COP, CLP, PEN y compañía no están: para
// esas canastas se usa open.er-api y la UI lo dice.
var ECB = [
  "AUD", "BGN", "BRL", "CAD", "CHF", "CNY", "CZK", "DKK", "EUR", "GBP",
  "HKD", "HUF", "IDR", "ILS", "INR", "ISK", "JPY", "KRW", "MXN", "MYR",
  "NOK", "NZD", "PHP", "PLN", "RON", "SEK", "SGD", "THB", "TRY", "USD", "ZAR"
]

var MONTHS = {
  Jan: "01", Feb: "02", Mar: "03", Apr: "04", May: "05", Jun: "06",
  Jul: "07", Aug: "08", Sep: "09", Oct: "10", Nov: "11", Dec: "12"
}

function isEcb(code) {
  return ECB.indexOf(String(code || "").toUpperCase()) !== -1
}

function providerFor(codes) {
  var list = Array.isArray(codes) ? codes : []
  for (var i = 0; i < list.length; i++) {
    if (!isEcb(list[i])) return "erapi"
  }
  return "frankfurter"
}

function sourceName(provider) {
  return provider === "erapi" ? "open.er-api" : "BCE"
}

function urlFor(provider, base, codes) {
  var target = String(base || "").toUpperCase()
  if (provider === "erapi") {
    return "https://open.er-api.com/v6/latest/" + encodeURIComponent(target)
  }
  var symbols = []
  var list = Array.isArray(codes) ? codes : []
  for (var i = 0; i < list.length; i++) {
    var code = String(list[i] || "").toUpperCase()
    if (code.length === 3 && code !== target && symbols.indexOf(code) === -1) symbols.push(code)
  }
  return "https://api.frankfurter.dev/v1/latest?base=" + encodeURIComponent(target)
    + (symbols.length > 0 ? "&symbols=" + encodeURIComponent(symbols.join(",")) : "")
}

function parseErApi(raw) {
  var payload
  try {
    payload = JSON.parse(String(raw || ""))
  } catch (error) {
    return { ok: false, error: "json" }
  }
  if (!payload || typeof payload !== "object") return { ok: false, error: "vacio" }
  if (typeof payload.base_code !== "string" || !payload.rates || typeof payload.rates !== "object")
    return { ok: false, error: "forma" }

  var date = ""
  var stamp = String(payload.time_last_update_utc || "")
  var match = stamp.match(/^[A-Za-z]{3},\s+(\d{1,2})\s+([A-Za-z]{3})\s+(\d{4})/)
  if (match) date = match[3] + "-" + (MONTHS[match[2]] || "01") + "-"
    + (match[1].length < 2 ? "0" + match[1] : match[1])

  var rates = {}
  for (var code in payload.rates) {
    var value = Number(payload.rates[code])
    if (isFinite(value) && value > 0) rates[code.toUpperCase()] = value
  }

  return {
    ok: true,
    base: payload.base_code.toUpperCase(),
    date: date,
    rates: rates,
    source: "open.er-api"
  }
}

function parseAny(raw) {
  var text = String(raw || "").trim()
  if (text.length === 0) return { ok: false, error: "vacio" }
  var erapi = parseErApi(text)
  if (erapi.ok) return erapi
  return parsePayload(text)
}

function hasRates(parsed, codes) {
  if (!parsed || !parsed.ok) return false
  var list = Array.isArray(codes) ? codes : []
  var base = String(parsed.base || "").toUpperCase()
  for (var i = 0; i < list.length; i++) {
    var code = String(list[i] || "").toUpperCase()
    if (code === base) continue
    var value = Number(parsed.rates[code])
    if (!isFinite(value) || value <= 0) return false
  }
  return true
}

function parsePayload(raw) {
  var payload
  try {
    payload = JSON.parse(String(raw || ""))
  } catch (error) {
    return { ok: false, error: "json" }
  }

  if (!payload || typeof payload !== "object") return { ok: false, error: "vacio" }
  if (typeof payload.base !== "string" || !payload.rates || typeof payload.rates !== "object")
    return { ok: false, error: "forma" }

  var date = typeof payload.date === "string" ? payload.date : ""
  var rates = {}
  for (var code in payload.rates) {
    var value = Number(payload.rates[code])
    if (isFinite(value) && value > 0) rates[code] = value
  }

  return { ok: true, base: payload.base.toUpperCase(), date: date, rates: rates, source: "frankfurter" }
}

function convert(amount, rate) {
  var value = Number(amount) * Number(rate)
  return isFinite(value) && value >= 0 ? value : NaN
}

// Two decimals for everyday amounts, more when the number is small: 0.0508 USD
// is useful, 0.05 is not.
function formatAmount(number) {
  var value = Number(number)
  if (!isFinite(value)) return ""
  var magnitude = Math.abs(value)
  var decimals = magnitude >= 1 ? 2 : magnitude >= 0.01 ? 4 : 6
  var text = value.toFixed(decimals)
  if (text.indexOf(".") !== -1) text = text.replace(/0+$/, "").replace(/\.$/, "")
  return text
}

function isFresh(savedAt, now, ttl) {
  var saved = Number(savedAt)
  var current = Number(now)
  var window = Number(ttl === undefined ? TTL_MS : ttl)
  if (!isFinite(saved) || !isFinite(current) || saved <= 0) return false
  if (current < saved) return false
  return current - saved <= window
}

// Wrapper stored on disk so a cached rate keeps its fetch time.
function wrap(payloadText, savedAt) {
  return JSON.stringify({ savedAt: Number(savedAt) || 0, payload: String(payloadText || "") })
}

function unwrap(raw) {
  var wrapper
  try {
    wrapper = JSON.parse(String(raw || ""))
  } catch (error) {
    return { payload: "", savedAt: 0 }
  }
  if (!wrapper || typeof wrapper !== "object") return { payload: "", savedAt: 0 }
  return {
    payload: typeof wrapper.payload === "string" ? wrapper.payload : "",
    savedAt: Number(wrapper.savedAt) || 0
  }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    parsePayload: parsePayload,
    parseErApi: parseErApi,
    parseAny: parseAny,
    hasRates: hasRates,
    providerFor: providerFor,
    urlFor: urlFor,
    sourceName: sourceName,
    isEcb: isEcb,
    convert: convert,
    formatAmount: formatAmount,
    isFresh: isFresh,
    wrap: wrap,
    unwrap: unwrap,
    ECB: ECB,
    TTL_MS: TTL_MS
  }
}
