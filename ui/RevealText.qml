import QtQuick
import qs.Commons

// Per-character entrance for the greeting: one animation drives a progress
// value and each character crosses its own threshold, so the line reveals left
// to right without one timer per letter. The shell font is monospace, which is
// what keeps the row from looking uneven.
Row {
  id: root

  property string text: ""
  property string fontFamily: ""
  property int pixelSize: 14
  property color color: "white"
  property real progress: 0
  property real step: 20

  readonly property var chars: Array.from(String(root.text))

  spacing: 0

  Repeater {
    model: root.chars

    delegate: Text {
      required property int index
      required property string modelData

      textFormat: Text.PlainText
      text: modelData === " " ? "\u00A0" : modelData
      font.family: root.fontFamily
      font.pixelSize: root.pixelSize
      color: root.color

      // Each character fades over a window of ~1.6 characters and the edge is
      // smoothed (smoothstep), so the line reads as one soft sweep instead of
      // characters snapping on one by one.
      readonly property real reveal: {
        var count = root.chars.length
        if (count === 0) return 0
        var raw = (root.progress * (count + 5) - index) / 1.6
        if (raw <= 0) return 0
        if (raw >= 1) return 1
        return raw * raw * (3 - 2 * raw)
      }

      opacity: reveal
      y: (1 - reveal) * Style.space(5)
    }
  }
}
