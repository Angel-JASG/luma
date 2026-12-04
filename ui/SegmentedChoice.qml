import QtQuick
import qs.Commons

// Small segmented control: a row of chips where exactly one matches `current`.
// The parent provides the labels and decides what choosing a value means.
Row {
  id: choice

  property string fontFamily: Style.font.menuFamily
  property var options: []
  property var current: null
  property var labelFor: function(value) { return String(value) }
  property color foreground: "white"
  property color accent: "white"
  property real itemWidth: Style.space(110)
  property real itemHeight: Style.space(32)

  signal choose(var value)

  spacing: Style.space(8)

  Repeater {
    model: choice.options.length

    delegate: Rectangle {
      id: item
      required property int index
      readonly property var value: choice.options[index]
      readonly property bool active: choice.current === item.value

      width: choice.itemWidth
      height: choice.itemHeight
      radius: Style.space(8)
      color: item.active ? Util.alpha(choice.accent, 0.22) : Util.alpha(choice.foreground, 0.06)
      border.width: 1
      border.color: item.active ? Util.alpha(choice.accent, 0.5) : Util.alpha(choice.foreground, 0.10)

      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: choice.labelFor(item.value)
        color: item.active ? choice.accent : choice.foreground
        opacity: item.active ? 1 : 0.7
        font.family: choice.fontFamily
        font.pixelSize: Style.font.caption
      }

      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: choice.choose(item.value)
      }
    }
  }
}
