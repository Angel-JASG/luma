import QtQuick
import qs.Commons

// About section of Settings: version, license line and config path.
Column {
  id: pane

  property string fontFamily: Style.font.menuFamily
  property bool active: false
  property string title: ""
  property string subtitle: ""
  property string configPath: ""
  property color foreground: "white"
  property color accent: "white"
  property color muted: "white"
  property int sectionDuration: 140
  property real rowWidth: 0

  width: rowWidth
  spacing: Style.space(8)
  opacity: active ? 1 : 0
  enabled: active
  visible: opacity > 0

  Behavior on opacity {
    NumberAnimation { duration: pane.sectionDuration; easing.type: Easing.OutCubic }
  }

  Text {
    textFormat: Text.PlainText
    text: pane.title
    color: pane.foreground
    font.family: pane.fontFamily
    font.pixelSize: Style.font.title
  }

  Text {
    textFormat: Text.PlainText
    text: pane.subtitle
    color: pane.muted
    opacity: 1
    font.family: pane.fontFamily
    font.pixelSize: Style.font.caption
  }

  Text {
    textFormat: Text.PlainText
    text: pane.configPath
    color: pane.accent
    opacity: 0.8
    font.family: pane.fontFamily
    font.pixelSize: Style.font.caption
  }
}
