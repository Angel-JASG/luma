pragma ComponentBehavior: Bound

import QtQuick
import qs.Commons

// Lluvia de glifos para el fondo Hacker. Una columna es un Text con saltos de
// línea; no hay Canvas por frame ni shader, así que una iGPU modesta lo aguanta.
Item {
  id: root

  property color color: "white"
  property real strength: 0.18
  property int density: 26
  property int speed: 9000
  property bool running: true

  readonly property string glyphs: "01<>[]{}/\\|=+*#$%&"

  Repeater {
    model: Math.max(1, root.density)

    delegate: Text {
      required property int index

      readonly property real columnWidth: root.width / Math.max(1, root.density)
      readonly property int columnDuration: Math.round(root.speed * (0.7 + Math.random() * 0.6))

      textFormat: Text.PlainText
      text: root.randomColumn()
      color: root.color
      opacity: root.strength
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.bodySmall
      lineHeight: 1.15
      x: index * columnWidth
      y: -implicitHeight

      NumberAnimation on y {
        from: -root.height
        to: root.height
        duration: columnDuration
        loops: Animation.Infinite
        running: root.running && root.visible
        easing.type: Easing.Linear
      }
    }
  }

  function randomColumn() {
    var text = ""
    var length = 18 + Math.floor(Math.random() * 22)
    for (var i = 0; i < length; i++) {
      text += root.glyphs.charAt(Math.floor(Math.random() * root.glyphs.length))
      if (i < length - 1) text += "\n"
    }
    return text
  }
}
