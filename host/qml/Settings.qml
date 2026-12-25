import QtQuick

// Ajustes del anfitrión F1. Conserva el resto de claves de config.json.
Item {
  id: root
  property var features: ({})
  property var theme: ({})
  property string fontFamily: ""
  property string error: ""
  signal close()
  signal saved()

  readonly property var keys: [
    "files", "previews", "calc", "currency", "units", "time", "quicklinks",
    "shell", "qr", "color", "web", "agents", "system", "extensions", "commands"
  ]

  onVisibleChanged: if (visible) forceActiveFocus()
  Keys.onEscapePressed: root.close()

  function setFeature(key, value) {
    if (root.keys.indexOf(key) === -1) return false
    var path = LumaHost.configHome() + "/luma/config.json"
    var current = LumaHost.readText(path, 65536)
    var config = {}
    if (current.ok) {
      try { config = JSON.parse(String(current.text || "{}")) || {} }
      catch (e) { config = {} }
    }
    if (typeof config !== "object" || config === null || Array.isArray(config)) config = {}
    var features = {}
    for (var i = 0; i < root.keys.length; i++) {
      features[root.keys[i]] = root.keys[i] === key ? Boolean(value)
        : Boolean(root.features && root.features[root.keys[i]])
    }
    config.features = features
    var result = LumaHost.writeText(path, JSON.stringify(config))
    root.error = result.ok ? "" : String(result.error || "")
    if (result.ok) root.saved()
    return result.ok
  }

  function toggle(key) {
    return setFeature(key, !(root.features && root.features[key]))
  }

  readonly property color ink: theme && theme.palette ? theme.palette.ink : "#edf5f0"
  readonly property color muted: theme && theme.palette ? theme.palette.muted : "#8e9490"
  readonly property color accent: theme && theme.palette ? theme.palette.accent : "#8fe6c6"
  readonly property color danger: theme && theme.palette && theme.palette.danger
    ? theme.palette.danger : "#ef7b8c"
  readonly property int radius: theme && theme.radius !== undefined ? theme.radius : 12

  Rectangle {
    anchors.fill: parent
    radius: root.radius
    color: theme && theme.parts && theme.parts.settings
      ? theme.parts.settings.background : "#f016181c"
    border.color: theme && theme.parts && theme.parts.settings
      && theme.parts.settings.border ? theme.parts.settings.border.color : "#42a79af5"
    border.width: 1

    Column {
      anchors.fill: parent
      anchors.margins: 12
      spacing: 6

      Text {
        width: parent.width
        text: "Ajustes · funciones"
        color: root.accent
        font.family: root.fontFamily
        font.pixelSize: 16
        textFormat: Text.PlainText
      }

      Text {
        width: parent.width
        text: root.error
        color: root.danger
        font.family: root.fontFamily
        font.pixelSize: 12
        textFormat: Text.PlainText
      }

      ListView {
        id: list
        width: parent.width
        height: parent.height - 90
        model: root.keys
        clip: true

        delegate: Rectangle {
          width: list.width
          height: 30
          radius: theme && theme.rowRadius !== undefined ? theme.rowRadius : 5
          color: root.features && root.features[modelData]
            ? (theme && theme.parts && theme.parts["row.selected"]
               ? theme.parts["row.selected"].background : "#298fe6c6")
            : (theme && theme.parts && theme.parts.row
               ? theme.parts.row.background : "#08121616")

          Row {
            anchors.fill: parent
            anchors.leftMargin: 8
            spacing: 12

            Text {
              anchors.verticalCenter: parent.verticalCenter
              width: 150
              text: modelData
              color: root.ink
              font.family: root.fontFamily
              font.pixelSize: 13
              textFormat: Text.PlainText
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: root.features && root.features[modelData] ? "on" : "off"
              color: root.features && root.features[modelData] ? root.accent : root.muted
              font.family: root.fontFamily
              font.pixelSize: 13
              textFormat: Text.PlainText
            }
          }

          MouseArea {
            anchors.fill: parent
            onClicked: root.toggle(modelData)
          }
        }
      }

      Text {
        width: parent.width
        text: "Esc para volver"
        color: root.muted
        font.family: root.fontFamily
        font.pixelSize: 12
        textFormat: Text.PlainText
      }
    }
  }
}
