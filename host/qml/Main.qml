import QtQuick
import QtQuick.Window
import "../DesktopApps.js" as DesktopApps
import "../Icons.js" as Icons
import "../Theme.js" as Theme
import "../../core/Color.js" as Color
import "../../core/Jsonc.js" as Jsonc
import "../../core/ThemeSpec.js" as ThemeSpec
import "../../core/Themes.js" as Themes
import "../../core/Greeting.js" as Greeting
import "../../core/Preview.js" as Preview

// Raíz del anfitrión F1: tarjeta configurable con el diseño y los tokens de
// Luma 0.1.4, sin Quickshell ni imports de Omarchy.
Window {
  id: root
  width: cardWidth + (windowPad + glowPad + entrancePad) * 2
  height: cardHeight + (windowPad + glowPad) * 2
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
  property bool closing: false
  readonly property bool reduceMotion: hostConfig.animations === false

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
  function effectOf(value, fallback) {
    return value === undefined || value === null ? fallback : value
  }

  readonly property int padding: Math.max(0, Number(theme.spacing) || 9)
  readonly property int windowPad: Math.max(0, Number(theme.inset) || 3)
  readonly property bool hasGradientHalo: Boolean(theme.borderGradientColors
    && theme.borderGradientColors.length >= 2)
  readonly property int glowPad: hasGradientHalo ? 40 : 0
  readonly property int entrancePad: {
    var ent = String(theme.animations && theme.animations.entrance || "")
    var ex = String(theme.exitStyle || (theme.animations && theme.animations.exit) || "")
    return ent.indexOf("slide-") === 0 || ex.indexOf("slide-") === 0 ? 40 : 0
  }
  readonly property int cardRadius: Math.max(0, Number(theme.radius) || 0)
  readonly property int fieldRadius: theme.fieldRadius !== undefined
    ? Math.max(0, Number(theme.fieldRadius)) : Math.max(0, cardRadius - 8)
  readonly property int fieldHeight: Math.max(36, Number(theme.fieldHeight) || 52)
  readonly property int rowHeight: Math.max(30, Number(theme.typography && theme.typography.rowSize || 14) + 24)
  readonly property int rowRadius: Math.max(0, Number(theme.rowRadius) || 0)
  readonly property int rowGap: Math.max(0, Number(theme.rowGap) || 2)
  readonly property bool rowJoined: String(theme.rowJoin || "separate") === "joined"
  readonly property int listRadius: theme.listRadius !== undefined
    ? Math.max(0, Number(theme.listRadius)) : rowRadius
  readonly property int listPad: Math.max(0, Number(theme.listPadding) || 0)
  readonly property int previewPad: Math.max(0, Number(theme.previewPadding) || 12)
  readonly property int listGap: 6
  readonly property int columnGap: 12
  readonly property int cardWidth: Math.max(320, Math.min(980, Math.round(Screen.width * 0.64)))
  readonly property bool actionVisible: (instant.copyValue.length > 0 || instant.error)
    && !settingsOpen
  readonly property bool hasRows: search.rows.length > 0 && !actionVisible && !settingsOpen
  readonly property bool filePreviewVisible: hasRows && root.selectedPath.length > 0
    && root.previewsEnabled
  readonly property bool twoPane: filePreviewVisible && cardWidth >= 620
  readonly property int previewHeight: Math.min(236, root.bodyHeight)
  readonly property int previewWidth: Math.max(220, Math.min(360,
    cardWidth - padding * 2 - columnGap - 240))
  readonly property int listWidth: twoPane
    ? cardWidth - padding * 2 - previewWidth - columnGap
    : cardWidth - padding * 2
  readonly property int maxRows: Math.max(3, Math.min(10,
    Math.floor(Screen.height * 0.52 / rowHeight)))
  readonly property int listRowsHeight: hasRows
    ? Math.max(rowHeight, Math.min(search.rows.length, maxRows) * rowHeight - rowGap) : 0
  readonly property int bodyHeight: Math.max(
    actionVisible ? rowHeight : 0,
    hasRows ? Math.max(listRowsHeight, filePreviewVisible ? 236 : 0) : 0)
  readonly property int cardHeight: Math.max(
    padding * 2 + fieldHeight + (bodyHeight > 0 ? listGap + bodyHeight : 0),
    settingsOpen ? 420 : 0)

  readonly property color ink: theme && theme.palette ? theme.palette.ink : "#edf5f0"
  readonly property color muted: theme && theme.palette ? theme.palette.muted : "#8e9490"
  readonly property color accent: theme && theme.palette ? theme.palette.accent : "#8fe6c6"
  readonly property color fieldText: part("field", "text", ink)
  readonly property color fieldMuted: part("field", "muted", muted)
  readonly property color rowText: part("row", "text", ink)
  readonly property color rowBorder: partBorder("row", "color", "transparent")
  readonly property color selectedInk: part("row.selected", "text", ink)
  readonly property color selectedBorder: partBorder("row.selected", "color", "transparent")
  readonly property int selectedBorderWidth: partBorder("row.selected", "width", 1)
  readonly property color rowBg: rowJoined ? "transparent" : part("row", "background", "transparent")
  readonly property color selectedBg: part("row.selected", "background", accent)
  readonly property int titleSize: theme && theme.typography && theme.typography.size
    ? Number(theme.typography.size) : 15
  readonly property int bodySize: theme && theme.typography && theme.typography.rowSize
    ? Number(theme.typography.rowSize) : 14
  readonly property bool pixelFont: theme && theme.typography
    && String(theme.typography.family) === "pixel"
  readonly property string fontFamily: pixelFont ? pixel.name : ""
  readonly property int textEffect: theme && theme.typography
    && String(theme.typography.effect) === "outline" ? Text.Outline : Text.Normal
  readonly property color effectColor: theme && theme.typography
    && theme.typography.effectColor ? theme.typography.effectColor : "transparent"
  readonly property int entranceMs: reduceMotion ? 0
    : (theme && theme.animations
       ? Math.max(0, Number(theme.animations.duration) || 140) : 140)
  readonly property int exitMs: {
    if (reduceMotion) return 0
    var ms = theme && theme.exitMs !== undefined ? theme.exitMs
      : (theme && theme.animations ? theme.animations.exitMs : undefined)
    return Math.max(0, Number(ms !== undefined ? ms : entranceMs) || 0)
  }
  readonly property string exitStyle: theme && theme.exitStyle
    ? String(theme.exitStyle) : (theme && theme.animations
      ? String(theme.animations.exit || "fade") : "fade")

  function motion(ms) { return reduceMotion ? 0 : Math.max(0, Number(ms) || 0) }
  function playFx(name) { if (fx) fx.play(name) }

  function close() {
    if (closing) return
    playFx("close")
    if (glass) glass.stop()
    closing = true
    closeTimer.interval = exitMs
    closeTimer.restart()
  }

  Timer {
    id: closeTimer
    onTriggered: Qt.quit()
  }

  FontLoader {
    id: pixel
    source: "../../assets/fonts/Silkscreen-Regular.ttf"
  }

  readonly property string greeting: {
    var home = LumaHost.env("HOME")
    var words = home.split("/")
    var who = LumaHost.config() && root.hostConfig.displayName
      ? String(root.hostConfig.displayName)
      : Greeting.displayName(words.length > 0 ? words[words.length - 1] : "")
    var hour = new Date().getHours()
    var key = Greeting.greetingKey(hour)
    var prefix = key === "morning" ? "Buenos días, %1"
      : key === "afternoon" ? "Buenas tardes, %1" : "Buenas noches, %1"
    return Greeting.greetingText(prefix, who)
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
    search.query = ""
    search.refresh()
    instant.features = {
      calc: true, currency: true, units: true, time: true, quicklinks: true, web: true
    }
    var qlCfgOk = LumaHost.writeText(LumaHost.configHome() + "/luma/config.json",
      '{"quicklinks":{"@gh":"https://github.com"}}').ok
    root.hostConfig = LumaHost.config()
    instant.query = "2+3*4"
    instant.refresh()
    var okCalc = instant.value === "= 14" && root.actionVisible
      && root.bodyHeight === root.rowHeight
      && root.cardHeight === root.padding * 2 + root.fieldHeight
        + root.listGap + root.rowHeight
    var ratesUrl = "https://api.frankfurter.dev/v1/latest?base=MXN&symbols=USD"
    var cacheOk = LumaHost.writeText(instant.cachePath("frankfurter", "MXN"), JSON.stringify({
      url: ratesUrl,
      savedAt: Date.now(),
      payload: '{"base":"MXN","date":"2026-12-25","rates":{"USD":0.05}}'
    }))
    instant.query = "100 USD a MXN"
    instant.refresh()
    var okCurrency = cacheOk && instant.value === "= 2000 MXN"
    instant.query = "10 km a mi"
    instant.refresh()
    var okUnits = instant.value.indexOf("mi") !== -1 && instant.icon === "units"
    instant.query = "hora tokyo"
    instant.refresh()
    var okTime = /^\d{2}:\d{2}$/.test(instant.value) && instant.icon === "time"
    instant.query = "@gh"
    instant.refresh()
    var okQuick = qlCfgOk && instant.copyValue === "https://github.com"
      && instant.icon === "link"
    instant.query = "!g hola"
    instant.refresh()
    var okWeb = instant.value === "www.google.com" && instant.icon === "search"
    var okTheme = Boolean(root.theme && root.theme.id === "glass"
      && root.theme.parts && root.theme.parts.panel
      && root.theme.parts.panel.border && root.theme.animations
      && root.theme.actions && root.theme.background === null
      && root.theme.exitStyle === "fall")
    glass.triggerAction(0.2, 120, root.accent)
    fx.play("type")
    var okFrame = glass.frameAlphaAt(0.5) > 0
    LumaHost.writeText(LumaHost.configHome() + "/luma/config.json", "{}")
    root.hostConfig = LumaHost.config()
    instant.features = root.hostConfig.features
    instant.quicklinks = root.hostConfig.quicklinks || ({})
    instant.query = input.text
    preview.path = root.selectedPath
    search.query = input.text
    search.refresh()
    return okFlow && okImage && okSettings && okApps && okCalc && okCurrency
      && okUnits && okTime && okQuick && okWeb && okTheme && okFrame
  }

  onActionVisibleChanged: if (root.actionVisible) root.playFx("resolve")

  onSelectedIndexChanged: if (search.rows.length > 0) {
    list.positionViewAtIndex(root.selectedIndex, ListView.Contain)
    root.playFx("select")
  }

  Item {
    id: card
    property bool revealed: false
    readonly property string entranceStyle: String(root.theme.animations
      && root.theme.animations.entrance || "fade")
    readonly property int baseX: root.entrancePad + root.glowPad + root.windowPad
    readonly property int baseY: root.glowPad + root.windowPad
    readonly property int startScale: entranceStyle === "pop" ? 0.86
      : (entranceStyle === "scale" || entranceStyle === "shrink" ? 0.96 : 1)
    readonly property int startDx: entranceStyle === "slide-left" ? 36
      : entranceStyle === "slide-right" ? -36 : 0
    readonly property int startDy: entranceStyle === "rise" ? 10
      : entranceStyle === "fall" ? -10 : 0
    readonly property int endScale: root.exitStyle === "pop" ? 0.86
      : (root.exitStyle === "scale" || root.exitStyle === "shrink" ? 0.96 : 1)
    readonly property int endDx: root.exitStyle === "slide-left" ? -36
      : root.exitStyle === "slide-right" ? 36 : 0
    readonly property int endDy: root.exitStyle === "rise" ? -10
      : root.exitStyle === "fall" ? 10 : 0
    x: root.closing ? baseX + endDx : (revealed ? baseX : baseX + startDx)
    y: root.closing ? baseY + endDy : (revealed ? baseY : baseY + startDy)
    width: root.cardWidth
    height: root.cardHeight
    opacity: root.closing || !revealed ? 0 : 1
    scale: root.closing ? endScale : (revealed ? 1 : startScale)
    transformOrigin: Item.Center
    transform: Translate { x: fx.shakeOffset }

    Component.onCompleted: Qt.callLater(function() {
      card.revealed = true
      glass.replay()
      root.playFx("open")
    })

    Behavior on opacity {
      NumberAnimation {
        duration: root.closing ? root.exitMs : root.entranceMs
        easing.type: Easing.OutCubic
      }
    }
    Behavior on scale {
      NumberAnimation {
        duration: root.closing ? root.exitMs : root.entranceMs
        easing.type: (!root.closing && card.entranceStyle === "pop")
          ? Easing.OutBack : Easing.OutCubic
      }
    }
    Behavior on x {
      NumberAnimation {
        duration: root.closing ? root.exitMs : root.entranceMs
        easing.type: Easing.OutCubic
      }
    }
    Behavior on y {
      NumberAnimation {
        duration: root.closing ? root.exitMs : root.entranceMs
        easing.type: Easing.OutCubic
      }
    }

    GlassSurface {
      id: glass
      anchors.fill: parent
      theme: root.theme
      part: "panel"
      radius: root.cardRadius
      accent: root.accent
      background: root.theme.background || null
      backgroundSource: String(root.theme.backgroundSource || "")
      borderKeyframes: root.theme.borderKeyframes || []
      borderLoop: String(root.theme.borderLoop || "none")
      fontFamily: root.fontFamily
      reduceMotion: root.reduceMotion
      running: !root.closing
    }

    ActionFx {
      id: fx
      anchors.fill: parent
      radius: root.cardRadius
      effects: root.theme.actions || ({})
      accent: root.accent
      enabled: !root.reduceMotion
      onPulseRequested: function(intensity, duration, color) {
        glass.triggerAction(intensity, duration, color)
      }
    }

    Item {
      id: body
      anchors.fill: parent
      anchors.margins: root.padding

      GlassSurface {
        id: fieldSurface
        anchors.top: parent.top
        anchors.left: parent.left
        width: root.listWidth
        height: root.fieldHeight
        theme: root.theme
        part: "field"
        radius: root.fieldRadius
        accent: root.accent
        reduceMotion: root.reduceMotion
        running: !root.closing
      }

      TextInput {
        id: input
        anchors.fill: fieldSurface
        anchors.leftMargin: 15
        anchors.rightMargin: 15
        maximumLength: 512
        color: root.fieldText
        font.family: root.fontFamily
        font.pixelSize: root.titleSize
        focus: true
        onTextChanged: {
          if (text.trim() === "ajustes") {
            root.settingsOpen = true
            text = ""
            focus = false
            return
          }
          root.playFx("type")
        }
        Keys.onEscapePressed: {
          if (root.settingsOpen) {
            root.settingsOpen = false
            focus = true
          } else if (input.text.length > 0) {
            input.text = ""
            root.playFx("close")
          } else {
            root.close()
          }
        }
        Keys.onDownPressed: {
          if (root.actionVisible || search.rows.length === 0) return
          root.selectedIndex = (root.selectedIndex + 1) % search.rows.length
          var item = search.rows[root.selectedIndex]
          root.selectedAppId = item.kind === "app" ? item.id : ""
          root.selectedPath = item.kind !== "app" ? item.path : ""
        }
        Keys.onUpPressed: {
          if (root.actionVisible || search.rows.length === 0) return
          root.selectedIndex = (root.selectedIndex - 1 + search.rows.length) % search.rows.length
          var item = search.rows[root.selectedIndex]
          root.selectedAppId = item.kind === "app" ? item.id : ""
          root.selectedPath = item.kind !== "app" ? item.path : ""
        }
        Keys.onReturnPressed: activate(Boolean(event.modifiers & Qt.ShiftModifier))
        Keys.onEnterPressed: activate(Boolean(event.modifiers & Qt.ShiftModifier))
      }

      Text {
        anchors.left: fieldSurface.left
        anchors.leftMargin: 15
        anchors.right: fieldSurface.right
        anchors.rightMargin: 15
        anchors.verticalCenter: fieldSurface.verticalCenter
        visible: input.text.length === 0 && !root.settingsOpen
        text: root.greeting
        color: root.fieldMuted
        font.family: root.fontFamily
        font.pixelSize: root.titleSize
        style: root.textEffect
        styleColor: root.effectColor
        opacity: 0.88
        textFormat: Text.PlainText
      }

      Rectangle {
        anchors.top: fieldSurface.bottom
        anchors.topMargin: 7
        anchors.horizontalCenter: fieldSurface.horizontalCenter
        width: Math.max(0, fieldSurface.width - 30)
        height: 1
        color: root.accent
        opacity: 0.55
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
          if (LumaHost.openPath(path)) {
            root.playFx("execute")
            root.close()
          } else root.playFx("error")
        }
      }

      Instant {
        id: instant
        query: input.text
        features: root.hostConfig.features
        quicklinks: root.hostConfig.quicklinks || ({})
      }

      FilePreview {
        id: preview
        previewEnabled: root.previewsEnabled
        path: root.selectedPath
      }

      function activate(shift) {
        if (root.actionVisible && instant.copyValue.length > 0) {
          LumaHost.run(["wl-copy", "--", instant.copyValue], 6000, 65536)
          root.playFx("copy")
          root.close()
          return
        }
        if (root.actionVisible && instant.error) {
          root.playFx("error")
          return
        }
        if (!root.filesEnabled) return
        if (root.selectedAppId.length > 0) {
          if (shift) return
          if (LumaHost.launchApp(root.selectedAppId)) {
            root.playFx("execute")
            root.close()
          } else root.playFx("error")
          return
        }
        if (root.selectedPath.length === 0) return
        if (shift) {
          LumaHost.run(["wl-copy", "--", root.selectedPath], 6000, 65536)
          root.playFx("copy")
          root.close()
        } else {
          search.picked(root.selectedPath)
        }
      }

      ActionPreview {
        id: action
        visible: root.actionVisible
        anchors.top: fieldSurface.bottom
        anchors.topMargin: root.listGap
        anchors.left: parent.left
        width: root.cardWidth - root.padding * 2
        height: root.rowHeight
        title: instant.title
        subtitle: instant.subtitle
        value: instant.value
        icon: instant.icon
        accent: root.accent
        ink: root.selectedInk
        muted: part("row.selected", "muted", root.muted)
        background: root.selectedBg
        border: root.selectedBorder
        borderWidth: root.selectedBorderWidth
        radius: root.rowRadius
        fontFamily: root.fontFamily
        textEffect: root.textEffect
        effectColor: root.effectColor
        textSize: root.bodySize
        onActivated: body.activate(false)
      }

      Item {
        id: listPane
        anchors.top: fieldSurface.bottom
        anchors.topMargin: root.listGap
        anchors.left: parent.left
        width: root.listWidth
        height: root.listRowsHeight
        visible: root.hasRows && (root.twoPane || !root.filePreviewVisible)

        GlassSurface {
          anchors.fill: parent
          theme: root.theme
          part: "list"
          radius: root.listRadius
          accent: root.accent
          reduceMotion: root.reduceMotion
          running: !root.closing
        }

        ListView {
          id: list
          anchors.fill: parent
          anchors.margins: root.listPad
          model: search.rows
          currentIndex: root.selectedIndex
          spacing: root.rowGap
          clip: true
          delegate: Rectangle {
            x: root.rowJoined ? 0 : 2
            width: list.width - (root.rowJoined ? 0 : 4)
            height: root.rowHeight - root.rowGap
            radius: root.rowJoined && index !== root.selectedIndex ? 0 : root.rowRadius
            color: index === root.selectedIndex ? root.selectedBg : root.rowBg
            border.color: index === root.selectedIndex ? root.selectedBorder : root.rowBorder
            border.width: index === root.selectedIndex
              ? root.selectedBorderWidth : partBorder("row", "width", 0)

            Image {
              id: rowAppIcon
              x: 10
              anchors.verticalCenter: parent.verticalCenter
              width: 16
              height: 16
              source: modelData.kind === "app"
                ? "image://luma/app/" + modelData.id : ""
              sourceSize.width: 32
              sourceSize.height: 32
              visible: modelData.kind === "app" && status === Image.Ready
              asynchronous: true
            }

            Image {
              x: 10
              anchors.verticalCenter: parent.verticalCenter
              width: 16
              height: 16
              source: Icons.uri(Icons.forRow(modelData),
                index === root.selectedIndex ? root.selectedInk : root.accent)
              visible: status === Image.Ready
                && (modelData.kind !== "app" || rowAppIcon.status !== Image.Ready)
              asynchronous: true
            }

            Text {
              anchors.fill: parent
              anchors.leftMargin: 34
              anchors.rightMargin: 10
              text: modelData.kind === "app" ? modelData.name : modelData.relative
              color: index === root.selectedIndex ? root.selectedInk : root.rowText
              font.family: root.fontFamily
              font.pixelSize: root.bodySize
              style: root.textEffect
              styleColor: root.effectColor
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
        visible: root.twoPane
        x: root.listWidth + root.columnGap / 2
        y: fieldSurface.bottom + root.listGap
        width: 1
        height: root.twoPane ? root.previewHeight : 0
        color: root.ink
        opacity: 0.10
      }

      Item {
        id: previewBlock
        visible: root.filePreviewVisible
        x: root.twoPane ? root.listWidth + root.columnGap : 0
        y: fieldSurface.bottom + root.listGap
        width: root.twoPane ? root.previewWidth : root.listWidth
        height: root.previewHeight

        GlassSurface {
          anchors.fill: parent
          theme: root.theme
          part: "preview"
          radius: root.rowRadius
          accent: root.accent
          reduceMotion: root.reduceMotion
          running: !root.closing
        }

        Flickable {
          anchors.fill: parent
          anchors.margins: root.previewPad
          contentHeight: bodyColumn.height
          clip: true

          Column {
            id: bodyColumn
            width: parent.width
            spacing: 8

            Row {
              width: parent.width
              spacing: 8
              Image {
                width: 18
                height: 18
                anchors.verticalCenter: parent.verticalCenter
                source: Icons.uri(Icons.forPath(root.selectedPath), root.accent)
                visible: status === Image.Ready
                asynchronous: true
              }
              Text {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 26
                text: {
                  var slash = root.selectedPath.lastIndexOf("/")
                  return slash === -1 ? root.selectedPath : root.selectedPath.slice(slash + 1)
                }
                color: root.ink
                font.family: root.fontFamily
                font.pixelSize: root.bodySize
                style: root.textEffect
                styleColor: root.effectColor
                elide: Text.ElideRight
                textFormat: Text.PlainText
              }
            }

            Image {
              visible: Preview.kindFor(root.selectedPath) === "image"
                && status === Image.Ready
              width: parent.width
              height: 150
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              sourceSize.width: Math.round(parent.width * 2)
              sourceSize.height: 300
              source: Preview.kindFor(root.selectedPath) === "image"
                ? "image://luma/file/" + encodeURIComponent(root.selectedPath) : ""
            }

            Text {
              visible: true
              width: parent.width
              text: root.selectedPath
              color: root.muted
              font.family: root.fontFamily
              font.pixelSize: Math.max(10, root.bodySize - 2)
              style: root.textEffect
              styleColor: root.effectColor
              wrapMode: Text.WrapAnywhere
              textFormat: Text.PlainText
            }

            Text {
              visible: true
              width: parent.width
              text: preview.info
              color: root.accent
              font.family: root.fontFamily
              font.pixelSize: Math.max(10, root.bodySize - 2)
              style: root.textEffect
              styleColor: root.effectColor
              textFormat: Text.PlainText
            }

            Text {
              visible: true
              width: parent.width
              text: preview.text
              color: root.ink
              font.family: root.fontFamily
              font.pixelSize: root.bodySize
              style: root.textEffect
              styleColor: root.effectColor
              wrapMode: Text.WrapAnywhere
              textFormat: Text.PlainText
            }
          }
        }
      }

    }

    Settings {
      id: settings
      z: 10
      visible: root.settingsOpen
      anchors.fill: parent
      anchors.margins: root.padding + 6
      features: root.hostConfig.features
      theme: root.theme
      fontFamily: root.fontFamily
      textEffect: root.textEffect
      effectColor: root.effectColor
      onSaved: root.hostConfig = LumaHost.config()
      onClose: {
        root.settingsOpen = false
        input.focus = true
      }
    }
  }
}
