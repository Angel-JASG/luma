// Settings helpers that do not need QML: value text, theme card ids and
// feature toggles. The caller passes merge/enabled and the strings.

function settingValue(spec, config, strings, enabled) {
  if (!spec) return ""
  if (spec.field.indexOf("features.") === 0)
    return enabled(config, spec.field.split(".")[1]) ? "on" : "off"
  var value = config[spec.field]
  return value === true ? strings.t("settings.on") : value === false ? strings.t("settings.off") : String(value)
}

// Built-ins first; a hand-written preset that reuses a built-in id would
// otherwise create a dead card.
function themeCardIds(baseIds, presetIds) {
  var out = []
  var seen = {}
  var lists = [baseIds || [], presetIds || []]
  for (var l = 0; l < lists.length; l++) {
    for (var i = 0; i < lists[l].length; i++) {
      var id = String(lists[l][i])
      if (Object.prototype.hasOwnProperty.call(seen, id)) continue
      seen[id] = true
      out.push(id)
    }
  }
  return out
}

function toggleFeature(config, feature, merge, enabled) {
  var next = merge(JSON.stringify(config))
  next.features[feature] = !enabled(config, feature)
  return next
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    settingValue: settingValue,
    themeCardIds: themeCardIds,
    toggleFeature: toggleFeature
  }
}
