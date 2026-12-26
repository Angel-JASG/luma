import QtQuick

// Lluvia de glifos acotada para el fondo `matrix` de un tema: sin Canvas por
// frame ni shader, cada columna es un Text que se desplaza en bucle.
Item {
  id: root
  property color color: "white"
  property real strength: 0.18
  property int density: 26
  property int speed: 9000
  property bool running: true
  property string fontFamily: ""

  readonly property string glyphs: "01<>[]{}/\\|=+*#$%&"

  function randomColumn() {
    var text = ""
    var length = 18 + Math.floor(Math.random() * 22)
    for (var i = 0; i < length; i++) {
      text += root.glyphs.charAt(Math.floor(Math.random() * root.glyphs.length))
      if (i < length - 1) text += "\n"
    }
    return text
  }

  Repeater {
    model: Math.max(1, Math.min(64, Number(root.density) || 26))
    delegate: Text {
      property int columnDuration: 9000
      readonly property real columnWidth: root.width / Math.max(1, root.density)

      Component.onCompleted: {
        var base = Math.max(1000, Number(root.speed) || 9000)
        columnDuration = Math.round(base * (0.7 + Math.random() * 0.6))
      }

      textFormat: Text.PlainText
      text: root.randomColumn()
      color: root.color
      opacity: root.strength
      font.family: root.fontFamily
      font.pixelSize: 12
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
}
