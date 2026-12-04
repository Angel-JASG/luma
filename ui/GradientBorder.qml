pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import QtQuick.Effects

// Anillo de borde con degradado cónico. Se pinta con relleno par-impar para
// que el centro quede transparente y la tarjeta se vea a través; el `angle`
// lo anima GlassSurface. GlassSurface usa dos instancias concéntricas, con más
// ancho, más blur y menos opacidad, para dispersar la aureola.
Item {
  id: root

  property var colors: []
  property real angle: 0
  property real radius: 0
  property real ringWidth: 2
  property real expand: 0
  property real ringOpacity: 1
  // 0 = nitido; 0..1 = radio del blur de GPU. El halo ancho lo usa para
  // fundir sus dos cantos con la tarjeta en vez de dejar escalones.
  property real blur: 0
  property int blurMax: 24

  readonly property int colorCount: colors ? colors.length : 0
  readonly property bool active: colorCount >= 2
  readonly property real outerRadius: Math.max(0, radius + expand)

  visible: active && ringOpacity > 0
  opacity: visible ? ringOpacity : 0
  layer.enabled: visible && blur > 0
  layer.effect: MultiEffect {
    blurEnabled: true
    blur: root.blur
    blurMax: root.blurMax
    autoPaddingEnabled: true
    shadowEnabled: false
  }

  function colorAt(index) {
    if (!active) return "transparent"
    return colors[index % colorCount]
  }

  function stopPosition(index) {
    if (colorCount <= 1) return 0
    return index >= colorCount ? 1 : index / colorCount
  }

  // Igual que GlassSurface.roundedRectPath, pero con origen libre para poder
  // encajar el rectángulo interior del anillo en la misma ShapePath.
  function roundedRectPathAt(x, y, w, h, r) {
    if (!(w > 0) || !(h > 0)) return ""
    var rad = Math.max(0, Math.min(r, Math.min(w, h) / 2))
    var x0 = Math.round(x * 100) / 100
    var y0 = Math.round(y * 100) / 100
    var w0 = Math.round(w * 100) / 100
    var h0 = Math.round(h * 100) / 100
    var r0 = Math.round(rad * 100) / 100
    if (r0 <= 0) return "M" + x0 + "," + y0 + " H" + (x0 + w0) + " V" + (y0 + h0) + " H" + x0 + " Z"
    return "M" + (x0 + r0) + "," + y0
      + " H" + (x0 + w0 - r0) + " A" + r0 + "," + r0 + " 0 0 1 " + (x0 + w0) + "," + (y0 + r0)
      + " V" + (y0 + h0 - r0) + " A" + r0 + "," + r0 + " 0 0 1 " + (x0 + w0 - r0) + "," + (y0 + h0)
      + " H" + (x0 + r0) + " A" + r0 + "," + r0 + " 0 0 1 " + x0 + "," + (y0 + h0 - r0)
      + " V" + (y0 + r0) + " A" + r0 + "," + r0 + " 0 0 1 " + (x0 + r0) + "," + y0 + " Z"
  }

  function ringPath(w, h, r, bw) {
    var width = Math.max(0.01, Math.min(bw, Math.min(w, h) / 2 - 0.01))
    return roundedRectPathAt(0, 0, w, h, r) + " "
      + roundedRectPathAt(width, width, w - width * 2, h - width * 2, r - width)
  }

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      fillRule: ShapePath.OddEvenFill
      strokeWidth: 0
      fillGradient: ConicalGradient {
        centerX: root.width / 2
        centerY: root.height / 2
        angle: root.angle
        GradientStop { position: root.stopPosition(0); color: root.colorAt(0) }
        GradientStop { position: root.stopPosition(1); color: root.colorAt(1) }
        GradientStop { position: root.stopPosition(2); color: root.colorAt(2) }
        GradientStop { position: root.stopPosition(3); color: root.colorAt(3) }
        GradientStop { position: root.stopPosition(4); color: root.colorAt(4) }
      }
      PathSvg { path: root.ringPath(root.width, root.height, root.outerRadius, root.ringWidth) }
    }
  }
}
