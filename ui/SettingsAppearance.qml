import QtQuick
import qs.Commons

// Appearance section of Settings. The parent resolves every card (palette,
// tokens) and passes the resulting list, so this pane never imports the theme
// engine and keeps the same reactivity as a direct binding.
Column {
  id: pane

  property string fontFamily: Style.font.menuFamily
  property bool active: false
  property bool animations: true
  property string animationsLabel: ""
  property string resultOrderLabel: ""
  property string resultOrderHint: ""
  property string resultAppsLabel: ""
  property string resultConfigLabel: ""
  property string resultFilesLabel: ""
  property string resultOrderFirst: "apps"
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
  property color foreground: "white"
  property color accent: "white"
  property color muted: "white"
  property color canvas: "transparent"
  property int sectionDuration: 140
  property int cardMotion: 120

  signal applyTheme(string id)
  signal removeTheme(string id)
  signal duplicateTheme()
  signal choosePreview(string value)
  signal chooseFocus(bool value)
  signal chooseAnimations(bool value)
  signal chooseResultOrder(string value)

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
    color: pane.muted
    opacity: 1
    font.family: pane.fontFamily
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

        fontFamily: pane.fontFamily
        cardId: card ? card.id : ""
        themeName: card ? card.name : ""
        current: card ? card.current : false
        removable: card ? card.removable : false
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
        font.family: pane.fontFamily
        font.pixelSize: Style.font.caption
      }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: pane.duplicateTheme() }
    }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: pane.deleteHint
      color: pane.muted
      opacity: 0.75
      font.family: pane.fontFamily
      font.pixelSize: Style.font.caption
    }
  }

  Text {
    textFormat: Text.PlainText
    text: pane.previewLabel
    color: pane.muted
    opacity: 1
    font.family: pane.fontFamily
    font.pixelSize: Style.font.caption
  }

  SegmentedChoice {
    options: ["expand", "fixed", "off"]
    fontFamily: pane.fontFamily
    current: pane.previewMode
    labelFor: function(value) { return value }
    foreground: pane.foreground
    accent: pane.accent
    onChoose: function(value) { pane.choosePreview(value) }
  }

  Text {
    textFormat: Text.PlainText
    text: pane.resultOrderLabel
    color: pane.muted
    font.family: pane.fontFamily
    font.pixelSize: Style.font.caption
  }

  Text {
    textFormat: Text.PlainText
    text: pane.resultOrderHint
    color: pane.muted
    opacity: 0.75
    font.family: pane.fontFamily
    font.pixelSize: Style.font.caption
  }

  SegmentedChoice {
    options: ["apps", "config", "files"]
    fontFamily: pane.fontFamily
    current: pane.resultOrderFirst
    labelFor: function(value) {
      if (value === "apps") return pane.resultAppsLabel
      if (value === "config") return pane.resultConfigLabel
      return pane.resultFilesLabel
    }
    foreground: pane.foreground
    accent: pane.accent
    itemWidth: Style.space(120)
    onChoose: function(value) { pane.chooseResultOrder(value) }
  }

  Text {
    textFormat: Text.PlainText
    text: pane.focusLabel
    color: pane.muted
    opacity: 1
    font.family: pane.fontFamily
    font.pixelSize: Style.font.caption
  }

  SegmentedChoice {
    options: [true, false]
    fontFamily: pane.fontFamily
    current: pane.focusLine
    labelFor: function(value) {
      return value ? pane.onLabel : pane.offLabel
    }
    foreground: pane.foreground
    accent: pane.accent
    onChoose: function(value) { pane.chooseFocus(value) }
  }

  Text {
    textFormat: Text.PlainText
    text: pane.animationsLabel
    color: pane.muted
    opacity: 1
    font.family: pane.fontFamily
    font.pixelSize: Style.font.caption
  }

  SegmentedChoice {
    options: [true, false]
    fontFamily: pane.fontFamily
    current: pane.animations
    labelFor: function(value) {
      return value ? pane.onLabel : pane.offLabel
    }
    foreground: pane.foreground
    accent: pane.accent
    onChoose: function(value) { pane.chooseAnimations(value) }
  }
}
