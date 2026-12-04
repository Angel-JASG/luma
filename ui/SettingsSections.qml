import QtQuick
import qs.Commons

// Section list for Settings. Labels and glyphs are injected by the parent so
// the component stays free of the launcher state and the i18n catalog.
Column {
  id: sidebar

  property string fontFamily: Style.font.menuFamily
  required property var sections
  property int current: 0
  required property var glyphFor
  required property var labelFor
  property color foreground: "white"
  property color accent: "white"
  property real cornerRadius: 0
  property real itemWidth: Style.space(190)
  property bool hoverable: true
  property int motionDuration: 120
  property int railDuration: 140

  signal select(int index)

  width: itemWidth
  spacing: Style.space(2)

  Repeater {
    model: sidebar.sections ? sidebar.sections.length : 0

    delegate: Rectangle {
      id: item
      required property int index
      readonly property string key: sidebar.sections[index]
      readonly property bool active: sidebar.current === index

      width: sidebar.itemWidth
      height: Style.space(38)
      radius: Math.min(Style.space(8), sidebar.cornerRadius)
      color: item.active ? Util.alpha(sidebar.foreground, 0.16)
        : (hover.containsMouse && sidebar.hoverable
          ? Util.alpha(sidebar.foreground, 0.09) : "transparent")

      // Colours need ColorAnimation: a NumberAnimation on a color leaves the
      // value parked, which is why hover looked stuck.
      Behavior on color {
        ColorAnimation { duration: sidebar.motionDuration; easing.type: Easing.OutCubic }
      }

      // A thin accent rail marks the section you are in, the same way the
      // launcher marks a row.
      Rectangle {
        width: Math.max(1, Style.space(2))
        height: Math.round(parent.height * 0.45)
        radius: width / 2
        x: Style.space(2)
        anchors.verticalCenter: parent.verticalCenter
        color: sidebar.accent
        opacity: item.active ? 0.9 : (hover.containsMouse && sidebar.hoverable ? 0.35 : 0)
        Behavior on opacity {
          NumberAnimation { duration: sidebar.railDuration; easing.type: Easing.OutCubic }
        }
      }

      Text {
        x: Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: sidebar.glyphFor(item.key)
        color: item.active ? sidebar.accent : sidebar.foreground
        opacity: item.active ? 1 : 0.5
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
      }

      Text {
        x: Style.space(42)
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: sidebar.labelFor(item.key)
        color: item.active ? sidebar.accent : sidebar.foreground
        opacity: item.active ? 1
          : (hover.containsMouse && sidebar.hoverable ? 0.95 : 0.72)
        font.family: sidebar.fontFamily
        font.pixelSize: Style.font.body
      }

      MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: sidebar.select(item.index)
      }
    }
  }
}
