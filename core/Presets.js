// Preset operations on a config object. Every function returns a new config
// and never mutates the input; the caller passes the merge/normalize function
// and decides when to save.

function copy(config, merge) {
  return merge(JSON.stringify(config))
}

function nextName(themes) {
  var count = Object.keys(themes || {}).length
  var n = count + 1
  var name = "preset-" + n
  while (Object.prototype.hasOwnProperty.call(themes, name)) {
    n++
    name = "preset-" + n
  }
  return name
}

function apply(config, id, merge) {
  var next = copy(config, merge)
  next.theme = id
  return next
}

// baseId must already be resolved to a built-in id (or "glass"); this keeps the
// preset metadata correct even when config.theme came in with different case.
function duplicate(config, baseId, snapshot, merge) {
  var next = copy(config, merge)
  var themes = next.themes || {}
  var name = nextName(themes)
  themes[name] = {
    base: baseId,
    name: name,
    overrides: snapshot
  }
  next.themes = themes
  next.theme = name
  return next
}

function remove(config, id, merge) {
  var next = copy(config, merge)
  var themes = next.themes || {}
  if (!Object.prototype.hasOwnProperty.call(themes, id)) return null
  delete themes[id]
  if (next.theme === id) next.theme = "glass"
  return next
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { apply: apply, duplicate: duplicate, remove: remove, nextName: nextName }
}
