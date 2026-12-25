import QtQuick

// Ajustes del anfitrión F1. Conserva el resto de claves de config.json.
Item {
  id: root
  property var features: ({})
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

  Rectangle {
    anchors.fill: parent
    radius: 10
    color: "#1b1e24"
    border.color: "#30343c"

    Column {
      anchors.fill: parent
      anchors.margins: 12
      spacing: 6

      Text {
        width: parent.width
        text: "Ajustes · funciones"
        color: "#e8eaed"
        font.pixelSize: 16
        textFormat: Text.PlainText
      }

      Text {
        width: parent.width
        text: root.error
        color: "#e58a8a"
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
          radius: 5
          color: index % 2 === 0 ? "#22262e" : "#1e2229"

          Row {
            anchors.fill: parent
            anchors.leftMargin: 8
            spacing: 12

            Text {
              anchors.verticalCenter: parent.verticalCenter
              width: 150
              text: modelData
              color: "#e8eaed"
              font.pixelSize: 13
              textFormat: Text.PlainText
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              text: root.features && root.features[modelData] ? "on" : "off"
              color: root.features && root.features[modelData] ? "#8fd19e" : "#8fa0b5"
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
        color: "#8fa0b5"
        font.pixelSize: 12
        textFormat: Text.PlainText
      }
    }
  }
}
