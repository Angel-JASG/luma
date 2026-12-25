import QtQuick
import "../../core/Calc.js" as Calc
import "../../core/Currency.js" as Currency
import "../../core/CurrencyExpression.js" as CurrencyExpression
import "../../core/IntentRouter.js" as IntentRouter

// Calc y divisas sobre el oráculo puro de core/, sin evaluar texto ni shells.
// Sólo se consumen intenciones calc y currency; cualquier otra se ignora.
Item {
  id: root
  property string query: ""
  property bool calcEnabled: true
  property bool currencyEnabled: true
  property string text: ""
  property string info: ""

  Timer {
    id: debounce
    interval: 300
    onTriggered: root.refresh()
  }

  function hash(value) {
    var h = 2166136261
    var source = String(value || "")
    for (var i = 0; i < source.length; i++) {
      h ^= source.charCodeAt(i)
      h = Math.imul(h, 16777619) >>> 0
    }
    return ("00000000" + h.toString(16)).slice(-8)
  }

  // Una entrada por proveedor y moneda base, no por cesta: acota los ficheros.
  function cachePath(provider, base) {
    return LumaHost.cacheHome() + "/luma/rates-" + hash(provider + ":" + base) + ".json"
  }

  function showConversion(intent, rates, date, source) {
    var out = CurrencyExpression.convert(intent.terms, rates, intent.to)
    if (!out.ok) return
    root.text = Currency.formatAmount(out.total) + " " + intent.to
    var safeDate = /^\d{4}-\d{2}-\d{2}$/.test(String(date || "")) ? date : ""
    root.info = source + (safeDate.length > 0 ? " · " + safeDate : "")
  }

  function refresh() {
    root.text = ""
    root.info = ""
    if (root.query.trim().length === 0) return
    var intent = IntentRouter.classify(root.query, Calc, { currency: CurrencyExpression })
    if (!intent) return
    if (intent.kind === "calc") {
      if (root.calcEnabled) {
        root.text = intent.text
        root.info = "calc"
      }
      return
    }
    if (intent.kind !== "currency" || !root.currencyEnabled) return

    var codes = CurrencyExpression.codes(intent.terms, intent.to)
    var provider = Currency.providerFor(codes)
    var url = Currency.urlFor(provider, intent.to, codes)
    var path = root.cachePath(provider, intent.to)
    var now = Date.now()
    var source = Currency.sourceName(provider)
    var stale = null
    var saved = LumaHost.readText(path, 65536)
    if (saved.ok) {
      var wrapped = null
      try { wrapped = JSON.parse(saved.text) } catch (e) { wrapped = null }
      var cached = Currency.parseAny(wrapped && wrapped.payload)
      if (wrapped && wrapped.url === url && wrapped.savedAt <= now
          && cached.ok && cached.base === intent.to && Currency.hasRates(cached, codes)) {
        if (Currency.isFresh(wrapped.savedAt, now)) {
          root.showConversion(intent, cached.rates, cached.date, source)
          return
        }
        stale = { rates: cached.rates, date: cached.date, source: source }
      }
    }
    var res = LumaHost.run(["curl", "-q", "-fsS", "--max-time", "6",
      "--max-filesize", "65536", url], 6000, 65536)
    if (!res.ok) {
      if (stale) root.showConversion(intent, stale.rates, stale.date, stale.source)
      else root.info = "sin red"
      return
    }
    var parsed = Currency.parseAny(res.stdout)
    if (!parsed.ok || parsed.base !== intent.to || !Currency.hasRates(parsed, codes)) return
    LumaHost.writeText(path, JSON.stringify({
      url: url, savedAt: now, payload: res.stdout
    }))
    root.showConversion(intent, parsed.rates, parsed.date, source)
  }

  onQueryChanged: debounce.restart()
}
