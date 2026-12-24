import QtQuick
import QtQuick.Window

// Raíz mínima del anfitrión F1. Sin Quickshell ni imports de Omarchy.
Window {
  id: root
  width: 560
  height: 88
  color: "#16181c"
  flags: Qt.FramelessWindowHint

  Rectangle {
    anchors.fill: parent
    border.color: "#3a3f47"
    color: "transparent"

    TextInput {
      id: input
      anchors.fill: parent
      anchors.margins: 20
      maximumLength: 512
      color: "#e8eaed"
      font.pixelSize: 20
      focus: true
      Keys.onEscapePressed: Qt.quit()
    }
  }
}
