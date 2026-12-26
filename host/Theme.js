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

var BLOCKED_KEYS = {
  "__proto__": true, "constructor": true, "prototype": true,
  "toString": true, "valueOf": true, "hasOwnProperty": true,
  "isPrototypeOf": true, "propertyIsEnumerable": true, "toLocaleString": true
}

var LIMITS = {
  radius: [0, 64], rowRadius: [0, 32], borderWidth: [0, 8], inset: [0, 40],
  spacing: [0, 40], fieldHeight: [24, 120], fieldRadius: [0, 64],
  listRadius: [0, 32], listPadding: [0, 32], previewPadding: [0, 32],
  rowGap: [0, 24], width: [0, 8], glowMs: [0, 20000],
  borderGradientSpeed: [0, 60000], borderGradientGlow: [0, 1],
  specularAlpha: [0, 1], innerBevelAlpha: [0, 1], volumeAlpha: [0, 1],
  rimAlpha: [0, 1], sweepGain: [0, 1], duration: [0, 20000],
  selectionMs: [0, 2000], rowStaggerMs: [0, 200], exitMs: [0, 20000], opacity: [0, 1],
  size: [8, 48], rowSize: [8, 36], lineHeight: [0.8, 3],
  blur: [0, 64], dim: [0, 1], intensity: [0, 1]
}

var ENUMS = {
  style: ["hairline", "soft", "double", "dashed", "dotted", "none"],
  borderStyle: ["hairline", "soft", "double", "dashed", "dotted", "none"],
  borderLoop: ["none", "once", "pulse", "infinite"],
  rowJoin: ["separate", "joined"],
  family: ["sans", "pixel"],
  effect: ["none", "pulse", "glow", "flash", "shake"],
  type: ["scanlines", "matrix"],
  fit: ["cover", "contain", "tile", "stretch"],
  position: ["center", "left", "right", "top", "bottom"],
  motion: ["none", "fixed", "kenburns", "parallax"],
  entrance: ["fade", "rise", "scale", "fall", "shrink", "pop", "slide-left", "slide-right", "none"],
  exit: ["fade", "rise", "scale", "fall", "shrink", "pop", "slide-left", "slide-right", "none"],
  entranceStyle: ["fade", "rise", "scale", "fall", "shrink", "pop", "slide-left", "slide-right", "none"],
  exitStyle: ["fade", "rise", "scale", "fall", "shrink", "pop", "slide-left", "slide-right", "none"]
}

// Copia recursiva y acotada: normaliza colores, acota rangos numéricos, valida
// enums, conserva objetos anidados y descarta claves reservadas antes de QML.
function cleanValue(Color, value, depth, keyName) {
  if (depth > 6) return undefined
  if (value === null || value === undefined) return value
  var kind = typeof value
  if (kind === "boolean") return value
  if (kind === "number") {
    if (!isFinite(value)) return undefined
    var range = LIMITS[keyName]
    return range ? Math.max(range[0], Math.min(range[1], value)) : value
  }
  if (kind === "string") {
    var text = String(value)
    if (text.length > 512) return undefined
    if (text.charAt(0) === "#" || /^rgba?\(/i.test(text)) {
      var parsed = Color.parse(text)
      return parsed ? Color.format(parsed) : undefined
    }
    var allowed = ENUMS[keyName]
    if (allowed && allowed.indexOf(text) === -1) return undefined
    return !/[<>{};`$\\\x00-\x1f\x7f]/.test(text) ? text : undefined
  }
  if (kind === "object") {
    var out = Array.isArray(value) ? [] : {}
    if (Array.isArray(value)) {
      if (value.length > 64) return undefined
      for (var i = 0; i < value.length; i++) {
        var elem = cleanValue(Color, value[i], depth + 1, undefined)
        if (elem !== undefined) out.push(elem)
      }
      return out
    }
    var keys = Object.keys(value)
    if (keys.length > 160) return undefined
    for (var k = 0; k < keys.length; k++) {
      var key = keys[k]
      if (BLOCKED_KEYS[key]) continue
      var clean = cleanValue(Color, value[key], depth + 1, key)
      if (clean !== undefined) out[key] = clean
    }
    return out
  }
  return undefined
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
    typography: { family: "sans", size: 15, rowSize: 14, lineHeight: 1.25 },
    radius: radius,
    rowRadius: Number(tokens.rowRadius) || 8,
    spacing: Number(tokens.spacing) || 9,
    inset: Number(tokens.inset) || 3,
    fieldHeight: Number(tokens.fieldHeight) || 50,
    fieldRadius: Math.max(0, radius - 8),
    listRadius: Number(tokens.rowRadius) || 8,
    listPadding: 0,
    previewPadding: 12,
    rowJoin: "separate",
    rowGap: 2,
    borderStyle: tokens.borderStyle || "hairline",
    borderWidth: Number(tokens.borderWidth) || 1,
    specularAlpha: Number(tokens.specularAlpha) || 0,
    innerBevelAlpha: Number(tokens.innerBevelAlpha) || 0,
    volumeAlpha: Number(tokens.volumeAlpha) || 0,
    sheen: Boolean(tokens.sheen),
    sweepGain: tokens.sheen ? 0.07 : 0,
    glow: Boolean(tokens.glow),
    glowMs: Number(tokens.glowMs) || 4200,
    rimTint: typeof tokens.rimTint === "string" && tokens.rimTint.length > 0
      ? tokens.rimTint : accent,
    rimAlpha: Number(tokens.borderAlpha) * 0.6,
    stripeTint: typeof tokens.stripeTint === "string" ? tokens.stripeTint : "",
    borderGradientColors: [],
    borderKeyframes: [],
    borderLoop: "pulse",
    background: null,
    actions: {},
    entranceStyle: tokens.entranceStyle || "fade",
    exitStyle: tokens.exitStyle || "fade",
    exitMs: Number(tokens.exitMs) || Number(tokens.entranceMs) || 120,
    animations: {
      entrance: tokens.entranceStyle || "fade",
      exit: tokens.exitStyle || "fade",
      duration: Number(tokens.entranceMs) || 120,
      exitMs: Number(tokens.exitMs) || Number(tokens.entranceMs) || 120,
      selection: Number(tokens.selectionMs) || 120,
      stagger: Number(tokens.rowStaggerMs) || 0
    },
    parts: {
      panel: {
        background: rgba(Color, canvas, tokens.opaqueAlpha),
        border: { color: rgba(Color, accent, tokens.borderAlpha), width: Number(tokens.borderWidth) || 1 }
      },
      field: {
        background: rgba(Color, accent, tokens.fieldAlpha),
        border: { color: rgba(Color, accent, tokens.fieldBorderAlpha), width: Number(tokens.fieldBorderWidth) || 1 }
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
        border: { color: rgba(Color, accent, Number(tokens.rowBorderAlpha) || 0.1), width: 1 }
      },
      "row.selected": {
        background: selected,
        border: { color: rgba(Color, accent, 0.6), width: 1 }
      },
      settings: {
        background: rgba(Color, canvas, tokens.opaqueAlpha),
        border: { color: rgba(Color, accent, tokens.borderAlpha), width: 1 }
      }
    }
  }
}

function clamp(value, min, max, fallback) {
  var n = Number(value)
  return isFinite(n) ? Math.max(min, Math.min(max, n)) : fallback
}

// Los fotogramas del borde viven en un array y `speed`/`density` tienen rangos
// distintos según su ruta: cleanValue no los conoce, así que se acotan aquí.
function normalizeTheme(Color, theme) {
  var clean = cleanValue(Color, theme, 0)
  if (!clean || typeof clean !== "object") return clean
  if (clean.background && typeof clean.background === "object") {
    if (clean.background.speed !== undefined)
      clean.background.speed = clamp(clean.background.speed, 4000, 120000, 18000)
    var effect = clean.background.effect
    if (effect && typeof effect === "object") {
      if (effect.speed !== undefined)
        effect.speed = clamp(effect.speed, 1000, 60000, 9000)
      if (effect.density !== undefined)
        effect.density = Math.round(clamp(effect.density, 4, 64, 26))
    }
  }
  if (Array.isArray(clean.borderKeyframes)) {
    var frames = []
    for (var i = 0; i < clean.borderKeyframes.length && frames.length < 16; i++) {
      var frame = clean.borderKeyframes[i]
      if (!frame || typeof frame !== "object") continue
      var at = Number(frame.at)
      var opacity = Number(frame.opacity)
      if (!isFinite(at) || !isFinite(opacity)) continue
      frames.push({
        at: Math.max(0, Math.min(100, at)),
        opacity: Math.max(0, Math.min(1, opacity))
      })
    }
    clean.borderKeyframes = frames
  }
  return clean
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
      if (resolved.ok) return normalizeTheme(Color, resolved.theme)
    }
  }
  var catalog = data.catalog || {}
  if (own(catalog, id)) return normalizeTheme(Color, catalog[id])
  var custom = data.custom || {}
  if (own(custom, id) || own(Themes.THEMES, id)) {
    var merged = Themes.resolve(id, custom, null)
    var built = synthesize(Color, merged)
    built.id = id
    built.name = merged.name || id
    return normalizeTheme(Color, built)
  }
  return {}
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    resolve: resolve, synthesize: synthesize, cleanValue: cleanValue,
    normalizeTheme: normalizeTheme
  }
}
