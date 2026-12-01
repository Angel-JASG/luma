import QtQuick
import qs.Commons

// What Enter will do, in one line: provider, action and the detail that matters
// (the result, the rate date, the query). It never executes anything itself.
Item {
  id: root

  property string glyph: ""
  property string title: ""
  property string detail: ""
  property string state: "ok"
  property color foreground: "white"
  property color accent: "white"
  property int rowHeight: 44

  readonly property bool dim: root.state === "loading" || root.state === "error" || root.state === "soon"

  implicitHeight: root.rowHeight

  Text {
    id: glyphText
    textFormat: Text.PlainText
    text: root.glyph
    color: root.state === "error" ? Commons.Color.urgent : root.accent
    opacity: root.dim ? 0.6 : 1
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.title
    anchors.left: parent.left
    anchors.leftMargin: Style.space(14)
    anchors.verticalCenter: parent.verticalCenter
  }

  Text {
    id: titleText
    textFormat: Text.PlainText
    text: root.title
    color: root.foreground
    opacity: root.dim ? 0.7 : 0.95
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
    anchors.left: glyphText.right
    anchors.leftMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    elide: Text.ElideRight
    width: Math.min(implicitWidth, parent.width * 0.4)
  }

  Text {
    textFormat: Text.PlainText
    text: root.detail
    color: root.foreground
    opacity: root.state === "error" ? 0.8 : 0.55
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.body
    anchors.right: parent.right
    anchors.rightMargin: Style.space(14)
    anchors.verticalCenter: parent.verticalCenter
    elide: Text.ElideLeft
    width: Math.max(0, parent.width - titleText.x - titleText.width - Style.space(24))
    horizontalAlignment: Text.AlignRight
  }
}
