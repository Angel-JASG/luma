// Maps application-library rows to the flat shape the result list renders.
// The three accessors are injected so this stays free of QML and testable.

function toRows(rawRows, entryName, entrySubtext, iconSource) {
  var out = []
  var rows = Array.isArray(rawRows) ? rawRows : []
  for (var i = 0; i < rows.length; i++) {
    var entry = rows[i] && rows[i].entry ? rows[i].entry : null
    if (!entry) continue
    var id = String(entry.id || "")
    if (id.length === 0) continue
    out.push({
      kind: "app",
      id: id,
      name: String(entryName ? entryName(entry) : (entry.name || id)),
      subtext: String(entrySubtext ? entrySubtext(entry) : ""),
      icon: String(iconSource ? iconSource(entry.icon) : "")
    })
  }
  return out
}

function clampIndex(index, count) {
  var n = Number(count) || 0
  if (n <= 0) return 0
  var i = Math.floor(Number(index) || 0)
  if (i < 0) return 0
  if (i > n - 1) return n - 1
  return i
}
