import QtQuick
import "../../core/Preview.js" as Preview

// Vista previa de solo lectura: tamaño, sondas de metadatos y texto acotado.
// Nunca se ejecuta el archivo: las sondas usan fd verificado y argv validado.
// Expone campos separados para la presentación y `info` para compatibilidad.
Item {
  id: root
  property string path: ""
  property string text: ""
  property string info: ""
  property string kind: ""
  property string title: ""
  property string subtitle: ""
  property string size: ""
  property string dimensions: ""
  property string duration: ""
  property string pages: ""
  property string lines: ""
  property string folder: ""
  property bool previewEnabled: true

  function clean(value) {
    return Preview.sanitizeText(String(value || ""))
      .replace(/[\u202A-\u202E\u2066-\u2069]/g, "")
  }

  function labelFor(kind, path) {
    var language = Preview.languageFor(path)
    if (kind === "code")
      return language.length > 0 ? "Código · " + language : "Código"
    if (kind === "image") return "Imagen"
    if (kind === "text") return "Texto"
    if (kind === "pdf") return "PDF"
    if (kind === "video") return "Vídeo"
    if (kind === "audio") return "Audio"
    return "Archivo"
  }

  function refresh() {
    root.text = ""
    root.info = ""
    root.kind = ""
    root.title = ""
    root.subtitle = ""
    root.size = ""
    root.dimensions = ""
    root.duration = ""
    root.pages = ""
    root.lines = ""
    root.folder = ""
    if (!root.previewEnabled || root.path.length === 0) return
    var kind = Preview.kindFor(root.path)
    root.kind = kind
    root.subtitle = labelFor(kind, root.path)
    var slash = root.path.lastIndexOf("/")
    root.title = clean(slash === -1 ? root.path : root.path.slice(slash + 1))
    root.folder = clean(slash > 0 ? root.path.slice(0, slash) : root.path)
    var parts = []
    var sizeResult = LumaHost.run(["stat", "-L", "-c", "%s", root.path], 6000, 65536)
    if (sizeResult.ok) {
      root.size = Preview.humanSize(Number(String(sizeResult.stdout || "").trim()))
      if (root.size.length > 0) parts.push(root.size)
    }
    if (kind === "image") {
      var img = LumaHost.run(["identify", "-ping", "-format", "%wx%h", root.path], 6000, 65536)
      var dim = clean(img.stdout).trim()
      if (img.ok && /^[0-9]+x[0-9]+$/.test(dim)) {
        root.dimensions = dim
        parts.push(dim)
      }
    } else if (kind === "pdf") {
      var pdf = LumaHost.run(["pdfinfo", root.path], 6000, 65536)
      var pageCount = Preview.parsePdfInfo(pdf.stdout)
      if (pdf.ok && isFinite(pageCount) && pageCount > 0) {
        root.pages = String(pageCount) + " páginas"
        parts.push(root.pages)
      }
    } else if (kind === "video" || kind === "audio") {
      var media = LumaHost.run(["ffprobe", "-v", "error", "-protocol_whitelist", "pipe",
        "-show_entries", "stream=width,height:format=duration",
        "-of", "default=noprint_wrappers=1", root.path], 6000, 65536)
      var meta = Preview.parseFfprobe(media.stdout)
      root.duration = media.ok ? Preview.formatDuration(meta.duration) : ""
      if (root.duration.length > 0) parts.push(root.duration)
      if (media.ok && isFinite(meta.width) && isFinite(meta.height)) {
        root.dimensions = meta.width + "x" + meta.height
        parts.push(root.dimensions)
      }
    }
    root.info = parts.join(" · ")
    if (kind === "text" || kind === "code" || kind === "other") {
      var result = LumaHost.readText(root.path, 65536)
      if (!result.ok) return
      var clipped = Preview.clipText(clean(result.text), 140)
      root.text = clipped.text
      root.lines = clipped.shown + "/" + clipped.total + " líneas"
      if (clipped.clipped) root.info += (root.info.length > 0 ? " · " : "") + root.lines
    }
  }

  onPathChanged: refresh()
}
