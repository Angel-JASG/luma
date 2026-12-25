import QtQuick
import QtQuick.Window
import "../DesktopApps.js" as DesktopApps

// Raíz del anfitrión F1: búsqueda y preview de archivos sin Quickshell ni Omarchy.
Window {
  id: root
  width: 900
  height: 420
  color: "#16181c"
  flags: Qt.FramelessWindowHint

  property string selectedPath: ""
  property string selectedAppId: ""
  property int selectedIndex: 0
  property var hostConfig: LumaHost.config()
  property bool filesEnabled: Boolean(hostConfig.features && hostConfig.features.files)
  property bool previewsEnabled: Boolean(hostConfig.features && hostConfig.features.previews)
  property bool settingsOpen: false

  // Comprobación de integración para --check-qml; no se expone a la UI.
  function integrationCheck() {
    if (LumaHost.searchRoots().length === 0) return false
    search.searchEnabled = true
    search.query = "probe"
    search.refresh()
    var path = ""
    for (var i = 0; i < search.rows.length; i++) {
      if (search.rows[i].name === "probe.txt") { path = search.rows[i].path; break }
    }
    if (path.length === 0) return false
    preview.previewEnabled = true
    preview.path = path
    preview.refresh()
    var okFlow = preview.info.length > 0
      && preview.text.indexOf("luma-qml-probe") !== -1
    var png = LumaHost.searchRoots()[0] + "/probe.png"
    var imgProbe = LumaHost.run(["identify", "-ping", "-format", "%wx%h", png], 6000, 65536)
    preview.path = png
    var okImage = !imgProbe.ok || preview.info.indexOf("2x3") !== -1
    preview.path = path
    var okSettings = settings.setFeature("web", true)
      && LumaHost.config().features.web === true
      && settings.setFeature("web", false)
      && LumaHost.config().features.web === false
    var okApps = DesktopApps.toRows(search.apps, "Probe", 5).length === 1
      && LumaHost.launchApp("luma-qml.desktop")
      && !LumaHost.launchApp("no-existe.desktop")
    instant.calcEnabled = true
    instant.query = "2+3*4"
    instant.refresh()
    var okCalc = instant.text === "14"
    var ratesUrl = "https://api.frankfurter.dev/v1/latest?base=MXN&symbols=USD"
    var cacheOk = LumaHost.writeText(instant.cachePath("frankfurter", "MXN"), JSON.stringify({
      url: ratesUrl,
      savedAt: Date.now(),
      payload: '{"base":"MXN","date":"2026-12-25","rates":{"USD":0.05}}'
    }))
    instant.currencyEnabled = true
    instant.query = "100 USD a MXN"
    instant.refresh()
    var okCurrency = cacheOk && instant.text === "2000 MXN"
    instant.calcEnabled = Boolean(root.hostConfig.features && root.hostConfig.features.calc)
    instant.currencyEnabled = Boolean(root.hostConfig.features && root.hostConfig.features.currency)
    instant.query = input.text
    return okFlow && okImage && okSettings && okApps && okCalc && okCurrency
  }

  Search {
    id: search
    searchEnabled: root.filesEnabled
    query: input.text
    onRowsChanged: {
      root.selectedIndex = 0
      var first = search.rows.length > 0 ? search.rows[0] : null
      root.selectedAppId = first && first.kind === "app" ? first.id : ""
      root.selectedPath = first && first.kind !== "app" ? first.path : ""
    }
    onPicked: {
      if (LumaHost.openPath(path)) Qt.quit()
    }
  }

  function activate(shift) {
    if (!root.filesEnabled) return
    if (root.selectedAppId.length > 0) {
      if (!shift && LumaHost.launchApp(root.selectedAppId)) Qt.quit()
      return
    }
    if (root.selectedPath.length === 0) return
    if (shift) {
      LumaHost.run(["wl-copy", "--", root.selectedPath], 6000, 65536)
      Qt.quit()
    } else {
      search.picked(root.selectedPath)
    }
  }

  onSelectedIndexChanged: if (search.rows.length > 0)
    list.positionViewAtIndex(root.selectedIndex, ListView.Contain)

  Instant {
    id: instant
    query: input.text
    calcEnabled: Boolean(hostConfig.features && hostConfig.features.calc)
    currencyEnabled: Boolean(hostConfig.features && hostConfig.features.currency)
  }

  FilePreview {
    id: preview
    previewEnabled: root.previewsEnabled
    path: root.selectedPath
  }

  Settings {
    id: settings
    z: 10
    visible: root.settingsOpen
    x: 20
    y: 90
    width: parent.width - 40
    height: parent.height - 110
    features: root.hostConfig.features
    onSaved: root.hostConfig = LumaHost.config()
    onClose: {
      root.settingsOpen = false
      input.focus = true
    }
  }

  Rectangle {
    x: 20
    y: 18
    width: parent.width - 40
    height: 56
    radius: 10
    color: "#1f2229"
    border.color: "#3a3f47"

    TextInput {
      id: input
      anchors.fill: parent
      anchors.margins: 16
      maximumLength: 512
      color: "#e8eaed"
      font.pixelSize: 20
      focus: true
      onTextChanged: {
        if (text.trim() === "ajustes") {
          root.settingsOpen = true
          text = ""
          focus = false
        }
      }
      Keys.onEscapePressed: {
        if (root.settingsOpen) {
          root.settingsOpen = false
          focus = true
        } else {
          Qt.quit()
        }
      }
      Keys.onDownPressed: {
        if (search.rows.length === 0) return
        root.selectedIndex = (root.selectedIndex + 1) % search.rows.length
        var item = search.rows[root.selectedIndex]
        root.selectedAppId = item.kind === "app" ? item.id : ""
        root.selectedPath = item.kind !== "app" ? item.path : ""
      }
      Keys.onUpPressed: {
        if (search.rows.length === 0) return
        root.selectedIndex = (root.selectedIndex - 1 + search.rows.length) % search.rows.length
        var item = search.rows[root.selectedIndex]
        root.selectedAppId = item.kind === "app" ? item.id : ""
        root.selectedPath = item.kind !== "app" ? item.path : ""
      }
      Keys.onReturnPressed: activate(Boolean(event.modifiers & Qt.ShiftModifier))
      Keys.onEnterPressed: activate(Boolean(event.modifiers & Qt.ShiftModifier))
    }
  }

  Rectangle {
    x: 20
    y: 90
    width: 360
    height: parent.height - 110
    radius: 10
    color: "#1b1e24"
    border.color: "#30343c"

    ListView {
      id: list
      anchors.fill: parent
      anchors.margins: 8
      model: search.rows
      currentIndex: root.selectedIndex
      clip: true
      delegate: Rectangle {
        width: list.width
        height: 34
        radius: 6
        color: index === root.selectedIndex ? "#2b3340" : "transparent"

        Text {
          anchors.fill: parent
          anchors.margins: 8
          text: modelData.kind === "app" ? modelData.name : modelData.relative
          color: "#e8eaed"
          font.pixelSize: 14
          elide: Text.ElideRight
          textFormat: Text.PlainText
        }

        MouseArea {
          anchors.fill: parent
          onClicked: {
            root.selectedIndex = index
            root.selectedAppId = modelData.kind === "app" ? modelData.id : ""
            root.selectedPath = modelData.kind === "app" ? "" : modelData.path
          }
        }
      }
    }
  }

  Rectangle {
    x: 396
    y: 90
    width: parent.width - 416
    height: parent.height - 110
    radius: 10
    color: "#1b1e24"
    border.color: "#30343c"

    Flickable {
      anchors.fill: parent
      anchors.margins: 12
      contentHeight: body.height
      clip: true

      Column {
        id: body
        width: parent.width

        Text {
          visible: instant.text.length > 0
          width: parent.width
          text: instant.text
          color: "#e8eaed"
          font.pixelSize: 22
          wrapMode: Text.WrapAnywhere
          textFormat: Text.PlainText
        }

        Text {
          visible: instant.info.length > 0
          width: parent.width
          text: instant.info
          color: "#8fa0b5"
          font.pixelSize: 12
          textFormat: Text.PlainText
        }

        Text {
          visible: instant.text.length === 0 && instant.info.length === 0
          width: parent.width
          text: root.selectedPath
          color: "#8fa0b5"
          font.pixelSize: 12
          wrapMode: Text.WrapAnywhere
          textFormat: Text.PlainText
        }

        Text {
          visible: instant.text.length === 0 && instant.info.length === 0
          width: parent.width
          text: preview.info
          color: "#8fa0b5"
          font.pixelSize: 12
          textFormat: Text.PlainText
        }

        Text {
          visible: instant.text.length === 0 && instant.info.length === 0
          width: parent.width
          text: preview.text
          color: "#e8eaed"
          font.pixelSize: 13
          wrapMode: Text.WrapAnywhere
          textFormat: Text.PlainText
        }
      }
    }
  }
}
