pragma ComponentBehavior: Bound

import QtQuick
import "../Icons.js" as Icons

// Columna de preview acorde con Luma 0.1.4: cabecera con glifo y tipo,
// marco para imagen, gutter para código, metadatos etiquetados y una
// transición breve al cambiar de archivo seleccionado.
Item {
  id: root
  property var preview: null
  property string path: root.preview ? String(root.preview.path || "") : ""
  property color ink: "#edf5f0"
  property color muted: "#8e9490"
  property color accent: "#8fe6c6"
  property string fontFamily: ""
  property int textEffect: Text.Normal
  property color effectColor: "transparent"
  property real lineHeight: 1.25
  property int bodySize: 14
  property int pad: 12
  property int radius: 8
  property bool reduceMotion: false
  property int motionMs: 140

  readonly property string kind: root.preview ? String(root.preview.kind || "other") : "other"
  readonly property string source: root.kind === "image" && root.path.length > 0
    ? "image://luma/file/" + encodeURIComponent(root.path) : ""
  readonly property string textSource: root.preview ? String(root.preview.text || "") : ""
  readonly property int lineCount: root.textSource.length === 0
    ? 0 : Math.min(400, root.textSource.split("\n").length)

  function metaRows() {
    var rows = []
    if (!root.preview) return rows
    if (root.preview.size) rows.push({ label: "Tamaño", value: String(root.preview.size) })
    if (root.preview.dimensions) rows.push({ label: "Dimensiones", value: String(root.preview.dimensions) })
    if (root.preview.duration) rows.push({ label: "Duración", value: String(root.preview.duration) })
    if (root.preview.pages) rows.push({ label: "Páginas", value: String(root.preview.pages) })
    if (root.preview.lines) rows.push({ label: "Líneas", value: String(root.preview.lines) })
    if (root.preview && String(root.preview.folder || "").length > 0)
      rows.push({ label: "Carpeta", value: String(root.preview.folder) })
    return rows
  }

  function mediaBits() {
    var bits = []
    if (!root.preview) return ""
    if (root.preview.size) bits.push(String(root.preview.size))
    if (root.preview.dimensions) bits.push(String(root.preview.dimensions))
    if (root.preview.duration) bits.push(String(root.preview.duration))
    return bits.join("  ·  ")
  }

  function replay() {
    if (root.reduceMotion) {
      fade.stop()
      rise.stop()
      root.opacity = 1
      root.y = 0
      return
    }
    fade.restart()
    rise.restart()
  }

  NumberAnimation {
    id: fade
    target: root
    property: "opacity"
    from: 0.35
    to: 1
    duration: root.motionMs
    easing.type: Easing.OutCubic
  }

  NumberAnimation {
    id: rise
    target: root
    property: "y"
    from: 6
    to: 0
    duration: root.motionMs
    easing.type: Easing.OutCubic
  }

  Component.onCompleted: replay()
  onPathChanged: replay()

  Row {
    id: header
    x: root.pad
    y: root.pad
    width: Math.max(0, root.width - root.pad * 2)
    spacing: 10

    Image {
      width: 20
      height: 20
      anchors.verticalCenter: parent.verticalCenter
      source: Icons.uri(Icons.forPath(root.path), root.accent)
      visible: status === Image.Ready
      asynchronous: true
    }

    Column {
      width: Math.max(0, header.width - 30)
      spacing: 1

      Text {
        width: parent.width
        text: root.preview ? String(root.preview.title || "") : ""
        color: root.ink
        font.family: root.fontFamily
        font.pixelSize: root.bodySize
        style: root.textEffect
        styleColor: root.effectColor
        elide: Text.ElideMiddle
        textFormat: Text.PlainText
      }

      Text {
        width: parent.width
        text: root.preview ? String(root.preview.subtitle || "") : ""
        color: root.muted
        font.family: root.fontFamily
        font.pixelSize: Math.max(9, root.bodySize - 2)
        style: root.textEffect
        styleColor: root.effectColor
        elide: Text.ElideRight
        textFormat: Text.PlainText
      }
    }
  }

  Item {
    id: paneBody
    x: root.pad
    y: header.y + header.height + 8
    width: Math.max(0, root.width - root.pad * 2)
    height: Math.max(0, root.height - y - root.pad)
    clip: true

    Rectangle {
      anchors.fill: parent
      visible: root.kind === "image"
      radius: root.radius
      color: "transparent"
      border.width: 1
      border.color: root.ink
      opacity: 0.12
    }

    Image {
      anchors.fill: parent
      anchors.bottomMargin: root.preview
        && (String(root.preview.size || "").length > 0
            || String(root.preview.dimensions || "").length > 0) ? 18 : 0
      visible: root.kind === "image" && status === Image.Ready
      source: root.source
      sourceSize.width: Math.round(width * 2)
      sourceSize.height: Math.round(height * 2)
      fillMode: Image.PreserveAspectFit
      asynchronous: true
      cache: false
    }

    Text {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      visible: root.kind === "image" && root.preview
        && (String(root.preview.size || "").length > 0
            || String(root.preview.dimensions || "").length > 0)
      text: root.preview ? [root.preview.size, root.preview.dimensions]
        .filter(function(v) { return String(v || "").length > 0 }).join("  ·  ") : ""
      color: root.ink
      opacity: 0.65
      font.family: root.fontFamily
      font.pixelSize: Math.max(9, root.bodySize - 2)
      style: root.textEffect
      styleColor: root.effectColor
      elide: Text.ElideRight
      textFormat: Text.PlainText
    }

    Flickable {
      id: codeView
      anchors.fill: parent
      visible: root.kind === "code" || root.kind === "text"
      clip: true
      contentWidth: paneBody.width
      contentHeight: codeText.height
      boundsBehavior: Flickable.StopAtBounds
      interactive: false

      readonly property real gutter: 26

      Text {
        x: 0
        y: 0
        width: codeView.gutter
        text: {
          var numbers = []
          for (var i = 1; i <= root.lineCount; i++) numbers.push(i)
          return numbers.join("\n")
        }
        color: root.ink
        opacity: 0.22
        font.family: root.fontFamily
        font.pixelSize: Math.max(9, root.bodySize - 2)
        lineHeight: root.lineHeight
        horizontalAlignment: Text.AlignRight
        textFormat: Text.PlainText
      }

      Text {
        id: codeText
        x: codeView.gutter + 8
        y: 0
        width: Math.max(0, paneBody.width - x - 8)
        text: root.textSource
        color: root.ink
        opacity: 0.9
        font.family: root.fontFamily
        font.pixelSize: Math.max(9, root.bodySize - 2)
        lineHeight: root.lineHeight
        wrapMode: Text.NoWrap
        elide: Text.ElideRight
        textFormat: Text.PlainText
      }
    }

    Rectangle {
      anchors.fill: parent
      anchors.bottomMargin: mediaInfo.height + 8
      visible: root.kind === "video"
      radius: root.radius
      color: "#40000000"
      border.width: 1
      border.color: root.ink
      opacity: 0.85

      Text {
        anchors.centerIn: parent
        text: "▶"
        color: root.accent
        opacity: 0.45
        font.family: root.fontFamily
        font.pixelSize: 44
        textFormat: Text.PlainText
      }

      Text {
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.top: parent.top
        anchors.topMargin: 6
        text: root.preview ? String(root.preview.duration || "") : ""
        color: "#ffffff"
        opacity: 0.85
        font.family: root.fontFamily
        font.pixelSize: Math.max(9, root.bodySize - 2)
        textFormat: Text.PlainText
      }
    }

    Text {
      anchors.fill: parent
      anchors.bottomMargin: mediaInfo.height + 8
      visible: root.kind === "audio"
      text: "♪"
      color: root.accent
      opacity: 0.22
      font.family: root.fontFamily
      font.pixelSize: 44
      horizontalAlignment: Text.AlignHCenter
      verticalAlignment: Text.AlignVCenter
      textFormat: Text.PlainText
    }

    Column {
      id: mediaInfo
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.bottom: parent.bottom
      spacing: 4
      visible: root.kind === "video" || root.kind === "audio"

      Text {
        width: parent.width
        text: root.mediaBits()
        color: root.ink
        opacity: 0.55
        font.family: root.fontFamily
        font.pixelSize: Math.max(9, root.bodySize - 2)
        elide: Text.ElideRight
        textFormat: Text.PlainText
      }

      Text {
        width: parent.width
        visible: root.kind === "audio" && root.preview
        text: "♪  " + String(root.preview.title || "")
        color: root.accent
        opacity: 0.8
        font.family: root.fontFamily
        font.pixelSize: root.bodySize
        elide: Text.ElideRight
        textFormat: Text.PlainText
      }

      Text {
        width: parent.width
        text: "Enter lo abre en tu reproductor"
        color: root.muted
        font.family: root.fontFamily
        font.pixelSize: Math.max(9, root.bodySize - 2)
        elide: Text.ElideRight
        textFormat: Text.PlainText
      }
    }

    Column {
      anchors.fill: parent
      spacing: 5
      visible: root.kind !== "image" && root.kind !== "code"
        && root.kind !== "text" && root.kind !== "video" && root.kind !== "audio"

      Repeater {
        model: root.metaRows()
        delegate: Row {
          id: metaRow
          required property var modelData
          width: parent.width
          spacing: 8
          Text {
            width: 78
            text: metaRow.modelData.label
            color: root.muted
            font.family: root.fontFamily
            font.pixelSize: Math.max(9, root.bodySize - 2)
            textFormat: Text.PlainText
          }
          Text {
            width: parent.width - 86
            text: metaRow.modelData.value
            color: root.ink
            opacity: 0.8
            font.family: root.fontFamily
            font.pixelSize: Math.max(9, root.bodySize - 2)
            elide: Text.ElideMiddle
            textFormat: Text.PlainText
          }
        }
      }
    }
  }
}
