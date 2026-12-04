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
  property string displayName: ""
  property string displayNameLabel: ""
  property string displayNameHint: ""
  property color foreground: "white"
  property color accent: "white"
  property color muted: "white"
  property int sectionDuration: 140
  property real rowWidth: 0

  signal chooseName(string value)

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
    text: pane.displayNameLabel
    color: pane.muted
    font.family: pane.fontFamily
    font.pixelSize: Style.font.caption
  }

  Rectangle {
    width: Math.min(pane.rowWidth, Style.space(360))
    height: Style.space(38)
    radius: Style.space(8)
    color: Util.alpha(pane.foreground, 0.06)
    border.width: 1
    border.color: Util.alpha(pane.foreground, 0.16)

    TextInput {
      id: nameInput
      anchors.fill: parent
      anchors.leftMargin: Style.space(10)
      anchors.rightMargin: Style.space(10)
      verticalAlignment: TextInput.AlignVCenter
      text: pane.displayName
      color: pane.foreground
      selectionColor: Util.alpha(pane.accent, 0.35)
      selectedTextColor: pane.foreground
      font.family: pane.fontFamily
      font.pixelSize: Style.font.body
      selectByMouse: true
      onEditingFinished: pane.chooseName(text)
      Keys.onReturnPressed: {
        pane.chooseName(text)
        focus = false
      }
    }
  }

  Text {
    textFormat: Text.PlainText
    text: pane.displayNameHint
    color: pane.muted
    opacity: 0.8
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
