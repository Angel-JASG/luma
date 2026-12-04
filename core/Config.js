// User configuration: ~/.config/luma/config.json. Everything is optional and a
// broken file never breaks the launcher — it falls back to these defaults.
//
// Features can be turned off one by one; a disabled feature never classifies,
// so its provider is unreachable rather than hidden after the fact.

var FEATURES = ["files", "previews", "calc", "currency", "units", "time", "quicklinks",
  "shell", "qr", "color", "web", "agents", "system", "extensions", "commands"]

var DEFAULTS = {
  theme: "glass",
  preview: "expand",   // expand | fixed | off
  animations: true,
  focusLine: true,
  agent: "default",
  browser: "",
  displayName: "",
  themes: {},
  quicklinks: {},
  features: { files: true, previews: true, calc: true, currency: true, web: true, agents: true,
    system: true, extensions: true, commands: true }
}

function defaults() {
  var copy = {
    theme: DEFAULTS.theme,
    preview: DEFAULTS.preview,
    animations: DEFAULTS.animations,
    focusLine: DEFAULTS.focusLine,
    agent: DEFAULTS.agent,
    browser: DEFAULTS.browser,
    displayName: DEFAULTS.displayName,
    themes: {},
    quicklinks: {},
    features: {}
  }
  for (var i = 0; i < FEATURES.length; i++) copy.features[FEATURES[i]] = true
  return copy
}

// Keys that would rewrite a prototype instead of storing a value. They are not
// data, they are a way to poison every object that reads the config. (An object
// literal cannot hold these as own keys: "__proto__" would set the prototype of
// the map itself, so they are compared as text.)
function reserved(key) {
  var k = String(key)
  return k === "__proto__" || k === "constructor" || k === "prototype"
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
  if (typeof parsed.focusLine === "boolean") config.focusLine = parsed.focusLine
  if (typeof parsed.agent === "string") config.agent = parsed.agent
  if (typeof parsed.browser === "string") config.browser = parsed.browser
  if (typeof parsed.displayName === "string")
    config.displayName = parsed.displayName.trim().slice(0, 40)
  if (parsed.quicklinks && typeof parsed.quicklinks === "object") {
    for (var alias in parsed.quicklinks) {
      var target = parsed.quicklinks[alias]
      // A quicklink opens a URL, never a local file or a flag.
      if (reserved(alias)) continue
      if (typeof target === "string" && alias.charAt(0) === "@" && /^https?:\/\//i.test(target))
        config.quicklinks[alias.toLowerCase()] = target
    }
  }
  if (parsed.themes && typeof parsed.themes === "object") {
    for (var preset in parsed.themes) {
      if (reserved(preset)) continue
      // resolve() matches ids case-insensitively; store them the same way or a
      // hand-written "Oscuro" would never be found again.
      var key = String(preset).toLowerCase()
      var value = parsed.themes[preset]
      if (value && typeof value === "object") config.themes[key] = value
    }
  }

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
