import QtQuick
import QtQuick.Window
import "../DesktopApps.js" as DesktopApps
import "../Theme.js" as Theme
import "../../core/Color.js" as Color
import "../../core/Jsonc.js" as Jsonc
import "../../core/ThemeSpec.js" as ThemeSpec
import "../../core/Themes.js" as Themes

// Raíz del anfitrión F1: búsqueda y preview con los tokens del tema activo.
Window {
  id: root
  width: 900
  height: 420
  color: "transparent"
  flags: Qt.FramelessWindowHint

  property string selectedPath: ""
  property string selectedAppId: ""
  property int selectedIndex: 0
  property var hostConfig: LumaHost.config()
  property var theme: Theme.resolve(LumaHost.theme(), {
    Color: Color, Jsonc: Jsonc, ThemeSpec: ThemeSpec, Themes: Themes
  })
  property bool filesEnabled: Boolean(hostConfig.features && hostConfig.features.files)
  property bool previewsEnabled: Boolean(hostConfig.features && hostConfig.features.previews)
  property bool settingsOpen: false

  function part(name, key, fallback) {
    var group = theme && theme.parts ? theme.parts[name] : null
    if (!group || group[key] === undefined || group[key] === null) return fallback
    return group[key]
  }

  function partBorder(name, key, fallback) {
    var border = part(name, "border", null)
    if (!border || border[key] === undefined || border[key] === null) return fallback
    return border[key]
  }

  readonly property color ink: theme && theme.palette && theme.palette.ink
    ? theme.palette.ink : "#edf5f0"
  readonly property color muted: theme && theme.palette && theme.palette.muted
    ? theme.palette.muted : "#8e9490"
  readonly property color accent: theme && theme.palette && theme.palette.accent
    ? theme.palette.accent : "#8fe6c6"
  readonly property color panelBg: part("panel", "background", "#f016181c")
  readonly property color panelBorder: partBorder("panel", "color", "#42a79af5")
  readonly property int panelRadius: theme && theme.radius !== undefined ? theme.radius : 18
  readonly property int panelBorderWidth: partBorder("panel", "width", 1)
  readonly property color fieldBg: part("field", "background", "#0b8fe6c6")
  readonly property color fieldBorder: partBorder("field", "color", "#3d8fe6c6")
  readonly property int fieldRadius: theme && theme.fieldRadius !== undefined
    ? theme.fieldRadius : Math.max(0, panelRadius - 4)
  readonly property int fieldHeight: theme && theme.fieldHeight !== undefined
    ? theme.fieldHeight : 52
  readonly property color listBg: part("list", "background", "#08121616")
  readonly property color listBorder: partBorder("list", "color", panelBorder)
  readonly property color previewBg: part("preview", "background", "#08121616")
  readonly property color previewBorder: partBorder("preview", "color", panelBorder)
  readonly property color rowBg: part("row", "background", "transparent")
  readonly property color rowSelectedBg: part("row.selected", "background", "#298fe6c6")
  readonly property color rowSelectedInk: part("row.selected", "text", ink)
  readonly property color rowMuted: part("row", "muted", muted)
  readonly property int rowRadius: theme && theme.rowRadius !== undefined ? theme.rowRadius : 8
  readonly property int spacing: theme && theme.spacing !== undefined ? theme.spacing : 9
  readonly property int bodySize: theme && theme.typography && theme.typography.rowSize
    ? theme.typography.rowSize : 14
  readonly property int headingSize: theme && theme.typography && theme.typography.size
    ? theme.typography.size : 20
  readonly property bool pixelFont: theme && theme.typography
    && String(theme.typography.family) === "pixel"
  readonly property string fontFamily: pixelFont ? pixel.name : ""

  FontLoader {
    id: pixel
    source: "../../assets/fonts/Silkscreen-Regular.ttf"
  }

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
    var okTheme = Boolean(root.theme && root.theme.id === "glass"
      && root.theme.palette && root.theme.parts)
    instant.calcEnabled = Boolean(root.hostConfig.features && root.hostConfig.features.calc)
    instant.currencyEnabled = Boolean(root.hostConfig.features && root.hostConfig.features.currency)
    instant.query = input.text
    return okFlow && okImage && okSettings && okApps && okCalc && okCurrency && okTheme
  }

  Rectangle {
    anchors.fill: parent
    radius: root.panelRadius
    color: root.panelBg
    border.color: root.panelBorder
    border.width: root.panelBorderWidth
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
    x: root.spacing + 8
    y: root.fieldHeight + root.spacing * 2 + 8
    width: parent.width - (root.spacing + 8) * 2
    height: parent.height - y - (root.spacing + 8)
    features: root.hostConfig.features
    theme: root.theme
    fontFamily: root.fontFamily
    onSaved: root.hostConfig = LumaHost.config()
    onClose: {
      root.settingsOpen = false
      input.focus = true
    }
  }

  Rectangle {
    x: root.spacing + 8
    y: root.spacing + 8
    width: parent.width - (root.spacing + 8) * 2
    height: root.fieldHeight
    radius: root.fieldRadius
    color: root.fieldBg
    border.color: root.fieldBorder
    border.width: 1

    TextInput {
      id: input
      anchors.fill: parent
      anchors.margins: 14
      maximumLength: 512
      color: root.ink
      font.family: root.fontFamily
      font.pixelSize: root.headingSize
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
    x: root.spacing + 8
    y: root.fieldHeight + root.spacing * 2 + 8
    width: 340
    height: parent.height - y - (root.spacing + 8)
    radius: Math.max(0, root.panelRadius - 4)
    color: root.listBg
    border.color: root.listBorder
    border.width: 1

    ListView {
      id: list
      anchors.fill: parent
      anchors.margins: 6
      model: search.rows
      currentIndex: root.selectedIndex
      clip: true
      delegate: Rectangle {
        width: list.width
        height: root.bodySize + 20
        radius: root.rowRadius
        color: index === root.selectedIndex ? root.rowSelectedBg : root.rowBg

        Text {
          anchors.fill: parent
          anchors.margins: 8
          text: modelData.kind === "app" ? modelData.name : modelData.relative
          color: index === root.selectedIndex ? root.rowSelectedInk : root.ink
          font.family: root.fontFamily
          font.pixelSize: root.bodySize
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
    x: root.spacing * 2 + 356
    y: root.fieldHeight + root.spacing * 2 + 8
    width: parent.width - x - (root.spacing + 8)
    height: parent.height - y - (root.spacing + 8)
    radius: Math.max(0, root.panelRadius - 4)
    color: root.previewBg
    border.color: root.previewBorder
    border.width: 1

    Flickable {
      anchors.fill: parent
      anchors.margins: 12
      contentHeight: body.height
      clip: true

      Column {
        id: body
        width: parent.width
        spacing: 6

        Text {
          visible: instant.text.length > 0
          width: parent.width
          text: instant.text
          color: root.accent
          font.family: root.fontFamily
          font.pixelSize: root.headingSize + 4
          wrapMode: Text.WrapAnywhere
          textFormat: Text.PlainText
        }

        Text {
          visible: instant.info.length > 0
          width: parent.width
          text: instant.info
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: Math.max(10, root.bodySize - 2)
          textFormat: Text.PlainText
        }

        Text {
          visible: instant.text.length === 0 && instant.info.length === 0
          width: parent.width
          text: root.selectedPath
          color: root.muted
          font.family: root.fontFamily
          font.pixelSize: Math.max(10, root.bodySize - 2)
          wrapMode: Text.WrapAnywhere
          textFormat: Text.PlainText
        }

        Text {
          visible: instant.text.length === 0 && instant.info.length === 0
          width: parent.width
          text: preview.info
          color: root.accent
          font.family: root.fontFamily
          font.pixelSize: Math.max(10, root.bodySize - 2)
          textFormat: Text.PlainText
        }

        Text {
          visible: instant.text.length === 0 && instant.info.length === 0
          width: parent.width
          text: preview.text
          color: root.ink
          font.family: root.fontFamily
          font.pixelSize: root.bodySize
          wrapMode: Text.WrapAnywhere
          textFormat: Text.PlainText
        }
      }
    }
  }
}
