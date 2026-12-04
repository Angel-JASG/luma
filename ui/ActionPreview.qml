import QtQuick
import qs.Commons
import qs.Commons as Commons

// What Enter will do, in one line: provider, what it is about to act on and the
// value that matters (result, converted amount, destination). It never executes
// anything itself.
Item {
  id: root

  property string fontFamily: Style.font.menuFamily
  property string glyph: ""
  property string iconSource: ""
  property string valueIcon: ""
  property string title: ""
  property string subtitle: ""
  property string value: ""
  property string state: "ok"
  property bool selected: false
  property color foreground: "white"
  property color accent: "white"
  property color selectedText: "white"
  property color selectedBackground: "transparent"
  property color selectedBorder: "transparent"
  property int bodySize: Style.font.body
  property int captionSize: Style.font.caption
  property string textEffect: "none"
  property color textEffectColor: "transparent"
  property color mutedColor: Commons.Color.foreground
  readonly property int textStyle: root.textEffect === "outline" ? Text.Outline
    : root.textEffect === "raised" ? Text.Raised
    : root.textEffect === "sunken" ? Text.Sunken : Text.Normal
  property int rowHeight: 52
  // Same row tokens as ResultList: the action row is a row, and a theme that
  // paints square, ringless selections has to paint this one the same way.
  property real rowAlpha: 0.13
  property real rowBorderAlpha: 0.30
  property real rowRadius: 9
  property int selectedBorderWidth: 1

  readonly property bool dim: root.state === "loading" || root.state === "error" || root.state === "soon"

  implicitHeight: root.rowHeight

  // It is the only actionable row when it shows, so it wears the same selected
  // treatment as the result rows instead of looking like a label.
  Rectangle {
    anchors.fill: parent
    radius: isFinite(root.rowRadius) && root.rowRadius > 0
      ? Math.min(Math.round(root.height / 2), Math.round(root.rowRadius)) : 0
    color: root.selected
      ? (root.selectedBackground.a > 0
        ? root.selectedBackground : Util.alpha(root.foreground, root.rowAlpha))
      : "transparent"
    border.width: root.selected
      ? (root.selectedBorder.a > 0
        ? Math.max(0, root.selectedBorderWidth)
        : (root.rowBorderAlpha > 0 ? 1 : 0)) : 0
    border.color: root.selectedBorder.a > 0
      ? root.selectedBorder : Util.alpha(root.accent, root.rowBorderAlpha)
  }

  Item {
    id: glyphSlot
    width: Style.space(24)
    height: width
    anchors.left: parent.left
    anchors.leftMargin: Style.space(14)
    anchors.verticalCenter: parent.verticalCenter

    Image {
      id: icon
      anchors.fill: parent
      anchors.margins: Style.space(1)
      source: root.iconSource
      sourceSize.width: 44
      sourceSize.height: 44
      fillMode: Image.PreserveAspectFit
      asynchronous: true
      visible: root.iconSource.length > 0 && status !== Image.Error
    }

    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: root.glyph
      color: root.state === "error" ? Commons.Color.urgent : root.accent
      opacity: root.dim ? 0.6 : 1
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.title
      visible: root.iconSource.length === 0 || icon.status === Image.Error
    }
  }

  Text {
    id: valueText
    textFormat: Text.PlainText
    text: (root.valueIcon.length > 0 ? root.valueIcon + "  " : "") + root.value
    color: root.state === "error" ? Commons.Color.urgent : root.accent
    opacity: root.dim ? 0.7 : 1
    font.family: root.fontFamily
    font.pixelSize: Style.font.subtitle
    style: root.textStyle
    styleColor: root.textEffectColor
    anchors.right: parent.right
    anchors.rightMargin: Style.space(16)
    anchors.verticalCenter: parent.verticalCenter
    elide: Text.ElideLeft
    width: Math.min(implicitWidth, parent.width * 0.45)
    horizontalAlignment: Text.AlignRight
  }

  Text {
    id: titleText
    textFormat: Text.PlainText
    text: root.title
    color: root.selected ? root.selectedText : root.foreground
    opacity: root.dim ? 0.75 : 0.95
    font.family: root.fontFamily
    font.pixelSize: root.bodySize
    style: root.textStyle
    styleColor: root.textEffectColor
    anchors.left: glyphSlot.right
    anchors.leftMargin: Style.space(10)
    anchors.right: valueText.left
    anchors.rightMargin: Style.space(12)
    anchors.top: parent.top
    anchors.topMargin: Style.space(9)
    elide: Text.ElideRight
  }

  Text {
    id: subtitleText
    textFormat: Text.PlainText
    text: root.subtitle
    color: root.mutedColor
    opacity: 1
    font.family: root.fontFamily
    font.pixelSize: root.captionSize
    style: root.textStyle
    styleColor: root.textEffectColor
    anchors.left: titleText.left
    anchors.right: valueText.left
    anchors.rightMargin: Style.space(12)
    anchors.top: titleText.bottom
    anchors.topMargin: Style.space(1)
    elide: Text.ElideRight
  }
}
