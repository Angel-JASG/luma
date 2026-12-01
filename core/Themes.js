// Appearance presets. A theme is a bundle of numbers, not a stylesheet, so the
// QML keeps one tree and only reads tokens: same layout, different material.
//
// `glass` leans on the compositor blur and shows colour through the card.
// `graphite` is the minimalist black: almost opaque, no sheen, no travelling
// light, hairline border. Both inherit the Omarchy palette for text/accent.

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
    rowInset: 0.006,
    rowAlpha: 0.13
  },
  graphite: {
    id: "graphite",
    name: "Grafito",
    surfaceTint: 0.0,
    surfaceDarken: 0.55,
    surfaceAlpha: 1.0,
    opaqueAlpha: 1.0,
    fieldAlpha: 0.045,
    fieldBorderAlpha: 0.10,
    borderAlpha: 0.14,
    specularAlpha: 0.05,
    innerBevelAlpha: 0.20,
    sheen: false,
    glow: false,
    radius: 10,
    borderWidth: 1,
    entranceMs: 120,
    glowMs: 0,
    rowInset: 0.006,
    rowAlpha: 0.10
  }
}

var DEFAULT_THEME = "glass"

// A user preset is a base theme plus token overrides, stored in config.json as
// `themes: { "mi-tema": { base: "glass", overrides: { radius: 14 } } }`.
function resolve(id, custom) {
  var key = String(id || "").trim().toLowerCase()
  var theme = THEMES[key]

  if (!theme && custom && custom[key]) {
    var preset = custom[key] || {}
    var base = THEMES[String(preset.base || DEFAULT_THEME)]
    theme = {}
    for (var field in base) theme[field] = base[field]
    theme.id = key
    theme.name = String(preset.name || key)
    var overrides = preset.overrides || {}
    for (var token in overrides) theme[token] = overrides[token]
  }

  return theme ? theme : THEMES[DEFAULT_THEME]
}

// Snapshot of the tokens of a resolved theme, ready to be saved as a preset.
function snapshot(theme) {
  var out = {}
  for (var key in theme) {
    if (key === "id" || key === "name") continue
    out[key] = theme[key]
  }
  return out
}

function ids() {
  var out = []
  for (var key in THEMES) out.push(key)
  return out
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { resolve: resolve, snapshot: snapshot, ids: ids, THEMES: THEMES, DEFAULT_THEME: DEFAULT_THEME }
}
