// Iconos SVG monocromos para el anfitrión F1, teñidos con el color del tema.
// SVG en data URI: sin red, sin archivos externos y sin fuentes privativas.

var PATHS = {
  calc: "M5 2h14a2 2 0 0 1 2 2v16a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2zm1 4v3h4V6H6zm6 0v3h4V6h-4zm-6 5v3h4v-3H6zm6 0v3h4v-3h-4zm-6 5v2h4v-2H6zm6 0v2h4v-2h-4z",
  currency: "M2 6h20v2H2V6zm2 4h16v8H4v-8zm7 2v4h2v-4h-2zM7 9h2v2H7V9zm8 0h2v2h-2V9z",
  app: "M4 4h7v7H4V4zm9 0h7v7h-7V4zM4 13h7v7H4v-7zm9 0h7v7h-7v-7z",
  file: "M6 2h8l5 5v15H6V2zm7 1.5V8h4.5L13 3.5zM8 11h8v2H8v-2zm0 4h8v2H8v-2z",
  image: "M3 4h18v16H3V4zm2 2v9l4-4 3 3 3-4 4 5V6H5zm3 2a2 2 0 1 1 0 4 2 2 0 0 1 0-4z",
  video: "M3 5h18v14H3V5zm3 3v8h12V8H6zm4 2 5 2-5 2v-4z",
  audio: "M12 3v12a3 3 0 1 1-2-2.83V7l7-2v9a3 3 0 1 1-2-2.83V6l-3 1z",
  pdf: "M6 2h8l5 5v15H6V2zm7 1.5V8h4.5L13 3.5zM8 11h8v3H8v-3zm0 5h5v2H8v-2z",
  code: "M9 6 3 12l6 6 1.4-1.4L5.8 12l4.6-4.6L9 6zm6 0-1.4 1.4L18.2 12l-4.6 4.6L15 18l6-6-6-6z",
  text: "M4 4h16v2H4V4zm0 5h16v2H4V9zm0 5h12v2H4v-2zm0 5h16v2H4v-2z",
  settings: "M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8zm0 2a2 2 0 1 1 0 4 2 2 0 0 1 0-4zm-1-8h2l.6 2.4 1.4.6 2.3-.9 1.4 1.4-.9 2.3.6 1.4L22 13v2l-2.4.6-.6 1.4.9 2.3-1.4 1.4-2.3-.9-1.4.6L13 22h-2l-.6-2.4-1.4-.6-2.3.9-1.4-1.4.9-2.3-.6-1.4L2 15v-2l2.4-.6.6-1.4-.9-2.3 1.4-1.4 2.3.9 1.4-.6L11 2z",
  copy: "M6 2h10v2H8v14H6V2zm4 4h10v16H10V6zm2 2v12h6V8h-6z",
  units: "M7 5h10l3 4-3 4H7L4 9l3-4zm0 10h10l3 4-3 4H7l-3-4 3-4z",
  time: "M12 2a10 10 0 1 0 0 20 10 10 0 0 0 0-20zm0 2a8 8 0 1 1 0 16 8 8 0 0 1 0-16zm-1 3h2v6l4 2-1 1.7-5-2.9V7z",
  link: "M10 7h4a5 5 0 0 1 0 10h-4v-2h4a3 3 0 0 0 0-6h-4v2H8a3 3 0 0 0 0 6h4v2h-4a5 5 0 0 1 0-10h2V7z",
  search: "M10 2a8 8 0 1 0 4.9 14.3l5.4 5.4 1.4-1.4-5.4-5.4A8 8 0 0 0 10 2zm0 2a6 6 0 1 1 0 12 6 6 0 0 1 0-12z"
}

function forPath(path) {
  var value = String(path || "").toLowerCase()
  var dot = value.lastIndexOf(".")
  var ext = dot > 0 ? value.slice(dot + 1) : ""
  if (ext === "png" || ext === "jpg" || ext === "jpeg" || ext === "gif"
      || ext === "webp" || ext === "bmp" || ext === "svg" || ext === "ico") return "image"
  if (ext === "mp4" || ext === "mkv" || ext === "webm" || ext === "mov" || ext === "avi") return "video"
  if (ext === "mp3" || ext === "flac" || ext === "ogg" || ext === "wav" || ext === "m4a") return "audio"
  if (ext === "pdf") return "pdf"
  if (ext === "rs" || ext === "js" || ext === "ts" || ext === "py" || ext === "json"
      || ext === "qml" || ext === "sh" || ext === "go" || ext === "c" || ext === "cpp") return "code"
  if (ext === "txt" || ext === "md" || ext === "log" || ext === "csv" || ext === "jsonc") return "text"
  return "file"
}

function forRow(row) {
  if (!row) return "file"
  if (row.kind === "calc") return "calc"
  if (row.kind === "currency") return "currency"
  if (row.kind === "units") return "units"
  if (row.kind === "time") return "time"
  if (row.kind === "quicklink") return "link"
  if (row.kind === "web") return "search"
  if (row.kind === "app") return "app"
  if (row.kind === "setting") return "settings"
  return forPath(row.path || row.relative || row.name)
}

// Color debe ser #rrggbb o #aarrggbb; se normaliza a los 6 últimos dígitos.
function uri(name, color) {
  var path = Object.prototype.hasOwnProperty.call(PATHS, name)
    ? PATHS[name] : PATHS.file
  var hex = String(color || "#8fe6c6").replace(/^#/, "").slice(-6)
  if (!/^[0-9a-fA-F]{6}$/.test(hex)) hex = "8fe6c6"
  return "data:image/svg+xml;utf8,"
    + "<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'>"
    + "<path fill='%23" + hex + "' d='" + path + "'/></svg>"
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { PATHS: PATHS, forPath: forPath, forRow: forRow, uri: uri }
}
