import QtQuick
import qs.Commons

// Providers section of Settings: preferred browser and agent. The choices are
// fixed; the parent supplies the current values, the labels and what to save.
Column {
  id: pane

  property string fontFamily: Style.font.menuFamily
  property bool active: false
  property string browser: ""
  property string agent: ""
  property string browserTitle: ""
  property string agentTitle: ""
  property string autoLabel: ""
  property color foreground: "white"
  property color accent: "white"
  property color muted: "white"
  property int sectionDuration: 140
  property real rowWidth: 0
  readonly property var browserOptions: ["", "brave", "chromium", "google-chrome", "firefox"]
  readonly property var agentOptions: ["default", "opencode", "claude", "codex", "gemini", "pi"]

  signal chooseBrowser(string value)
  signal chooseAgent(string value)

  width: rowWidth
  spacing: Style.space(16)
  opacity: active ? 1 : 0
  enabled: active
  visible: opacity > 0

  Behavior on opacity {
    NumberAnimation { duration: pane.sectionDuration; easing.type: Easing.OutCubic }
  }

  Column {
    spacing: Style.space(4)

    Text {
      textFormat: Text.PlainText
      text: pane.browserTitle
      color: pane.muted
      opacity: 1
      font.family: pane.fontFamily
      font.pixelSize: Style.font.caption
    }

    SegmentedChoice {
      options: pane.browserOptions
      fontFamily: pane.fontFamily
      current: pane.browser
      itemWidth: Style.space(96)
      itemHeight: Style.space(30)
      labelFor: function(value) {
        var text = String(value)
        return text.length === 0 ? pane.autoLabel : text
      }
      foreground: pane.foreground
      accent: pane.accent
      onChoose: function(value) { pane.chooseBrowser(value) }
    }
  }

  Column {
    spacing: Style.space(4)

    Text {
      textFormat: Text.PlainText
      text: pane.agentTitle
      color: pane.muted
      opacity: 1
      font.family: pane.fontFamily
      font.pixelSize: Style.font.caption
    }

    SegmentedChoice {
      options: pane.agentOptions
      fontFamily: pane.fontFamily
      current: pane.agent
      itemWidth: Style.space(96)
      itemHeight: Style.space(30)
      foreground: pane.foreground
      accent: pane.accent
      onChoose: function(value) { pane.chooseAgent(value) }
    }
  }
}
