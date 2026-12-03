import QtQuick
import qs.Commons

// Omarchy's own themes, separate from Luma's material cards. Choosing one
// changes the desktop theme; Luma follows it when the Omarchy card is active.
Column {
  id: pane

  property var names: []
  property string current: ""
  property string label: ""
  property color foreground: "white"
  property color accent: "white"

  signal choose(string name)

  spacing: Style.space(6)
  visible: names.length > 0

  Text {
    textFormat: Text.PlainText
    text: pane.label
    color: pane.foreground
    opacity: 0.5
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.caption
  }

  Flow {
    width: parent.width
    spacing: Style.space(6)

    Repeater {
      model: pane.names

      delegate: Rectangle {
        id: chip
        required property string modelData
        readonly property bool active: pane.current === modelData

        activeFocusOnTab: true
        Keys.onReturnPressed: pane.choose(chip.modelData)
        Keys.onEnterPressed: pane.choose(chip.modelData)
        Keys.onSpacePressed: pane.choose(chip.modelData)

        width: chipText.implicitWidth + Style.space(20)
        height: Style.space(28)
        radius: Style.space(8)
        color: chip.active ? Util.alpha(pane.accent, 0.22) : Util.alpha(pane.foreground, 0.06)
        border.width: chip.active || chip.activeFocus ? 2 : 1
        border.color: chip.active || chip.activeFocus ? Util.alpha(pane.accent, 0.7) : Util.alpha(pane.foreground, 0.10)

        Text {
          id: chipText
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: chip.modelData
          color: chip.active ? pane.accent : pane.foreground
          opacity: chip.active ? 1 : 0.7
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
        }

        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: pane.choose(chip.modelData)
        }
      }
    }
  }
}
