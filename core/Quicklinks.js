// Quicklinks from config: { "@github": "https://github.com/..." }.
// `@alias` alone or `@alias resto` (the rest is appended to the URL for
// searches, e.g. "@gh alpyr/luma").

function parse(text) {
  var match = String(text || "").trim().match(/^@([A-Za-z0-9._-]+)(?:\s+(.+))?$/)
  if (!match) return null
  return { kind: "quicklink", alias: "@" + match[1].toLowerCase(), rest: match[2] ? String(match[2]).trim() : "" }
}

function resolve(link, links) {
  if (!link || !links) return ""
  var target = links[link.alias]
  if (typeof target !== "string" || target.length === 0) return ""
  if (link.rest.length === 0) return target
  return target.replace(/\/?$/, "/") + encodeURIComponent(link.rest)
}

function names(links) {
  var out = []
  for (var key in links || {}) out.push(key)
  return out
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { parse: parse, resolve: resolve, names: names }
}
