// File search helpers: build the `fd` argv, parse its output and rank in JS.
// Pure so the ranking and the argv are unit-tested without spawning anything.
//
// Rules that matter: the pattern handed to fd is regex-escaped (a file named
// "a(b).txt" must not break the search), and every term still has to appear in
// name or path afterwards, so "conf hypr" narrows instead of widening.

var MAX_RESULTS = 300
var DISPLAY_LIMIT = 6
var MAX_TERMS = 4
var MAX_TERM_CHARS = 48
var CACHE_LIMIT = 32
var CACHE_TTL_MS = 60000

var EXCLUDES = [
  ".git", "node_modules", ".cache", "__pycache__", ".npm", ".nvm", ".cargo",
  ".rustup", ".gradle", ".venv", "venv", ".local/share/Trash", "target"
]

var ACCENTS = {
  "á": "a", "à": "a", "ä": "a", "â": "a", "ã": "a", "å": "a",
  "é": "e", "è": "e", "ë": "e", "ê": "e",
  "í": "i", "ì": "i", "ï": "i", "î": "i",
  "ó": "o", "ò": "o", "ö": "o", "ô": "o", "õ": "o",
  "ú": "u", "ù": "u", "ü": "u", "û": "u",
  "ñ": "n", "ç": "c"
}

function stripAccents(value) {
  var text = String(value || "").toLowerCase()
  var out = ""
  for (var i = 0; i < text.length; i++) {
    var ch = text.charAt(i)
    out += Object.prototype.hasOwnProperty.call(ACCENTS, ch) ? ACCENTS[ch] : ch
  }
  return out
}

function escapePattern(value) {
  return String(value || "").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
}

function terms(query) {
  var raw = stripAccents(query).split(/\s+/)
  var out = []
  for (var i = 0; i < raw.length && out.length < MAX_TERMS; i++) {
    var term = raw[i]
    if (term.length === 0) continue
    out.push(term.slice(0, MAX_TERM_CHARS))
  }
  return out
}

// Cache key: the same normalized text (accents, extra spaces) must hit the
// same list, and a different HOME must not reuse another tree's paths.
function cacheKey(query, home) {
  return String(home || "") + "\n" + stripAccents(query).replace(/\s+/g, " ").trim()
}

// Small LRU with TTL so repeated keystrokes over the same word do not spawn fd
// again, and a path removed or replaced during the session stops being served.
function createCache(limit, ttlMs, clock) {
  var max = Math.max(1, Number(limit) || CACHE_LIMIT)
  var ttl = ttlMs === undefined ? CACHE_TTL_MS : Math.max(0, Number(ttlMs) || 0)
  var now = typeof clock === "function" ? clock : function() { return Date.now() }
  var order = []
  var data = {}

  function forget(key) {
    for (var i = 0; i < order.length; i++) {
      if (order[i] !== key) continue
      order.splice(i, 1)
      break
    }
    delete data[key]
  }

  function touch(key) {
    for (var i = 0; i < order.length; i++) {
      if (order[i] !== key) continue
      order.splice(i, 1)
      break
    }
    order.push(key)
  }

  function get(key) {
    if (!Object.prototype.hasOwnProperty.call(data, key)) return null
    if (now() - data[key].at > ttl) {
      forget(key)
      return null
    }
    touch(key)
    return data[key].value
  }

  function put(key, value) {
    if (Object.prototype.hasOwnProperty.call(data, key)) touch(key)
    else order.push(key)
    data[key] = { value: value, at: now() }
    while (order.length > max) delete data[order.shift()]
  }

  return {
    get: get,
    put: put,
    has: function(key) { return get(key) !== null },
    size: function() { return order.length },
    clear: function() { order = []; data = {} }
  }
}

function buildArgv(query, home) {
  var list = terms(query)
  // --fixed-strings makes fd treat the pattern literally, so it must not be
  // escaped here: escaping it would search for the backslashes themselves.
  var pattern = list.length > 0 ? list[0] : "."
  var argv = [
    "fd", "--color=never", "--no-ignore", "--type=f", "--type=d",
    "--max-results", String(MAX_RESULTS), "--fixed-strings"
  ]
  for (var i = 0; i < EXCLUDES.length; i++) argv.push("--exclude", EXCLUDES[i])
  // `--`: a query that starts with a dash is a pattern, never an fd option.
  argv.push("--", pattern, home)
  return argv
}

function parseOutput(text, home) {
  var lines = String(text || "").split("\n")
  var prefix = String(home || "").replace(/\/+$/, "")
  var out = []
  var seen = {}

  for (var i = 0; i < lines.length; i++) {
    var path = lines[i].replace(/\r$/, "").trim()
    if (path.length === 0) continue
    if (seen[path]) continue
    seen[path] = true

    var relative = path.indexOf(prefix + "/") === 0 ? path.slice(prefix.length + 1) : path
    var slash = relative.lastIndexOf("/")
    var name = slash === -1 ? relative : relative.slice(slash + 1)
    var dot = name.lastIndexOf(".")
    var ext = dot > 0 ? name.slice(dot + 1).toLowerCase() : ""

    out.push({ path: path, relative: relative, name: name, dir: slash === -1 ? "" : relative.slice(0, slash), ext: ext })
  }

  return out
}

// Name hit beats path hit, a prefix beats a substring, and a shallower path
// beats a deeper one. Deterministic topology on purpose: the same query always
// shows the same order.
function score(item, list) {
  var name = stripAccents(item.name)
  var relative = stripAccents(item.relative)
  var total = 0

  for (var i = 0; i < list.length; i++) {
    var term = list[i]
    var at = name.indexOf(term)
    if (at === 0) total += 120
    else if (at > 0) total += 70
    else if (relative.indexOf(term) !== -1) total += 20
    else return -1
  }

  total -= item.relative.split("/").length * 2
  total -= Math.min(20, Math.floor(item.relative.length / 40))
  return total
}

function rank(items, query, limit) {
  var list = terms(query)
  var rows = []
  for (var i = 0; i < items.length; i++) {
    var value = score(items[i], list)
    if (value < 0) continue
    rows.push({ item: items[i], score: value })
  }

  rows.sort(function(a, b) {
    if (a.score !== b.score) return b.score - a.score
    if (a.item.relative.length !== b.item.relative.length) return a.item.relative.length - b.item.relative.length
    return a.item.relative < b.item.relative ? -1 : 1
  })

  var out = []
  var max = Math.max(1, Number(limit) || DISPLAY_LIMIT)
  for (var j = 0; j < rows.length && out.length < max; j++) out.push(rows[j].item)
  return out
}

// Turns file rows into the flat shape the result list renders.
function toRows(items) {
  var out = []
  for (var i = 0; i < items.length; i++) {
    out.push({
      kind: "file",
      id: items[i].path,
      name: items[i].name,
      subtext: items[i].dir,
      icon: "",
      path: items[i].path,
      ext: items[i].ext
    })
  }
  return out
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    buildArgv: buildArgv,
    parseOutput: parseOutput,
    rank: rank,
    toRows: toRows,
    stripAccents: stripAccents,
    escapePattern: escapePattern,
    cacheKey: cacheKey,
    createCache: createCache,
    terms: terms,
    MAX_RESULTS: MAX_RESULTS,
    MAX_TERMS: MAX_TERMS,
    MAX_TERM_CHARS: MAX_TERM_CHARS,
    CACHE_TTL_MS: CACHE_TTL_MS,
    EXCLUDES: EXCLUDES
  }
}
