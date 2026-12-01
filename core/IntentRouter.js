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
function classify(text, calc) {
  var source = String(text === undefined || text === null ? "" : text).trim()
  if (source.length === 0) return { kind: "apps", query: "" }

  var agent = agentIntent(source)
  if (agent) return agent

  var web = webIntent(source)
  if (web) return web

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
    currencyIntent: currencyIntent,
    webIntent: webIntent,
    agentIntent: agentIntent,
    providers: WEB_PROVIDERS,
    currencies: CURRENCIES
  }
}
