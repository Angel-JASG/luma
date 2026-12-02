// Appearance presets. A theme is a complete bundle: every material token is
// written here, never inherited from a previous one, so a theme can be read,
// compared and tuned without guessing what it borrows.
//
// The panel tokens (surfaceTint, surfaceAlpha, specular...) are mixed over the
// Omarchy palette. `canvasTint` / `inkTint` / `accentTint` are an escape hatch
// for themes that must hold their own identity on any Omarchy theme (a light
// paper card on a dark desktop, an indigo accent on a green theme).
//
// glass         — the house look: colour through the card, breathing rim, rises.
// graphite      — black slab, hairline border, no motion at all.
// linear        — near-black canvas, indigo accent, tight radius, crisp fade.
// raycast       — charcoal palette, red rim stripe, spring scale in/out.
// vercel        — flat white paper, blue accent, hairline, no light tricks.
// notion        — warm paper, violet accent, soft edges, quiet rise.
// omarchy       — Omarchy's own menu: opaque, square, accent text on the
//                 selection, instant in and out.
// omarchy-light — the same rules on paper.

var THEMES = {
  glass: {
    id: "glass",
    name: "Cristal",
    surfaceTint: 0.14,
    surfaceDarken: 0.0,
    surfaceAlpha: 0.36,
    opaqueAlpha: 0.94,
    fieldAlpha: 0.10,
    fieldBorderAlpha: 0.20,
    borderAlpha: 0.30,
    specularAlpha: 0.17,
    innerBevelAlpha: 0.38,
    sheen: true,
    glow: true,
    radius: 18,
    borderWidth: 1,
    entranceMs: 180,
    glowMs: 4200,
    rowBorderAlpha: 0.30,
    rowAlpha: 0.13,
    rowRadius: 9,
    rowText: "foreground",
    canvasTint: "",
    canvasMix: 0,
    inkTint: "",
    inkMix: 0,
    accentTint: "",
    rimTint: "",
    stripeTint: "",
    volumeAlpha: 0.22,
    selectionMs: 120,
    rowStaggerMs: 16,
    borderStyle: "hairline",
    entranceStyle: "rise",
    exitStyle: "fall",
    exitMs: 120
  },
  graphite: {
    id: "graphite",
    name: "Grafito",
    surfaceTint: 0.0,
    surfaceDarken: 0.0,
    surfaceAlpha: 1.0,
    opaqueAlpha: 1.0,
    fieldAlpha: 0.045,
    fieldBorderAlpha: 0.10,
    borderAlpha: 0.16,
    specularAlpha: 0.0,
    innerBevelAlpha: 0.0,
    sheen: false,
    glow: false,
    radius: 3,
    borderWidth: 1,
    entranceMs: 90,
    glowMs: 0,
    rowBorderAlpha: 0.30,
    rowAlpha: 0.10,
    rowRadius: 3,
    rowText: "foreground",
    canvasTint: "#0b0b0c",
    canvasMix: 1.0,
    inkTint: "#ededed",
    inkMix: 1.0,
    accentTint: "",
    rimTint: "",
    stripeTint: "",
    volumeAlpha: 0.22,
    selectionMs: 0,
    rowStaggerMs: 0,
    borderStyle: "hairline",
    entranceStyle: "fade",
    exitStyle: "fade",
    exitMs: 90
  },
  linear: {
    id: "linear",
    name: "Linear",
    surfaceTint: 0.06,
    surfaceDarken: 0.42,
    surfaceAlpha: 0.93,
    opaqueAlpha: 0.98,
    fieldAlpha: 0.055,
    fieldBorderAlpha: 0.13,
    borderAlpha: 0.18,
    specularAlpha: 0.0,
    innerBevelAlpha: 0.24,
    sheen: false,
    glow: false,
    radius: 12,
    borderWidth: 1,
    entranceMs: 150,
    glowMs: 0,
    rowBorderAlpha: 0.18,
    rowAlpha: 0.10,
    rowRadius: 6,
    rowText: "foreground",
    canvasTint: "#0f1011",
    canvasMix: 1.0,
    inkTint: "#f7f8f8",
    inkMix: 1.0,
    accentTint: "#5e6ad2",
    rimTint: "#34343a",
    stripeTint: "",
    volumeAlpha: 0.16,
    selectionMs: 150,
    rowStaggerMs: 14,
    borderStyle: "hairline",
    entranceStyle: "fade",
    exitStyle: "fade",
    exitMs: 110
  },
  raycast: {
    id: "raycast",
    name: "Raycast",
    surfaceTint: 0.08,
    surfaceDarken: 0.5,
    surfaceAlpha: 0.9,
    opaqueAlpha: 0.97,
    fieldAlpha: 0.06,
    fieldBorderAlpha: 0.14,
    borderAlpha: 0.22,
    specularAlpha: 0.10,
    innerBevelAlpha: 0.28,
    sheen: true,
    glow: true,
    radius: 9,
    borderWidth: 1,
    entranceMs: 160,
    glowMs: 6000,
    rowBorderAlpha: 0.30,
    rowAlpha: 0.12,
    rowRadius: 5,
    rowText: "foreground",
    canvasTint: "#07080a",
    canvasMix: 1.0,
    inkTint: "#f4f4f6",
    inkMix: 1.0,
    accentTint: "#ff6161",
    rimTint: "#242728",
    stripeTint: "#ff5757",
    volumeAlpha: 0.26,
    selectionMs: 170,
    rowStaggerMs: 18,
    borderStyle: "hairline",
    entranceStyle: "scale",
    exitStyle: "shrink",
    exitMs: 120
  },
  vercel: {
    id: "vercel",
    name: "Vercel",
    surfaceTint: 0.0,
    surfaceDarken: 0.0,
    surfaceAlpha: 0.99,
    opaqueAlpha: 1.0,
    fieldAlpha: 0.04,
    fieldBorderAlpha: 0.12,
    borderAlpha: 0.08,
    specularAlpha: 0.0,
    innerBevelAlpha: 0.06,
    sheen: false,
    glow: false,
    radius: 6,
    borderWidth: 1,
    entranceMs: 130,
    glowMs: 0,
    rowBorderAlpha: 0.16,
    rowAlpha: 0.06,
    rowRadius: 4,
    rowText: "foreground",
    canvasTint: "#fafafa",
    canvasMix: 1.0,
    inkTint: "#171717",
    inkMix: 1.0,
    accentTint: "#0070f3",
    rimTint: "#e5e5e5",
    stripeTint: "",
    volumeAlpha: 0.04,
    selectionMs: 120,
    rowStaggerMs: 12,
    borderStyle: "hairline",
    entranceStyle: "fade",
    exitStyle: "fade",
    exitMs: 90
  },
  notion: {
    id: "notion",
    name: "Notion",
    surfaceTint: 0.02,
    surfaceDarken: 0.0,
    surfaceAlpha: 0.99,
    opaqueAlpha: 1.0,
    fieldAlpha: 0.05,
    fieldBorderAlpha: 0.10,
    borderAlpha: 0.12,
    specularAlpha: 0.03,
    innerBevelAlpha: 0.10,
    sheen: false,
    glow: true,
    radius: 14,
    borderWidth: 1,
    entranceMs: 170,
    glowMs: 5200,
    rowBorderAlpha: 0.0,
    rowAlpha: 0.07,
    rowRadius: 9,
    rowText: "foreground",
    canvasTint: "#fbfaf7",
    canvasMix: 1.0,
    inkTint: "#191919",
    inkMix: 1.0,
    accentTint: "#5645d4",
    rimTint: "#e8e3d9",
    stripeTint: "",
    volumeAlpha: 0.05,
    selectionMs: 140,
    rowStaggerMs: 16,
    borderStyle: "soft",
    entranceStyle: "rise",
    exitStyle: "fall",
    exitMs: 120
  },
  omarchy: {
    id: "omarchy",
    name: "Omarchy",
    // Copied from Omarchy's own menu, which is the reference: an opaque panel
    // in the theme background, square corners (Hyprland's rounding is 0),
    // a hairline border from the foreground, selection at 8% of the foreground
    // with the accent as text, and no opening animation at all.
    surfaceTint: 0.0,
    surfaceDarken: 0.0,
    surfaceAlpha: 1.0,
    opaqueAlpha: 1.0,
    fieldAlpha: 0.0,
    fieldBorderAlpha: 0.0,
    borderAlpha: 0.12,
    specularAlpha: 0.0,
    innerBevelAlpha: 0.0,
    sheen: false,
    glow: false,
    radius: 0,
    borderWidth: 1,
    entranceMs: 0,
    glowMs: 0,
    rowAlpha: 0.08,
    rowRadius: 0,
    rowText: "accent",
    rowBorderAlpha: 0.0,
    canvasTint: "",
    canvasMix: 0,
    inkTint: "",
    inkMix: 0,
    accentTint: "",
    rimTint: "",
    stripeTint: "",
    volumeAlpha: 0.0,
    selectionMs: 0,
    rowStaggerMs: 0,
    borderStyle: "hairline",
    entranceStyle: "none",
    exitStyle: "none",
    exitMs: 0
  },
  "omarchy-light": {
    id: "omarchy-light",
    name: "Omarchy claro",
    surfaceTint: 0.0,
    surfaceDarken: 0.0,
    surfaceAlpha: 1.0,
    opaqueAlpha: 1.0,
    fieldAlpha: 0.0,
    fieldBorderAlpha: 0.0,
    borderAlpha: 0.14,
    specularAlpha: 0.0,
    innerBevelAlpha: 0.0,
    sheen: false,
    glow: false,
    radius: 0,
    borderWidth: 1,
    entranceMs: 0,
    glowMs: 0,
    rowAlpha: 0.07,
    rowRadius: 0,
    rowText: "accent",
    rowBorderAlpha: 0.0,
    canvasTint: "#f5f5f4",
    canvasMix: 1.0,
    inkTint: "#141414",
    inkMix: 1.0,
    accentTint: "#0055cc",
    rimTint: "",
    stripeTint: "",
    volumeAlpha: 0.0,
    selectionMs: 0,
    rowStaggerMs: 0,
    borderStyle: "hairline",
    entranceStyle: "none",
    exitStyle: "none",
    exitMs: 0
  }
}

var DEFAULT_THEME = "glass"

// Tokens have a type and, when they are numbers, a range. A config file is
// user-editable text: a `null`, a string where a number belongs or a `base`
// that no longer exists must never take the launcher down, so presets are
// coerced back to the base theme instead of trusted.
var LIMITS = {
  surfaceTint: [0, 1], surfaceDarken: [0, 1], surfaceAlpha: [0, 1],
  opaqueAlpha: [0, 1], fieldAlpha: [0, 1], fieldBorderAlpha: [0, 1],
  borderAlpha: [0, 1], specularAlpha: [0, 1], innerBevelAlpha: [0, 1],
  rowAlpha: [0, 1], rowBorderAlpha: [0, 1], volumeAlpha: [0, 1],
  canvasMix: [0, 1], inkMix: [0, 1],
  radius: [0, 64], rowRadius: [0, 32], borderWidth: [0, 4],
  entranceMs: [0, 1000], exitMs: [0, 600], glowMs: [0, 60000],
  selectionMs: [0, 600], rowStaggerMs: [0, 200]
}

// The material tokens, written out instead of derived from a theme: adding one
// is a deliberate act, and every theme has to answer for it (the tests enforce
// that). `id` and `name` are identity, not material.
var TOKENS = [
  "surfaceTint", "surfaceDarken", "surfaceAlpha", "opaqueAlpha",
  "fieldAlpha", "fieldBorderAlpha", "borderAlpha", "specularAlpha",
  "innerBevelAlpha", "sheen", "glow", "radius", "borderWidth",
  "entranceMs", "glowMs", "rowAlpha", "rowRadius", "rowText",
  "rowBorderAlpha", "canvasTint", "canvasMix", "inkTint", "inkMix",
  "accentTint", "rimTint", "stripeTint", "volumeAlpha", "selectionMs",
  "rowStaggerMs", "borderStyle", "entranceStyle", "exitStyle", "exitMs"
]

// Built-ins are literals, but a literal can have a typo ("9" instead of 9) and
// used to reach QML unchecked. They are normalised once, at load, with the same
// coercion presets get.
for (var builtInId in THEMES) {
  var builtIn = mergeTokens(THEMES[builtInId], null)
  builtIn.id = THEMES[builtInId].id
  builtIn.name = THEMES[builtInId].name
  THEMES[builtInId] = builtIn
}

function own(object, key) {
  return Object.prototype.hasOwnProperty.call(object, key)
}

function coerce(defaultValue, value) {
  if (typeof value === "undefined" || value === null) return defaultValue
  if (typeof defaultValue === "number") {
    var n = Number(value)
    if (!isFinite(n)) return defaultValue
    return n
  }
  if (typeof defaultValue === "boolean") return typeof value === "boolean" ? value : defaultValue
  if (typeof defaultValue === "string") return typeof value === "string" ? value : defaultValue
  return defaultValue
}

// Copy `overrides` over `base`, token by token, keeping base values when the
// override has the wrong type, and clamping the numeric ones.
function mergeTokens(base, overrides) {
  var out = {}
  var source = overrides && typeof overrides === "object" ? overrides : {}
  for (var i = 0; i < TOKENS.length; i++) {
    var key = TOKENS[i]
    var value = coerce(base[key], own(source, key) ? source[key] : undefined)
    var range = LIMITS[key]
    if (range && typeof value === "number") value = Math.max(range[0], Math.min(range[1], value))
    out[key] = value
  }
  return out
}

// A user preset is a base theme plus token overrides, stored in config.json as
// `themes: { "mi-tema": { base: "glass", overrides: { radius: 14 } } }`.
function resolve(id, custom, spec) {
  var key = String(id || "").trim().toLowerCase()
  // Un tema JSONC ya viene resuelto por ThemeSpec. Tiene prioridad sobre el
  // built-in con el mismo id para permitir overrides locales.
  if (spec && typeof spec === "object" && String(spec.id) === key) return spec

  // `hasOwnProperty`: a key like "__proto__" would otherwise hand back
  // Object.prototype and read tokens that do not exist.
  var theme = own(THEMES, key) ? THEMES[key] : null

  if (!theme && custom && typeof custom === "object" && own(custom, key)) {
    var preset = custom[key]
    if (!preset || typeof preset !== "object") return THEMES[DEFAULT_THEME]
    var base = own(THEMES, String(preset.base || ""))
      ? THEMES[String(preset.base)] : THEMES[DEFAULT_THEME]
    theme = mergeTokens(base, preset.overrides)
    theme.id = key
    theme.name = typeof preset.name === "string" && preset.name.length > 0 ? preset.name : key
  }

  return theme ? theme : THEMES[DEFAULT_THEME]
}

// Snapshot of the tokens of a resolved theme, ready to be saved as a preset.
function snapshot(theme) {
  var out = {}
  // Solo tokens materiales: un tema JSONC trae parts/palette/shaders y esos
  // objetos no se pueden guardar como overrides de un preset.
  for (var i = 0; i < TOKENS.length; i++) {
    var key = TOKENS[i]
    if (own(theme, key)) out[key] = theme[key]
  }
  return out
}

function ids() {
  var out = []
  for (var key in THEMES) out.push(key)
  return out
}

// True when the theme paints its own canvas instead of borrowing Omarchy's.
function isOwnCanvas(theme) {
  return !!theme && typeof theme.canvasTint === "string" && theme.canvasTint.length > 0
}

// Safe read for QML: tokens written by hand can be null, numbers or objects.
function text(value) {
  return typeof value === "string" ? value : ""
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    resolve: resolve,
    snapshot: snapshot,
    ids: ids,
    isOwnCanvas: isOwnCanvas,
    text: text,
    mergeTokens: mergeTokens,
    TOKENS: TOKENS,
    THEMES: THEMES,
    DEFAULT_THEME: DEFAULT_THEME
  }
}
