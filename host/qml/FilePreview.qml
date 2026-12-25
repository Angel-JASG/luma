import QtQuick
import "../../core/Preview.js" as Preview

// Vista previa de solo lectura: tamaño, sondas de metadatos y texto acotado.
// Nunca se ejecuta el archivo: las sondas usan fd verificado y argv validado.
Item {
  id: root
  property string path: ""
  property string text: ""
  property string info: ""
  property string kind: ""
  property bool previewEnabled: true

  function clean(value) {
    return Preview.sanitizeText(String(value || ""))
      .replace(/[\u202A-\u202E\u2066-\u2069]/g, "")
  }

  function refresh() {
    root.text = ""
    root.info = ""
    root.kind = ""
    if (!root.previewEnabled || root.path.length === 0) return
    var kind = Preview.kindFor(root.path)
    root.kind = kind
    var parts = []
    var sizeResult = LumaHost.run(["stat", "-L", "-c", "%s", root.path], 6000, 65536)
    if (sizeResult.ok) {
      var size = Preview.humanSize(Number(String(sizeResult.stdout || "").trim()))
      if (size.length > 0) parts.push(size)
    }
    if (kind === "image") {
      var img = LumaHost.run(["identify", "-ping", "-format", "%wx%h", root.path], 6000, 65536)
      var dim = clean(img.stdout).trim()
      if (img.ok && /^[0-9]+x[0-9]+$/.test(dim)) parts.push(dim)
    } else if (kind === "pdf") {
      var pdf = LumaHost.run(["pdfinfo", root.path], 6000, 65536)
      var pages = Preview.parsePdfInfo(pdf.stdout)
      if (pdf.ok && isFinite(pages) && pages > 0) parts.push(pages + " páginas")
    } else if (kind === "video" || kind === "audio") {
      var media = LumaHost.run(["ffprobe", "-v", "error", "-protocol_whitelist", "pipe",
        "-show_entries", "stream=width,height:format=duration",
        "-of", "default=noprint_wrappers=1", root.path], 6000, 65536)
      var meta = Preview.parseFfprobe(media.stdout)
      var dur = Preview.formatDuration(meta.duration)
      if (media.ok && dur.length > 0) parts.push(dur)
      if (media.ok && isFinite(meta.width) && isFinite(meta.height))
        parts.push(meta.width + "x" + meta.height)
    }
    root.info = parts.join(" · ")
    if (kind === "text" || kind === "code" || kind === "other") {
      var result = LumaHost.readText(root.path, 65536)
      if (!result.ok) return
      var clipped = Preview.clipText(clean(result.text), 140)
      root.text = clipped.text
      if (clipped.clipped) root.info += (root.info.length > 0 ? " · " : "")
        + clipped.shown + "/" + clipped.total + " líneas"
    }
  }

  onPathChanged: refresh()
}
