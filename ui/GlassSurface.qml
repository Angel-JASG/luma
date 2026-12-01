import QtQuick
import qs.Commons

// Liquid-glass material for the card. The backdrop blur comes from Hyprland,
// which only blurs the surface of this window; everything here is the material
// drawn on top: a tinted veil, a bright outer rim, a dark inner bevel, a
// specular sheen along the top and a soft light that travels inside.
Item {
  id: root

  property color tint: "transparent"
  property color highlight: "white"
  property color accent: "white"
  property real radius: 0
  property bool sheen: true
  property real sweep: 0

  function replay() {
    root.sweep = 0
    if (root.sheen && !Style.reduceMotion) lightSweep.restart()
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
    duration: Style.duration(7000)
    loops: Animation.Infinite
    running: false
    easing.type: Easing.InOutSine
  }

  Rectangle {
    anchors.fill: parent
    radius: root.radius
    color: root.tint
  }

  // Specular: light pooling under the top edge, the way glass catches a lamp.
  Rectangle {
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    height: Math.max(2, parent.height * 0.55)
    radius: root.radius
    gradient: Gradient {
      GradientStop { position: 0.0; color: Util.alpha(root.highlight, 0.17) }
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
      GradientStop { position: 1.0; color: Util.alpha("#000000", 0.22) }
    }
  }

  // Outer rim: the lit edge. Thicker and brighter than a hairline, which is
  // what makes it read as glass and not as a bordered box.
  Rectangle {
    anchors.fill: parent
    radius: root.radius
    color: "transparent"
    border.width: Math.max(1, Style.space(1))
    border.color: Util.alpha(root.highlight, 0.34)
  }

  // Inner bevel: a dark line just inside the rim, so the edge has thickness.
  Rectangle {
    anchors.fill: parent
    anchors.margins: Math.max(1, Style.space(1))
    radius: Math.max(0, root.radius - Style.space(1))
    color: "transparent"
    border.width: 1
    border.color: Util.alpha("#000000", 0.38)
  }

  // Accent rim: a faint coloured line inside the bevel, the refracted tint.
  Rectangle {
    anchors.fill: parent
    anchors.margins: Math.max(2, Style.space(2))
    radius: Math.max(0, root.radius - Style.space(2))
    color: "transparent"
    border.width: 1
    border.color: Util.alpha(root.accent, 0.18)
  }

  // Light travelling inside the glass, clipped to the card.
  Item {
    id: sweepClip
    anchors.fill: parent
    anchors.margins: Math.max(1, Style.space(1))
    clip: true
    visible: root.sheen

    Rectangle {
      id: band
      width: Math.max(80, root.width * 0.34)
      height: root.height * 2.2
      y: -root.height * 0.6
      rotation: 14
      x: -band.width + (root.width + band.width * 2) * root.sweep
      gradient: Gradient {
        GradientStop { position: 0.0; color: Util.alpha(root.highlight, 0.0) }
        GradientStop { position: 0.5; color: Util.alpha(root.highlight, 0.07) }
        GradientStop { position: 1.0; color: Util.alpha(root.highlight, 0.0) }
      }
    }
  }
}
