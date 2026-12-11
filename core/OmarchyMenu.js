// Reads Omarchy's own menu definition instead of hardcoding labels: the tree,
// the icons and the actions come from `default/omarchy/omarchy-menu.jsonc`, and
// the labels from `default/i18n/<lang>/menu.json`. That is why a row says
// "Shutdown" in English and "Apagar" in Spanish without Luma inventing either.
//
// The action strings are trusted files shipped by Omarchy (or the user's own
// extension file), and they run through Hyprland's dispatcher, the same path a
// keybinding uses. User text never reaches them.

function stripJsonc(raw) {
  var text = String(raw || "")
  var out = ""
  var inString = false
  var escaped = false

  for (var i = 0; i < text.length; i++) {
    var ch = text.charAt(i)
    var next = text.charAt(i + 1)

    if (inString) {
      out += ch
      if (escaped) { escaped = false; continue }
      if (ch === "\\") { escaped = true; continue }
      if (ch === "\"") inString = false
      continue
    }

    if (ch === "\"") { inString = true; out += ch; continue }
    if (ch === "/" && next === "/") {
      while (i < text.length && text.charAt(i) !== "\n") i++
      continue
    }
    out += ch
  }

  // Trailing commas before a closing brace or bracket.
  return out.replace(/,\s*([}\]])/g, "$1")
}

function parseDefinition(raw) {
  var parsed
  try {
    parsed = JSON.parse(stripJsonc(raw))
  } catch (error) {
    return {}
  }
  return parsed && typeof parsed === "object" ? parsed : {}
}

// { "system.lock": {label: "Lock"} } from default/i18n/<lang>/menu.json
function parseTranslations(raw) {
  var parsed
  try {
    parsed = JSON.parse(String(raw || "{}"))
  } catch (error) {
    return {}
  }
  return parsed && typeof parsed === "object" ? parsed : {}
}

function labelFor(id, entry, translations, lang) {
  var translated = translations[id]
  if (translated && typeof translated.label === "string" && translated.label.length > 0)
    return translated.label
  if (entry && typeof entry.label === "string") return entry.label
  return id
}

// Omarchy's menu mixes its own icon font with Nerd Font glyphs; when a leaf has
// no icon of its own we borrow its section's, which is what makes "Apagar" and
// friends read as icons instead of blank space.
var ICON_FALLBACK = {
  "system.shutdown": "\u{f0425}",
  "system.reboot": "\u{f0755}",
  "system.logout": "\u{f0377}",
  "system.lock": "\u{f0348}",
  "system.suspend": "\u{f04b2}",
  "system.screensaver": "\u{f0456}",
  "system.hibernate": "\u{f08a1}",
  "install": "\u{f0250}",
  "remove": "\u{f0b4c}",
  "update": "\u{f0453}",
  "about": "\u{f02fd}",
  "learn": "\u{f01a7}"
}

function ancestorIcon(id, definition) {
  var path = String(id || "")
  while (path.indexOf(".") !== -1) {
    path = path.slice(0, path.lastIndexOf("."))
    var node = definition ? definition[path] : null
    if (node && typeof node.icon === "string" && node.icon.length > 0) return node.icon
  }
  return ""
}

function breadcrumb(id, definition, translations, lang) {
  var parts = []
  var path = String(id || "")
  while (path.indexOf(".") !== -1) {
    path = path.slice(0, path.lastIndexOf("."))
    if (definition[path]) parts.unshift(labelFor(path, definition[path], translations, lang))
  }
  return parts.join(" › ")
}

function iconFor(entry, id, definition) {
  if (entry && typeof entry.icon === "string" && entry.icon.length > 0) return entry.icon

  if (id && ICON_FALLBACK[id]) return ICON_FALLBACK[id]

  var inherited = ancestorIcon(id, definition)
  if (inherited.length > 0) return inherited

  return "\u{f0542}"
}

// Children of `path` (["root"] by default). Dotted ids define the tree, and
// groups that only exist as prefixes are created on the fly.
function childrenOf(definition, path) {
  // Cada nivel del stack guarda el id completo ("setup", "setup.default"), no
  // un segmento. Unir todo el stack producía "setup.setup.default." y dejaba
  // vacío cualquier submenú de segundo nivel en adelante.
  var tail = path && path.length > 1 ? String(path[path.length - 1]) : ""
  var prefix = tail.length > 0 ? tail + "." : ""
  var seen = {}
  var rows = []

  for (var id in definition) {
    if (id === "root") continue
    if (prefix.length > 0 && id.indexOf(prefix) !== 0) continue

    var rest = prefix.length > 0 ? id.slice(prefix.length) : id
    if (rest.length === 0) continue

    var dot = rest.indexOf(".")
    var childId = dot === -1 ? rest : rest.slice(0, dot)
    var fullId = prefix + childId
    if (seen[fullId]) continue
    seen[fullId] = true

    var entry = definition[fullId] || {}
    rows.push({
      id: fullId,
      hasChildren: dot !== -1 || entry.action === undefined && entry.target === undefined && !entry.provider,
      entry: entry
    })
  }

  return rows
}

function rowsFor(definition, translations, path, lang, skip) {
  var children = childrenOf(definition, path)
  var rows = []

  for (var i = 0; i < children.length; i++) {
    var child = children[i]
    if (skip && skip.indexOf(child.id) !== -1) continue

    var entry = child.entry
    // Un proveedor no trae acción: abrirlo exige un motor que Luma no tiene.
    // Se oculta para no dejar una fila que no hace nada al pulsarla.
    if (entry.provider && typeof entry.action !== "string") continue
    rows.push({
      kind: "menu",
      id: "menu:" + child.id,
      name: labelFor(child.id, entry, translations, lang),
      subtext: "",
      icon: "",
      glyph: iconFor(entry, child.id, definition),
      hasChildren: child.hasChildren && entry.action === undefined && !entry.provider,
      action: typeof entry.action === "string" ? entry.action : "",
      target: typeof entry.target === "string" ? entry.target : "",
      provider: typeof entry.provider === "string" ? entry.provider : ""
    })
  }

  rows.sort(function(a, b) { return a.name.toLowerCase() < b.name.toLowerCase() ? -1 : 1 })
  return rows
}

// Flat search over every leaf with an action, so typing "apagar" or "shutdown"
// finds the same row the menu would show, with Omarchy's own label.
function search(definition, translations, query, lang, skip) {
  var text = String(query || "").toLowerCase().trim()
  if (text.length < 3) return []
  if (/[\/\.]/.test(text)) return []

  var rows = []

  // Which ids are someone's parent, in one pass. Asking that inside the loop
  // meant scanning every key for every entry (~180k comparisons per keystroke
  // on Omarchy's 425-entry menu) and 250 ms of lag while typing.
  var parents = {}
  for (var any in definition) {
    // Every ancestor, not just the direct parent: Omarchy's tree can skip a
    // level ("a" and "a.b.c"), and "a" still has children then.
    var cut = any.lastIndexOf(".")
    while (cut > 0) {
      parents[any.slice(0, cut)] = true
      cut = any.lastIndexOf(".", cut - 1)
    }
  }

  for (var id in definition) {
    if (id === "root") continue
    if (skip && skip.indexOf(id) !== -1) continue
    var entry = definition[id] || {}
    var action = typeof entry.action === "string" ? entry.action : ""
    var hasChildren = parents[id] === true
    if (action.length === 0 && !hasChildren) continue

    var label = labelFor(id, entry, translations, lang)
    var candidates = [String(label).toLowerCase()]
    if (typeof entry.label === "string") candidates.push(entry.label.toLowerCase())
    if (Array.isArray(entry.aliases)) {
      for (var a = 0; a < entry.aliases.length; a++)
        candidates.push(String(entry.aliases[a]).toLowerCase())
    }
    var leaf = id.indexOf(".") !== -1 ? id.slice(id.lastIndexOf(".") + 1) : id
    candidates.push(leaf.toLowerCase())

    var score = -1
    for (var c = 0; c < candidates.length; c++) {
      var value = candidates[c]
      if (value === text) { score = 100; break }
      if (value.indexOf(text) === 0) score = Math.max(score, 80)
      else if (value.indexOf(text) !== -1) score = Math.max(score, 50)
    }
    if (score < 0) continue

    rows.push({
      score: score,
      kind: "menu",
      id: "menu:" + id,
      name: (breadcrumb(id, definition, translations, lang).length > 0
        ? breadcrumb(id, definition, translations, lang) + " › " : "") + label,
      subtext: "",
      icon: "",
      glyph: iconFor(entry, id, definition),
      hasChildren: hasChildren,
      action: action,
      target: "",
      provider: ""
    })
  }

  // Score first: a row whose label starts with the query ("Capturar") must beat
  // a longer label that merely contains it ("Activar captura de fallos").
  rows.sort(function(a, b) {
    if (a.score !== b.score) return b.score - a.score
    if (a.name.length !== b.name.length) return a.name.length - b.name.length
    return a.name < b.name ? -1 : 1
  })
  return rows
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    stripJsonc: stripJsonc,
    parseDefinition: parseDefinition,
    parseTranslations: parseTranslations,
    childrenOf: childrenOf,
    rowsFor: rowsFor,
    search: search
  }
}
