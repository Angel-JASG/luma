import QtQuick
import qs.Commons

// Feature section of Settings. It renders the list and delegates the meaning of
// "enabled" and "toggle" to the parent, so no config lives here.
Column {
  id: pane

  property string fontFamily: Style.font.menuFamily
  property var features: []
  required property var config
  required property var isEnabled
  required property var labelFor
  property bool active: false
  property real rowWidth: 0
  property color foreground: "white"
  property color accent: "white"
  property int sectionDuration: 140
  property int switchDuration: 120

  signal toggle(string feature)

  width: rowWidth
  spacing: Style.space(4)
  opacity: active ? 1 : 0
  enabled: active
  visible: opacity > 0

  Behavior on opacity {
    NumberAnimation { duration: pane.sectionDuration; easing.type: Easing.OutCubic }
  }

  Repeater {
    model: pane.features

    delegate: FeatureRow {
      required property string modelData

      featureId: modelData
      fontFamily: pane.fontFamily
      checked: pane.isEnabled(pane.config, modelData)
      label: pane.labelFor(modelData)
      rowWidth: pane.rowWidth
      foreground: pane.foreground
      accent: pane.accent
      motionDuration: pane.switchDuration
      onToggle: function(featureId) { pane.toggle(featureId) }
    }
  }
}
