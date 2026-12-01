// Perimeter of a rounded rectangle, parameterised 0..1, walked clockwise from
// the top-left edge. Used to slide the travelling light around a card border.
// Pure math on purpose: no QML, exercised by tests/borderpath.test.js.

var QUARTER = Math.PI / 2

function clampRadius(width, height, radius) {
  var w = Math.max(0, Number(width) || 0)
  var h = Math.max(0, Number(height) || 0)
  var r = Math.max(0, Number(radius) || 0)
  return Math.min(r, Math.min(w, h) / 2)
}

function perimeterLength(width, height, radius) {
  var r = clampRadius(width, height, radius)
  var w = Math.max(0, Number(width) || 0)
  var h = Math.max(0, Number(height) || 0)
  return 2 * Math.max(0, w - 2 * r) + 2 * Math.max(0, h - 2 * r) + 4 * (QUARTER * r)
}

function arcPoint(cx, cy, r, angle) {
  return { x: cx + r * Math.cos(angle), y: cy + r * Math.sin(angle) }
}

function pointAt(width, height, radius, t) {
  var w = Math.max(0, Number(width) || 0)
  var h = Math.max(0, Number(height) || 0)
  var r = clampRadius(w, h, radius)
  var total = perimeterLength(w, h, r)
  if (total <= 0) return { x: 0, y: 0 }

  var fraction = Number(t) || 0
  fraction = fraction - Math.floor(fraction)
  var d = fraction * total

  var horizontal = Math.max(0, w - 2 * r)
  var vertical = Math.max(0, h - 2 * r)
  var arc = QUARTER * r

  // 1. Top edge, left to right.
  if (d <= horizontal) return { x: r + d, y: 0 }
  d -= horizontal

  // 2. Top-right corner, -90deg to 0deg.
  if (arc > 0 && d <= arc) return arcPoint(w - r, r, r, -QUARTER + d / r)
  d -= arc

  // 3. Right edge, top to bottom.
  if (d <= vertical) return { x: w, y: r + d }
  d -= vertical

  // 4. Bottom-right corner, 0deg to 90deg.
  if (arc > 0 && d <= arc) return arcPoint(w - r, h - r, r, d / r)
  d -= arc

  // 5. Bottom edge, right to left.
  if (d <= horizontal) return { x: w - r - d, y: h }
  d -= horizontal

  // 6. Bottom-left corner, 90deg to 180deg.
  if (arc > 0 && d <= arc) return arcPoint(r, h - r, r, QUARTER + d / r)
  d -= arc

  // 7. Left edge, bottom to top.
  if (d <= vertical) return { x: 0, y: h - r - d }
  d -= vertical

  // 8. Top-left corner, 180deg to 270deg.
  if (arc > 0) return arcPoint(r, r, r, Math.PI + Math.min(d / r, QUARTER))

  return { x: 0, y: 0 }
}
