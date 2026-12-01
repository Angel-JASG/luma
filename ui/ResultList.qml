import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../core/Preview.js" as Preview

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
  readonly property int inset: 0
  readonly property int radius: Style.space(9)

  function glyphFor(row) {
    if (!row) return "·"
    if (row.kind === "app") return ""
    if (row.kind === "setting") return "󰒓"
    if (row.kind === "menu") return row.glyph || "󰅂"
    if (row.kind === "about") return "󰋽"

    var kind = Preview.kindFor(String(row.path || ""))
    if (kind === "image") return "󰋩"
    if (kind === "video") return "󰕧"
    if (kind === "audio") return "󰝚"
    if (kind === "pdf") return "󰈦"
    if (kind === "code") return "󰅩"
    if (kind === "text") return "󰈙"
    return "󰈔"
  }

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

      x: root.inset
      width: view.width - root.inset * 2
      height: root.rowHeight - Style.space(2)
      radius: root.radius
      color: hasCursor ? Util.alpha(root.foreground, 0.13) : "transparent"
      border.width: hasCursor ? 1 : 0
      border.color: Util.alpha(root.accent, 0.30)

      Text {
        id: glyph
        textFormat: Text.PlainText
        text: root.glyphFor(modelData)
        color: parent.hasCursor ? root.selectedText : root.foreground
        opacity: parent.hasCursor ? 1 : 0.55
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
        anchors.left: parent.left
        anchors.leftMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        visible: text.length > 0
      }

      Image {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: Style.space(12)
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
        text: String(modelData.name || "")
        color: parent.hasCursor ? root.selectedText : root.foreground
        opacity: parent.hasCursor ? 1 : 0.92
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
        elide: Text.ElideRight
        anchors.left: icon.visible ? icon.right : glyph.right
        anchors.leftMargin: icon.visible || glyph.visible ? Style.space(10) : Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, parent.width - x - Style.space(12) - subtext.width - Style.space(8))
      }

      Text {
        id: subtext
        textFormat: Text.PlainText
        text: String(modelData.subtext || "")
        color: root.foreground
        opacity: 0.4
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
    anchors.leftMargin: Style.space(18)
    anchors.right: parent.right
    anchors.rightMargin: Style.space(18)
    anchors.verticalCenter: parent.verticalCenter
    color: root.foreground
    opacity: 0.45
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
    elide: Text.ElideRight
  }
}
