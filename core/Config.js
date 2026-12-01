// User configuration: ~/.config/luma/config.json. Everything is optional and a
// broken file never breaks the launcher — it falls back to these defaults.
//
// Features can be turned off one by one; a disabled feature never classifies,
// so its provider is unreachable rather than hidden after the fact.

var FEATURES = ["files", "previews", "calc", "currency", "web", "agents", "system"]

var DEFAULTS = {
  theme: "glass",
  preview: "expand",   // expand | fixed | off
  animations: true,
  features: { files: true, previews: true, calc: true, currency: true, web: true, agents: true, system: true }
}

function defaults() {
  var copy = {
    theme: DEFAULTS.theme,
    preview: DEFAULTS.preview,
    animations: DEFAULTS.animations,
    features: {}
  }
  for (var i = 0; i < FEATURES.length; i++) copy.features[FEATURES[i]] = true
  return copy
}

function merge(raw) {
  var config = defaults()
  var parsed
  try {
    parsed = JSON.parse(String(raw || ""))
  } catch (error) {
    return config
  }
  if (!parsed || typeof parsed !== "object") return config

  if (typeof parsed.theme === "string") config.theme = parsed.theme
  if (parsed.preview === "expand" || parsed.preview === "fixed" || parsed.preview === "off")
    config.preview = parsed.preview
  if (typeof parsed.animations === "boolean") config.animations = parsed.animations

  if (parsed.features && typeof parsed.features === "object") {
    for (var i = 0; i < FEATURES.length; i++) {
      var key = FEATURES[i]
      if (typeof parsed.features[key] === "boolean") config.features[key] = parsed.features[key]
    }
  }

  return config
}

function enabled(config, feature) {
  if (!config || !config.features) return true
  return config.features[feature] !== false
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { merge: merge, defaults: defaults, enabled: enabled, FEATURES: FEATURES, DEFAULTS: DEFAULTS }
}
