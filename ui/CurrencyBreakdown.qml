import QtQuick
import qs.Commons

// Desglose de una conversión con varios términos. Es sólo presentación: el
// cálculo y las tasas viven en Luma.qml; aquí no se inventa nada.
Item {
  id: root

  property var conversion: ({})
  property var intent: ({})
  property string source: ""
  property string date: ""
  property string errorText: ""
  property bool loading: false
  property color foreground: "white"
  property color muted: "white"
  property color accent: "white"
  property string fontFamily: Style.font.menuFamily
  property int bodySize: Style.font.body
  property int captionSize: Style.font.caption
  property int pad: Style.space(12)
  property var formatAmount: function(value) { return String(value) }

  Column {
    anchors.fill: parent
    anchors.margins: root.pad
    spacing: Style.space(8)

    Text {
      textFormat: Text.PlainText
      text: "→ " + String(root.intent.to || "")
      color: root.accent
      font.family: root.fontFamily
      font.pixelSize: root.bodySize
      font.bold: true
    }

    Repeater {
      model: root.intent.terms || []

      delegate: Row {
        required property var modelData
        required property int index
        width: parent.width
        spacing: Style.space(8)

        readonly property var line: root.conversion.ok && root.conversion.lines
          ? root.conversion.lines[index] : null

        Text {
          textFormat: Text.PlainText
          text: (modelData.sign < 0 ? "- " : (index > 0 ? "+ " : ""))
            + root.formatAmount(modelData.amount) + " " + modelData.code
          color: root.foreground
          font.family: root.fontFamily
          font.pixelSize: root.captionSize
          width: Math.max(0, parent.width * 0.52)
          elide: Text.ElideRight
        }

        Text {
          textFormat: Text.PlainText
          text: parent.line ? root.formatAmount(parent.line.value) + " " + root.intent.to : "…"
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: root.captionSize
          width: Math.max(0, parent.width * 0.42)
          horizontalAlignment: Text.AlignRight
          elide: Text.ElideRight
        }
      }
    }

    Rectangle {
      width: parent.width
      height: Math.max(1, Style.space(1))
      color: Util.alpha(root.foreground, 0.12)
    }

    Text {
      textFormat: Text.PlainText
      text: root.conversion.ok
        ? root.formatAmount(root.conversion.total) + " " + String(root.intent.to || "")
        : (root.loading ? "…" : root.errorText)
      color: root.conversion.ok ? root.accent : root.muted
      font.family: root.fontFamily
      font.pixelSize: Style.font.title
      font.bold: true
      width: parent.width
      elide: Text.ElideRight
    }

    Text {
      textFormat: Text.PlainText
      text: [root.source, root.date].filter(function(part) { return String(part || "").length > 0 }).join(" · ")
      color: root.muted
      opacity: 0.8
      font.family: root.fontFamily
      font.pixelSize: root.captionSize
      width: parent.width
      elide: Text.ElideRight
      visible: text.length > 0
    }
  }
}
