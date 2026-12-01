import QtQuick
import qs.Commons
import "../core/BorderPath.js" as BorderPath

// Liquid light travelling the card edge: a bright head, a soft bloom and a
// fading tail that walks the rounded perimeter from core/BorderPath.js.
// No shaders, no path rebuilds, and it stops when motion is reduced.
Item {
  id: root

  property color color: "transparent"
  property color highlight: "white"
  property real cardRadius: 0
  // Distance from the card edge. The bloom is wider than a spark, so a path on
  // the exact edge spills light outside the glass and breaks the silhouette.
  property real inset: 6
  property real phase: 0
  property int tailLength: 22
  property real tailSpread: 0.0013
  property real headSize: 7
  property bool animate: true

  readonly property bool living: animate && !Style.reduceMotion
    && color.a > 0 && width > 0 && height > 0

  visible: living

  // Restarted on every open, so the light always enters from the same corner
  // instead of appearing mid-lap.
  function replay() {
    if (!root.living) { travel.stop(); return }
    root.phase = 0
    travel.restart()
  }

  onLivingChanged: {
    if (root.living) root.replay()
    else travel.stop()
  }

  NumberAnimation {
    id: travel
    target: root
    property: "phase"
    from: 0
    to: 1
    duration: Style.duration(9000)
    loops: Animation.Infinite
    running: false
  }

  Repeater {
    model: root.tailLength

    delegate: Item {
      id: spark
      required property int index

      readonly property real innerWidth: Math.max(0, root.width - root.inset * 2)
      readonly property real innerHeight: Math.max(0, root.height - root.inset * 2)
      readonly property real innerRadius: Math.max(0, root.cardRadius - root.inset)
      readonly property var head: BorderPath.pointAt(innerWidth, innerHeight, innerRadius,
        root.phase - index * root.tailSpread)
      readonly property real falloff: Math.pow(1 - index / Math.max(1, root.tailLength), 1.4)
      readonly property real core: Math.max(1.5, root.headSize * (0.3 + 0.7 * falloff))

      width: root.headSize
      height: root.headSize
      x: root.inset + head.x - width / 2
      y: root.inset + head.y - height / 2

      // Bloom: wide, faint, and only on the first few sparks so the tail reads
      // as light rather than as a dotted line.
      Rectangle {
        anchors.centerIn: parent
        width: spark.core * 2
        height: width
        radius: width / 2
        color: root.color
        opacity: 0.10 * spark.falloff
        antialiasing: true
      }

      Rectangle {
        anchors.centerIn: parent
        width: spark.core
        height: width
        radius: width / 2
        color: spark.index === 0
          ? Util.alpha(root.highlight, 0.9)
          : Util.alpha(root.color, 0.85)
        opacity: spark.index === 0 ? 1 : 0.95 * spark.falloff
        antialiasing: true
      }
    }
  }
}
