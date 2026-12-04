// Presentation helpers: pure text and glyph decisions for previews, settings
// and empty states. No QML imports: callers pass the strings catalog and the
// live values the decision needs, so every branch is testable with node.
//
// The ctx object used by preview* carries: strings (with t), formatAmount,
// formatUnits, ratesDate, timeNow, converted, ratesError, browserName,
// privateCommand(url), agentAvailable(agent) and homeName.

function intentGlyph(kind) {
  if (kind === "units") return "󰇜"
  if (kind === "time") return "󰥔"
  if (kind === "quicklink") return "󰌷"
  if (kind === "shell") return "❯"
  if (kind === "qr") return "▦"
  if (kind === "color") return "󰃉"
  if (kind === "calc") return "󰃬"
  if (kind === "currency") return "$"
  if (kind === "web") return "󰖟"
  if (kind === "ai") return "󰚩"
  return ""
}

function fileGlyph(kind) {
  if (kind === "image") return "󰋩"
  if (kind === "video") return "󰕧"
  if (kind === "audio") return "󰝚"
  if (kind === "pdf") return "󰈦"
  if (kind === "code") return "󰅩"
  if (kind === "text") return "󰈙"
  return "󰈔"
}

function settingsGlyph(key) {
  if (key === "appearance") return "󰏘"
  if (key === "features") return "󰒓"
  if (key === "providers") return "󰈀"
  return "󰋽"
}

function valueIcon(kind) {
  return kind === "web" ? "󰖟" : ""
}

function agentLabel(agent, strings) {
  if (agent === "opencode") return "OpenCode"
  if (agent === "claude") return "Claude Code"
  if (agent === "codex") return "Codex"
  if (agent === "gemini") return "Gemini"
  if (agent === "pi") return "Pi"
  return strings.t("intent.defaultAgent")
}

function kindLabel(kind, path, strings, languageFor) {
  if (kind === "code") {
    var language = languageFor(path)
    return language.length > 0 ? strings.t("preview.code") + " · " + language : strings.t("preview.code")
  }
  if (kind === "image") return strings.t("preview.image")
  if (kind === "text") return strings.t("preview.text")
  if (kind === "pdf") return "PDF"
  if (kind === "video") return strings.t("preview.video")
  if (kind === "audio") return strings.t("preview.audio")
  return strings.t("preview.other")
}

function previewTitle(intent, ctx) {
  var it = intent
  if (it.kind === "units") return it.amount + " " + it.from + " → " + it.to
  if (it.kind === "time") return it.city
  if (it.kind === "quicklink") return it.alias
  if (it.kind === "shell") return "> " + it.command
  if (it.kind === "qr") return it.payload
  if (it.kind === "color") return ctx.strings.t("intent.colorPicker")
  if (it.kind === "screenshot") return ctx.strings.t("intent.screenshot")
  if (it.kind === "calc") return it.expression
  if (it.kind === "currency") {
    if (it.terms && it.terms.length > 0) {
      var parts = []
      for (var i = 0; i < it.terms.length; i++) {
        var term = it.terms[i]
        var prefix = i === 0
          ? (term.sign < 0 ? "- " : "")
          : (term.sign < 0 ? "- " : "+ ")
        parts.push(prefix + ctx.formatAmount(term.amount) + " " + term.code)
      }
      return parts.join(" ")
    }
    return ctx.formatAmount(it.amount) + " " + it.from
  }
  if (it.kind === "web") return it.query
  if (it.kind === "ai") return it.prompt
  return ""
}

function previewSubtitle(intent, ctx) {
  var it = intent
  if (it.kind === "units") return ctx.strings.t("intent.units") + " · " + ctx.strings.t("intent.enterCopies")
  if (it.kind === "time") return it.zone
  if (it.kind === "quicklink") return it.url
  if (it.kind === "shell") return ctx.strings.t("intent.opensTerminal")
  if (it.kind === "qr") return ctx.strings.t("intent.qrHint")
  if (it.kind === "color") return ctx.strings.t("intent.colorHint")
  if (it.kind === "screenshot") return ctx.strings.t("intent.screenshotHint")
  if (it.kind === "calc") return ctx.strings.t("intent.calculator") + " · " + ctx.strings.t("intent.enterCopies")
  if (it.kind === "currency") {
    var rate = ctx.ratesDate.length > 0 ? ctx.strings.t("intent.rate").replace("%1", ctx.ratesDate) : ""
    var source = String(ctx.ratesSource || "")
    if (source.length > 0) {
      return "→ " + it.to + " · " + source + (rate.length > 0 ? " · " + rate : "")
    }
    return "→ " + it.to + (rate.length > 0 ? " · " + rate : "")
  }
  if (it.kind === "web") {
    var browser = ctx.browserName.length > 0 ? ctx.browserName : ctx.strings.t("intent.defaultBrowser")
    if (it.private) {
      var command = ctx.privateCommand(it.url)
      var target = command ? command[0] : ctx.strings.t("intent.defaultBrowser")
      return it.providerName + " · " + ctx.strings.t("intent.privateWindow").replace("%1", target)
    }
    return it.providerName + " · " + browser
  }
  if (it.kind === "ai") {
    var lives = ctx.agentAvailable(it.agent)
    return agentLabel(it.agent, ctx.strings) + " · "
      + (lives ? ctx.strings.t("intent.newSession") : ctx.strings.t("intent.notInstalled"))
      + " · " + ctx.homeName
  }
  return ""
}

function previewValue(intent, ctx) {
  var it = intent
  if (it.kind === "units") return ctx.formatUnits(it.value) + " " + it.to
  if (it.kind === "time") return ctx.timeNow.length > 0 ? ctx.timeNow : "…"
  if (it.kind === "quicklink") {
    var host = String(it.url).match(/^https?:\/\/([^\/]+)/)
    return host ? host[1] : ""
  }
  if (it.kind === "calc") return "= " + it.text
  if (it.kind === "currency") {
    var conversion = ctx.conversion
    if (conversion && typeof conversion === "object") {
      if (conversion.ok) return ctx.formatAmount(conversion.total) + " " + it.to
      if (conversion.error === "rate") {
        return ctx.strings.t("intent.rateUnavailable").replace("%1", String(conversion.code || ""))
      }
      if (ctx.ratesError && ctx.ratesError.length > 0) return ctx.ratesError
      return "…"
    }
    if (ctx.ratesError && ctx.ratesError.length > 0) return ctx.ratesError
    if (isNaN(ctx.converted)) return "…"
    return ctx.formatAmount(ctx.converted) + " " + it.to
  }
  if (it.kind === "web") {
    var match = String(it.url || "").match(/^https?:\/\/([^\/]+)/)
    return match ? match[1] : ""
  }
  if (it.kind === "ai") return ctx.strings.t("intent.modelDefault")
  return ""
}

function previewState(intent, ctx) {
  var it = intent
  if (it.kind === "ai") return ctx.agentAvailable(it.agent) ? "ok" : "error"
  if (it.kind === "currency") {
    var conversion = ctx.conversion
    if (conversion && typeof conversion === "object") {
      if (conversion.ok) return "ok"
      if (conversion.error === "loading") return "loading"
      if (conversion.error) return "error"
      if (ctx.ratesError && ctx.ratesError.length > 0) return "error"
      return "loading"
    }
    if (ctx.ratesError && ctx.ratesError.length > 0) return "error"
    if (isNaN(ctx.converted)) return "loading"
  }
  return "ok"
}

function emptyLabel(ready, strings) {
  if (!ready) return strings.t("results.unavailable")
  return strings.t("results.empty")
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    intentGlyph: intentGlyph,
    fileGlyph: fileGlyph,
    settingsGlyph: settingsGlyph,
    valueIcon: valueIcon,
    agentLabel: agentLabel,
    kindLabel: kindLabel,
    previewTitle: previewTitle,
    previewSubtitle: previewSubtitle,
    previewValue: previewValue,
    previewState: previewState,
    emptyLabel: emptyLabel
  }
}
