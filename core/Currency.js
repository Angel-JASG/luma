// Currency helpers: parse the Frankfurter (ECB) payload, convert, format and
// decide whether a cached rate is still fresh. Pure JS, tested in node.
//
// Rates are daily reference rates published by the European Central Bank; the
// payload carries the date they belong to, and that date is what the UI shows.
// Nothing here invents a rate.

var TTL_MS = 6 * 60 * 60 * 1000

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

  return { ok: true, base: payload.base.toUpperCase(), date: date, rates: rates }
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
  var decimals = value >= 1 ? 2 : value >= 0.01 ? 4 : 6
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
    convert: convert,
    formatAmount: formatAmount,
    isFresh: isFresh,
    wrap: wrap,
    unwrap: unwrap,
    TTL_MS: TTL_MS
  }
}
