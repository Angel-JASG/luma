// Intent classification. Pure and synchronous: the UI never blocks, and every
// provider gets a normalised object instead of guessing from raw text.
//
// Priority is strict and tested: an explicit prefix wins, then currency, then
// pure arithmetic, then a web query, and only then application/file search.
// A path or a sentence can never fall into an action that executes something.

var WEB_PROVIDERS = {
  "!b": { id: "brave", name: "Brave Search", url: "https://search.brave.com/search?q=%1" },
  "!g": { id: "google", name: "Google", url: "https://www.google.com/search?q=%1" },
  "!bi": { id: "bing", name: "Bing", url: "https://www.bing.com/search?q=%1" },
  "!ddg": { id: "duckduckgo", name: "DuckDuckGo", url: "https://duckduckgo.com/?q=%1" },
  "!n": { id: "private", name: "DuckDuckGo (privado)", url: "https://duckduckgo.com/?q=%1", private: true }
}

var AGENT_ALIASES = {
  "%o": "opencode",
  "%c": "claude",
  "%x": "codex",
  "%p": "pi",
  "%ai": "default"
}

// Currencies Luma will accept without claiming to know every code in ISO 4217.
// Anything else stays a plain search, which is the safe default.
var CURRENCIES = [
  "MXN", "USD", "EUR", "GBP", "JPY", "CAD", "AUD", "CHF", "CNY", "BRL", "ARS",
  "CLP", "COP", "PEN", "UYU", "DOP", "GTQ", "HNL", "NIO", "CRC", "PAB", "BOB",
  "PYG", "VES", "SEK", "NOK", "DKK", "PLN", "CZK", "HUF", "RON", "BGN", "TRY",
  "RUB", "UAH", "ILS", "INR", "KRW", "SGD", "HKD", "TWD", "THB", "IDR", "MYR",
  "PHP", "VND", "NZD", "ZAR", "AED", "SAR", "QAR", "EGP", "NGN", "KES", "MAD"
]

var CURRENCY_SET = {}
for (var c = 0; c < CURRENCIES.length; c++) CURRENCY_SET[CURRENCIES[c]] = true

var CUR_PREPOSITIONS = "(?:a|al|to|en|in|hacia|into)"

function normalizeAmount(raw) {
  var value = String(raw || "").replace(",", ".")
  var number = Number(value)
  return isFinite(number) && number >= 0 ? number : NaN
}

function currencyIntent(text) {
  var match = String(text).trim().match(
    new RegExp("^([0-9]+(?:[.,][0-9]+)?)\\s*([A-Za-z]{3})\\s*" + CUR_PREPOSITIONS + "\\s*([A-Za-z]{3})$", "i"))
  if (!match) return null

  var from = match[2].toUpperCase()
  var to = match[3].toUpperCase()
  if (!CURRENCY_SET[from] || !CURRENCY_SET[to]) return null
  if (from === to) return null

  var amount = normalizeAmount(match[1])
  if (!isFinite(amount)) return null

  return { kind: "currency", amount: amount, from: from, to: to }
}

function webIntent(text) {
  var match = String(text).trim().match(/^(![A-Za-z]{1,3})\s+(.+)$/)
  if (!match) return null
  var provider = WEB_PROVIDERS[match[1].toLowerCase()]
  if (!provider) return null
  var query = match[2].trim()
  if (query.length === 0) return null

  return {
    kind: "web",
    provider: provider.id,
    providerName: provider.name,
    url: provider.url.replace("%1", encodeURIComponent(query)),
    query: query,
    private: provider.private === true
  }
}

function agentIntent(text) {
  var match = String(text).trim().match(/^(%[A-Za-z]{1,2})\s+([\s\S]+)$/)
  if (!match) return null
  var agent = AGENT_ALIASES[match[1].toLowerCase()]
  if (!agent) return null
  var prompt = match[2].trim()
  if (prompt.length === 0) return null
  return { kind: "ai", agent: agent, prompt: prompt }
}

// `calc` is passed in so this module stays free of the evaluator's imports and
// the router can be tested on its own.
function shellIntent(text) {
  var match = String(text).trim().match(/^>\s*(.+)$/)
  if (!match) return null
  var command = match[1].trim()
  if (command.length === 0) return null
  return { kind: "shell", command: command }
}

function quicklinkIntent(text, links) {
  var match = String(text).trim().match(/^@([A-Za-z0-9._-]+)(?:\s+(.+))?$/)
  if (!match) return null
  var alias = "@" + match[1].toLowerCase()
  if (!links || typeof links[alias] !== "string" || links[alias].length === 0) return null
  return { kind: "quicklink", alias: alias, url: links[alias], rest: match[2] ? String(match[2]).trim() : "" }
}

function qrIntent(text) {
  var match = String(text).trim().match(/^qr\s+(.+)$/i)
  if (!match) return null
  return { kind: "qr", payload: match[1].trim() }
}

function screenshotIntent(text) {
  return /^(captura|captura de pantalla|pantallazo|screenshot|screen capture)$/i.test(String(text).trim())
    ? { kind: "screenshot" } : null
}

function colorIntent(text) {
  return /^(color|colorpicker|color picker|color de pantalla)$/i.test(String(text).trim())
    ? { kind: "color" } : null
}

function featureKey(kind) {
  if (kind === "ai") return "agents"
  if (kind === "quicklink") return "quicklinks"
  if (kind === "menu") return "system"
  return kind
}

function classify(text, calc, options) {
  var source = String(text === undefined || text === null ? "" : text).trim()
  if (source.length === 0) return { kind: "apps", query: "" }

  var agent = agentIntent(source)
  if (agent) return agent

  var shell = shellIntent(source)
  if (shell) return shell

  var quicklink = quicklinkIntent(source, options && options.quicklinks)
  if (quicklink) return quicklink

  var qr = qrIntent(source)
  if (qr) return qr

  var color = colorIntent(source)
  if (color) return color

  var screenshot = screenshotIntent(source)
  if (screenshot) return screenshot

  var web = webIntent(source)
  if (web) return web

  var units = options && options.units ? options.units.parse(source) : null
  if (units) return units

  var time = options && options.time ? options.time.parse(source) : null
  if (time) return time

  var currency = currencyIntent(source)
  if (currency) return currency

  if (calc && calc.looksLikeExpression(source)) {
    var result = calc.evaluate(source)
    if (result.ok) return { kind: "calc", expression: source, value: result.value, text: result.text }
  }

  return { kind: "apps", query: source }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    classify: classify,
    featureKey: featureKey,
    shellIntent: shellIntent,
    quicklinkIntent: quicklinkIntent,
    qrIntent: qrIntent,
    colorIntent: colorIntent,
    screenshotIntent: screenshotIntent,
    currencyIntent: currencyIntent,
    webIntent: webIntent,
    agentIntent: agentIntent,
    providers: WEB_PROVIDERS,
    currencies: CURRENCIES
  }
}
