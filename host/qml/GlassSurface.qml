import QtQuick
import QtQuick.Shapes

// Material configurable del anfitrión F1. Dibuja capas según los tokens del
// tema activo: tinte, borde (hairline/soft/double/dashed/dotted/none), bevel,
// specular, volume, stripe, rim, sheen y borde cónico graduado.
Item {
  id: root
  property var theme: ({})
  property string part: "panel"
  property int radius: 0
  property real pulse: 0

  function group(name) {
    var parts = theme && theme.parts ? theme.parts : {}
    return parts[name] || {}
  }
  function field(name, fallback) {
    var g = group(root.part)
    return g[name] === undefined || g[name] === null ? fallback : g[name]
  }
  function borderField(name, fallback) {
    var b = field("border", {})
    return b && b[name] !== undefined && b[name] !== null ? b[name] : fallback
  }
  function withAlpha(colorValue, amount) {
    var a = Number(amount)
    return Qt.rgba(colorValue.r, colorValue.g, colorValue.b,
      isFinite(a) ? Math.max(0, Math.min(1, a)) : 0)
  }
  function roundedRectPath(w, h, r) {
    var rr = Math.max(0, Math.min(r, Math.min(w, h) / 2))
    if (w <= 0 || h <= 0) return ""
    return "M " + rr + " 0 H " + (w - rr) + " A " + rr + " " + rr + " 0 0 1 " + w + " " + rr
      + " V " + (h - rr) + " A " + rr + " " + rr + " 0 0 1 " + (w - rr) + " " + h
      + " H " + rr + " A " + rr + " " + rr + " 0 0 1 0 " + (h - rr)
      + " V " + rr + " A " + rr + " " + rr + " 0 0 1 " + rr + " 0 Z"
  }

  readonly property color tint: field("background", "transparent")
  readonly property color borderColor: borderField("color", "transparent")
  readonly property int borderWidth: Number(borderField("width", 0)) || 0
  readonly property int borderInset: Math.max(0, Number(borderField("inset", 0)) || 0)
  readonly property string borderStyle: String(borderField("style", "hairline"))
  readonly property bool isPanel: root.part === "panel"
  readonly property real specularAlpha: isPanel ? (Number(theme.specularAlpha) || 0) : 0
  readonly property real bevelAlpha: isPanel ? (Number(theme.innerBevelAlpha) || 0) : 0
  readonly property real volumeAlpha: isPanel ? (Number(theme.volumeAlpha) || 0) : 0
  readonly property bool sheen: isPanel && Boolean(theme.sheen)
  readonly property real sweepGain: isPanel ? (Number(theme.sweepGain) || 0) : 0
  readonly property color stripe: isPanel ? (theme.stripeTint || "transparent") : "transparent"
  readonly property bool glow: isPanel && (Number(theme.glowMs) || 0) > 0
  readonly property color rimColor: isPanel ? (theme.rimTint || root.borderColor) : "transparent"
  readonly property real rimAlpha: isPanel ? (Number(theme.rimAlpha) || 0) : 0
  readonly property var gradientColors: isPanel && Array.isArray(theme.borderGradientColors)
    ? theme.borderGradientColors : []
  readonly property bool gradientBorder: root.gradientColors.length >= 2
  readonly property int gradientSpeed: Math.max(1, Number(theme.borderGradientSpeed) || 6000)
  readonly property real gradientGlow: Number(theme.borderGradientGlow) || 0
  readonly property real sweepPeak: Math.max(0.002, Math.min(0.998, root.pulse))
  readonly property real sweepAlpha: Math.sin(Math.PI * root.sweepPeak) * root.sweepGain
  readonly property color grad0: gradientColors.length > 0 ? gradientColors[0] : borderColor
  readonly property color grad1: gradientColors.length > 1 ? gradientColors[1] : grad0
  readonly property color grad2: gradientColors.length > 2 ? gradientColors[2] : grad1
  readonly property color grad3: gradientColors.length > 3 ? gradientColors[3] : grad2

  NumberAnimation on pulse {
    from: 0
    to: 1
    duration: 6400
    loops: Animation.Infinite
    running: root.sheen
  }

  NumberAnimation on pulse {
    from: 0
    to: 1
    duration: Math.max(200, Number(root.theme.glowMs) || 4200)
    loops: Animation.Infinite
    running: root.glow && !root.sheen
    easing.type: Easing.InOutSine
  }

  Timer {
    interval: 50
    repeat: true
    running: root.gradientBorder && root.gradientSpeed > 0
    onTriggered: root.gradientAngle = (root.gradientAngle + 360 * interval / root.gradientSpeed) % 360
  }
  property real gradientAngle: 0

  // Halos del borde graduado: dos anillos apilados con opacidad decreciente.
  Shape {
    anchors.fill: parent
    anchors.margins: -24
    visible: root.gradientBorder && root.gradientGlow > 0
    opacity: Math.min(1, root.gradientGlow * 0.30)
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: 0
      fillRule: ShapePath.OddEvenFill
      fillGradient: ConicalGradient {
        centerX: width / 2; centerY: height / 2; angle: root.gradientAngle
        GradientStop { position: 0.0; color: root.grad0 }
        GradientStop { position: 0.33; color: root.grad1 }
        GradientStop { position: 0.66; color: root.grad2 }
        GradientStop { position: 1.0; color: root.grad0 }
      }
      PathSvg {
        path: root.roundedRectPath(width, height, root.radius + 24) + " "
          + root.roundedRectPath(Math.max(0, width - 84), Math.max(0, height - 84),
            Math.max(0, root.radius))
      }
    }
  }

  Shape {
    anchors.fill: parent
    anchors.margins: -14
    visible: root.gradientBorder && root.gradientGlow > 0
    opacity: Math.min(1, root.gradientGlow * 0.60)
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: 0
      fillRule: ShapePath.OddEvenFill
      fillGradient: ConicalGradient {
        centerX: width / 2; centerY: height / 2; angle: root.gradientAngle
        GradientStop { position: 0.0; color: root.grad0 }
        GradientStop { position: 0.33; color: root.grad1 }
        GradientStop { position: 0.66; color: root.grad2 }
        GradientStop { position: 1.0; color: root.grad0 }
      }
      PathSvg {
        path: root.roundedRectPath(width, height, root.radius + 14) + " "
          + root.roundedRectPath(Math.max(0, width - 64), Math.max(0, height - 64),
            Math.max(0, root.radius))
      }
    }
  }

  Rectangle {
    anchors.fill: parent
    radius: root.radius
    color: root.tint
  }

  Rectangle {
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    height: Math.max(2, parent.height * 0.55)
    radius: root.radius
    visible: root.specularAlpha > 0
    gradient: Gradient {
      GradientStop { position: 0.0; color: root.withAlpha("#ffffff", root.specularAlpha) }
      GradientStop { position: 0.30; color: root.withAlpha("#ffffff", 0.04) }
      GradientStop { position: 1.0; color: "transparent" }
    }
  }

  Rectangle {
    anchors.bottom: parent.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    height: Math.max(2, parent.height * 0.4)
    radius: root.radius
    visible: root.volumeAlpha > 0
    gradient: Gradient {
      GradientStop { position: 0.0; color: "transparent" }
      GradientStop { position: 1.0; color: root.withAlpha("#000000", root.volumeAlpha) }
    }
  }

  // Efectos de fondo declarados por el tema (scanlines / matrix), acotados.
  Repeater {
    model: (root.isPanel && root.theme.background && root.theme.background.effect
      && Number(root.theme.background.effect.opacity) > 0) ? 24 : 0
    Rectangle {
      x: 0
      y: (parent.height - 24) * index / 24
      width: parent.width
      height: root.theme.background.effect.type === "scanlines" ? 1 : 2
      color: root.theme.background.tint || root.accent
      opacity: Number(root.theme.background.opacity || 1)
        * Number(root.theme.background.effect.opacity || 0.15) * 0.5
    }
  }

  Rectangle {
    anchors.fill: parent
    anchors.margins: root.borderInset
    radius: Math.max(0, root.radius - root.borderInset)
    color: "transparent"
    visible: !root.gradientBorder && root.borderStyle !== "none"
      && root.borderStyle !== "dashed" && root.borderStyle !== "dotted"
      && root.borderWidth > 0
    border.width: root.borderStyle === "soft" ? Math.max(2, root.borderWidth)
      : Math.max(1, root.borderWidth)
    border.color: root.withAlpha(root.borderColor,
      root.borderStyle === "soft" ? 0.8 : 1)
  }

  // `double`: línea interior paralela al borde exterior.
  Rectangle {
    anchors.fill: parent
    anchors.margins: Math.max(root.borderInset + 2, 3)
    radius: Math.max(0, root.radius - root.borderInset - 2)
    color: "transparent"
    visible: !root.gradientBorder && root.borderStyle === "double" && root.borderWidth > 0
    border.width: 1
    border.color: root.withAlpha(root.borderColor, 0.45)
  }

  Shape {
    anchors.fill: parent
    anchors.margins: root.borderInset
    visible: !root.gradientBorder
      && (root.borderStyle === "dashed" || root.borderStyle === "dotted")
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: Math.max(1, root.borderWidth)
      strokeColor: root.borderColor
      fillColor: "transparent"
      strokeStyle: ShapePath.DashLine
      dashPattern: root.borderStyle === "dotted" ? [1, 2] : [6, 4]
      PathSvg {
        path: root.roundedRectPath(root.width - root.borderInset * 2,
          root.height - root.borderInset * 2, Math.max(0, root.radius - root.borderInset))
      }
    }
  }

  Rectangle {
    anchors.fill: parent
    anchors.margins: 1
    radius: Math.max(0, root.radius - 1)
    color: "transparent"
    visible: root.bevelAlpha > 0 && root.borderStyle !== "none"
      && root.borderStyle !== "soft" && root.borderStyle !== "dashed"
      && root.borderStyle !== "dotted" && !root.gradientBorder
    border.width: 1
    border.color: root.withAlpha("#000000", root.bevelAlpha)
  }

  Rectangle {
    anchors.fill: parent
    anchors.margins: 2
    radius: Math.max(0, root.radius - 2)
    color: "transparent"
    visible: root.rimAlpha > 0 && root.borderStyle !== "dashed"
      && root.borderStyle !== "dotted" && !root.gradientBorder
    border.width: 1
    border.color: root.withAlpha(root.rimColor,
      root.rimAlpha + (root.glow ? 0.14 * Math.sin(Math.PI * root.pulse) : 0))
  }

  Rectangle {
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    height: 1
    visible: root.stripe.a > 0.002
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0.0; color: root.withAlpha(root.stripe, 0.55) }
      GradientStop { position: 0.45; color: root.withAlpha(root.stripe, 0.22) }
      GradientStop { position: 1.0; color: "transparent" }
    }
  }

  Shape {
    anchors.fill: parent
    visible: root.sheen && root.sweepAlpha > 0.001
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: 0
      fillColor: "transparent"
      fillGradient: LinearGradient {
        x1: 0; y1: 0; x2: root.width; y2: 0
        GradientStop { position: Math.max(0, root.sweepPeak - 0.22); color: "transparent" }
        GradientStop { position: root.sweepPeak; color: root.withAlpha("#ffffff", root.sweepAlpha) }
        GradientStop { position: Math.min(1, root.sweepPeak + 0.22); color: "transparent" }
      }
      PathSvg { path: root.roundedRectPath(root.width, root.height, root.radius) }
    }
  }

  Shape {
    anchors.fill: parent
    visible: root.gradientBorder
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeWidth: 0
      fillRule: ShapePath.OddEvenFill
      fillGradient: ConicalGradient {
        centerX: root.width / 2
        centerY: root.height / 2
        angle: root.gradientAngle
        GradientStop { position: 0.0; color: root.grad0 }
        GradientStop { position: 0.25; color: root.grad1 }
        GradientStop { position: 0.5; color: root.grad2 }
        GradientStop { position: 0.75; color: root.grad3 }
        GradientStop { position: 1.0; color: root.grad0 }
      }
      PathSvg {
        path: root.roundedRectPath(root.width, root.height, root.radius)
          + " " + root.roundedRectPath(root.width - Math.max(2, root.borderWidth) * 2,
            root.height - Math.max(2, root.borderWidth) * 2,
            Math.max(0, root.radius - Math.max(2, root.borderWidth)))
      }
    }
  }
}
