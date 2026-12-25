import QtQuick
import "../../core/Calc.js" as Calc
import "../../core/Currency.js" as Currency
import "../../core/CurrencyExpression.js" as CurrencyExpression
import "../../core/Duration.js" as Duration
import "../../core/IntentRouter.js" as IntentRouter
import "../../core/Timezones.js" as Timezones
import "../../core/Units.js" as Units

// Intenciones puras del oráculo de core/: calc, divisas, unidades, hora,
// quicklinks y web. Nunca ejecuta texto libre ni abre URLs sin validar.
Item {
  id: root
  property string query: ""
  property var features: ({})
  property var quicklinks: ({})
  property string title: ""
  property string subtitle: ""
  property string value: ""
  property string icon: "calc"
  property string copyValue: ""
  property bool error: false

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

  function hostOf(url) {
    var match = String(url || "").match(/^https?:\/\/([^\/]+)/)
    return match ? match[1] : ""
  }

  function showConversion(intent, rates, date, source) {
    var out = CurrencyExpression.convert(intent.terms, rates, intent.to)
    if (!out.ok) return
    root.title = String(root.query).trim()
    var safeDate = /^\d{4}-\d{2}-\d{2}$/.test(String(date || "")) ? date : ""
    root.subtitle = "DIVISAS · " + source + (safeDate.length > 0 ? " · " + safeDate : "")
      + " · ENTER COPIA"
    root.copyValue = Currency.formatAmount(out.total) + " " + intent.to
    root.value = "= " + root.copyValue
    root.icon = "currency"
  }

  function clear() {
    root.title = ""
    root.subtitle = ""
    root.value = ""
    root.copyValue = ""
    root.error = false
  }

  function refresh() {
    root.clear()
    if (root.query.trim().length === 0) return
    var intent = IntentRouter.classify(root.query, Calc, {
      currency: CurrencyExpression,
      units: root.features && root.features.units
        ? { parse: function(text) {
          if (/toString|constructor|valueOf|hasOwnProperty|__proto__/.test(String(text || "")))
            return null
          return Units.parse(text) || Duration.parse(text)
        } } : null,
      time: root.features && root.features.time ? Timezones : null,
      quicklinks: root.features && root.features.quicklinks ? root.quicklinks : null
    })
    if (!intent) return
    if (intent.kind === "calc") {
      if (!root.features || !root.features.calc) return
      root.title = intent.expression
      root.subtitle = "CALCULADORA · ENTER COPIA"
      root.value = "= " + intent.text
      root.copyValue = intent.text
      root.icon = "calc"
      return
    }
    if (intent.kind === "units") {
      root.title = intent.amount + " " + intent.from + " → " + intent.to
      root.subtitle = "UNIDADES · ENTER COPIA"
      root.value = Units.format(intent.value) + " " + intent.to
      root.copyValue = root.value
      root.icon = "units"
      return
    }
    if (intent.kind === "time") {
      var clock = LumaHost.localTime(intent.zone)
      if (clock.length === 0) return
      root.title = intent.city
      root.subtitle = intent.zone + " · ENTER COPIA"
      root.value = clock
      root.copyValue = clock
      root.icon = "time"
      return
    }
    if (intent.kind === "quicklink" && root.features && root.features.quicklinks) {
      root.title = intent.alias
      root.subtitle = intent.url + " · ENTER COPIA"
      root.value = hostOf(intent.url)
      root.copyValue = intent.url + (intent.rest.length > 0 ? " " + intent.rest : "")
      root.icon = "link"
      return
    }
    if (intent.kind === "web" && root.features && root.features.web) {
      root.title = intent.query
      root.subtitle = intent.providerName + " · ENTER COPIA"
      root.value = hostOf(intent.url)
      root.copyValue = intent.url
      root.icon = "search"
      return
    }
    if (intent.kind !== "currency" || !root.features || !root.features.currency) return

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
      else {
        root.title = String(root.query).trim()
        root.subtitle = "DIVISAS · sin red"
        root.icon = "currency"
        root.error = true
      }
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
