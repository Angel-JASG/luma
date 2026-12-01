import QtQuick
import qs.Commons
import qs.Commons as Commons

// Result rows for Luma. Deliberately dumb: it renders whatever flat rows it is
// given and reports the index the user activated or pointed at.
Item {
  id: root

  property var rows: []
  property int selectedIndex: 0
  property int rowHeight: 44
  property int maxRows: 7
  property string emptyText: ""
  property color foreground: Commons.Color.foreground
  property color accent: Commons.Color.accent
  property color selectedBackground: Commons.Color.menu.selectedBackground
  property color selectedText: Commons.Color.menu.selectedText

  signal activated(int index)
  signal hovered(int index)

  readonly property bool empty: root.rows.length === 0

  ListView {
    id: view
    anchors.fill: parent
    visible: !root.empty
    model: root.rows
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: false
    currentIndex: root.selectedIndex

    onCurrentIndexChanged: if (count > 0) positionViewAtIndex(currentIndex, ListView.Contain)

    delegate: Rectangle {
      required property var modelData
      required property int index

      readonly property bool hasCursor: index === root.selectedIndex

      width: view.width
      height: root.rowHeight
      radius: Style.cornerRadius > 0 ? Math.max(2, Style.cornerRadius - 2) : 0
      color: hasCursor ? root.selectedBackground : "transparent"

      Text {
        textFormat: Text.PlainText
        text: modelData.kind === "file" ? "▤" : (modelData.kind === "app" ? "▣" : "·")
        color: root.foreground
        opacity: parent.hasCursor ? 0.9 : 0.5
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.bodySmall
        anchors.left: parent.left
        anchors.leftMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        visible: !icon.visible
      }

      Image {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(18)
        height: width
        source: modelData.icon || ""
        sourceSize.width: Math.round(width * 2)
        sourceSize.height: Math.round(height * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        visible: source != ""
      }

      Text {
        id: label
        textFormat: Text.PlainText
        text: modelData.name || ""
        color: parent.hasCursor ? root.selectedText : root.foreground
        opacity: parent.hasCursor ? 1 : 0.92
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
        elide: Text.ElideRight
        anchors.left: icon.visible ? icon.right : parent.left
        anchors.leftMargin: icon.visible ? Style.space(10) : Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, parent.width - x - Style.space(12) - subtext.width - Style.space(8))
      }

      Text {
        id: subtext
        textFormat: Text.PlainText
        text: modelData.subtext || ""
        color: root.foreground
        opacity: 0.42
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.caption
        elide: Text.ElideRight
        visible: text.length > 0
        anchors.right: parent.right
        anchors.rightMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(parent.width * 0.35, implicitWidth)
        horizontalAlignment: Text.AlignRight
      }

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: if (containsMouse) root.hovered(index)
        onClicked: root.activated(index)
      }
    }
  }

  Text {
    textFormat: Text.PlainText
    text: root.emptyText
    visible: root.empty
    anchors.left: parent.left
    anchors.leftMargin: Style.space(14)
    anchors.right: parent.right
    anchors.rightMargin: Style.space(14)
    anchors.verticalCenter: parent.verticalCenter
    color: root.foreground
    opacity: 0.45
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }
}
