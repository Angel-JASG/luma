import QtQuick
import "../../core/Preview.js" as Preview

// Vista previa de texto de solo lectura, tope de 64 KB y sin ejecutar archivos.
Item {
  id: root
  property string path: ""
  property string text: ""
  property string info: ""
  property bool previewEnabled: true

  function refresh() {
    if (!root.previewEnabled || root.path.length === 0) {
      root.text = ""
      root.info = ""
      return
    }
    var result = LumaHost.readText(root.path, 65536)
    if (!result.ok) {
      root.text = ""
      root.info = String(result.error || "")
      return
    }
    var clean = Preview.sanitizeText(String(result.text || ""))
      .replace(/[\u202A-\u202E\u2066-\u2069]/g, "")
    var clipped = Preview.clipText(clean, 140)
    root.text = clipped.text
    root.info = clipped.clipped
      ? clipped.shown + " / " + clipped.total + " líneas" : ""
  }

  onPathChanged: refresh()
}
