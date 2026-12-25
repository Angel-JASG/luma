// Ranking de aplicaciones .desktop del anfitrión F1. JS puro, sin QML ni
// Quickshell: la lectura de archivos la hace HostBridge.desktopApps().
// No expone Exec: lanzar aplicaciones exigirá argv validado en otro corte.

var MAX_APPS = 20

function clean(value) {
  var text = String(value === undefined || value === null ? "" : value)
  var out = ""
  for (var i = 0; i < text.length; i++) {
    var code = text.charCodeAt(i)
    if (code < 0x20 || code === 0x7f || (code >= 0x80 && code <= 0x9f)
        || (code >= 0x202a && code <= 0x202e)
        || (code >= 0x2066 && code <= 0x2069)) continue
    out += text.charAt(i)
  }
  return out.trim()
}

function toRows(apps, query, limit) {
  var list = []
  if (Array.isArray(apps)) list = apps
  else if (apps && typeof apps.length === "number") {
    for (var n = 0; n < apps.length; n++) list.push(apps[n])
  }
  var text = String(query === undefined || query === null ? "" : query)
    .trim().toLowerCase()
  var max = limit === 0 ? 0 : Math.max(1, Number(limit) || MAX_APPS)
  var scored = []

  for (var i = 0; i < list.length; i++) {
    var app = list[i] || {}
    var id = clean(app.id)
    var name = clean(app.name)
    if (name.length === 0 || id.length === 0) continue
    if (text.length > 0) {
      var at = name.toLowerCase().indexOf(text)
      var inId = id.toLowerCase().indexOf(text) !== -1
      if (at === -1 && !inId) continue
      scored.push({ app: app, id: id, name: name, score: at === 0 ? 120 : (at > 0 ? 70 : 20) })
    } else {
      scored.push({ app: app, id: id, name: name, score: 0 })
    }
  }

  scored.sort(function(a, b) {
    if (a.score !== b.score) return b.score - a.score
    if (a.name !== b.name) return a.name < b.name ? -1 : 1
    return a.id < b.id ? -1 : (a.id > b.id ? 1 : 0)
  })

  var out = []
  for (var j = 0; j < scored.length && out.length < max; j++) {
    var entry = scored[j]
    out.push({
      kind: "app",
      id: entry.id,
      name: entry.name,
      subtext: entry.name,
      icon: clean(entry.app.icon)
    })
  }
  return out
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { toRows: toRows, clean: clean, MAX_APPS: MAX_APPS }
}
