// Resuelve el tema activo del anfitrión F1 con los módulos puros de core/.
// Prioridad: JSONC de usuario > catálogo curado > preset o built-in.
// Recibe los módulos por argumento: QML no permite import anidado en JS.

function own(map, key) {
  return map && Object.prototype.hasOwnProperty.call(map, key)
}

function rgba(Color, hex, amount) {
  var alpha = Number(amount)
  return Color.withAlpha(String(hex || "#000000"), isFinite(alpha) ? alpha : 1)
}

function safeColor(Color, value, fallback) {
  var parsed = Color.parse(String(value || ""))
  return parsed ? Color.format(parsed) : fallback
}

// Copia sólo los tokens que consume la UI, con colores y números normalizados.
function cleanCatalog(Color, theme) {
  if (!theme || typeof theme !== "object") return {}
  var palette = theme.palette || {}
  var parts = theme.parts || {}
  var out = {
    id: String(theme.id || ""),
    palette: {
      canvas: safeColor(Color, palette.canvas, "#111118"),
      ink: safeColor(Color, palette.ink, "#edf5f0"),
      accent: safeColor(Color, palette.accent, "#8fe6c6"),
      muted: safeColor(Color, palette.muted, "#8e9490"),
      selection: safeColor(Color, palette.selection, "#298fe6c6"),
      danger: safeColor(Color, palette.danger, "#ef7b8c")
    },
    typography: {
      family: theme.typography && String(theme.typography.family) === "pixel" ? "pixel" : "sans",
      size: Number(theme.typography && theme.typography.size) || 15,
      rowSize: Number(theme.typography && theme.typography.rowSize) || 14
    },
    radius: Number(theme.radius) || 0,
    rowRadius: Number(theme.rowRadius) || 0,
    spacing: Number(theme.spacing) || 9,
    fieldHeight: Number(theme.fieldHeight) || 50,
    fieldRadius: Number(theme.fieldRadius) || 0,
    parts: {}
  }
  var names = ["panel", "field", "list", "preview", "row", "row.selected", "settings"]
  for (var i = 0; i < names.length; i++) {
    var name = names[i]
    var src = parts[name] || {}
    var border = src.border || {}
    out.parts[name] = {
      background: safeColor(Color, src.background, "#00000000"),
      text: safeColor(Color, src.text, out.palette.ink),
      muted: safeColor(Color, src.muted, out.palette.muted),
      border: {
        color: safeColor(Color, border.color, "#00000000"),
        width: Number(border.width) || 0
      }
    }
  }
  return out
}

// Un preset o built-in trae tokens materiales, no parts/palette. Se sintetiza
// un juego equivalente sobre los colores del propio token para la vista F1.
function synthesize(Color, tokens) {
  var canvas = safeColor(Color, tokens.canvasTint, "#111118")
  var ink = safeColor(Color, tokens.inkTint, "#edf5f0")
  var accent = safeColor(Color, tokens.accentTint, "#8fe6c6")
  var muted = "#8e9490"
  var radius = Number(tokens.radius) || 12
  var selected = rgba(Color, accent, Math.min(0.65, Number(tokens.rowAlpha) + 0.2))
  var borderInk = rgba(Color, accent, Number(tokens.borderAlpha) * 0.6)
  return {
    palette: {
      canvas: canvas, ink: ink, accent: accent, muted: muted, selection: selected
    },
    typography: { family: "sans", size: 15, rowSize: 14 },
    radius: radius,
    rowRadius: Number(tokens.rowRadius) || 8,
    spacing: Number(tokens.spacing) || 9,
    fieldHeight: Number(tokens.fieldHeight) || 50,
    fieldRadius: Math.max(0, radius - 4),
    parts: {
      panel: {
        background: rgba(Color, canvas, tokens.opaqueAlpha),
        border: { color: rgba(Color, accent, tokens.borderAlpha), width: tokens.borderWidth }
      },
      field: {
        background: rgba(Color, accent, tokens.fieldAlpha),
        border: { color: rgba(Color, accent, tokens.fieldBorderAlpha), width: 1 }
      },
      list: {
        background: rgba(Color, canvas, 0.75),
        border: { color: borderInk, width: 1 }
      },
      preview: {
        background: rgba(Color, canvas, 0.75),
        border: { color: borderInk, width: 1 }
      },
      row: {
        background: rgba(Color, ink, tokens.rowAlpha),
        text: ink, muted: muted
      },
      "row.selected": {
        background: selected, text: ink, muted: muted
      },
      settings: {
        background: rgba(Color, canvas, tokens.opaqueAlpha),
        border: { color: rgba(Color, accent, tokens.borderAlpha), width: 1 }
      }
    }
  }
}

function resolve(data, mods) {
  if (!data || typeof data !== "object" || !mods) return {}
  var Color = mods.Color
  var Jsonc = mods.Jsonc
  var ThemeSpec = mods.ThemeSpec
  var Themes = mods.Themes
  var id = String(data.requested || data.id || "glass")
  var specText = String(data.spec || "")
  if (specText.length > 0) {
    var parsed = Jsonc.parse(specText)
    if (parsed.ok && String(parsed.value.id) === id) {
      var resolved = ThemeSpec.resolve(parsed.value, Themes.THEMES, Color)
      if (resolved.ok) return resolved.theme
    }
  }
  var catalog = data.catalog || {}
  if (own(catalog, id)) return cleanCatalog(Color, catalog[id])
  var custom = data.custom || {}
  if (own(custom, id) || own(Themes.THEMES, id)) {
    var merged = Themes.resolve(id, custom, null)
    var built = synthesize(Color, merged)
    built.id = id
    built.name = merged.name || id
    return built
  }
  return {}
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { resolve: resolve, synthesize: synthesize, cleanCatalog: cleanCatalog }
}
