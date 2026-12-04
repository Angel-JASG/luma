pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import qs.Commons

// Fondo opcional de un tema. La imagen vive en assets/ del propio tema y se
// pinta por debajo del specular/borde de GlassSurface, nunca encima del texto.
Item {
  id: root

  property var background: null
  property url source: ""
  property color tint: "transparent"
  property color effectColor: "white"
  property bool active: false
  property bool animationsEnabled: true
  property real radius: 0

  readonly property var bg: root.background || ({})
  readonly property bool hasImage: root.active && String(root.source) !== ""
  readonly property bool animatedImage: root.hasImage && root.bg.animated === true
    && /\.(gif|webp)$/i.test(String(root.bg.image || "")) && root.bg.fit !== "tile"
  readonly property real blur: Number(root.bg.blur) || 0
  readonly property real dim: Number(root.bg.dim) || 0
  readonly property real imageOpacity: root.bg.opacity !== undefined ? Number(root.bg.opacity) : 1
  readonly property string motion: String(root.bg.motion || "none")
  readonly property int speed: Number(root.bg.speed) || 18000
  readonly property var effect: root.bg.effect || null
  readonly property bool running: root.active && root.animationsEnabled && !Style.reduceMotion

  property real motionX: 0
  property real motionY: 0
  property real motionScale: 1

  visible: root.active && (root.hasImage || root.effect !== null)
  clip: true

  function fillMode() {
    var fit = String(root.bg.fit || "cover")
    if (fit === "contain") return Image.PreserveAspectFit
    if (fit === "tile") return Image.Tile
    if (fit === "stretch") return Image.Stretch
    return Image.PreserveAspectCrop
  }

  function horizontalAlignment() {
    var position = String(root.bg.position || "center")
    if (position === "left") return Image.AlignLeft
    if (position === "right") return Image.AlignRight
    return Image.AlignHCenter
  }

  function verticalAlignment() {
    var position = String(root.bg.position || "center")
    if (position === "top") return Image.AlignTop
    if (position === "bottom") return Image.AlignBottom
    return Image.AlignVCenter
  }

  Item {
    id: media
    anchors.fill: parent
    x: root.motionX
    y: root.motionY
    scale: root.motionScale

    Image {
      id: still
      anchors.fill: parent
      source: root.hasImage && !root.animatedImage ? root.source : ""
      sourceSize.width: root.bg.fit === "tile" ? 0 : 1920
      sourceSize.height: root.bg.fit === "tile" ? 0 : 1080
      fillMode: root.fillMode()
      horizontalAlignment: root.horizontalAlignment()
      verticalAlignment: root.verticalAlignment()
      asynchronous: true
      opacity: root.imageOpacity
      visible: source !== ""
      layer.enabled: visible && root.blur > 0
      layer.effect: MultiEffect {
        blurEnabled: true
        blur: Math.min(1, root.blur / 32) * 0.9
        blurMax: 32
        autoPaddingEnabled: true
        shadowEnabled: false
      }
    }

    AnimatedImage {
      anchors.fill: parent
      source: root.animatedImage ? root.source : ""
      sourceSize.width: 1920
      sourceSize.height: 1080
      fillMode: root.fillMode()
      horizontalAlignment: root.horizontalAlignment()
      verticalAlignment: root.verticalAlignment()
      asynchronous: true
      opacity: root.imageOpacity
      visible: source !== ""
      playing: root.running
      layer.enabled: visible && root.blur > 0
      layer.effect: MultiEffect {
        blurEnabled: true
        blur: Math.min(1, root.blur / 32) * 0.9
        blurMax: 32
        autoPaddingEnabled: true
        shadowEnabled: false
      }
    }
  }

  Rectangle {
    anchors.fill: parent
    visible: String(root.bg.tint || "").length > 0
    color: String(root.bg.tint || "").length > 0 ? root.bg.tint : "transparent"
  }

  Rectangle {
    anchors.fill: parent
    color: "#000000"
    opacity: root.dim
  }

  MatrixRain {
    anchors.fill: parent
    visible: root.effect !== null && String(root.effect.type) === "matrix"
    color: String(root.effect && root.effect.color || "").length > 0
      ? root.effect.color : root.effectColor
    strength: root.effect ? Number(root.effect.opacity) : 0.18
    density: root.effect ? Number(root.effect.density) : 26
    speed: root.effect ? Number(root.effect.speed) : 9000
    running: root.running && visible
  }

  Repeater {
    model: root.effect !== null && String(root.effect.type) === "scanlines"
      ? Math.max(1, Math.floor(root.height / 3)) : 0

    delegate: Rectangle {
      required property int index
      width: root.width
      height: 1
      y: index * 3
      color: String(root.effect && root.effect.color || "").length > 0
        ? root.effect.color : root.effectColor
      opacity: root.effect ? Number(root.effect.opacity) : 0.18
    }
  }

  HoverHandler {
    id: hover
    enabled: root.running && root.motion === "parallax"
    onPointChanged: {
      if (!enabled || root.width <= 0 || root.height <= 0) return
      root.motionX = (hover.point.position.x / root.width - 0.5) * -Style.space(16)
      root.motionY = (hover.point.position.y / root.height - 0.5) * -Style.space(16)
    }
  }

  SequentialAnimation {
    running: root.running && root.motion === "kenburns"
    loops: Animation.Infinite
    NumberAnimation {
      target: root
      property: "motionScale"
      from: 1
      to: 1.06
      duration: Math.max(1, root.speed)
      easing.type: Easing.InOutSine
    }
    NumberAnimation {
      target: root
      property: "motionScale"
      from: 1.06
      to: 1
      duration: Math.max(1, root.speed)
      easing.type: Easing.InOutSine
    }
  }

  Component.onCompleted: {
    if (root.motion !== "kenburns") root.motionScale = 1
  }
}
