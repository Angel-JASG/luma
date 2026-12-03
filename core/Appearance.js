// Theme card models for Settings. Pure: receives ids, config and the color
// helpers, so Luma keeps the palette decisions and this stays testable.

function cards(ids, config, helpers, specs) {
  if (!helpers) throw new Error("Appearance.cards necesita helpers")
  var list = Array.isArray(ids) ? ids : []
  var themes = config && config.themes ? config.themes : {}
  var current = config ? config.theme : ""
  var h = helpers
  var out = []

  for (var i = 0; i < list.length; i++) {
    var id = String(list[i])
    var isUser = specs && Object.prototype.hasOwnProperty.call(specs, id)
    var isPreset = config && config.themes
      && Object.prototype.hasOwnProperty.call(config.themes, id)
    var theme = isUser ? specs[id] : h.resolve(id, themes)
    out.push({
      id: id,
      name: theme.name,
      current: current === id,
      removable: !!isPreset && !isUser,
      paint: h.isOwnCanvas(theme)
        ? h.mix(h.background, h.tint(theme.canvasTint), theme.canvasMix)
        : h.mix(h.background, h.foreground, theme.surfaceTint),
      ink: h.text(theme.inkTint).length > 0 ? h.tint(theme.inkTint) : h.foreground,
      tone: h.text(theme.accentTint).length > 0 ? h.tint(theme.accentTint) : h.accent,
      radius: theme.radius,
      surfaceAlpha: theme.surfaceAlpha,
      borderAlpha: theme.borderAlpha,
      rowAlpha: theme.rowAlpha
    })
  }
  return out
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { cards: cards }
}
