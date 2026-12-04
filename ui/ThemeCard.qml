import QtQuick
import qs.Commons

// One theme card in Settings. It is deliberately dumb: the parent resolves the
// theme and passes the colors, so this file never touches the theme engine.
Rectangle {
  id: card

  property string fontFamily: Style.font.menuFamily
  activeFocusOnTab: true
  Keys.onReturnPressed: card.apply()
  Keys.onEnterPressed: card.apply()
  Keys.onSpacePressed: card.apply()
  Keys.onDeletePressed: if (card.removable) card.remove()

  property string cardId: ""
  property string themeName: ""
  property bool current: false
  property bool removable: false
  property string activeLabel: ""
  property color canvasColor: "transparent"
  property color foreground: "white"
  property color accent: "white"
  property color paint: "transparent"
  property color ink: "white"
  property color tone: "white"
  property real cardRadius: 12
  property real surfaceAlpha: 1
  property real borderAlpha: 0.30
  property real rowAlpha: 0.10
  property real cardWidth: 0
  property int motionDuration: 120

  signal apply()
  signal remove()

  width: cardWidth
  height: Style.space(92)
  radius: Style.space(12)
  color: Util.alpha(canvasColor, cardHover.containsMouse && !current ? 0.82 : 0.6)
  border.width: current || activeFocus ? 2 : 1
  border.color: current || activeFocus ? accent
    : Util.alpha(foreground, cardHover.containsMouse ? 0.26 : 0.12)

  Behavior on color {
    ColorAnimation { duration: card.motionDuration }
  }
  Behavior on border.color {
    ColorAnimation { duration: card.motionDuration }
  }

  Rectangle {
    x: Style.space(10)
    y: Style.space(9)
    width: parent.width - Style.space(20)
    height: Style.space(44)
    radius: Math.min(Style.space(8), card.cardRadius)
    color: card.surfaceAlpha > 0.9 ? card.paint : Util.alpha(card.paint, 0.72)
    border.width: 1
    border.color: Util.alpha(card.ink, card.borderAlpha)

    // A selection pill and an accent dot: the two things the eye reads first
    // in the real launcher.
    Rectangle {
      x: Style.space(6)
      y: Style.space(8)
      width: parent.width * 0.52
      height: Style.space(14)
      radius: Style.space(4)
      color: Util.alpha(card.ink, card.rowAlpha)
      border.width: 1
      border.color: Util.alpha(card.tone, 0.30)
    }
    Rectangle {
      x: Style.space(6)
      y: Style.space(28)
      width: Style.space(7)
      height: width
      radius: width / 2
      color: card.tone
    }
    Rectangle {
      x: Style.space(17)
      y: Style.space(31)
      width: parent.width * 0.42
      height: Math.max(1, Style.space(2))
      radius: 1
      color: Util.alpha(card.ink, 0.45)
    }
  }

  Text {
    x: Style.space(12)
    y: Style.space(58)
    textFormat: Text.PlainText
    text: card.themeName
    color: card.foreground
    font.family: card.fontFamily
    font.pixelSize: Style.font.body
  }

  Text {
    x: Style.space(12)
    y: Style.space(75)
    textFormat: Text.PlainText
    text: card.current ? card.activeLabel : card.cardId
    color: card.current ? card.accent : card.foreground
    opacity: card.current ? 1 : 0.4
    font.family: card.fontFamily
    font.pixelSize: Style.font.caption
  }

  MouseArea {
    id: cardHover
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: card.apply()
    onPressAndHold: if (card.removable) card.remove()
  }
}
