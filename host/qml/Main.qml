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
  readonly property int fieldHeight: theme.fieldHeight !== undefined
    ? Math.max(36, Number(theme.fieldHeight) || 54) : 54
  readonly property int rowHeight: 44
  readonly property int rowRadius: Math.max(0, Number(theme.rowRadius) || 0)
  readonly property int rowGap: theme.rowGap !== undefined
    ? Math.max(0, Number(theme.rowGap) || 0) : 2
  readonly property bool rowJoined: String(theme.rowJoin || "separate") === "joined"
  readonly property int listRadius: theme.listRadius !== undefined
    ? Math.max(0, Number(theme.listRadius)) : rowRadius
  readonly property int listPad: Math.max(0, Number(theme.listPadding) || 0)
  readonly property int previewPad: Math.max(0, Number(theme.previewPadding) || 12)
  readonly property int listGap: 6
  readonly property int columnGap: 12
  readonly property int selectionMs: Math.max(0, Number(
    theme.selectionMs !== undefined ? theme.selectionMs
      : (theme.animations && theme.animations.selection !== undefined
         ? theme.animations.selection : 120)) || 0)
  readonly property int rowStaggerMs: Math.max(0, Number(
    theme.rowStaggerMs !== undefined ? theme.rowStaggerMs
      : (theme.animations && theme.animations.stagger !== undefined
         ? theme.animations.stagger : 0)) || 0)
  readonly property bool focusLine: hostConfig.focusLine !== false
  readonly property int baseCardWidth: Math.max(320, Math.min(980,
    Math.round(Screen.width * 0.64)))
  readonly property bool actionVisible: (instant.copyValue.length > 0 || instant.error)
    && !settingsOpen
  readonly property bool hasRows: search.rows.length > 0 && !actionVisible && !settingsOpen
  readonly property bool emptyVisible: input.text.trim().length > 0
    && !actionVisible && !settingsOpen && !hasRows
  readonly property bool filePreviewVisible: hasRows && root.selectedPath.length > 0
    && root.previewsEnabled
  readonly property bool previewExpanded: hostConfig.preview === "expand"
    && filePreviewVisible && baseCardWidth >= 620
  readonly property int cardWidth: previewExpanded
    ? Math.min(1180, Math.round(Screen.width * 0.78)) : baseCardWidth
  readonly property bool twoPane: filePreviewVisible && cardWidth >= 620
  readonly property int previewHeight: Math.min(236, root.bodyHeight)
  readonly property int previewWidth: Math.max(220, Math.min(360,
    cardWidth - padding * 2 - columnGap - 240))
  readonly property int listWidth: twoPane
    ? cardWidth - padding * 2 - previewWidth - columnGap
    : cardWidth - padding * 2
  readonly property int maxRows: Math.max(7, Math.min(12,
    Math.floor(Screen.height * 0.52 / rowHeight)))
  readonly property int listRowsHeight: hasRows
    ? Math.max(rowHeight, Math.min(search.rows.length, maxRows) * rowHeight - rowGap) : 0
  readonly property int bodyHeight: Math.max(
    actionVisible ? rowHeight : 0,
    emptyVisible ? rowHeight : 0,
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
  readonly property int textEffect: {
    var effect = theme && theme.typography ? String(theme.typography.effect || "none") : "none"
    return effect === "outline" ? Text.Outline
      : effect === "raised" ? Text.Raised
      : effect === "sunken" ? Text.Sunken : Text.Normal
  }
  readonly property real lineHeight: theme && theme.typography
    && Number(theme.typography.lineHeight) > 0
    ? Number(theme.typography.lineHeight) : 1.25
  readonly property color effectColor: theme && theme.typography
    && theme.typography.effectColor ? theme.typography.effectColor : "transparent"
  readonly property color selectedMuted: part("row.selected", "muted", muted)
  readonly property string themeBackgroundSource: {
    var bg = root.theme && root.theme.background
    if (!bg || !bg.image) return ""
    return LumaHost.resolveThemeBackground(String(root.theme.id || ""), String(bg.image))
  }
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

  function closeLauncher() {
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
    glass.borderKeyframes = [
      { at: 0, opacity: 0.4 }, { at: 50, opacity: 1 }, { at: 100, opacity: 0.2 }
    ]
    glass.borderLoop = "infinite"
    glass.borderPhase = 0.25
    var okFrame = Math.abs(glass.frameAlphaAt(0.25) - 0.7) < 0.001
      && Math.abs(glass.frameAlpha - 0.7) < 0.001
    glass.stop()
    var okStop = glass.pulse === 0
    glass.replay()
    glass.borderKeyframes = root.theme.borderKeyframes || []
    glass.borderLoop = String(root.theme.borderLoop || "none")
    instant.query = ""
    instant.refresh()
    input.text = "zzzz-no-existe-probe"
    search.query = input.text
    search.refresh()
    var bgOk = LumaHost.writeText(
      LumaHost.configHome() + "/luma/themes/mi-fondo/theme.jsonc",
      '{"apiVersion":1,"id":"mi-fondo"}').ok
      && LumaHost.writeText(
        LumaHost.configHome() + "/luma/themes/mi-fondo/assets/bg.png", "png").ok
      && LumaHost.resolveThemeBackground("mi-fondo", "assets/bg.png")
         .indexOf("file://") === 0
      && LumaHost.resolveThemeBackground("mi-fondo", "assets/../theme.jsonc") === ""
    var okEmpty = root.emptyVisible && root.bodyHeight === root.rowHeight
      && root.exitMs > 0 && root.focusLine && root.themeBackgroundSource === "" && bgOk
    LumaHost.writeText(LumaHost.configHome() + "/luma/config.json", "{}")
    root.hostConfig = LumaHost.config()
    instant.features = root.hostConfig.features
    instant.quicklinks = root.hostConfig.quicklinks || ({})
    input.text = ""
    instant.query = input.text
    preview.path = root.selectedPath
    search.query = input.text
    search.refresh()
    return okFlow && okImage && okSettings && okApps && okCalc && okCurrency
      && okUnits && okTime && okQuick && okWeb && okTheme && okFrame
      && okStop && okEmpty
  }

  onActionVisibleChanged: if (root.actionVisible) root.playFx("resolve")

  onSelectedIndexChanged: if (search.rows.length > 0) root.playFx("select")

  Timer {
    id: burstTimer
    onTriggered: body.revealBurst = false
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
      body.revealBurst = !root.reduceMotion && root.rowStaggerMs > 0
      burstTimer.interval = Math.max(320, root.rowStaggerMs * 12 + 200)
      burstTimer.restart()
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
      backgroundSource: root.themeBackgroundSource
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
      fxEnabled: !root.reduceMotion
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

      property bool mouseIgnoredUntilMoved: true
      property bool revealBurst: false

      function selectIndex(index) {
        if (search.rows.length === 0) return
        var next = Math.max(0, Math.min(search.rows.length - 1, index))
        if (next === root.selectedIndex) return
        root.selectedIndex = next
        var item = search.rows[next]
        root.selectedAppId = item.kind === "app" ? item.id : ""
        root.selectedPath = item.kind !== "app" ? item.path : ""
      }

      function moveSelection(delta) {
        if (root.actionVisible || search.rows.length === 0) return
        selectIndex(root.selectedIndex + delta)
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
        verticalAlignment: TextInput.AlignVCenter
        focus: true
        onTextChanged: {
          body.revealBurst = false
          if (text.trim() === "ajustes") {
            root.settingsOpen = true
            text = ""
            focus = false
            return
          }
          root.playFx("type")
        }
        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            if (root.settingsOpen) {
              root.settingsOpen = false
              input.focus = true
            } else if (input.text.length > 0) {
              input.text = ""
              root.playFx("close")
            } else {
              root.closeLauncher()
            }
            event.accepted = true
          } else if (event.key === Qt.Key_Up) {
            body.moveSelection(-1)
            event.accepted = true
          } else if (event.key === Qt.Key_Down) {
            body.moveSelection(1)
            event.accepted = true
          } else if (event.key === Qt.Key_PageUp) {
            body.moveSelection(-5)
            event.accepted = true
          } else if (event.key === Qt.Key_PageDown) {
            body.moveSelection(5)
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            body.activate(Boolean(event.modifiers & Qt.ShiftModifier))
            event.accepted = true
          }
        }
      }

      RevealText {
        anchors.left: fieldSurface.left
        anchors.leftMargin: 15
        anchors.right: fieldSurface.right
        anchors.rightMargin: 15
        anchors.top: fieldSurface.top
        anchors.bottom: fieldSurface.bottom
        visible: input.text.length === 0 && !root.settingsOpen
        text: root.greeting
        color: root.fieldMuted
        fontFamily: root.fontFamily
        pixelSize: root.titleSize
        textEffect: root.textEffect
        effectColor: root.effectColor
        step: root.reduceMotion ? 0 : 18
        opacity: 0.88
      }

      Rectangle {
        visible: root.focusLine
        anchors.top: fieldSurface.bottom
        anchors.topMargin: 7
        anchors.horizontalCenter: fieldSurface.horizontalCenter
        width: Math.max(0, fieldSurface.width - 30)
        height: 1
        color: root.accent
        opacity: input.activeFocus ? 0.55 : 0.18
        Behavior on opacity {
          NumberAnimation { duration: root.motion(140) }
        }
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
          if (root.closing) return
          if (LumaHost.openPath(path)) {
            root.playFx("execute")
            root.closeLauncher()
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
        if (root.closing) return
        if (root.actionVisible && instant.copyValue.length > 0) {
          LumaHost.run(["wl-copy", "--", instant.copyValue], 6000, 65536)
          root.playFx("copy")
          root.closeLauncher()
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
            root.closeLauncher()
          } else root.playFx("error")
          return
        }
        if (root.selectedPath.length === 0) return
        if (shift) {
          LumaHost.run(["wl-copy", "--", root.selectedPath], 6000, 65536)
          root.playFx("copy")
          root.closeLauncher()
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
        muted: root.selectedMuted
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
        height: root.emptyVisible ? root.rowHeight : root.listRowsHeight
        visible: (root.hasRows || root.emptyVisible)
          && (root.twoPane || !root.filePreviewVisible)

        GlassSurface {
          anchors.fill: parent
          theme: root.theme
          part: "list"
          radius: root.listRadius
          accent: root.accent
          reduceMotion: root.reduceMotion
          running: !root.closing
        }

        ResultList {
          id: resultList
          anchors.fill: parent
          anchors.margins: root.listPad
          rows: root.emptyVisible ? [] : search.rows
          emptyText: root.emptyVisible ? "Sin coincidencias" : ""
          emptyColor: root.muted
          selectedIndex: root.selectedIndex
          rowHeight: root.rowHeight
          rowGap: root.rowGap
          rowRadius: root.rowRadius
          listRadius: root.listRadius
          listPadding: 0
          rowJoined: root.rowJoined
          revealBurst: body.revealBurst
          selectionMs: root.selectionMs
          rowStaggerMs: root.rowStaggerMs
          reduceMotion: root.reduceMotion
          fontFamily: root.fontFamily
          textSize: root.bodySize
          captionSize: Math.max(9, root.bodySize - 2)
          textEffect: root.textEffect
          effectColor: root.effectColor
          ink: root.rowText
          muted: root.muted
          accent: root.accent
          selectedInk: root.selectedInk
          selectedMuted: root.selectedMuted
          rowBackground: root.rowBg
          rowBorder: root.rowBorder
          rowBorderWidth: partBorder("row", "width", 0)
          selectedBackground: root.selectedBg
          selectedBorder: root.selectedBorder
          selectedBorderWidth: root.selectedBorderWidth
          onActivated: function(index) {
            if (root.closing) return
            body.selectIndex(index)
            body.activate(false)
          }
          onHovered: function(index) {
            if (!body.mouseIgnoredUntilMoved) body.selectIndex(index)
          }
          onMouseMoved: body.mouseIgnoredUntilMoved = false
          onWheel: function(delta) { body.moveSelection(delta) }
        }
      }

      Rectangle {
        visible: root.twoPane
        x: root.listWidth + root.columnGap / 2
        y: fieldSurface.bottom + root.listGap
        width: 1
        height: root.twoPane ? root.bodyHeight : 0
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
