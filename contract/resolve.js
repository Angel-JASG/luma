// Resuelve referencias en los argumentos de un vector, tanto al generar el
// oráculo como al verificarlo. Así ambas partes usan la misma semántica.

const { loadLibrary } = require("../tests/harness")

const cache = {}

function lib(relPath) {
  if (!cache[relPath]) cache[relPath] = loadLibrary(relPath)
  return cache[relPath]
}

function resolve(value) {
  if (Array.isArray(value)) return value.map(resolve)
  if (value && typeof value === "object") {
    if (typeof value.$lib === "string")
      return typeof value.$fn === "string" ? lib(value.$lib)[value.$fn] : lib(value.$lib)
    if (value.$mock === "strings")
      return { t: function(key) { return key } }
    const out = {}
    for (const key of Object.keys(value)) out[key] = resolve(value[key])
    return out
  }
  return value
}

module.exports = { lib: lib, resolve: resolve }
