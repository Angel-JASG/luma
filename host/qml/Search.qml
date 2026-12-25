import QtQuick
import "../DesktopApps.js" as DesktopApps
import "../../core/Files.js" as Files
import "../../core/Preview.js" as Preview

// Búsqueda independiente sobre LumaHost.run, limitada a searchRoots().
Item {
  id: root
  property string query: ""
  property var rows: []
  property int limit: 40
  property bool searchEnabled: true
  // Los .desktop se leen una vez al arrancar, no en cada pulsación.
  property var apps: DesktopApps.toRows(LumaHost.desktopApps(), "", 400)

  Timer {
    id: debounce
    interval: 150
    onTriggered: root.refresh()
  }

  function clean(value) {
    return Preview.sanitizeText(String(value || "")).replace(/[\u202A-\u202E\u2066-\u2069]/g, "")
  }

  function refresh() {
    if (!root.searchEnabled) {
      root.rows = []
      return
    }
    var text = String(root.query || "").trim()
    if (text.length === 0) {
      root.rows = []
      return
    }
    var all = []
    var roots = LumaHost.searchRoots()
    for (var i = 0; i < roots.length; i++) {
      var prefix = roots[i] + "/"
      var result = LumaHost.run(Files.buildArgv(text, roots[i]), 6000, 65536)
      if (!result.ok) continue
      var found = Files.parseOutput(result.stdout, roots[i])
      for (var j = 0; j < found.length; j++) {
        if (String(found[j].path || "").indexOf(prefix) !== 0) continue
        all.push(found[j])
      }
    }
    var ranked = Files.rank(all, text, root.limit)
    var out = DesktopApps.toRows(root.apps, text, Math.min(12, root.limit))
    for (var k = 0; k < ranked.length && out.length < root.limit; k++) {
      out.push({
        kind: "file",
        name: clean(ranked[k].name),
        relative: clean(ranked[k].relative),
        path: clean(ranked[k].path)
      })
    }
    root.rows = out
  }

  signal picked(string path)
  onQueryChanged: debounce.restart()
}
