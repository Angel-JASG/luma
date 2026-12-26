pragma ComponentBehavior: Bound

import QtQuick

// Entrada carácter a carácter del saludo: una sola animación mueve `progress` y
// cada letra cruza su umbral, sin un timer por carácter. El renglón ocupa toda
// la altura del campo para que los glifos queden centrados verticalmente.
Item {
  id: root
  property string text: ""
  property string fontFamily: ""
  property int pixelSize: 15
  property color color: "white"
  property int textEffect: Text.Normal
  property color effectColor: "transparent"
  property real progress: 0
  property int step: 20

  readonly property var chars: Array.from(String(root.text))

  NumberAnimation on progress {
    from: 0
    to: 1
    duration: Math.max(1, root.chars.length * root.step)
    easing.type: Easing.Linear
    running: root.visible && root.chars.length > 0
  }

  Row {
    anchors.fill: parent

    Repeater {
      model: root.chars
      delegate: Text {
        required property int index
        required property string modelData

        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: modelData === " " ? "\u00A0" : modelData
        font.family: root.fontFamily
        font.pixelSize: root.pixelSize
        color: root.color
        style: root.textEffect
        styleColor: root.effectColor

        readonly property real reveal: {
          var count = root.chars.length
          if (count === 0) return 0
          var raw = (root.progress * (count + 5) - index) / 1.6
          if (raw <= 0) return 0
          if (raw >= 1) return 1
          return raw * raw * (3 - 2 * raw)
        }

        opacity: reveal
        transform: Translate { y: (1 - reveal) * 5 }
      }
    }
  }
}
