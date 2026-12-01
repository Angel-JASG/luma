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

function iconFor(entry, id, definition) {
  if (entry && typeof entry.icon === "string" && entry.icon.length > 0) return entry.icon

  if (id && ICON_FALLBACK[id]) return ICON_FALLBACK[id]

  if (id && id.indexOf(".") !== -1) {
    var parentId = id.slice(0, id.lastIndexOf("."))
    var parent = definition ? definition[parentId] : null
    if (parent && typeof parent.icon === "string" && parent.icon.length > 0) return parent.icon
  }

  return "\u{f0542}"
}

// Children of `path` (["root"] by default). Dotted ids define the tree, and
// groups that only exist as prefixes are created on the fly.
function childrenOf(definition, path) {
  var prefix = path && path.length > 1 ? path.slice(1).join(".") + "." : ""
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
    rows.push({
      kind: "menu",
      id: "menu:" + child.id,
      name: labelFor(child.id, entry, translations, lang),
      subtext: "",
      icon: "",
      glyph: iconFor(entry, id, definition),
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

  for (var id in definition) {
    if (id === "root") continue
    if (skip && skip.indexOf(id) !== -1) continue
    var entry = definition[id] || {}
    var action = typeof entry.action === "string" ? entry.action : ""
    if (action.length === 0) continue

    var label = labelFor(id, entry, translations, lang)
    var normalized = String(label).toLowerCase()
    var score = normalized === text ? 100 : normalized.indexOf(text) === 0 ? 80
      : normalized.indexOf(text) !== -1 ? 50 : -1
    if (score < 0) continue

    var parent = id.indexOf(".") !== -1 ? id.slice(0, id.lastIndexOf(".")).split(".").pop() : ""
    var parentLabel = parent ? labelFor(parent, definition[parent] || {}, translations, lang) : ""

    rows.push({
      kind: "menu",
      id: "menu:" + id,
      name: label,
      subtext: parentLabel,
      icon: "",
      glyph: iconFor(entry, id, definition),
      hasChildren: false,
      action: action,
      target: "",
      provider: ""
    })
  }

  rows.sort(function(a, b) { return a.name < b.name ? -1 : 1 })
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
