import QtQuick
import qs.Commons

// Liquid-glass material for the card: a tinted veil over the compositor's blur,
// a specular sheen along the top, a soft inner rim in the accent and a slow
// light sweep. The backdrop blur itself comes from Hyprland (see `luma
// setup-blur`); a Wayland client cannot sample what is behind it, so the
// material is drawn, not refracted.
Item {
  id: root

  property color tint: "transparent"
  property color highlight: "white"
  property color accent: "white"
  property real radius: 0
  property bool sheen: true

  function replay() {
    band.x = -band.width * 1.2
    if (root.sheen && !Style.reduceMotion) sweep.restart()
  }

  Rectangle {
    anchors.fill: parent
    radius: root.radius
    color: root.tint
  }

  // Specular: light pooling along the top edge, the way glass catches a lamp.
  Rectangle {
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.right: parent.right
    height: Math.max(2, parent.height * 0.5)
    radius: root.radius
    gradient: Gradient {
      GradientStop { position: 0.0; color: Util.alpha(root.highlight, 0.14) }
      GradientStop { position: 0.45; color: Util.alpha(root.highlight, 0.02) }
      GradientStop { position: 1.0; color: Util.alpha(root.highlight, 0.0) }
    }
  }

  // Inner rim: a hairline of accent just inside the card edge, which is what
  // makes the surface read as a lens instead of a flat panel.
  Rectangle {
    anchors.fill: parent
    anchors.margins: Math.max(1, Style.space(1))
    radius: Math.max(0, root.radius - 1)
    color: "transparent"
    border.width: 1
    border.color: Util.alpha(root.accent, 0.24)
  }

  // Sheen: one soft band crossing the card, slow enough to feel like light and
  // not like a loading bar. Static when the user reduces motion.
  Item {
    id: sweepClip
    anchors.fill: parent
    anchors.margins: 1
    clip: true
    visible: root.sheen

    Rectangle {
      id: band
      width: Math.max(60, root.width * 0.32)
      height: root.height * 2
      y: -root.height * 0.5
      rotation: 16
      gradient: Gradient {
        GradientStop { position: 0.0; color: Util.alpha(root.highlight, 0.0) }
        GradientStop { position: 0.5; color: Util.alpha(root.highlight, 0.055) }
        GradientStop { position: 1.0; color: Util.alpha(root.highlight, 0.0) }
      }

      x: -band.width

      // Replayed on open: without this the band is wherever it happened to be
      // when the plugin loaded, which reads as "it restarts in the middle".
      NumberAnimation {
        id: sweep
        target: band
        property: "x"
        from: -band.width * 1.2
        to: root.width + band.width * 0.2
        duration: Style.duration(7200)
        loops: Animation.Infinite
        running: root.sheen && !Style.reduceMotion
        easing.type: Easing.InOutSine
      }
    }
  }
}
