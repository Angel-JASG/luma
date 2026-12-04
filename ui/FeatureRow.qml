import QtQuick
import qs.Commons

// One feature row in Settings: label on the left, switch on the right. The
// parent owns the config; this component only reflects `checked` and emits
// toggle() when the switch is clicked.
Row {
  id: row

  property string fontFamily: Style.font.menuFamily
  property string featureId: ""
  property bool checked: false
  property string label: ""
  property real rowWidth: 0
  property color foreground: "white"
  property color accent: "white"
  property int motionDuration: 120

  signal toggle(string featureId)

  width: rowWidth
  height: Style.space(38)
  spacing: Style.space(10)

  Text {
    width: Math.max(0, row.width - Style.space(80))
    anchors.verticalCenter: parent.verticalCenter
    textFormat: Text.PlainText
    text: row.label
    color: row.foreground
    opacity: 0.92
    font.family: row.fontFamily
    font.pixelSize: Style.font.body
  }

  Rectangle {
    id: track
    width: Style.space(52)
    height: Style.space(24)
    radius: height / 2
    color: row.checked ? Util.alpha(row.accent, 0.55) : Util.alpha(row.foreground, 0.12)

    Rectangle {
      width: Style.space(18)
      height: width
      radius: width / 2
      y: Style.space(3)
      x: row.checked ? track.width - width - Style.space(3) : Style.space(3)
      color: row.foreground

      Behavior on x { NumberAnimation { duration: row.motionDuration } }
    }

    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: row.toggle(row.featureId)
    }
  }
}
