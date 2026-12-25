import QtQuick
import "../Icons.js" as Icons

// Fila de acción compacta estilo 0.1.4: icono SVG, título, subtítulo y valor
// alineado a la derecha sobre el fondo de fila seleccionada del tema.
Item {
  id: root
  property string title: ""
  property string subtitle: ""
  property string value: ""
  property string icon: "calc"
  property color accent: "#8fe6c6"
  property color ink: "#edf5f0"
  property color muted: "#8e9490"
  property color background: "#298fe6c6"
  property color border: "transparent"
  property int borderWidth: 1
  property int radius: 0
  property string fontFamily: ""
  property int textEffect: Text.Normal
  property color effectColor: "transparent"
  property int textSize: 14
  signal activated()

  Rectangle {
    anchors.fill: parent
    radius: root.radius
    color: root.background
    border.color: root.border
    border.width: root.borderWidth

    Image {
      id: iconImg
      x: 12
      anchors.verticalCenter: parent.verticalCenter
      width: 18
      height: 18
      source: Icons.uri(root.icon, root.accent)
      visible: status === Image.Ready
      asynchronous: true
    }

    Column {
      anchors.left: iconImg.right
      anchors.leftMargin: 10
      anchors.right: valueText.left
      anchors.rightMargin: 10
      anchors.verticalCenter: parent.verticalCenter

      Text {
        width: parent.width
        text: root.title
        color: root.ink
        font.family: root.fontFamily
        font.pixelSize: root.textSize
        style: root.textEffect
        styleColor: root.effectColor
        elide: Text.ElideRight
        textFormat: Text.PlainText
      }

      Text {
        width: parent.width
        text: root.subtitle
        color: root.muted
        font.family: root.fontFamily
        font.pixelSize: Math.max(9, root.textSize - 2)
        style: root.textEffect
        styleColor: root.effectColor
        elide: Text.ElideRight
        textFormat: Text.PlainText
      }
    }

    Text {
      id: valueText
      anchors.right: parent.right
      anchors.rightMargin: 14
      anchors.verticalCenter: parent.verticalCenter
      text: root.value
      color: root.accent
      font.family: root.fontFamily
      font.pixelSize: root.textSize
      style: root.textEffect
      styleColor: root.effectColor
      textFormat: Text.PlainText
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.activated()
    }
  }
}
