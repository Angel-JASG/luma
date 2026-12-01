// Preview classification and small metadata parsers. Pure JS: the QML sheet
// only renders what this decides, and every read is bounded.
//
// Nothing here executes a file: previews are text bytes, an image decode, or a
// metadata probe with argv, never the file itself.

var TEXT_MAX_BYTES = 65536
var TEXT_MAX_LINES = 400

var KIND_BY_EXT = {
  image: ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "ico", "avif", "tif", "tiff", "heic", "jxl"],
  video: ["mp4", "mkv", "webm", "avi", "mov", "m4v", "mpeg", "mpg", "ogv"],
  audio: ["mp3", "flac", "ogg", "oga", "opus", "wav", "m4a", "aac", "alac", "aiff"],
  pdf: ["pdf"],
  code: ["rs", "js", "mjs", "ts", "tsx", "jsx", "py", "rb", "go", "zig", "c", "h", "cpp", "hpp",
    "java", "kt", "swift", "lua", "sh", "bash", "zsh", "fish", "qml", "css", "scss", "html",
    "json", "jsonc", "yaml", "yml", "toml", "ini", "conf", "sql", "nix", "dockerfile", "mk", "cmake"],
  text: ["md", "markdown", "txt", "log", "csv", "tsv", "org", "rst"]
}

var LANGUAGE_BY_EXT = {
  rs: "Rust", js: "JavaScript", mjs: "JavaScript", ts: "TypeScript", tsx: "TypeScript",
  jsx: "JavaScript", py: "Python", rb: "Ruby", go: "Go", zig: "Zig", c: "C", h: "C",
  cpp: "C++", hpp: "C++", java: "Java", kt: "Kotlin", swift: "Swift", lua: "Lua",
  sh: "Shell", bash: "Shell", zsh: "Shell", fish: "Shell", qml: "QML", css: "CSS",
  scss: "SCSS", html: "HTML", json: "JSON", jsonc: "JSON", yaml: "YAML", yml: "YAML",
  toml: "TOML", ini: "INI", conf: "Config", sql: "SQL", nix: "Nix", mk: "Make",
  cmake: "CMake", md: "Markdown", markdown: "Markdown", txt: "Texto", log: "Log",
  csv: "CSV", tsv: "TSV", org: "Org"
}

var KIND_CACHE = {}
for (var kindName in KIND_BY_EXT) {
  var list = KIND_BY_EXT[kindName]
  for (var i = 0; i < list.length; i++) KIND_CACHE[list[i]] = kindName
}

function extensionOf(path) {
  var value = String(path || "")
  var slash = value.lastIndexOf("/")
  var name = slash === -1 ? value : value.slice(slash + 1)
  var dot = name.lastIndexOf(".")
  if (dot <= 0) return ""
  return name.slice(dot + 1).toLowerCase()
}

function kindFor(path) {
  var ext = extensionOf(path)
  return KIND_CACHE[ext] || "other"
}

function languageFor(path) {
  return LANGUAGE_BY_EXT[extensionOf(path)] || ""
}

function humanSize(bytes) {
  var value = Number(bytes)
  if (!isFinite(value) || value < 0) return ""
  if (value < 1024) return value + " B"
  var kb = value / 1024
  if (kb < 1024) return (kb < 10 ? kb.toFixed(1) : Math.round(kb)) + " KB"
  var mb = kb / 1024
  if (mb < 1024) return (mb < 10 ? mb.toFixed(1) : Math.round(mb)) + " MB"
  return (mb / 1024).toFixed(1) + " GB"
}

// A file can start with a byte-order mark or carry control characters that
// render as boxes and push the first line around. Strip them before display.
function sanitizeText(raw) {
  return String(raw === undefined || raw === null ? "" : raw)
    .replace(/^\uFEFF/, "")
    .replace(/[\u0000-\u0008\u000B\u000C\u000E-\u001F\u007F]/g, "")
}

// Bounded text: keep the first lines and say how many were left out.
function clipText(raw, maxLines) {
  var limit = Math.max(1, Number(maxLines) || TEXT_MAX_LINES)
  var text = sanitizeText(raw).replace(/\r\n/g, "\n")
  var lines = text.split("\n")
  var out = lines.slice(0, limit)
  return { text: out.join("\n"), shown: out.length, total: lines.length, clipped: lines.length > limit }
}

function parsePdfInfo(raw) {
  var match = String(raw || "").match(/^Pages:\s+(\d+)/m)
  return match ? Number(match[1]) : NaN
}

function parseFfprobe(raw) {
  var text = String(raw || "")
  var result = { duration: NaN, width: NaN, height: NaN }

  var duration = text.match(/duration=([0-9.]+)/)
  if (duration) result.duration = Number(duration[1])

  var width = text.match(/width=(\d+)/)
  var height = text.match(/height=(\d+)/)
  if (width && height) {
    result.width = Number(width[1])
    result.height = Number(height[1])
    return result
  }

  var size = text.match(/(\d{2,5})x(\d{2,5})/)
  if (size) {
    result.width = Number(size[1])
    result.height = Number(size[2])
  }
  return result
}

function formatDuration(seconds) {
  var value = Number(seconds)
  if (!isFinite(value) || value <= 0) return ""
  var total = Math.round(value)
  var minutes = Math.floor(total / 60)
  var rest = total % 60
  if (minutes < 60) return minutes + ":" + (rest < 10 ? "0" : "") + rest
  var hours = Math.floor(minutes / 60)
  return hours + ":" + (minutes % 60 < 10 ? "0" : "") + (minutes % 60) + ":" + (rest < 10 ? "0" : "") + rest
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    kindFor: kindFor,
    sanitizeText: sanitizeText,
    languageFor: languageFor,
    extensionOf: extensionOf,
    humanSize: humanSize,
    clipText: clipText,
    parsePdfInfo: parsePdfInfo,
    parseFfprobe: parseFfprobe,
    formatDuration: formatDuration,
    TEXT_MAX_BYTES: TEXT_MAX_BYTES,
    TEXT_MAX_LINES: TEXT_MAX_LINES
  }
}
