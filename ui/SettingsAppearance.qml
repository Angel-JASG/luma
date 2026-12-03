import QtQuick
import qs.Commons

// Appearance section of Settings. The parent resolves every card (palette,
// tokens) and passes the resulting list, so this pane never imports the theme
// engine and keeps the same reactivity as a direct binding.
Column {
  id: pane

  property bool active: false
  property real rowWidth: 0
  property var cards: []
  property string previewMode: ""
  property bool focusLine: false
  property string galleryLabel: ""
  property string duplicateLabel: ""
  property string deleteHint: ""
  property string previewLabel: ""
  property string focusLabel: ""
  property string activeLabel: ""
  property string onLabel: ""
  property string offLabel: ""
  property string omarchyLabel: ""
  property var omarchyThemes: []
  property string omarchyCurrent: ""
  property color foreground: "white"
  property color accent: "white"
  property color canvas: "transparent"
  property int sectionDuration: 140
  property int cardMotion: 120

  signal applyTheme(string id)
  signal removeTheme(string id)
  signal duplicateTheme()
  signal choosePreview(string value)
  signal chooseFocus(bool value)
  signal chooseOmarchy(string name)

  width: rowWidth
  spacing: Style.space(10)
  opacity: active ? 1 : 0
  enabled: active
  visible: opacity > 0

  Behavior on opacity {
    NumberAnimation { duration: pane.sectionDuration; easing.type: Easing.OutCubic }
  }

  Text {
    textFormat: Text.PlainText
    text: pane.galleryLabel
    color: pane.foreground
    opacity: 0.5
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.caption
  }

  Grid {
    width: parent.width
    columns: 3
    spacing: Style.space(10)

    Repeater {
      model: pane.cards.length

      delegate: ThemeCard {
        required property int index
        readonly property var card: pane.cards[index]

        cardId: card ? card.id : ""
        themeName: card ? card.name : ""
        current: card ? card.current : false
        canvasColor: pane.canvas
        foreground: pane.foreground
        accent: pane.accent
        paint: card ? card.paint : "transparent"
        ink: card ? card.ink : pane.foreground
        tone: card ? card.tone : pane.accent
        cardRadius: card ? card.radius : 0
        surfaceAlpha: card ? card.surfaceAlpha : 1
        borderAlpha: card ? card.borderAlpha : 0.3
        rowAlpha: card ? card.rowAlpha : 0.1
        motionDuration: pane.cardMotion
        cardWidth: Math.floor((pane.rowWidth - Style.space(20)) / 3)
        activeLabel: pane.activeLabel
        onApply: if (card) pane.applyTheme(card.id)
        onRemove: if (card) pane.removeTheme(card.id)
      }
    }
  }

  Row {
    spacing: Style.space(10)

    Rectangle {
      width: Style.space(180)
      height: Style.space(34)
      radius: Style.space(8)
      color: Util.alpha(pane.foreground, 0.10)
      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: pane.duplicateLabel
        color: pane.accent
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.caption
      }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pane.duplicateTheme() }
    }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: pane.deleteHint
      color: pane.foreground
      opacity: 0.35
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.caption
    }
  }

  Text {
    textFormat: Text.PlainText
    text: pane.previewLabel
    color: pane.foreground
    opacity: 0.5
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.caption
  }

  SegmentedChoice {
    options: ["expand", "fixed", "off"]
    current: pane.previewMode
    labelFor: function(value) { return value }
    foreground: pane.foreground
    accent: pane.accent
    onChoose: function(value) { pane.choosePreview(value) }
  }

  Text {
    textFormat: Text.PlainText
    text: pane.focusLabel
    color: pane.foreground
    opacity: 0.5
    font.family: Style.font.menuFamily
    font.pixelSize: Style.font.caption
  }

  SegmentedChoice {
    options: [true, false]
    current: pane.focusLine
    labelFor: function(value) {
      return value ? pane.onLabel : pane.offLabel
    }
    foreground: pane.foreground
    accent: pane.accent
    onChoose: function(value) { pane.chooseFocus(value) }
  }

  OmarchyThemes {
    width: pane.rowWidth
    names: pane.omarchyThemes
    current: pane.omarchyCurrent
    label: pane.omarchyLabel
    foreground: pane.foreground
    accent: pane.accent
    onChoose: function(name) { pane.chooseOmarchy(name) }
  }
}
