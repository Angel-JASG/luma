import QtQuick
import QtQuick.Shapes
import qs.Commons

// Liquid-glass material for the card. The backdrop blur comes from Hyprland,
// which only blurs the surface of this window; everything here is the material
// drawn on top: a tinted veil, a bright outer rim, a dark inner bevel, a
// specular sheen along the top and a soft light that travels inside.
Item {
  id: root

  property color tint: "transparent"
  property var background: null
  property url backgroundSource: ""
  property bool backgroundAnimations: true
  property color highlight: "white"
  property color borderColor: "white"
  property color accent: "white"
  property real radius: 0
  property bool sheen: true
  property real sweep: 0
  property real borderAlpha: 0.30
  property real specularAlpha: 0.17
  property real bevelAlpha: 0.38
  property bool glow: true
  property real pulse: 0
  property int glowMs: 4200
  property var borderKeyframes: []
  property string borderLoop: "none"
  property real borderPhase: 0
  property real borderWidth: 1
  property real borderInset: 0
  // Pulso de una acción (teclear, resolver, ejecutar). Es un latido corto que
  // se suma al borde; no reemplaza el glow lento del tema.
  property real actionPulse: 0
  property real actionIntensity: 0
  property color actionColor: accent
  property int actionDuration: 160
  readonly property real actionAlpha:
    root.actionIntensity * Math.sin(Math.PI * Math.max(0, Math.min(1, root.actionPulse)))
  // Optional multi-colour border: a conic gradient ring that rotates. The
  // solid border is hidden while it is active; `borderGradientSpeed` is one
  // full turn in milliseconds (0 = static).
  property var borderGradientColors: []
  property int borderGradientSpeed: 0
  property real borderGradientGlow: 0
  property real gradientAngle: 0
  property real gradientGlowAngle: 0
  // The windows stop the turn while they are hidden: a rotating conic gradient
  // is expensive on modest iGPUs and must not tick behind a closed launcher.
  property bool gradientRunning: true
  readonly property bool gradientBorder: root.borderGradientColors
    && root.borderGradientColors.length >= 2
  // Optional identity: a rim colour of its own and a one-pixel accent stripe
  // along the top edge (the Raycast banner, reduced to a line).
  property color rimColor: accent
  property color stripe: "transparent"
  property real volumeAlpha: 0.22
  // How bright the travelling highlight gets; themes raise it for a wetter glass.
  property real sweepGain: 0.07
  // Base alpha of the refracted accent rim; themes tune it with the glow opacity.
  property real rimAlpha: 0.10
  // hairline: one thin lit edge. soft: two pixels, no bevel. double: edge plus
  // an inner line. none: no border at all, the surface ends where the tint ends.
  property string borderStyle: "hairline"
  // The refracted accent line belongs to themes with light tricks; a flat theme
  // must not get an extra coloured ring it never asked for.
  property bool rimVisible: false

  // The light fades in and out across the lap (sin), so the loop restart is
  // invisible and the band never sits parked on an edge.
  readonly property real sweepPeak: Math.max(0.002, Math.min(0.998, root.sweep))
  readonly property real sweepStart: Math.max(0, root.sweepPeak - 0.22)
  readonly property real sweepEnd: Math.min(1, root.sweepPeak + 0.22)
  readonly property real sweepAlpha: Math.max(0, Math.sin(Math.PI * Math.max(0, Math.min(1, root.sweep)))) * root.sweepGain
  readonly property string roundedPath: root.roundedRectPath(root.width, root.height, root.radius)
  readonly property real frameAlpha: root.borderKeyframes.length >= 2
    && root.borderLoop !== "none" && root.glowMs > 0 && !Style.reduceMotion
    ? root.frameAlphaAt(root.borderPhase) : 1

  function frameAlphaAt(phase) {
    var frames = root.borderKeyframes
    if (!frames || frames.length < 2) return 1
    var at = Math.max(0, Math.min(100, Number(phase) * 100))
    for (var i = 1; i < frames.length; i++) {
      var previous = frames[i - 1]
      var next = frames[i]
      if (at > next.at) continue
      var span = Number(next.at) - Number(previous.at)
      var t = span > 0 ? (at - Number(previous.at)) / span : 0
      return Number(previous.opacity) + (Number(next.opacity) - Number(previous.opacity)) * t
    }
    return Number(frames[frames.length - 1].opacity)
  }

  function roundedRectPath(w, h, r) {
    if (!(w > 0) || !(h > 0)) return ""
    var rad = Math.max(0, Math.min(r, Math.min(w, h) / 2))
    var w0 = Math.round(w * 100) / 100
    var h0 = Math.round(h * 100) / 100
    var r0 = Math.round(rad * 100) / 100
    if (r0 <= 0) return "M0,0 H" + w0 + " V" + h0 + " H0 Z"
    return "M" + r0 + ",0 H" + (w0 - r0) + " A" + r0 + "," + r0 + " 0 0 1 " + w0 + "," + r0
      + " V" + (h0 - r0) + " A" + r0 + "," + r0 + " 0 0 1 " + (w0 - r0) + "," + h0
      + " H" + r0 + " A" + r0 + "," + r0 + " 0 0 1 0," + (h0 - r0)
      + " V" + r0 + " A" + r0 + "," + r0 + " 0 0 1 " + r0 + ",0 Z"
  }

  // The travelling light has no end state: it is stopped when the launcher
  // closes instead of ticking under a hidden surface forever.
  function stop() {
    lightSweep.stop()
    root.sweep = 0
  }

  function replay() {
    root.sweep = 0
    if (root.sheen && !Style.reduceMotion) lightSweep.restart()
  }

  function triggerAction(intensity, duration, tint) {
    if (Style.reduceMotion) return
    var amount = Number(intensity)
    if (!isFinite(amount)) amount = 0.15
    root.actionIntensity = Math.max(0, Math.min(1, amount))
    root.actionColor = tint ? tint : root.accent
    root.actionDuration = Math.max(1, Math.round(Number(duration) || 160))
    root.actionPulse = 0
    actionPulseAnimation.restart()
  }

  // Progress-driven, not from/to: from/to bindings are captured when the
  // animation starts, and on the first open the card has no width yet, which
  // made the first lap start slow, stall and vanish.
  NumberAnimation {
    id: lightSweep
    target: root
    property: "sweep"
    from: 0
    to: 1
    duration: Style.duration(6400)
    loops: Animation.Infinite
    running: false
    easing.type: Easing.Linear
  }

  SequentialAnimation {
    id: actionPulseAnimation
    NumberAnimation {
      target: root
      property: "actionPulse"
      from: 0
      to: 1
      duration: Math.max(1, Math.round(root.actionDuration / 2))
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: root
      property: "actionPulse"
      to: 0
      duration: Math.max(1, Math.round(root.actionDuration / 2))
      easing.type: Easing.InCubic
    }
  }

  // 20 fps for the sharp ring is enough for a slow glow and is much lighter on
  // an iGPU than 60 fps. The blurred aura only drifts 6 degrees per second: it
  // is ambient light, not the moving highlight, and at 1 fps the blur is cheap.
  Timer {
    interval: 50
    repeat: true
    running: root.gradientBorder && root.borderGradientSpeed > 0
      && root.gradientRunning && !Style.reduceMotion
    onTriggered: {
      root.gradientAngle = (root.gradientAngle
        + 360 * interval / Math.max(1, root.borderGradientSpeed)) % 360
    }
  }
  Timer {
    interval: 1000
    repeat: true
    running: root.gradientBorder && root.borderGradientSpeed > 0
      && root.gradientRunning && !Style.reduceMotion
    onTriggered: root.gradientGlowAngle = (root.gradientGlowAngle + 6) % 360
  }

  // Two halos: a wide, very soft one for dispersion and a tighter one that
  // keeps the colour close to the edge. Both live behind the tint; the window
  // reserves glowPad so the blur fades out instead of being cut by the surface.
  GradientBorder {
    anchors.fill: parent
    anchors.margins: -24
    colors: root.borderGradientColors
    angle: root.gradientGlowAngle
    radius: root.radius
    ringWidth: Math.max(1, root.borderWidth) + 42
    expand: 24
    ringOpacity: Math.min(1, root.borderGradientGlow * root.frameAlpha * 0.30
      + root.actionAlpha * 0.35)
    blur: 1.0
    blurMax: 48
  }

  GradientBorder {
    anchors.fill: parent
    anchors.margins: -14
    colors: root.borderGradientColors
    angle: root.gradientGlowAngle
    radius: root.radius
    ringWidth: Math.max(1, root.borderWidth) + 28
    expand: 14
    ringOpacity: Math.min(1, root.borderGradientGlow * root.frameAlpha * 0.60
      + root.actionAlpha * 0.65)
    blur: 1.0
    blurMax: 32
  }

  Rectangle {
    anchors.fill: parent
    radius: root.radius
    color: root.tint
  }

  ThemeBackground {
    anchors.fill: parent
    radius: root.radius
    active: root.background !== null
    background: root.background
    source: root.backgroundSource
    tint: root.background && String(root.background.tint || "").length > 0
      ? root.background.tint : "transparent"
    effectColor: root.accent
    animationsEnabled: root.backgroundAnimations
  }

  // Specular: light pooling under the top edge, the way glass catches a lamp.
  Rectangle {
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    height: Math.max(2, parent.height * 0.55)
    radius: root.radius
    gradient: Gradient {
      GradientStop { position: 0.0; color: Util.alpha(root.highlight, root.specularAlpha) }
      GradientStop { position: 0.30; color: Util.alpha(root.highlight, 0.04) }
      GradientStop { position: 1.0; color: Util.alpha(root.highlight, 0.0) }
    }
  }

  // Volume: the lower inside of a lens is always a little darker.
  Rectangle {
    anchors.bottom: parent.bottom
    anchors.left: parent.left
    anchors.right: parent.right
    height: Math.max(2, parent.height * 0.4)
    radius: root.radius
    gradient: Gradient {
      GradientStop { position: 0.0; color: Util.alpha("#000000", 0.0) }
      GradientStop { position: 1.0; color: Util.alpha("#000000", root.volumeAlpha) }
    }
  }

  // Outer rim: the lit edge. Thicker and brighter than a hairline, which is
  // what makes it read as glass and not as a bordered box.
  Rectangle {
    anchors.fill: parent
    anchors.margins: Math.max(0, root.borderInset)
    radius: root.radius
    color: "transparent"
    visible: !root.gradientBorder && root.borderStyle !== "none"
      && root.borderStyle !== "dashed" && root.borderStyle !== "dotted"
    border.width: root.borderStyle === "soft"
      ? Math.max(2, root.borderWidth) : Math.max(1, root.borderWidth)
    border.color: Util.alpha(root.borderColor,
      Math.min(1, (root.borderStyle === "soft" ? root.borderAlpha * 0.8 : root.borderAlpha)
        * root.frameAlpha + root.actionAlpha))
  }

  // Breath: one slow, undirected swell of the accent rim. No travelling light,
  // no direction to follow, nothing that pulls the eye while you read.
  NumberAnimation on pulse {
    from: 0
    to: 1
    duration: Style.duration(root.glowMs)
    loops: Animation.Infinite
    running: root.glow && root.glowMs > 0 && !Style.reduceMotion
    easing.type: Easing.InOutSine
  }

  NumberAnimation on borderPhase {
    from: 0
    to: 1
    duration: Math.max(1, Style.duration(root.glowMs))
    loops: root.borderLoop === "once" ? 1 : Animation.Infinite
    running: root.borderKeyframes.length >= 2 && root.borderLoop !== "none"
      && root.glowMs > 0 && !Style.reduceMotion
    easing.type: Easing.Linear
  }

  // Inner bevel: a dark line just inside the rim, so the edge has thickness.
  Rectangle {
    anchors.fill: parent
    anchors.margins: Math.max(1, Style.space(1))
    radius: Math.max(0, root.radius - Style.space(1))
    color: "transparent"
    visible: !root.gradientBorder && root.borderStyle !== "none"
      && root.borderStyle !== "soft" && root.borderStyle !== "dashed"
      && root.borderStyle !== "dotted" && root.bevelAlpha > 0
    border.width: 1
    border.color: Util.alpha("#000000", root.bevelAlpha)
  }

  // Accent rim: a faint coloured line inside the bevel, the refracted tint.
  Rectangle {
    anchors.fill: parent
    anchors.margins: Math.max(2, Style.space(2))
    radius: Math.max(0, root.radius - Style.space(2))
    color: "transparent"
    visible: !root.gradientBorder && root.borderStyle !== "none"
      && root.borderStyle !== "dashed" && root.borderStyle !== "dotted" && root.rimVisible
    border.width: 1
    border.color: Util.alpha(root.rimColor,
      Math.min(1, (root.glow ? root.rimAlpha + 0.14 * Math.sin(Math.PI * root.pulse) : root.rimAlpha)
        * root.frameAlpha + root.actionAlpha))
  }

  // Bent border: dashed or dotted. It uses the same rounded silhouette as the
  // glass, so the pattern follows the corners instead of a rectangle.
  Shape {
    anchors.fill: parent
    anchors.margins: Math.max(0, root.borderInset)
    visible: !root.gradientBorder
      && (root.borderStyle === "dashed" || root.borderStyle === "dotted")
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeWidth: Math.max(1, root.borderWidth)
      strokeColor: Util.alpha(root.borderColor, root.borderAlpha * root.frameAlpha)
      fillColor: "transparent"
      strokeStyle: ShapePath.DashLine
      dashPattern: root.borderStyle === "dotted" ? [1, 2] : [6, 4]
      PathSvg { path: root.roundedRectPath(root.width - root.borderInset * 2, root.height - root.borderInset * 2, Math.max(0, root.radius - root.borderInset)) }
    }
  }

  // Identity stripe: two pixels of the theme's own colour fading to nothing,
  // so a theme can sign the card without tinting the whole surface.
  Rectangle {
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    height: Math.max(1, Style.space(1))
    radius: root.radius
    visible: !root.gradientBorder && String(root.stripe) !== "#00000000" && root.stripe.a > 0
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0.0; color: Util.alpha(root.stripe, 0.55) }
      GradientStop { position: 0.45; color: Util.alpha(root.stripe, 0.22) }
      GradientStop { position: 1.0; color: Util.alpha(root.stripe, 0.0) }
    }
  }

  // Light travelling inside the glass. It is the fill of a rounded shape, so
  // it cannot paint outside the silhouette: a rotated band clipped to a
  // rectangle did exactly that at the corners.
  Shape {
    anchors.fill: parent
    visible: root.sheen
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeWidth: 0
      fillColor: "transparent"
      fillGradient: LinearGradient {
        x1: 0
        y1: 0
        x2: root.width
        y2: 0

        GradientStop { position: root.sweepStart; color: Util.alpha(root.highlight, 0.0) }
        GradientStop { position: root.sweepPeak; color: Util.alpha(root.highlight, root.sweepAlpha) }
        GradientStop { position: root.sweepEnd; color: Util.alpha(root.highlight, 0.0) }
      }

      PathSvg { path: root.roundedPath }
    }
  }

  // Latido de acción: un anillo corto con el color que declaró el tema.
  Rectangle {
    anchors.fill: parent
    anchors.margins: Math.max(0, root.borderInset)
    radius: root.radius
    color: "transparent"
    visible: root.actionAlpha > 0
    border.width: Math.max(1, root.borderWidth)
    border.color: Util.alpha(root.actionColor, root.actionAlpha)
  }

  // Sharp, fully saturated edge on top of the glass.
  GradientBorder {
    anchors.fill: parent
    colors: root.borderGradientColors
    angle: root.gradientAngle
    radius: root.radius
    ringWidth: Math.max(1, root.borderWidth)
    expand: 0
    ringOpacity: Math.min(1, root.frameAlpha + root.actionAlpha)
  }
}
