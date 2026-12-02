import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "ui"
import "core/Greeting.js" as Greeting
import "core/Apps.js" as Apps
import "core/Locale.js" as Locale
import "core/Calc.js" as Calc
import "core/IntentRouter.js" as Router
import "core/Currency.js" as Currency
import "core/Files.js" as Files
import "core/Preview.js" as Preview
import "core/Highlight.js" as Highlight
import "core/Themes.js" as Themes
import "core/Config.js" as Config
import "core/OmarchyMenu.js" as OmarchyMenu
import "core/Units.js" as Units
import "core/Timezones.js" as Timezones
import "core/Quicklinks.js" as Quicklinks
import "core/Dmenu.js" as Dmenu
import "core/Agents.js" as Agents
import "core/Jsonc.js" as Jsonc
import "core/Color.js" as Color
import "core/ThemeSpec.js" as ThemeSpec
import "core/Commands.js" as Commands

// Luma — minimalist universal command launcher.
// Phase 1: greeting as the field placeholder, one search field, liquid-glass
// card and application search. The window covers the card only, so the
// compositor's blur lands behind the glass and never over the whole desktop.
Item {
  id: root

  // Injected by omarchy-shell when this plugin is summoned.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null

  readonly property string pluginId: (root.manifest && root.manifest.id)
    ? String(root.manifest.id) : "angel-jasg.luma"

  // ---------------------------------------------------------------- state

  property bool opened: false
  property bool closing: false
  property bool greeted: false
  property string query: ""
  property int selectedIndex: 0
  property var rows: []
  property int currentHour: 8
  property bool blurEnabled: false
  property string omarchyLanguageCode: ""
  property real greetProgress: 0
  property var intent: ({ kind: "apps" })
  property var rates: ({})
  property string ratesPair: ""
  property string ratesDate: ""
  property bool ratesLoading: false
  property string ratesError: ""
  property var appRows: []
  property var fileRows: []
  property int searchGen: 0
  property var pendingFileSearch: null
  property var fileSearchCache: Files.createCache(32)
  property var previewData: ({ mode: "empty" })
  property string previewPath: ""
  property string browserName: ""
  property string themeId: "glass"
  property var config: Config.defaults()
  property var themeNames: []
  property string currentTheme: ""
  property var privateBrowsers: []
  property bool settingsOpen: false
  // The host tracks opened/closed. Settings must not lie to it: the launcher is
  // still open, only hidden behind its own window.
  property bool launcherHidden: false
  property bool revealBurst: false
  property bool burstPending: false
  property var menuStack: []
  property bool menuNavigating: false
  property bool writingConfig: false
  property var menuDefinition: ({})
  property var menuTranslations: ({})
  property string defaultAgent: "opencode"
  property var agentInstalled: ({})
  // Protocolo dmenu de Omarchy. Un request vive hasta que escribe selectionFile
  // y crea doneFile, o hasta que el usuario cancela.
  property bool dmenuActive: false
  property string dmenuMode: "select"
  property string dmenuPrompt: ""
  property var dmenuOptions: []
  property bool dmenuMultiple: false
  property var dmenuSelected: []
  property var dmenuOnChange: []
  property string dmenuSelectionPath: ""
  property string dmenuDonePath: ""
  property var dmenuSaved: []
  property var commands: []
  property var commandRows: []
  property var extensionRows: []
  property int extensionGen: 0
  property string extensionQueryText: ""
  readonly property string extensionsHost: decodeURIComponent(
    String(Qt.resolvedUrl("scripts/extensions-host.js")).replace("file://", ""))
  property var userThemeSpec: null
  property string userThemeError: ""
  readonly property string requestedTheme: String(root.config.theme || root.themeId)
  readonly property bool validThemeId: /^[a-z0-9][a-z0-9._-]*$/.test(root.requestedTheme)
  readonly property string userThemePath: !root.validThemeId || !root.homeOk ? ""
    : root.themeConfigHome() + "/luma/themes/" + root.requestedTheme + "/theme.jsonc"
  readonly property var theme: Themes.resolve(root.requestedTheme, root.config.themes, root.userThemeSpec)
  readonly property int typeHeading: root.theme.typography && root.theme.typography.size
    ? root.theme.typography.size : Style.font.heading
  readonly property int typeRow: root.theme.typography && root.theme.typography.rowSize
    ? root.theme.typography.rowSize : Style.font.body
  readonly property int typeCaption: root.theme.typography && root.theme.typography.rowSize
    ? Math.max(9, root.theme.typography.rowSize - 2) : Style.font.caption
  readonly property bool previewAllowed: root.config.preview !== "off"
  readonly property bool focusLine: root.config.focusLine !== false

  readonly property string userName: Greeting.displayName(Quickshell.env("USER"))
  readonly property bool hasQuery: root.query.length > 0
  readonly property var appLibrary: root.shell ? root.shell.appLibrary : null
  readonly property bool libraryReady: !!root.appLibrary
    && typeof root.appLibrary.sortedEntries === "function"

  // Omarchy's display language wins; a machine with no language file yet falls
  // back to the system locale instead of silently speaking English.
  readonly property string language: Locale.pickLanguage(
    root.omarchyLanguageCode,
    Quickshell.env("LANG"),
    Quickshell.env("LC_ALL"),
    Quickshell.env("LC_MESSAGES"))

  Strings { id: strings; language: root.language }

  // ---------------------------------------------------------------- theme

  // A theme may bring its own canvas, ink and accent: a paper card has to keep
  // its text dark even when Omarchy's theme is dark. An empty token means "use
  // the desktop palette", which is what glass and graphite do.
  readonly property bool ownCanvas: Themes.isOwnCanvas(root.theme)
  readonly property bool ownInk: Themes.text(root.theme.inkTint).length > 0
  readonly property bool ownAccent: Themes.text(root.theme.accentTint).length > 0
  readonly property color canvas: root.ownCanvas
    ? root.mix(Commons.Color.background, root.tintOf(root.theme.canvasTint), root.theme.canvasMix)
    : Commons.Color.background
  readonly property color foreground: root.ownInk
    ? root.mix(Commons.Color.foreground, root.tintOf(root.theme.inkTint), root.theme.inkMix)
    : Commons.Color.foreground
  readonly property color accent: root.ownAccent
    ? root.tintOf(root.theme.accentTint) : Commons.Color.accent
  readonly property color surfaceColor: Util.alpha(
    root.mix(root.mix(root.canvas, root.foreground, root.theme.surfaceTint),
      "#000000", root.theme.surfaceDarken),
    root.blurEnabled ? root.theme.surfaceAlpha : root.theme.opaqueAlpha)
  readonly property color fieldFill: Util.alpha(root.foreground, root.theme.fieldAlpha)
  readonly property color fieldBorder: Util.alpha(root.foreground, root.theme.fieldBorderAlpha)
  readonly property int cornerRadius: Math.max(Style.space(root.theme.radius), Style.cornerRadius)
  readonly property int fieldRadius: Math.max(0, root.cornerRadius - Style.space(8))

  // -------------------------------------------------------------- metrics

  readonly property int padding: root.theme.spacing !== undefined
    ? Math.max(0, Math.round(root.theme.spacing)) : Style.space(8)
  readonly property int windowPad: root.theme.inset !== undefined
    ? Math.max(0, Math.round(root.theme.inset)) : Style.space(3)
  // One width, always. The preview column appears inside it, so opening a file
  // never resizes or shifts the launcher.
  readonly property int cardWidth: Math.min(Style.space(980), Math.round(root.screenWidth * 0.64))
  readonly property int listWidth: root.twoPane
    ? Math.max(0, root.cardWidth - root.padding * 2 - root.previewWidth - root.columnGap)
    : root.cardWidth - root.padding * 2
  // The card hangs from a fixed line: growing results must not drag the field
  // up and down the screen while you type.
  readonly property int cardTop: Math.round(root.screenHeight * 0.22)
  readonly property int rowHeight: Style.space(44)
  readonly property int fieldHeight: Style.space(54)
  readonly property int maxRows: 7
  readonly property int listGap: Style.space(6)
  readonly property bool twoPane: root.previewAllowed && root.hasQuery
    && root.intent.kind === "apps" && root.previewData.mode === "file"
  readonly property bool widePreview: root.previewData.kind === "code" || root.previewData.kind === "text"
  readonly property int previewWidth: Style.space(root.widePreview ? 470 : 320)
  readonly property int columnGap: Style.space(12)
  readonly property int actionHeight: root.listIntent ? 0 : root.rowHeight
  readonly property int previewHeight: root.twoPane ? Style.space(236) : 0
  readonly property bool listIntent: root.intent.kind === "apps"
    || root.intent.kind === "system" || root.intent.kind === "settings"
    || root.intent.kind === "menu"
  readonly property bool rowsVisible: root.hasQuery
  readonly property int listHeight: (!root.listIntent || !root.rowsVisible) ? 0
    : (root.rows.length > 0 ? Math.min(root.rows.length, root.maxRows) * root.rowHeight : root.rowHeight)
  readonly property int contentHeight: {
    var rows = root.listHeight
    var preview = root.previewHeight
    var action = root.actionHeight
    var body = rows
    if (preview > 0) body = Math.max(body, preview)
    if (action > 0) body = Math.max(body, action)
    return body
  }
  readonly property int cardHeight: root.padding * 2 + root.fieldHeight
    + (root.contentHeight > 0 ? root.listGap + root.contentHeight : 0)

  // ------------------------------------------------------------- screen

  readonly property var targetScreen: {
    var monitor = Hyprland.focusedMonitor
    var name = monitor ? String(monitor.name || "") : ""
    for (var i = 0; i < Quickshell.screens.length; i++) {
      if (Quickshell.screens[i].name === name) return Quickshell.screens[i]
    }
    return Quickshell.screens.length > 0 ? Quickshell.screens[0] : null
  }

  readonly property int screenWidth: root.targetScreen ? root.targetScreen.width : 1920
  readonly property int screenHeight: root.targetScreen ? root.targetScreen.height : 1080

  readonly property int greetStep: 18

  readonly property bool homeOk: /^\//.test(Quickshell.env("HOME") || "")
  readonly property string cacheDir: !root.homeOk ? ""
    : (Quickshell.env("XDG_CACHE_HOME") && /^\//.test(Quickshell.env("XDG_CACHE_HOME"))
      ? Quickshell.env("XDG_CACHE_HOME") : (Quickshell.env("HOME") + "/.cache")) + "/luma"

  // Directorio privado que crea `luma select/input` (0700). El payload no
  // decide la ruta: solo puede nombrar selection o done dentro de este prefijo.
  readonly property string runtimeRoot: {
    var dir = Quickshell.env("XDG_RUNTIME_DIR")
    return dir && dir.length > 0 && dir.charAt(0) === "/" ? dir : "/tmp"
  }
  readonly property string menuDirPrefix: root.runtimeRoot + "/luma-menu-"

  readonly property real converted: {
    if (root.intent.kind !== "currency") return NaN
    var rate = Number(root.rates[root.intent.to])
    if (!isFinite(rate) || rate <= 0) return NaN
    return Currency.convert(root.intent.amount, rate)
  }

  readonly property string greetingText: {
    if (root.dmenuActive && root.dmenuPrompt.length > 0) return root.dmenuPrompt
    if (root.settingsOpen) return strings.t("settings.title")
    var name = root.userName
    if (name.length === 0) return strings.t("search.placeholder")
    return Greeting.greetingText(
      strings.t("greeting." + Greeting.greetingKey(root.currentHour)), name)
  }

  // ------------------------------------------------------------- lifecycle

  // Theme lives in Luma's own entry inside shell.json (`"theme": "graphite"`),
  // which is where the shell convention says per-plugin settings go.
  function themeConfigHome() {
    var dir = Quickshell.env("XDG_CONFIG_HOME")
    return dir && dir.length > 0 && dir.charAt(0) === "/"
      ? dir : (Quickshell.env("HOME") + "/.config")
  }

  // Un tema JSONC inválido se descarta y el built-in sigue funcionando. El
  // error queda en userThemeError para que Ajustes o el log lo muestren.
  function loadUserTheme(raw) {
    if (root.userThemePath.length === 0) {
      root.userThemeSpec = null
      root.userThemeError = ""
      return
    }
    var content = String(raw === undefined || raw === null ? "" : raw)
    if (content.length > 65536) {
      root.userThemeSpec = null
      root.userThemeError = "tema demasiado grande"
      console.warn("Luma", root.userThemeError)
      return
    }
    var parsed = Jsonc.parse(content)
    if (!parsed.ok) {
      root.userThemeSpec = null
      root.userThemeError = "tema inválido: " + parsed.error
      console.warn("Luma", root.userThemeError)
      return
    }
    if (String(parsed.value.id) !== root.requestedTheme) {
      root.userThemeSpec = null
      root.userThemeError = "el id del archivo no coincide con " + root.requestedTheme
      console.warn("Luma", root.userThemeError)
      return
    }
    var resolved = ThemeSpec.resolve(parsed.value, Themes.THEMES, Color)
    if (!resolved.ok) {
      root.userThemeSpec = null
      root.userThemeError = "tema inválido: " + resolved.error
      console.warn("Luma", root.userThemeError)
      return
    }
    root.userThemeSpec = resolved.theme
    root.userThemeError = ""
  }

  function loadCommands(raw) {
    var content = String(raw === undefined || raw === null ? "" : raw)
    if (content.length > 65536) {
      root.commands = []
      console.warn("Luma commands.jsonc: archivo demasiado grande")
      return
    }
    var parsed = Jsonc.parse(content)
    if (!parsed.ok) {
      root.commands = []
      console.warn("Luma commands.jsonc:", parsed.error)
      return
    }
    var checked = Commands.parse(parsed.value)
    if (!checked.ok) {
      root.commands = []
      console.warn("Luma commands.jsonc:", checked.error)
      return
    }
    root.commands = checked.commands
  }

  function applyShellConfig(raw) {
    var config
    try {
      config = JSON.parse(String(raw || ""))
    } catch (error) {
      return
    }
    var found = null

    var list = config && config.plugins ? config.plugins : []
    for (var i = 0; i < list.length; i++) {
      if (list[i] && String(list[i].id) === root.pluginId) found = list[i]
    }

    // A bar entry keeps its settings inline in the layout, so the theme can also
    // live next to the widget that opened it.
    var layout = config && config.bar && config.bar.layout ? config.bar.layout : {}
    for (var section in layout) {
      var entries = layout[section]
      if (!entries || !entries.length) continue
      for (var j = 0; j < entries.length; j++) {
        if (entries[j] && String(entries[j].id) === root.pluginId) found = entries[j]
      }
    }

    if (found && typeof found.theme === "string") root.themeId = found.theme
  }

  // Luma's own animations switch, independent from Omarchy's global one.
  function motion(ms) {
    return root.config.animations === false ? 0 : Style.duration(ms)
  }

  // Entrance and exit are theme decisions: fade, rise, scale, fall, shrink.
  readonly property string motionStyle: root.closing
    ? String(root.theme.exitStyle || "fade")
    : String(root.theme.entranceStyle || "fade")
  // Frozen when the transition starts: reading the theme mid-flight changed the
  // duration of an animation that was already running.
  property int cardMs: 160

  // Token colours travel as strings ("#fafafa") so they survive JSON; mix()
  // needs real colour values, and Qt.rgba(NaN) is a silent black.
  function tintOf(hex) {
    var s = String(hex || "")
    if (!/^#[0-9a-fA-F]{6}$/.test(s)) return "transparent"
    return Qt.rgba(parseInt(s.slice(1, 3), 16) / 255,
      parseInt(s.slice(3, 5), 16) / 255,
      parseInt(s.slice(5, 7), 16) / 255, 1)
  }

  function mix(base, tint, amount) {
    var t = Math.max(0, Math.min(1, Number(amount) || 0))
    // Either side may arrive as a hex string (theme tokens, "#000000"): a
    // string has no .r, and Qt.rgba(NaN) is a silent black.
    var b = typeof base === "string" ? Qt.color(base) : base
    var c = typeof tint === "string" ? Qt.color(tint) : tint
    if (!b || !c) return b || c || "transparent"
    return Qt.rgba(b.r + (c.r - b.r) * t,
      b.g + (c.g - b.g) * t,
      b.b + (c.b - b.b) * t,
      1)
  }

  // Los sondeos de tema y navegador solo hacen falta con el lanzador abierto.
  // Antes lanzaban cuatro procesos en cada arranque del shell aunque nadie
  // abriera Luma. open() los relanza, así un tema cambiado fuera se refleja.
  function refreshLazyProbes() {
    themeListProbe.running = true
    themeCurrentProbe.running = true
    browserBinProbe.running = true
    browserProbe.running = true
  }

  function open(payloadJson) {
    var enter = Number(root.theme.entranceMs)
    root.cardMs = root.motion(isFinite(enter) ? enter : 160)
    var payload = ({})
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = ({}) }

    closeTimer.stop()
    settingsLeaveTimer.stop()
    root.closing = false
    root.menuStack = []
    root.menuNavigating = false
    root.settingsOpen = false
    root.opened = true
    root.refreshLazyProbes()
    root.fileSearchCache.clear()
    root.cancelFileSearch()
    root.greeted = false
    root.currentHour = new Date().getHours()
    root.selectedIndex = 0
    root.query = ""
    // Una petición dmenu anterior no puede quedar esperando para siempre: se
    // marca como cancelada antes de reemplazar el estado.
    if (root.dmenuActive && root.dmenuDonePath.length > 0) dmenuDoneFile.setText("\n")
    root.dmenuActive = false
    root.dmenuMode = "select"
    root.dmenuPrompt = ""
    root.dmenuOptions = []
    root.dmenuMultiple = false
    root.dmenuSelected = []
    root.dmenuOnChange = []
    root.dmenuSelectionPath = ""
    root.dmenuDonePath = ""
    root.dmenuSaved = []
    if (input.text.length > 0) input.text = ""

    if (payload.mode === "select" || payload.mode === "input") {
      if (!root.beginDmenu(payload)) {
        root.close()
        return
      }
    }

    if (root.dmenuActive) root.refreshDmenu()
    else root.refreshRows()

    // A query arriving over IPC must not be able to arm a shell escape: `>` is
    // something a person types, with the preview in front of them.
    if (!root.dmenuActive && typeof payload.query === "string" && !/^\s*[>%!]/.test(payload.query))
      root.setQuery(payload.query)

    if (root.libraryReady && typeof root.appLibrary.refreshIcons === "function")
      root.appLibrary.refreshIcons()

    root.revealBurst = false
    root.burstPending = true

    root.greetProgress = 0
    root.menuStack = []
    root.menuNavigating = false
    greetTimer.restart()
    if (root.dmenuActive) {
      greetTimer.stop()
      root.greeted = true
      root.greetProgress = 1
    }
    Qt.callLater(function() {
      if (input) input.forceActiveFocus()
      glass.replay()
    })
  }

  function close() {
    if (root.dmenuActive) {
      root.dmenuFinish(null)
      return
    }
    if (root.settingsOpen) {
      root.cancelFileSearch()
      root.settingsOpen = false
      root.launcherHidden = false
      root.opened = false
      root.closing = false
      root.intent = { kind: "apps", query: "" }
      root.rows = []
      return
    }
    if (!root.opened || root.closing) return
    root.cancelFileSearch()
    // The exit may be longer than the fixed 130 ms of before: give the window
    // the time the theme asked for, before the binding starts animating.
    var leave = Number(root.theme.exitMs)
    root.cardMs = root.motion(isFinite(leave) ? leave : 120)
    root.closing = true
    closeTimer.interval = Math.max(0, root.cardMs)
    closeTimer.restart()
  }

  function finishClose() {
    revealTimer.stop()
    root.cancelFileSearch()
    root.revealBurst = false
    if (glass) glass.stop()
    root.menuStack = []
    root.menuNavigating = false
    root.settingsOpen = false
    root.opened = false
    root.closing = false
    root.dmenuActive = false
    root.dmenuMode = "select"
    root.dmenuPrompt = ""
    root.dmenuOptions = []
    root.dmenuMultiple = false
    root.dmenuSelected = []
    root.dmenuOnChange = []
    root.dmenuSaved = []
    root.dmenuSelectionPath = ""
    root.dmenuDonePath = ""
    root.query = ""
    if (input.text.length > 0) input.text = ""

    // Release what the preview was holding: 220 lines of highlighted text, the
    // decoded thumbnail and the image source. keepLoaded keeps the tree, not
    // its contents.
    root.rows = []
    root.appRows = []
    root.fileRows = []
    root.previewPath = ""
    root.previewData = ({ mode: "empty" })
    root.selectedIndex = 0
  }

  // ---------------------------------------------------------------- search

  function setQuery(next) {
    var value = String(next === undefined || next === null ? "" : next)
    if (value === root.query) return
    root.query = value
    if (input.text !== value) input.text = value
    root.selectedIndex = 0
    root.refreshRows()
  }

  // El CLI comprueba que Luma está cargado antes de enviarle un payload dmenu.
  // Sin esta respuesta, el shim cae al binario original de Omarchy.
  function ping() { return "ok" }

  // --------------------------------------------------------------- dmenu

  function menuPath(candidate) {
    // El CLI usa XDG_RUNTIME_DIR o /tmp como raíz; el shell puede tener un
    // entorno distinto. Se aceptan las dos raíces, siempre con el prefijo.
    var prefixes = [root.menuDirPrefix, "/tmp/luma-menu-"]
    for (var i = 0; i < prefixes.length; i++) {
      var path = Dmenu.filePath(candidate, prefixes[i])
      if (path.length > 0) return path
    }
    return ""
  }

  function beginDmenu(payload) {
    var selectionPath = root.menuPath(payload.selectionFile)
    var donePath = root.menuPath(payload.doneFile)
    var token = Dmenu.token(selectionPath)
    // Un request necesita las dos rutas y el mismo token. Si no, no se abre un
    // menú que no podría cerrarse ni devolver nada.
    if (selectionPath.length === 0 || donePath.length === 0
      || token.length === 0 || token !== Dmenu.token(donePath)) {
      root.dmenuActive = false
      return false
    }

    root.dmenuActive = true
    root.dmenuMode = payload.mode === "input" ? "input" : "select"
    var fallback = root.dmenuMode === "input"
      ? strings.t("dmenu.inputPrompt") : strings.t("dmenu.selectPrompt")
    root.dmenuPrompt = String(payload.prompt || fallback)
    root.dmenuOptions = Array.isArray(payload.options) ? payload.options : []
    root.dmenuMultiple = root.dmenuMode === "select" && payload.multiple === true
    root.dmenuSelectionPath = selectionPath
    root.dmenuDonePath = donePath
    root.dmenuOnChange = Dmenu.argv(payload.onChange)
    root.dmenuSelected = Dmenu.selected(root.dmenuOptions,
      Array.isArray(payload.selected) ? payload.selected : [],
      root.dmenuOnChange.length > 0)
    root.dmenuSaved = root.dmenuSelected.slice()
    return true
  }

  function refreshDmenu() {
    if (!root.dmenuActive) return

    if (root.dmenuMode === "input") {
      root.rows = []
      root.selectedIndex = 0
      root.updatePreview()
      return
    }

    var rows = []
    if (root.dmenuMultiple) {
      rows.push({
        kind: "dmenu", id: "dmenu:apply", name: strings.t("dmenu.apply"),
        subtext: strings.t("dmenu.selectedCount").replace("%1", String(root.dmenuSelected.length)),
        icon: "", glyph: "󰄬", value: "", apply: true, checked: false
      })
    }

    var hits = Dmenu.filter(root.dmenuOptions, root.query)
    for (var i = 0; i < hits.length; i++) {
      var hit = hits[i]
      var checked = root.dmenuSelected.indexOf(hit.value) !== -1
      rows.push({
        kind: "dmenu", id: "dmenu:" + hit.index, name: hit.label,
        subtext: hit.detail, icon: "",
        glyph: root.dmenuMultiple ? (checked ? "󰄬" : "󰄱") : hit.icon,
        value: hit.value, apply: false, checked: checked
      })
    }

    root.rows = rows
    if (root.selectedIndex >= rows.length) root.selectedIndex = Math.max(0, rows.length - 1)
    root.updatePreview()
  }

  function dmenuActivate(index) {
    if (root.dmenuMode === "input") {
      var typed = String(root.query || "").trim()
      root.dmenuFinish(typed.length > 0 ? root.query : null)
      return
    }

    var position = typeof index === "number" ? index : root.selectedIndex
    var row = root.rows[Apps.clampIndex(position, root.rows.length)]
    if (!row) return

    if (root.dmenuMultiple) {
      if (row.apply) {
        root.dmenuFinish(Dmenu.selection(Dmenu.selected(root.dmenuOptions, root.dmenuSelected, true)))
        return
      }
      var previous = root.dmenuSelected.slice()
      var next = Dmenu.toggle(root.dmenuSelected, row.value)
      if (root.dmenuOnChange.length > 0) {
        root.dmenuSelected = next
        root.dmenuSaved = previous
        dmenuChangeProc.enqueue(next)
      } else {
        root.dmenuSelected = next
      }
      root.refreshDmenu()
      return
    }

    root.dmenuFinish(row.value)
  }

  // El llamador espera dos archivos: la selección y el aviso de que terminó.
  // Sin el segundo, un script se queda esperando para siempre.
  function dmenuFinish(selection) {
    if (!root.dmenuActive) return
    var donePath = root.dmenuDonePath
    var selectionPath = root.dmenuSelectionPath

    if (donePath.length > 0) {
      if (selection !== null && selection !== undefined && selectionPath.length > 0) {
        dmenuSelectionFile.setText(String(selection) + "\n")
      }
      // FileView no crea un archivo con texto vacío; un salto de línea basta
      // para que el llamador vea el aviso sin depender de `touch`.
      dmenuDoneFile.setText("\n")
    }

    root.dmenuActive = false
    root.dmenuDonePath = ""
    root.dmenuSelectionPath = ""
    root.rows = []
    root.close()
  }

  function agentBinary(agent) {
    var binary = agent === "default" ? String(root.defaultAgent || "").trim() : String(agent || "")
    return Agents.binary(binary)
  }

  function agentArgv(agent, prompt) {
    return Agents.argv(root.agentBinary(agent), prompt)
  }

  function probeAgent(agent) {
    var binary = root.agentBinary(agent)
    if (binary.length === 0) return
    if (Object.prototype.hasOwnProperty.call(root.agentInstalled, binary)) return
    var next = {}
    for (var key in root.agentInstalled) next[key] = root.agentInstalled[key]
    next[binary] = null
    root.agentInstalled = next
    agentProbe.queried = binary
    agentProbe.command = ["which", binary]
    agentProbe.running = true
  }

  function featureKey(kind) {
    if (kind === "ai") return "agents"
    if (kind === "quicklink") return "quicklinks"
    if (kind === "menu") return "system"
    return kind
  }

  function classify(text) {
    var trimmed = String(text).trim()

    // Explicit intents win over the menu: "color" is the colour picker, not a
    // menu row that happens to be called Color.
    var next = Router.classify(text, Calc, {
      quicklinks: root.config.quicklinks || ({}),
      units: Units,
      time: Timezones
    })
    if (next.kind !== "apps" && Config.enabled(root.config, root.featureKey(next.kind)))
      return next

    if (/^(ajustes|ajustes de luma|luma settings|settings|configurar luma)$/i.test(trimmed))
      return { kind: "settings", query: text }

    var themeMatch = trimmed.match(/^(?:temas?|themes?)\s*(.*)$/i)
    if (themeMatch) {
      var rows = []
      for (var t = 0; t < root.themeNames.length; t++) {
        var name = String(root.themeNames[t])
        if (themeMatch[1].length > 0
          && name.toLowerCase().indexOf(themeMatch[1].toLowerCase()) === -1) continue
        rows.push({ kind: "menu", id: "theme:" + name,
          name: name, subtext: name === root.currentTheme ? strings.t("settings.themeActive") : "",
          icon: "", glyph: "󰏘", hasChildren: false,
          action: "omarchy theme set " + name, target: "", provider: "" })
      }
      if (rows.length > 0) return { kind: "menu", query: text, rows: rows }
    }

    if (/^(menu|menú|m)$/i.test(trimmed))
      return { kind: "menu", query: text, rows: root.menuRows(["root"]) }

    if (Config.enabled(root.config, "system")) {
      var menuHits = OmarchyMenu.search(root.menuDefinition, root.menuTranslations,
        trimmed, root.language === "en" ? "en" : "es", ["apps"])
      if (menuHits.length > 0) return { kind: "menu", query: text, rows: menuHits }
    }

    return { kind: "apps", query: text }
  }

  function refreshRows() {
    if (root.dmenuActive) {
      root.refreshDmenu()
      return
    }
    if (root.menuNavigating && root.intent.kind === "menu") return

    var next = root.classify(root.query)
    root.intent = next
    root.previewIconSource = root.providerIconSource()
    if (next.kind === "ai") root.probeAgent(next.agent)

    root.fileRows = []
    root.commandRows = []
    root.extensionRows = []
    root.extensionGen++
    root.searchGen++

    if (next.kind === "settings") {
      root.appRows = []
      root.fileRows = []
      root.rows = [root.settingsRow()]
      root.armBurst(root.rows)
      root.selectedIndex = 0
      root.updatePreview()
      return
    }

    if (next.kind === "menu") {
      root.appRows = []
      root.fileRows = []
      // Keep the current level: a background reload of the menu files must not
      // bounce you back to the root while you are inside a submenu.
      if (root.menuStack.length === 0) root.menuStack = ["root"]
      // Inside a submenu the level wins over the query: otherwise a background
      // reclassify would replace the submenu with the search results again.
      var searching = root.menuStack.length <= 1 && String(next.query).trim().length > 0
        && !/^(menu|menú|m)$/i.test(String(next.query).trim())
      root.armBurst(next.rows)
      root.rows = searching && next.rows && next.rows.length > 0
        ? next.rows : root.menuRows(root.menuStack)
      root.selectedIndex = 0
      root.updatePreview()
      return
    }

    if (next.kind === "system") {
      root.appRows = []
      root.fileRows = []
      root.rows = next.rows
      root.armBurst(root.rows)
      if (root.selectedIndex >= root.rows.length) root.selectedIndex = Math.max(0, root.rows.length - 1)
      root.updatePreview()
      return
    }

    if (next.kind !== "apps") {
      root.appRows = []
      root.rows = []
      root.selectedIndex = 0
      if (next.kind === "currency") root.ensureRates()
      if (next.kind === "time") root.lookupTime(next.zone)
      root.updatePreview()
      return
    }

    root.commandRows = Config.enabled(root.config, "commands")
      ? Commands.match(root.commands, next.query) : []
    root.appRows = root.queryApps(next.query)
    root.rebuildRows()
    root.scheduleExtensions(next.query)

    if (Config.enabled(root.config, "files") && next.query.trim().length >= 2) fileDebounce.restart()
  }

  function queryApps(query) {
    if (!root.libraryReady) return []
    var raw = root.appLibrary.sortedEntries(query) || []
    var lib = root.appLibrary
    return Apps.toRows(raw,
      function(entry) { return lib.entryName(entry) },
      function(entry) { return lib.entrySubtext(entry) },
      function(icon) { return lib.iconSource(icon) })
  }

  // The entrance is a greeting for the first list after opening: arming it at
  // open() would be useless (no rows are painted yet) and would make every
  // keystroke restart the stagger.
  function armBurst(rows) {
    if (!root.burstPending || !rows || rows.length === 0) return
    root.burstPending = false
    root.revealBurst = true
    revealTimer.restart()
  }

  function rebuildRows() {
    var rows = root.commandRows.slice().concat(root.appRows)
    if (root.fileRows.length > 0) rows = rows.concat(root.fileRows)
    if (root.extensionRows.length > 0) rows = rows.concat(root.extensionRows)
    root.rows = rows
    root.armBurst(rows)
    if (root.selectedIndex >= rows.length) root.selectedIndex = Math.max(0, rows.length - 1)
    root.updatePreview()
  }

  function scheduleExtensions(text) {
    root.extensionGen++
    var query = String(text === undefined || text === null ? "" : text).trim()
    if (!Config.enabled(root.config, "extensions") || query.length < 2) {
      root.extensionRows = []
      root.rebuildRows()
      return
    }
    root.extensionQueryText = query
    extensionQuery.gen = root.extensionGen
    extensionDebounce.restart()
  }

  function runExtensionQuery() {
    if (root.extensionQueryText.length < 2) return
    extensionQuery.command = ["timeout", "8s", "node", root.extensionsHost, "query", root.extensionQueryText]
    extensionQuery.running = true
  }

  // Invalida cualquier fd en vuelo. Sin esto, una búsqueda que termina justo
  // al cerrar el launcher o abrir Ajustes repinta filas sobre una ventana que
  // ya no está, con la consulta vacía.
  function cancelFileSearch() {
    root.searchGen++
    root.pendingFileSearch = null
    if (fdSearch.running) fdSearch.running = false
  }

  function requestFileSearch(query, gen) {
    if (gen !== root.searchGen) return
    if (!root.homeOk || root.intent.kind !== "apps") return
    if (query.length < 2) return
    var home = Quickshell.env("HOME")
    var key = Files.cacheKey(query, home)
    var cached = root.fileSearchCache.get(key)
    if (cached !== null) {
      root.fileRows = cached
      root.rebuildRows()
      return
    }

    fdSearch.gen = gen
    fdSearch.queryKey = key
    fdSearch.command = ["timeout", "4s"].concat(Files.buildArgv(query, home))
    fdSearch.running = true
  }

  function runFileSearch() {
    if (!root.homeOk || root.intent.kind !== "apps") return
    var query = root.query.trim()
    root.searchGen++
    var gen = root.searchGen
    // No se reutiliza el Process mientras haya un fd vivo: se cancela y la
    // última consulta se lanza cuando el anterior haya salido, así su stdout
    // no puede pisar la lista nueva.
    if (fdSearch.running) {
      root.pendingFileSearch = { query: query, gen: gen }
      fdSearch.running = false
      return
    }
    root.pendingFileSearch = null
    root.requestFileSearch(query, gen)
  }

  function selectIndex(index) {
    var next = Apps.clampIndex(index, root.rows.length)
    if (next === root.selectedIndex) return
    root.selectedIndex = next
    root.updatePreview()
  }

  function moveSelection(delta) {
    if (root.rows.length === 0) return
    root.selectIndex(root.selectedIndex + delta)
  }

  function activate(index) {
    if (root.dmenuActive) {
      root.dmenuActivate(index)
      return
    }
    var row = root.rows[index]
    if (!row) return

    if (row.kind === "extension") {
      if (!row.extensionDir) return
      extensionActivate.command = ["timeout", "8s", "node", root.extensionsHost,
        "activate", row.extensionDir, JSON.stringify(row.item || {})]
      extensionActivate.running = true
      root.finishClose()
      return
    }

    if (row.kind === "command") {
      if (!row.argv || row.argv.length === 0) return
      root.finishClose()
      root.runLater(row.argv)
      return
    }

    if (row.kind === "menu") {
      if (row.hasChildren) {
        var nextStack = root.menuStack.length > 0
          ? root.menuStack.concat([String(row.id).replace("menu:", "")])
          : ["root", String(row.id).replace("menu:", "")]
        root.menuStack = nextStack
        root.menuNavigating = true
        root.rows = root.menuRows(nextStack)
        root.selectedIndex = 0
        return
      }

      if (String(row.id).indexOf("theme:") === 0) {
        // A theme name comes from a directory listing: it goes as one argv
        // element to `omarchy`, not inside a command string for the shell.
        Quickshell.execDetached(["omarchy", "theme", "set", String(row.id).slice(6)])
        root.finishClose()
        return
      }

      if (row.action) {
        // Omarchy's own action string, dispatched the same way a keybinding
        // would. It comes from Omarchy's menu file, never from user input.
        Quickshell.execDetached(["hyprctl", "dispatch", "exec", String(row.action)])
        root.finishClose()
        return
      }

      return
    }

    if (row.kind === "setting") {
      if (row.id === "luma:settings") root.openSettings()
      return
    }

    if (row.kind === "system") {
      if (row.settings) {
        root.openSettings()
        return
      }
      Quickshell.execDetached(row.command)
      root.finishClose()
      return
    }

    if (root.intent.kind === "settings") return

    if (row.kind === "file") {
      Quickshell.execDetached(["xdg-open", row.path])
      root.finishClose()
      return
    }

    if (!root.libraryReady) return
    var lib = root.appLibrary
    if (typeof lib.launch === "function") lib.launch(row.id, row.name)
    root.finishClose()
  }

  function copySelectedPath() {
    var row = root.rows[Apps.clampIndex(root.selectedIndex, root.rows.length)]
    if (!row || row.kind !== "file") return
    Quickshell.execDetached(["wl-copy", row.path])
    root.finishClose()
  }

  // Playback happens in the user's own player (Enter opens the file), so the
  // launcher never becomes a media player with its own keymap.
  // ---------------------------------------------------------------- preview

  function updatePreview() {
    if (root.dmenuActive || !Config.enabled(root.config, "previews") || root.intent.kind !== "apps" || root.rows.length === 0) {
      root.previewPath = ""
      root.previewData = ({ mode: "empty" })
      return
    }

    var row = root.rows[Apps.clampIndex(root.selectedIndex, root.rows.length)]
    if (!row) {
      root.previewPath = ""
      root.previewData = ({ mode: "empty" })
      return
    }

    if (row.kind === "app" || row.kind === "extension" || row.kind === "command") {
      root.previewPath = ""
      root.previewData = ({ mode: "empty" })
      return
    }

    if (root.previewPath === row.path) return
    root.loadFilePreview(row)
  }

  function kindLabel(kind, path) {
    if (kind === "code") {
      var language = Preview.languageFor(path)
      return language.length > 0 ? strings.t("preview.code") + " · " + language : strings.t("preview.code")
    }
    if (kind === "image") return strings.t("preview.image")
    if (kind === "text") return strings.t("preview.text")
    if (kind === "pdf") return "PDF"
    if (kind === "video") return strings.t("preview.video")
    if (kind === "audio") return strings.t("preview.audio")
    return strings.t("preview.other")
  }

  function loadFilePreview(row) {
    var kind = Preview.kindFor(row.path)
    root.previewPath = row.path
    root.previewData = ({
      mode: "file",
      kind: kind,
      title: row.name,
      subtitle: root.kindLabel(kind, row.path),
      path: row.path
    })

    statProbe.target = row.path
    statProbe.command = ["stat", "-c", "%s", row.path]
    statProbe.running = true

    if (kind === "code" || kind === "text") {
      textProbe.target = row.path
      textProbe.command = ["head", "-c", String(Preview.TEXT_MAX_BYTES), row.path]
      textProbe.running = true
    } else if (kind === "image") {
      imageProbe.target = row.path
      imageProbe.command = ["identify", "-format", "%wx%h", row.path]
      imageProbe.running = true
    } else if (kind === "pdf") {
      pdfProbe.target = row.path
      pdfProbe.command = ["pdfinfo", row.path]
      pdfProbe.running = true
    } else if (kind === "video") {
      mediaProbe.target = row.path
      mediaProbe.command = ["ffprobe", "-v", "error", "-protocol_whitelist", "file", "-show_entries",
        "stream=width,height:format=duration", "-of", "default=noprint_wrappers=1", row.path]
      mediaProbe.running = true
      root.buildThumb(row.path)
    }
  }

  // One frame, cached per file. The launcher shows a still and hands playback to
  // the user's own player (Enter), so it never grows a second keymap for
  // seeking and volume.
  function buildThumb(path) {
    if (root.cacheDir.length === 0) return
    var stamp = path.replace(/[^A-Za-z0-9]/g, "_") + "-" + path.length
    var out = root.cacheDir + "/thumbs/" + stamp + ".jpg"
    thumbProbe.target = path
    thumbProbe.output = out
    thumbProbe.command = ["ffmpeg", "-y", "-loglevel", "error", "-protocol_whitelist", "file", "-ss", "1", "-i", path,
      "-frames:v", "1", "-vf", "scale=640:-1", out]
    thumbProbe.running = true
    root.patchPreview({ thumb: "file://" + out })
  }

  function codePalette() {
    return {
      keyword: root.accent.toString(),
      string: root.mix(root.accent, root.foreground, 0.55).toString(),
      number: root.mix(root.accent, Commons.Color.urgent, 0.55).toString(),
      comment: Util.alpha(root.foreground, 0.38).toString()
    }
  }

  function patchPreview(patch) {
    var merged = ({})
    for (var key in root.previewData) merged[key] = root.previewData[key]
    for (var patchKey in patch) merged[patchKey] = patch[patchKey]
    root.previewData = merged
  }

  property int settingsSection: 0
  readonly property var settingsSections: ["appearance", "features", "providers", "about"]
  readonly property var presetIds: {
    var ids = []
    for (var key in root.config.themes) ids.push(key)
    return ids
  }

  function settingValue(spec) {
    if (!spec) return ""
    if (spec.field.indexOf("features.") === 0)
      return Config.enabled(root.config, spec.field.split(".")[1]) ? "on" : "off"
    var value = root.config[spec.field]
    return value === true ? strings.t("settings.on") : value === false ? strings.t("settings.off") : String(value)
  }

  function themeCardIds() {
    return Themes.ids().concat(root.presetIds)
  }

  function applyTheme(id) {
    var config = Config.merge(JSON.stringify(root.config))
    config.theme = id
    root.config = config
    root.saveConfig()
  }

  function duplicateTheme() {
    var base = root.config.theme
    var name = "preset-" + (root.presetIds.length + 1)
    var config = Config.merge(JSON.stringify(root.config))
    config.themes[name] = {
      base: Themes.THEMES[base] ? base : "glass",
      name: name,
      overrides: Themes.snapshot(root.theme)
    }
    config.theme = name
    root.config = config
    root.saveConfig()
  }

  function deleteTheme(id) {
    if (!root.config.themes[id]) return
    var config = Config.merge(JSON.stringify(root.config))
    delete config.themes[id]
    if (config.theme === id) config.theme = "glass"
    root.config = config
    root.saveConfig()
  }

  property var pendingCommand: null

  // Anything that takes over the screen (pickers, players, browsers) runs after
  // the launcher is gone, never underneath it.
  function runLater(argv) {
    root.pendingCommand = argv
    runLaterTimer.restart()
  }

  Timer {
    id: runLaterTimer
    interval: 180
    onTriggered: {
      if (root.pendingCommand) Quickshell.execDetached(root.pendingCommand)
      root.pendingCommand = null
    }
  }

  function makeQr(payload) {
    if (root.cacheDir.length === 0) return
    var path = root.cacheDir + "/qr.png"
    // `--`: the text is data, never a flag, even if it starts with a dash.
    qrProbe.command = ["qrencode", "-o", path, "-s", "8", "-m", "2", "--", payload]
    qrProbe.running = true
  }

  function saveConfig() {
    root.writingConfig = true
    userConfigFile.setText(JSON.stringify(root.config, null, 2) + "\n")
    configWriteTimer.restart()
  }

  function menuRows(path) {
    var lang = root.language === "en" ? "en" : "es"
    var rows = OmarchyMenu.rowsFor(root.menuDefinition, root.menuTranslations,
      path && path.length > 0 ? path : ["root"], lang, ["apps"])
    if (rows.length > 0) return rows

    // The definition is read asynchronously; until it lands, offer the sections
    // Luma would show anyway instead of an empty menu.
    if (!path || path.length <= 1) {
      return [
        { kind: "menu", id: "menu:appearance", name: lang === "en" ? "Appearance" : "Apariencia",
          subtext: "", icon: "", glyph: "\u{f0464}", hasChildren: true, action: "", target: "", provider: "" },
        { kind: "menu", id: "menu:setup", name: lang === "en" ? "Setup" : "Configurar",
          subtext: "", icon: "", glyph: "\u{f0493}", hasChildren: true, action: "", target: "", provider: "" },
        { kind: "menu", id: "menu:system", name: lang === "en" ? "System" : "Sistema",
          subtext: "", icon: "", glyph: "\u{f0425}", hasChildren: true, action: "", target: "", provider: "" }
      ]
    }
    return rows
  }

  function settingsGlyph(key) {
    if (key === "appearance") return "󰏘"
    if (key === "features") return "󰒓"
    if (key === "providers") return "󰈀"
    return "󰋽"
  }

  function settingsRow() {
    return {
      kind: "setting",
      id: "luma:settings",
      name: strings.t("settings.title"),
      subtext: strings.t("settings.openHint"),
      glyph: "󰒓",
      hasChildren: false,
      action: "",
      target: "",
      provider: ""
    }
  }

  function openSettings() {
    closeTimer.stop()
    settingsLeaveTimer.stop()
    root.cancelFileSearch()
    root.closing = false
    // The settings window is a window of its own: the launcher must not stay
    // behind it. The host keeps the plugin alive either way.
    root.launcherHidden = true
    if (glass) glass.stop()
    root.closing = false
    root.revealBurst = false
    root.settingsOpen = true
    root.launcherHidden = true
    root.query = ""
    if (input.text.length > 0) input.text = ""
    root.intent = { kind: "settings", query: "" }
    root.appRows = []
    root.fileRows = []
    root.rows = []
    root.settingsSection = 0
    root.selectedIndex = 0
    root.updatePreview()
    Qt.callLater(function() { if (settingsWindow) settingsWindow.playIn() })
  }

  function closeSettings() {
    if (!root.settingsOpen) return
    settingsWindow.playOut()
    settingsLeaveTimer.interval = root.motion(120)
    settingsLeaveTimer.restart()
  }

  function execute() {
    if (root.closing) return
    if (root.dmenuActive) {
      root.dmenuActivate()
      return
    }
    var it = root.intent

    if (it.kind === "apps" || it.kind === "system" || it.kind === "settings" || it.kind === "menu") {
      root.activate(root.selectedIndex)
      return
    }

    if (it.kind === "ai") {
      if (!root.agentAvailable(it.agent)) return
      var agentCommand = root.agentArgv(it.agent, it.prompt)
      if (agentCommand.length === 0) return
      root.finishClose()
      root.runLater(agentCommand)
      return
    }

    if (it.kind === "calc" && it.text) {
      Quickshell.execDetached(["wl-copy", String(it.text)])
      root.finishClose()
      return
    }

    if (it.kind === "currency" && !isNaN(root.converted)) {
      Quickshell.execDetached(["wl-copy", Currency.formatAmount(root.converted) + " " + it.to])
      root.finishClose()
      return
    }

    if (it.kind === "units") {
      Quickshell.execDetached(["wl-copy", Units.format(it.value) + " " + it.to])
      root.finishClose()
      return
    }

    if (it.kind === "time" && root.timeNow.length > 0) {
      Quickshell.execDetached(["wl-copy", it.city + " " + root.timeNow + " (" + it.zone + ")"])
      root.finishClose()
      return
    }

    if (it.kind === "quicklink") {
      if (!/^https?:\/\//.test(String(it.url))) return
      root.finishClose()
      root.runLater(["xdg-open", "--", it.url])
      return
    }

    if (it.kind === "shell") {
      // A shell escape is exactly that: the user typed the command, the preview
      // showed it verbatim, and Enter runs it in a terminal that stays open so
      // the output is readable. Nothing from files or the network lands here.
      root.finishClose()
      root.runLater(["omarchy-launch-terminal", "bash", "-c", String(it.command) + "; exec bash -i"])
      return
    }

    if (it.kind === "qr") {
      root.finishClose()
      root.makeQr(it.payload)
      return
    }

    if (it.kind === "color") {
      root.finishClose()
      root.runLater(["hyprpicker", "-a"])
      return
    }

    if (it.kind === "screenshot") {
      root.finishClose()
      root.runLater(["omarchy", "capture", "screenshot", "fullscreen", "copy"])
      return
    }

    if (it.kind === "web") {
      var command = it.private ? root.privateCommand(it.url) : null
      Quickshell.execDetached(command ? command : ["xdg-open", it.url])
      root.finishClose()
    }
  }

  // `!n` means a private window of the browser that actually exists here: the
  // default one if it names a real binary, otherwise the first known browser.
  function privateCommand(url) {
    var flags = {
      "brave": "--incognito", "brave-browser": "--incognito", "chromium": "--incognito",
      "google-chrome": "--incognito", "firefox": "--private-window"
    }
    var preferred = String(root.browserName || "").replace(/\.desktop$/, "")
    var list = root.privateBrowsers.slice()
    if (flags[preferred]) list.unshift(preferred)

    for (var i = 0; i < list.length; i++) {
      if (flags[list[i]]) return [list[i], flags[list[i]], url]
    }
    return null
  }

  property string timeNow: ""
  property string previewIconSource: ""

  function lookupTime(zone) {
    root.timeNow = ""
    timeProbe.target = zone
    timeProbe.command = ["env", "TZ=" + zone, "date", "+%H:%M"]
    timeProbe.running = true
  }

  function ensureRates() {
    var it = root.intent
    if (it.kind !== "currency") return
    var pair = it.from + it.to
    if (root.ratesPair === pair) return
    root.rates = ({})
    root.ratesDate = ""
    root.ratesError = ""
    root.ratesPair = pair
  }

  function ingestCache(raw) {
    if (root.intent.kind !== "currency" || root.ratesPair.length === 0) return
    var cache = Currency.unwrap(raw)
    var parsed = Currency.parsePayload(cache.payload)

    if (parsed.ok && parsed.rates[root.intent.to]) {
      root.rates = parsed.rates
      root.ratesDate = parsed.date
    }

    if (!parsed.ok || !Currency.isFresh(cache.savedAt, Date.now())) root.fetchRates()
  }

  function fetchRates() {
    if (root.ratesLoading || root.intent.kind !== "currency") return
    var it = root.intent
    root.ratesLoading = true
    fetchProc.url = "https://api.frankfurter.dev/v1/latest?base=" + encodeURIComponent(it.from)
      + "&symbols=" + encodeURIComponent(it.to)
    fetchProc.running = true
  }

  function previewGlyph() {
    var kind = root.intent.kind
    if (kind === "units") return "󰇜"
    if (kind === "time") return "󰥔"
    if (kind === "quicklink") return "󰌷"
    if (kind === "shell") return "❯"
    if (kind === "qr") return "▦"
    if (kind === "color") return "󰃉"
    if (kind === "calc") return "󰃬"
    if (kind === "currency") return "$"
    if (kind === "web") return "󰖟"
    if (kind === "ai") return "󰚩"
    return ""
  }

  function fileGlyph(kind) {
    if (kind === "image") return "󰋩"
    if (kind === "video") return "󰕧"
    if (kind === "audio") return "󰝚"
    if (kind === "pdf") return "󰈦"
    if (kind === "code") return "󰅩"
    if (kind === "text") return "󰈙"
    return "󰈔"
  }

  function previewTitle() {
    var it = root.intent
    if (it.kind === "units") return it.amount + " " + it.from + " → " + it.to
    if (it.kind === "time") return it.city
    if (it.kind === "quicklink") return it.alias
    if (it.kind === "shell") return "> " + it.command
    if (it.kind === "qr") return it.payload
    if (it.kind === "color") return strings.t("intent.colorPicker")
    if (it.kind === "screenshot") return strings.t("intent.screenshot")
    if (it.kind === "calc") return it.expression
    if (it.kind === "currency") return Currency.formatAmount(it.amount) + " " + it.from
    if (it.kind === "web") return it.query
    if (it.kind === "ai") return it.prompt
    return ""
  }

  function previewSubtitle() {
    var it = root.intent
    if (it.kind === "units") return strings.t("intent.units") + " · " + strings.t("intent.enterCopies")
    if (it.kind === "time") return it.zone
    if (it.kind === "quicklink") return it.url
    if (it.kind === "shell") return strings.t("intent.opensTerminal")
    if (it.kind === "qr") return strings.t("intent.qrHint")
    if (it.kind === "color") return strings.t("intent.colorHint")
    if (it.kind === "screenshot") return strings.t("intent.screenshotHint")
    if (it.kind === "calc") return strings.t("intent.calculator") + " · " + strings.t("intent.enterCopies")
    if (it.kind === "currency") {
      var rate = root.ratesDate.length > 0 ? strings.t("intent.rate").replace("%1", root.ratesDate) : ""
      return "→ " + it.to + (rate.length > 0 ? " · " + rate : "")
    }
    if (it.kind === "web") {
      var browser = root.browserName.length > 0 ? root.browserName : strings.t("intent.defaultBrowser")
      if (it.private) {
        var command = root.privateCommand(it.url)
        var target = command ? command[0] : strings.t("intent.defaultBrowser")
        return it.providerName + " · " + strings.t("intent.privateWindow").replace("%1", target)
      }
      return it.providerName + " · " + browser
    }
    if (it.kind === "ai") {
      var lives = root.agentAvailable(it.agent)
      var dir = (Quickshell.env("HOME") || "").split("/").pop()
      return root.agentLabel(it.agent) + " · "
        + (lives ? strings.t("intent.newSession") : strings.t("intent.notInstalled")) + " · " + dir
    }
    return ""
  }

  function previewValue() {
    var it = root.intent
    if (it.kind === "units") return Units.format(it.value) + " " + it.to
    if (it.kind === "time") return root.timeNow.length > 0 ? root.timeNow : "…"
    if (it.kind === "quicklink") {
      var host = String(it.url).match(/^https?:\/\/([^\/]+)/)
      return host ? host[1] : ""
    }
    if (it.kind === "calc") return "= " + it.text
    if (it.kind === "currency") {
      if (isNaN(root.converted)) return root.ratesError.length > 0 ? root.ratesError : "…"
      return Currency.formatAmount(root.converted) + " " + it.to
    }
    if (it.kind === "web") {
      var match = String(it.url || "").match(/^https?:\/\/([^\/]+)/)
      return match ? match[1] : ""
    }
    if (it.kind === "ai") return strings.t("intent.modelDefault")
    return ""
  }

  function agentLabel(agent) {
    if (agent === "opencode") return "OpenCode"
    if (agent === "claude") return "Claude Code"
    if (agent === "codex") return "Codex"
    if (agent === "pi") return "Pi"
    return strings.t("intent.defaultAgent")
  }

  function agentAvailable(agent) {
    var binary = root.agentBinary(agent)
    if (binary.length === 0) return false
    if (!Object.prototype.hasOwnProperty.call(root.agentInstalled, binary)) return true
    return root.agentInstalled[binary] !== false
  }

  function providerIconSource() {
    var it = root.intent
    if (it.kind === "web") {
      if (it.provider === "brave") return Quickshell.iconPath("brave-desktop", true)
      if (it.provider === "google") return Quickshell.iconPath("google-chrome", true)
      if (it.provider === "bing") return Quickshell.iconPath("msedge", true)
      return ""
    }
    if (it.kind === "ai" && it.agent === "opencode") return Quickshell.iconPath("opencode", true)
    return ""
  }


  function previewValueIcon() {
    return root.intent.kind === "web" ? "󰖟" : ""
  }

  function previewState() {
    var it = root.intent
    if (it.kind === "ai") return root.agentAvailable(it.agent) ? "ok" : "error"
    if (it.kind === "currency") {
      if (isNaN(root.converted)) return root.ratesError.length > 0 ? "error" : "loading"
    }
    return "ok"
  }

  function emptyLabel() {
    if (!root.libraryReady) return strings.t("results.unavailable")
    return strings.t("results.empty")
  }

  // ------------------------------------------------------------------ data

  Timer {
    id: closeTimer
    interval: Style.duration(130)
    onTriggered: root.finishClose()
  }

  Timer {
    id: greetTimer
    interval: root.motion(80)
    onTriggered: {
      root.greeted = true
      greetReveal.restart()
    }
  }

  NumberAnimation {
    id: greetReveal
    target: root
    property: "greetProgress"
    from: 0
    to: 1
    duration: root.motion(240 + Math.min(28, root.greetingText.length) * root.greetStep)
    easing.type: Easing.Linear
  }

  FileView {
    id: ratesFile
    path: root.ratesPair.length > 0 ? root.cacheDir + "/rates-" + root.ratesPair + ".json" : ""
    printErrors: false
    onLoaded: root.ingestCache(text())
    onLoadFailed: if (root.ratesPair.length > 0) root.fetchRates()
  }

  Process {
    id: fetchProc
    property string url: ""
    command: url.length > 0
      ? ["curl", "-fsS", "--max-time", "6", "--max-filesize", "65536", url] : []
    running: false
    stdout: StdioCollector { id: fetchOut; waitForEnd: true }

    onExited: function(code) {
      root.ratesLoading = false
      if (code !== 0) {
        if (root.ratesDate.length === 0) root.ratesError = strings.t("intent.offline")
        return
      }
      var payload = fetchOut.text
      var parsed = Currency.parsePayload(payload)
      if (!parsed.ok || !parsed.rates[root.intent.to]) {
        if (root.ratesDate.length === 0) root.ratesError = strings.t("intent.offline")
        return
      }
      root.rates = parsed.rates
      root.ratesDate = parsed.date
      root.ratesError = ""
      ratesFile.setText(Currency.wrap(payload, Date.now()))
    }
  }

  Timer {
    id: fileDebounce
    interval: Style.duration(170)
    onTriggered: root.runFileSearch()
  }

  Timer {
    id: extensionDebounce
    interval: 180
    onTriggered: root.runExtensionQuery()
  }

  Process {
    id: extensionQuery
    property int gen: 0
    command: []
    running: false
    stdout: StdioCollector { id: extensionOut; waitForEnd: true }
    onExited: function(code) {
      if (gen !== root.extensionGen) return
      if (code !== 0) {
        root.extensionRows = []
        root.rebuildRows()
        return
      }
      var parsed = null
      try { parsed = JSON.parse(extensionOut.text) } catch (error) { parsed = null }
      if (!parsed || !parsed.ok || !Array.isArray(parsed.rows)) {
        root.extensionRows = []
        root.rebuildRows()
        return
      }
      var rows = []
      for (var i = 0; i < parsed.rows.length && rows.length < 32; i++) {
        var item = parsed.rows[i]
        if (!item || typeof item.title !== "string") continue
        rows.push({
          kind: "extension",
          id: "ext:" + String(item.extensionId || "") + ":" + i,
          name: item.title,
          subtext: String(item.subtitle || ""),
          icon: "",
          glyph: "󰚩",
          extensionId: String(item.extensionId || ""),
          extensionDir: String(item.extensionDir || ""),
          item: item.item || {}
        })
      }
      root.extensionRows = rows
      root.rebuildRows()
      if (parsed.errors && parsed.errors.length > 0)
        console.warn("Luma extensiones", JSON.stringify(parsed.errors))
    }
  }

  Process {
    id: extensionActivate
    command: []
    running: false
    stdout: StdioCollector { id: extensionActivateOut; waitForEnd: true }
    onExited: function(code) {
      if (code === 0) return
      var detail = String(extensionActivateOut.text || "").trim()
      console.warn("Luma extensión no pudo activar", detail)
    }
  }

  Process {
    id: fdSearch
    property string queryKey: ""
    property int gen: 0
    stdout: StdioCollector { id: fdOut; waitForEnd: true }
    onExited: function(code) {
      if (fdSearch.gen !== root.searchGen) {
        // Carrera cancelada: ahora sí se puede lanzar la última consulta.
        var pending = root.pendingFileSearch
        root.pendingFileSearch = null
        if (pending !== null) root.requestFileSearch(pending.query, pending.gen)
        return
      }
      // 124: timeout de pared. La salida parcial sigue sirviendo para pintar,
      // pero no se guarda en caché para no fijar una lista incompleta.
      if (code !== 0 && code !== 124) {
        console.warn("Luma: fd terminó con", code)
        return
      }
      var home = Quickshell.env("HOME")
      var items = Files.parseOutput(fdOut.text, home)
      var ranked = Files.rank(items, root.query, 6)
      var rows = Files.toRows(ranked)
      if (code === 0 && fdSearch.queryKey.length > 0)
        root.fileSearchCache.put(fdSearch.queryKey, rows)
      root.fileRows = rows
      root.rebuildRows()
    }
  }

  Process {
    id: statProbe
    property string target: ""
    stdout: StdioCollector { id: statOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0 || statProbe.target !== root.previewPath) return
      root.patchPreview({ size: Preview.humanSize(Number(String(statOut.text).trim())) })
    }
  }

  Process {
    id: textProbe
    property string target: ""
    stdout: StdioCollector { id: textOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0 || textProbe.target !== root.previewPath) return
      var clipped = Preview.clipText(textOut.text, Highlight.MAX_LINES)
      root.patchPreview({
        text: clipped.text,
        html: Highlight.toRichText(Highlight.highlight(clipped.text, Preview.extensionOf(root.previewPath)).lines,
          root.codePalette()),
        lines: clipped.total > clipped.shown ? clipped.shown + " / " + clipped.total : String(clipped.total)
      })
    }
  }

  Process {
    id: imageProbe
    property string target: ""
    stdout: StdioCollector { id: imageOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0 || imageProbe.target !== root.previewPath) return
      var size = String(imageOut.text).trim()
      if (size.length === 0) return
      root.patchPreview({ meta: { dimensions: size.replace("x", " × ") } })
    }
  }

  Process {
    id: pdfProbe
    property string target: ""
    stdout: StdioCollector { id: pdfOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0 || pdfProbe.target !== root.previewPath) return
      var pages = Preview.parsePdfInfo(pdfOut.text)
      if (isNaN(pages)) return
      root.patchPreview({ meta: { pages: pages } })
    }
  }

  Process {
    id: thumbProbe
    property string target: ""
    property string output: ""
    stderr: StdioCollector { id: thumbErr; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0 || thumbProbe.target !== root.previewPath) {
        if (thumbProbe.target === root.previewPath) root.patchPreview({ thumb: "" })
        return
      }
      root.patchPreview({ thumb: "file://" + thumbProbe.output + "?v=" + Date.now() })
    }
  }

  Process {
    id: mediaProbe
    property string target: ""
    stdout: StdioCollector { id: mediaOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0 || mediaProbe.target !== root.previewPath) return
      var info = Preview.parseFfprobe(mediaOut.text)
      var meta = {}
      if (isFinite(info.width) && isFinite(info.height))
        meta.dimensions = info.width + " × " + info.height
      if (isFinite(info.duration))
        meta.duration = Preview.formatDuration(info.duration)
      root.patchPreview({ meta: meta })
    }
  }

  // Omarchy's own menu definition and its translation catalog: labels and icons
  // come from there, so Luma never invents a name for an action.
  FileView {
    id: menuDefinitionFile
    path: (Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy")
      + "/default/omarchy/omarchy-menu.jsonc"
    printErrors: false
    watchChanges: true
    onLoaded: {
      root.menuDefinition = OmarchyMenu.parseDefinition(text())
      if (root.intent.kind === "menu") root.rows = root.menuRows(root.menuStack)
      else if (root.hasQuery) root.refreshRows()
    }
    onFileChanged: {
      root.menuDefinition = OmarchyMenu.parseDefinition(text())
      if (root.intent.kind === "menu") root.rows = root.menuRows(root.menuStack)
    }
  }

  FileView {
    id: menuTranslationsFile
    path: (Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy")
      + "/default/i18n/" + root.language + "/menu.json"
    printErrors: false
    watchChanges: true
    onLoaded: {
      root.menuTranslations = OmarchyMenu.parseTranslations(text())
      if (root.intent.kind === "menu") root.rows = root.menuRows(root.menuStack)
      else if (root.hasQuery) root.refreshRows()
    }
    onFileChanged: {
      root.menuTranslations = OmarchyMenu.parseTranslations(text())
      if (root.intent.kind === "menu") root.rows = root.menuRows(root.menuStack)
    }
    onLoadFailed: root.menuTranslations = ({})
  }

  FileView {
    id: userConfigFile
    path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config"))
      + "/luma/config.json"
    printErrors: false
    watchChanges: true
    onLoaded: root.config = Config.merge(text())
    onFileChanged: if (!root.writingConfig) root.config = Config.merge(text())
    onLoadFailed: root.config = Config.merge("")
  }

  FileView {
    id: userThemeFile
    path: root.userThemePath
    printErrors: false
    watchChanges: true
    onPathChanged: {
      root.userThemeSpec = null
      root.userThemeError = ""
    }
    onLoaded: root.loadUserTheme(text())
    onFileChanged: root.loadUserTheme(text())
    onLoadFailed: {
      root.userThemeSpec = null
      root.userThemeError = ""
    }
  }

  FileView {
    id: userCommandsFile
    path: root.themeConfigHome() + "/luma/commands.jsonc"
    printErrors: false
    watchChanges: true
    onLoaded: root.loadCommands(text())
    onFileChanged: root.loadCommands(text())
    onLoadFailed: root.commands = []
  }

  FileView {
    id: shellConfigFile
    path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config"))
      + "/omarchy/shell.json"
    printErrors: false
    watchChanges: true
    onLoaded: root.applyShellConfig(text())
    onFileChanged: root.applyShellConfig(text())
  }

  // Archivos del protocolo dmenu. El llamador los crea con mktemp; Luma solo
  // escribe la selección y toca el archivo de aviso.
  FileView {
    id: dmenuSelectionFile
    path: root.dmenuSelectionPath
    printErrors: false
    atomicWrites: true
  }

  FileView {
    id: dmenuDoneFile
    path: root.dmenuDonePath
    printErrors: false
    atomicWrites: true
  }

  Timer {
    id: configWriteTimer
    interval: 350
    onTriggered: root.writingConfig = false
  }

  Timer {
    interval: 400
    repeat: true
    running: root.opened && !root.closing
    onTriggered: if (input && !input.activeFocus) input.forceActiveFocus()
  }

  Process {
    id: timeProbe
    property string target: ""
    stdout: StdioCollector { id: timeOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0 || timeProbe.target !== root.intent.zone) return
      root.timeNow = String(timeOut.text).trim()
    }
  }

  Process {
    id: qrProbe
    onExited: function(code) {
      if (code !== 0) return
      Quickshell.execDetached(["xdg-open", root.cacheDir + "/qr.png"])
    }
  }

  Process {
    id: themeListProbe
    command: ["omarchy", "theme", "list"]
    running: false
    stdout: StdioCollector { id: themeListOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) return
      var names = []
      var lines = String(themeListOut.text).split("\n")
      for (var i = 0; i < lines.length; i++) {
        var name = lines[i].trim()
        if (name.length > 0) names.push(name)
      }
      root.themeNames = names
    }
  }

  Process {
    id: themeCurrentProbe
    command: ["omarchy", "theme", "current"]
    running: false
    stdout: StdioCollector { id: themeCurrentOut; waitForEnd: true }
    onExited: function(code) {
      if (code === 0) root.currentTheme = String(themeCurrentOut.text).trim()
    }
  }

  Process {
    id: browserBinProbe
    command: ["which", "brave", "brave-browser", "chromium", "google-chrome", "firefox"]
    running: false
    stdout: StdioCollector { id: browserBinOut; waitForEnd: true }
    onExited: function(code) {
      var list = []
      var lines = String(browserBinOut.text).split("\n")
      for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim()
        if (line.length === 0) continue
        var slash = line.lastIndexOf("/")
        list.push(slash >= 0 ? line.slice(slash + 1) : line)
      }
      root.privateBrowsers = list
    }
  }

  Process {
    id: browserProbe
    command: ["xdg-settings", "get", "default-web-browser"]
    running: false
    stdout: StdioCollector { id: browserOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) return
      var name = String(browserOut.text).trim().replace(/\.desktop$/, "")
      if (name.length > 0) root.browserName = name
    }
  }

  Process {
    id: agentProbe
    property string queried: ""
    command: []
    running: false
    stdout: StdioCollector { id: agentOut; waitForEnd: true }
    onExited: function(code) {
      if (agentProbe.queried.length === 0) return
      var next = {}
      for (var key in root.agentInstalled) next[key] = root.agentInstalled[key]
      next[agentProbe.queried] = code === 0
      root.agentInstalled = next
    }
  }

  FileView {
    id: defaultAgentFile
    path: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config"))
      + "/omarchy/defaults/agent"
    printErrors: false
    watchChanges: true
    onLoaded: {
      var value = String(text()).trim()
      root.defaultAgent = value.length > 0 ? value : "opencode"
      if (root.intent.kind === "ai") root.probeAgent(root.intent.agent)
    }
    onFileChanged: {
      var value = String(text()).trim()
      root.defaultAgent = value.length > 0 ? value : "opencode"
      if (root.intent.kind === "ai") root.probeAgent(root.intent.agent)
    }
  }

  // onChange del protocolo dmenu: argv, nunca shell. Si el comando devuelve un
  // array JSON, ese array manda; si falla, se vuelve a la selección anterior.
  Process {
    id: dmenuChangeProc
    property var queue: []
    property var current: []
    property string output: ""

    function enqueue(values) {
      var argv = root.dmenuOnChange.concat([Dmenu.selection(values)])
      queue = queue.concat([{ values: values, argv: argv }])
      if (!running) startNext()
    }

    function startNext() {
      if (queue.length === 0) return
      var item = queue[0]
      queue = queue.slice(1)
      current = item.values
      output = ""
      command = item.argv
      running = true
    }

    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: dmenuChangeProc.output = text
    }

    onExited: function(code) {
      var applied = current
      if (output.trim().length > 0) {
        try { applied = JSON.parse(output) } catch (error) { applied = current }
      }
      if (code === 0 && Array.isArray(applied)) {
        root.dmenuSelected = Dmenu.selected(root.dmenuOptions, applied, true)
        root.dmenuSaved = root.dmenuSelected
      } else {
        root.dmenuSelected = root.dmenuSaved
      }
      root.refreshDmenu()
      startNext()
    }
  }

  Process {
    id: cacheDirProc
    command: root.cacheDir.length > 0 ? ["mkdir", "-p", root.cacheDir + "/thumbs"] : []
    running: root.cacheDir.length > 0
  }

  Timer {
    id: settingsLeaveTimer
    repeat: false
    onTriggered: {
      root.settingsOpen = false
      root.launcherHidden = false
      root.intent = { kind: "apps", query: "" }
      root.rows = []
      root.selectedIndex = 0
    }
  }

  // The staggered entrance is a greeting, not a transition: after this window
  // every new row appears at once, so typing never flickers.
  Timer {
    id: revealTimer
    interval: Style.duration(260)
    repeat: false
    onTriggered: root.revealBurst = false
  }

  Timer {
    interval: 60000
    repeat: true
    running: root.opened
    onTriggered: root.currentHour = new Date().getHours()
  }

  FileView {
    id: blurMarker
    path: (Quickshell.env("XDG_STATE_HOME")
      || (Quickshell.env("HOME") + "/.local/state")) + "/luma/blur"
    printErrors: false
    watchChanges: true
    onLoaded: root.blurEnabled = text().trim() === "on"
    onFileChanged: root.blurEnabled = text().trim() === "on"
    onLoadFailed: root.blurEnabled = false
  }

  FileView {
    id: omarchyLanguageFile
    path: Quickshell.env("OMARCHY_LANGUAGE_FILE")
      || ((Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config"))
        + "/omarchy/language")
    printErrors: false
    watchChanges: true
    onLoaded: root.omarchyLanguageCode = text().trim()
    onFileChanged: root.omarchyLanguageCode = text().trim()
    onLoadFailed: root.omarchyLanguageCode = ""
  }

  // ------------------------------------------------------------------- ui

  // ---------------------------------------------------------------- settings
  // A separate window, not a list inside the launcher: it has its own sidebar,
  // live theme gallery and room to grow.
  PanelWindow {
    id: settingsWindow

    visible: root.settingsOpen && !!root.targetScreen
    screen: root.targetScreen
    implicitWidth: Math.min(Style.space(1000), Math.round(root.screenWidth * 0.72))
    implicitHeight: Math.min(Style.space(620), Math.round(root.screenHeight * 0.74))
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    margins {
      top: Math.max(0, Math.round((root.screenHeight - settingsWindow.implicitHeight) / 2))
      left: Math.max(0, Math.round((root.screenWidth - settingsWindow.implicitWidth) / 2))
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "luma-settings"

    // A window that appears, not one that is switched on: fade and a breath of
    // scale, on the window's own content item so nothing has to be wrapped.
    function playIn() {
      if (!contentItem || !root.settingsOpen) return
      leaveFade.stop()
      leaveScale.stop()
      leaving = false
      contentItem.transformOrigin = Item.Center
      contentItem.opacity = 0
      contentItem.scale = 0.985
      enterFade.start()
      enterScale.start()
    }

    function playOut() {
      if (!contentItem) return
      leaving = true
      enterFade.stop()
      enterScale.stop()
      leaveFade.start()
      leaveScale.start()
    }

    property bool leaving: false
    onVisibleChanged: if (visible) Qt.callLater(playIn)

    PropertyAnimation {
      id: enterFade
      target: settingsWindow.contentItem
      property: "opacity"
      to: 1
      duration: root.motion(170)
      easing.type: Easing.OutCubic
    }
    PropertyAnimation {
      id: enterScale
      target: settingsWindow.contentItem
      property: "scale"
      to: 1
      duration: root.motion(220)
      easing.type: Easing.OutCubic
    }
    PropertyAnimation {
      id: leaveFade
      target: settingsWindow.contentItem
      property: "opacity"
      to: 0
      duration: root.motion(120)
      easing.type: Easing.InCubic
    }
    PropertyAnimation {
      id: leaveScale
      target: settingsWindow.contentItem
      property: "scale"
      to: 0.985
      duration: root.motion(120)
      easing.type: Easing.InCubic
    }

    GlassSurface {
      anchors.fill: parent
      radius: root.cornerRadius
      // A settings window has to be readable: the palette tint stays, but at
      // 98.5% it never lets the desktop through and under the text.
      tint: root.theme.settingsBackground
        ? Color.withAlpha(root.theme.settingsBackground, 0.985)
        : Util.alpha(root.theme.surfaceAlpha > 0.9 ? root.surfaceColor
          : root.mix(root.canvas, root.foreground, 0.18), 0.985)
      highlight: root.foreground
      accent: root.accent
      borderColor: root.theme.settingsBorder || root.theme.panelBorder || root.foreground
      rimColor: Themes.text(root.theme.rimTint).length > 0 ? root.theme.rimTint : root.accent
      stripe: Themes.text(root.theme.stripeTint).length > 0 ? root.theme.stripeTint : "transparent"
      rimVisible: root.theme.glow || root.theme.sheen || Themes.text(root.theme.rimTint).length > 0
      volumeAlpha: root.theme.volumeAlpha
      borderAlpha: root.theme.borderAlpha
      borderStyle: String(root.theme.borderStyle || "hairline")
      specularAlpha: root.theme.specularAlpha
      bevelAlpha: root.theme.innerBevelAlpha
      borderWidth: Math.max(1, Style.space(root.theme.borderWidth))
      borderInset: root.theme.borderInset || 0
      glow: root.theme.glow && root.settingsOpen
      glowMs: root.theme.glowMs
      sheen: root.theme.sheen && root.settingsOpen
    }

    Text {
      x: Style.space(28)
      y: Style.space(22)
      textFormat: Text.PlainText
      text: strings.t("settings.title")
      color: root.foreground
      font.family: Style.font.menuFamily
      font.pixelSize: root.typeHeading
    }

    Rectangle {
      id: closeButton
      x: settingsWindow.implicitWidth - width - Style.space(18)
      y: Style.space(16)
      width: Style.space(30)
      height: width
      radius: width / 2
      color: closeHover.containsMouse ? Util.alpha(root.foreground, 0.14) : "transparent"
      border.width: 1
      border.color: Util.alpha(root.foreground, 0.16)

      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: "✕"
        color: root.foreground
        opacity: 0.8
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
      }

      MouseArea {
        id: closeHover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.closeSettings()
      }
    }

    Text {
      x: Style.space(28)
      y: settingsWindow.implicitHeight - Style.space(30)
      textFormat: Text.PlainText
      text: strings.t("settings.closeHint")
      color: root.foreground
      opacity: 0.35
      font.family: Style.font.menuFamily
      font.pixelSize: Style.font.caption
    }

    // The settings window owns the keyboard while it is up, so Esc closes it
    // here instead of reaching the launcher behind.
    Item {
      anchors.fill: parent
      focus: true
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          root.closeSettings()
          event.accepted = true
          return
        }
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Right) {
          root.settingsSection = Math.min(root.settingsSections.length - 1,
            root.settingsSection + 1)
          event.accepted = true
          return
        }
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Left) {
          root.settingsSection = Math.max(0, root.settingsSection - 1)
          event.accepted = true
        }
      }
    }

    // Sidebar
    Column {
      x: Style.space(24)
      y: Style.space(64)
      width: Style.space(190)
      spacing: Style.space(2)
      enabled: !settingsWindow.leaving

      Repeater {
        model: root.settingsSections.length

        delegate: Rectangle {
          required property int index
          readonly property string key: root.settingsSections[index]
          readonly property bool active: root.settingsSection === index

          width: Style.space(190)
          height: Style.space(38)
          radius: Math.min(Style.space(8), root.cornerRadius)
          color: active ? Util.alpha(root.foreground, 0.16)
            : (hover.containsMouse && settingsWindow.visible
              ? Util.alpha(root.foreground, 0.09) : "transparent")

          // Colours need ColorAnimation: a NumberAnimation on a color leaves
          // the value parked, which is why hover looked stuck.
          Behavior on color {
            ColorAnimation { duration: root.motion(120); easing.type: Easing.OutCubic }
          }

          // A thin accent rail marks the section you are in, the same way the
          // launcher marks a row.
          Rectangle {
            width: Math.max(1, Style.space(2))
            height: Math.round(parent.height * 0.45)
            radius: width / 2
            x: Style.space(2)
            anchors.verticalCenter: parent.verticalCenter
            color: root.accent
            opacity: active ? 0.9 : (hover.containsMouse ? 0.35 : 0)
            Behavior on opacity {
              NumberAnimation { duration: root.motion(140); easing.type: Easing.OutCubic }
            }
          }

          Text {
            x: Style.space(14)
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: root.settingsGlyph(key)
            color: active ? root.accent : root.foreground
            opacity: active ? 1 : 0.5
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
          }

          Text {
            x: Style.space(42)
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: strings.t("settings.section." + key)
            color: active ? root.accent : root.foreground
            opacity: active ? 1
              : (hover.containsMouse && settingsWindow.visible ? 0.95 : 0.72)
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
          }

          MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (root.settingsSection === index) return
              root.settingsSection = index
            }
          }
        }
      }
    }

    // Content
    Item {
      id: settingsContent
      enabled: !settingsWindow.leaving
      x: Style.space(230)
      y: Style.space(64)
      width: settingsWindow.implicitWidth - x - Style.space(28)
      height: settingsWindow.implicitHeight - y - Style.space(28)

      // -------------------------------------------------- appearance
      Column {
        width: settingsContent.width
        spacing: Style.space(10)
        opacity: root.settingsSection === 0 ? 1 : 0
        enabled: root.settingsSection === 0
        visible: opacity > 0
        Behavior on opacity {
          NumberAnimation { duration: root.motion(140); easing.type: Easing.OutCubic }
        }

        Text {
          textFormat: Text.PlainText
          text: strings.t("settings.gallery")
          color: root.foreground
          opacity: 0.5
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
        }

        Grid {
          width: parent.width
          columns: 3
          spacing: Style.space(10)

          Repeater {
            model: root.themeCardIds()

            delegate: Rectangle {
              required property string modelData
              readonly property var cardTheme: Themes.resolve(modelData, root.config.themes)
              readonly property bool current: root.config.theme === modelData
              // The swatch paints the theme with its own palette, so six cards
              // read as six different materials instead of six borders.
              // Themes that borrow the desktop palette must be previewed with
              // that palette, not with the palette of the active theme.
              readonly property color paint: Themes.isOwnCanvas(cardTheme)
                ? root.mix(Commons.Color.background, root.tintOf(cardTheme.canvasTint), cardTheme.canvasMix)
                : root.mix(Commons.Color.background, Commons.Color.foreground, cardTheme.surfaceTint)
              readonly property color ink: Themes.text(cardTheme.inkTint).length > 0
                ? root.tintOf(cardTheme.inkTint) : Commons.Color.foreground
              readonly property color tone: Themes.text(cardTheme.accentTint).length > 0
                ? root.tintOf(cardTheme.accentTint) : Commons.Color.accent

              width: Math.floor((settingsContent.width - Style.space(20)) / 3)
              height: Style.space(92)
              radius: Style.space(12)
              color: Util.alpha(root.canvas,
                cardHover.containsMouse && !current ? 0.82 : 0.6)
              border.width: current ? 2 : 1
              border.color: current ? root.accent
                : Util.alpha(root.foreground, cardHover.containsMouse ? 0.26 : 0.12)

              Behavior on color {
                ColorAnimation { duration: root.motion(120) }
              }
              Behavior on border.color {
                ColorAnimation { duration: root.motion(120) }
              }

              Rectangle {
                x: Style.space(10)
                y: Style.space(9)
                width: parent.width - Style.space(20)
                height: Style.space(44)
                radius: Math.min(Style.space(8), cardTheme.radius)
                color: cardTheme.surfaceAlpha > 0.9 ? paint : Util.alpha(paint, 0.72)
                border.width: 1
                border.color: Util.alpha(ink, cardTheme.borderAlpha)

                // A selection pill and an accent dot: the two things the eye
                // reads first in the real launcher.
                Rectangle {
                  x: Style.space(6)
                  y: Style.space(8)
                  width: parent.width * 0.52
                  height: Style.space(14)
                  radius: Style.space(4)
                  color: Util.alpha(ink, cardTheme.rowAlpha)
                  border.width: 1
                  border.color: Util.alpha(tone, 0.30)
                }
                Rectangle {
                  x: Style.space(6)
                  y: Style.space(28)
                  width: Style.space(7)
                  height: width
                  radius: width / 2
                  color: tone
                }
                Rectangle {
                  x: Style.space(17)
                  y: Style.space(31)
                  width: parent.width * 0.42
                  height: Math.max(1, Style.space(2))
                  radius: 1
                  color: Util.alpha(ink, 0.45)
                }
              }

              Text {
                x: Style.space(12)
                y: Style.space(58)
                textFormat: Text.PlainText
                text: cardTheme.name
                color: root.foreground
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.body
              }

              Text {
                x: Style.space(12)
                y: Style.space(75)
                textFormat: Text.PlainText
                text: current ? strings.t("settings.themeActive") : modelData
                color: current ? root.accent : root.foreground
                opacity: current ? 1 : 0.4
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.caption
              }

              MouseArea {
                id: cardHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.applyTheme(modelData)
                onPressAndHold: root.deleteTheme(modelData)
              }
            }
          }
        }

        Row {
          spacing: Style.space(10)

          Rectangle {
            width: Style.space(180)
            height: Style.space(34)
            radius: Style.space(8)
            color: Util.alpha(root.foreground, 0.10)
            Text {
              anchors.centerIn: parent
              textFormat: Text.PlainText
              text: strings.t("settings.duplicate")
              color: root.accent
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.duplicateTheme() }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: strings.t("settings.deleteHint")
            color: root.foreground
            opacity: 0.35
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }
        }

        Text {
          textFormat: Text.PlainText
          text: strings.t("settings.previewMode")
          color: root.foreground
          opacity: 0.5
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
        }

        Row {
          spacing: Style.space(8)

          Repeater {
            model: ["expand", "fixed", "off"]

            delegate: Rectangle {
              required property string modelData
              readonly property bool active: root.config.preview === modelData

              width: Style.space(110)
              height: Style.space(32)
              radius: Style.space(8)
              color: active ? Util.alpha(root.accent, 0.22) : Util.alpha(root.foreground, 0.06)
              border.width: 1
              border.color: active ? Util.alpha(root.accent, 0.5) : Util.alpha(root.foreground, 0.10)

              Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: modelData
                color: active ? root.accent : root.foreground
                opacity: active ? 1 : 0.7
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.caption
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  var config = Config.merge(JSON.stringify(root.config))
                  config.preview = modelData
                  root.config = config
                  root.saveConfig()
                }
              }
            }
          }
        }

        Text {
          textFormat: Text.PlainText
          text: strings.t("settings.focusLine")
          color: root.foreground
          opacity: 0.5
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
        }

        Row {
          spacing: Style.space(8)

          Repeater {
            model: [true, false]

            delegate: Rectangle {
              required property bool modelData
              readonly property bool active: root.focusLine === modelData

              width: Style.space(110)
              height: Style.space(32)
              radius: Style.space(8)
              color: active ? Util.alpha(root.accent, 0.22) : Util.alpha(root.foreground, 0.06)
              border.width: 1
              border.color: active ? Util.alpha(root.accent, 0.5) : Util.alpha(root.foreground, 0.10)

              Text {
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: modelData ? strings.t("settings.on") : strings.t("settings.off")
                color: active ? root.accent : root.foreground
                opacity: active ? 1 : 0.7
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.caption
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  var config = Config.merge(JSON.stringify(root.config))
                  config.focusLine = modelData
                  root.config = config
                  root.saveConfig()
                }
              }
            }
          }
        }
      }

      // -------------------------------------------------- features
      Column {
        width: settingsContent.width
        spacing: Style.space(4)
        opacity: root.settingsSection === 1 ? 1 : 0
        enabled: root.settingsSection === 1
        visible: opacity > 0
        Behavior on opacity {
          NumberAnimation { duration: root.motion(140); easing.type: Easing.OutCubic }
        }

        Repeater {
          model: Config.FEATURES

          delegate: Row {
            required property string modelData
            readonly property bool on: Config.enabled(root.config, modelData)

            width: settingsContent.width
            height: Style.space(38)
            spacing: Style.space(10)

            Text {
              width: settingsContent.width - Style.space(80)
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: strings.t("settings.feature." + modelData)
              color: root.foreground
              opacity: 0.92
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
            }

            Rectangle {
              width: Style.space(52)
              height: Style.space(24)
              radius: height / 2
              color: parent.on ? Util.alpha(root.accent, 0.55) : Util.alpha(root.foreground, 0.12)

              Rectangle {
                width: Style.space(18)
                height: width
                radius: width / 2
                y: Style.space(3)
                x: parent.parent.on ? parent.width - width - Style.space(3) : Style.space(3)
                color: root.foreground

                Behavior on x { NumberAnimation { duration: root.motion(120) } }
              }

              MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                  var config = Config.merge(JSON.stringify(root.config))
                  config.features[parent.parent.modelData] = !parent.parent.on
                  root.config = config
                  root.saveConfig()
                }
              }
            }
          }
        }
      }

      // -------------------------------------------------- providers
      Column {
        width: settingsContent.width
        spacing: Style.space(16)
        opacity: root.settingsSection === 2 ? 1 : 0
        enabled: root.settingsSection === 2
        visible: opacity > 0
        Behavior on opacity {
          NumberAnimation { duration: root.motion(140); easing.type: Easing.OutCubic }
        }

        Column {
          spacing: Style.space(4)
          Text {
            textFormat: Text.PlainText
            text: strings.t("settings.browser")
            color: root.foreground
            opacity: 0.5
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }
          Row {
            spacing: Style.space(8)
            Repeater {
              model: ["", "brave", "chromium", "google-chrome", "firefox"]
              delegate: Rectangle {
                required property string modelData
                readonly property bool active: root.config.browser === modelData
                width: Style.space(96)
                height: Style.space(30)
                radius: Style.space(8)
                color: active ? Util.alpha(root.accent, 0.22) : Util.alpha(root.foreground, 0.06)
                border.width: 1
                border.color: active ? Util.alpha(root.accent, 0.5) : Util.alpha(root.foreground, 0.10)
                Text {
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: modelData.length === 0 ? strings.t("settings.auto") : modelData
                  color: active ? root.accent : root.foreground
                  opacity: active ? 1 : 0.7
                  font.family: Style.font.menuFamily
                  font.pixelSize: Style.font.caption
                }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    var config = Config.merge(JSON.stringify(root.config))
                    config.browser = modelData
                    root.config = config
                    root.saveConfig()
                  }
                }
              }
            }
          }
        }

        Column {
          spacing: Style.space(4)
          Text {
            textFormat: Text.PlainText
            text: strings.t("settings.agent")
            color: root.foreground
            opacity: 0.5
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.caption
          }
          Row {
            spacing: Style.space(8)
            Repeater {
              model: ["default", "opencode", "claude", "codex", "pi"]
              delegate: Rectangle {
                required property string modelData
                readonly property bool active: root.config.agent === modelData
                width: Style.space(96)
                height: Style.space(30)
                radius: Style.space(8)
                color: active ? Util.alpha(root.accent, 0.22) : Util.alpha(root.foreground, 0.06)
                border.width: 1
                border.color: active ? Util.alpha(root.accent, 0.5) : Util.alpha(root.foreground, 0.10)
                Text {
                  anchors.centerIn: parent
                  textFormat: Text.PlainText
                  text: modelData
                  color: active ? root.accent : root.foreground
                  opacity: active ? 1 : 0.7
                  font.family: Style.font.menuFamily
                  font.pixelSize: Style.font.caption
                }
                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    var config = Config.merge(JSON.stringify(root.config))
                    config.agent = modelData
                    root.config = config
                    root.saveConfig()
                  }
                }
              }
            }
          }
        }
      }

      // -------------------------------------------------- about
      Column {
        width: settingsContent.width
        spacing: Style.space(8)
        opacity: root.settingsSection === 3 ? 1 : 0
        enabled: root.settingsSection === 3
        visible: opacity > 0
        Behavior on opacity {
          NumberAnimation { duration: root.motion(140); easing.type: Easing.OutCubic }
        }

        Text {
          textFormat: Text.PlainText
          text: "Luma 0.1.0"
          color: root.foreground
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.title
        }
        Text {
          textFormat: Text.PlainText
          text: "MIT · Angel-JASG · plugin de Omarchy"
          color: root.foreground
          opacity: 0.55
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
        }
        Text {
          textFormat: Text.PlainText
          text: "~/.config/luma/config.json"
          color: root.accent
          opacity: 0.8
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
        }
      }
    }
  }

  PanelWindow {
    id: panel

    // Card-sized surface: Hyprland blurs what is behind this window and nothing
    // else, so the desktop keeps its own focus.
    implicitWidth: Math.round(root.cardWidth + root.windowPad * 2)
    implicitHeight: Math.round(root.cardHeight + root.windowPad * 2)
    screen: root.targetScreen
    visible: root.opened && !root.launcherHidden && !!root.targetScreen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    margins {
      top: Math.max(0, root.cardTop - root.windowPad)
      left: Math.max(0, Math.round((root.screenWidth - panel.implicitWidth) / 2))
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    WlrLayershell.namespace: "luma"

    property bool revealed: false

    onVisibleChanged: {
      revealed = false
      if (visible) Qt.callLater(function() { panel.revealed = true })
    }

    BorderSurface {
      id: card
      width: root.cardWidth
      height: root.cardHeight
      radius: root.cornerRadius
      color: "transparent"
      borderSpec: Border.none()
      anchors.horizontalCenter: parent.horizontalCenter
      enabled: !root.closing
      readonly property bool shown: panel.revealed && !root.closing
      readonly property bool framed: root.motionStyle === "rise" || root.motionStyle === "fall"
      y: root.windowPad + (shown || !framed ? 0 : Style.space(10))
      opacity: shown ? 1 : 0
      scale: shown || root.motionStyle !== "scale" && root.motionStyle !== "shrink" ? 1 : 0.96
      transformOrigin: Item.Center

      // Always enabled: disabling a Behavior in flight snaps the property. The
      // values themselves do not move unless the style uses them.
      Behavior on opacity {
        NumberAnimation { duration: root.cardMs; easing.type: Easing.OutCubic }
      }
      Behavior on scale {
        NumberAnimation { duration: root.cardMs; easing.type: Easing.OutCubic }
      }
      Behavior on y {
        NumberAnimation { duration: root.cardMs; easing.type: Easing.OutCubic }
      }

      GlassSurface {
        id: glass
        anchors.fill: parent
        radius: root.cornerRadius
        tint: root.surfaceColor
        highlight: root.foreground
        accent: root.accent
        borderColor: root.theme.panelBorder || root.foreground
        rimColor: Themes.text(root.theme.rimTint).length > 0 ? root.theme.rimTint : root.accent
        stripe: Themes.text(root.theme.stripeTint).length > 0 ? root.theme.stripeTint : "transparent"
        rimVisible: root.theme.glow || root.theme.sheen
          || Themes.text(root.theme.rimTint).length > 0
        volumeAlpha: root.theme.volumeAlpha
        borderAlpha: root.theme.borderAlpha
        borderStyle: String(root.theme.borderStyle || "hairline")
        specularAlpha: root.theme.specularAlpha
        bevelAlpha: root.theme.innerBevelAlpha
        glow: root.theme.glow && root.opened && !root.closing
        glowMs: root.theme.glowMs
        borderWidth: Math.max(1, Style.space(root.theme.borderWidth))
        borderInset: root.theme.borderInset || 0
        sheen: root.theme.sheen && root.opened && !root.closing && !root.hasQuery
      }

      Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.padding

        readonly property int leftWidth: root.listWidth

        Rectangle {
          id: field
          anchors.top: parent.top
          anchors.left: parent.left
          width: body.leftWidth
          height: root.fieldHeight
          radius: root.fieldRadius
          color: root.fieldFill
          border.width: 1
          border.color: root.fieldBorder
        }

        // Writing line: on a dark card the input's own edge disappears, so a
        // thin accent rule under the text says where the caret is. It can be
        // turned off in Ajustes.
        Rectangle {
          id: focusRule
          visible: root.focusLine
          anchors.bottom: field.bottom
          anchors.bottomMargin: Style.space(7)
          anchors.horizontalCenter: field.horizontalCenter
          width: Math.max(0, field.width - Style.space(30))
          height: Math.max(1, Style.space(1))
          radius: height / 2
          color: root.accent
          opacity: input.activeFocus ? 0.55 : 0.18
          Behavior on opacity { NumberAnimation { duration: root.motion(140) } }
        }

        FilterInput {
          id: input
          anchors.fill: field
          leftPadding: Style.space(15)
          rightPadding: Style.space(15)
          color: root.foreground
          selectionColor: Util.alpha(root.accent, 0.35)
          selectedTextColor: root.foreground
          font.family: Style.font.menuFamily
          font.pixelSize: root.typeHeading
          verticalAlignment: TextInput.AlignVCenter
          keyHandler: keyHandler
          onTextEdited: root.setQuery(text)
        }

        // The greeting lives here: it is the field's placeholder, revealed
        // character by character when the launcher opens.
        RevealText {
          id: placeholder
          anchors.left: field.left
          anchors.leftMargin: input.leftPadding
          anchors.verticalCenter: field.verticalCenter
          width: input.width - input.leftPadding - input.rightPadding
          clip: true
          text: root.greetingText
          fontFamily: Style.font.menuFamily
          pixelSize: input.font.pixelSize
          color: root.foreground
          progress: root.greetProgress
          step: root.greetStep
          opacity: (root.greeted && !root.hasQuery && panel.revealed) ? 0.88 : 0
          visible: opacity > 0.01

          Behavior on opacity {
            NumberAnimation { duration: Style.duration(root.hasQuery ? 110 : 180); easing.type: Easing.OutCubic }
          }
        }

        // FilterInput forwards every key it does not type here, so Escape,
        // arrows and Enter stay out of the text.
        Item {
          id: keyHandler
          anchors.fill: parent

          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) {
              if (root.dmenuActive) {
                root.dmenuFinish(null)
                event.accepted = true
                return
              }
              if (root.menuStack.length > 1) {
                root.menuStack = root.menuStack.slice(0, root.menuStack.length - 1)
                if (root.menuStack.length <= 1) {
                  root.menuStack = []
                  root.menuNavigating = false
                  root.rows = []
                  root.intent = { kind: "apps", query: "" }
                } else {
                  root.rows = root.menuRows(root.menuStack)
                }
                root.selectedIndex = 0
              } else if (root.settingsOpen && !root.hasQuery) root.closeSettings()
              else if (root.hasQuery) root.setQuery("")
              else root.close()
              event.accepted = true
            } else if (event.key === Qt.Key_Up) {
              root.moveSelection(-1)
              event.accepted = true
            } else if (event.key === Qt.Key_Down) {
              root.moveSelection(1)
              event.accepted = true
            } else if (event.key === Qt.Key_PageUp) {
              root.moveSelection(-5)
              event.accepted = true
            } else if (event.key === Qt.Key_PageDown) {
              root.moveSelection(5)
              event.accepted = true
            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
              if (root.dmenuActive) root.execute()
              else if (event.modifiers & Qt.ShiftModifier) root.copySelectedPath()
              else root.execute()
              event.accepted = true
            }
          }
        }

        ActionPreview {
          id: preview
          anchors.top: field.bottom
          anchors.topMargin: root.listGap
          anchors.left: parent.left
          width: body.leftWidth
          height: root.actionHeight
          visible: height > 0
          selected: !root.listIntent
          glyph: root.previewGlyph()
          iconSource: root.previewIconSource
          valueIcon: root.previewValueIcon()
          title: root.previewTitle()
          subtitle: root.previewSubtitle()
          value: root.previewValue()
          state: root.previewState()
          foreground: root.foreground
          accent: root.accent
          rowHeight: root.rowHeight
          selectedText: root.theme.selectedText || (String(root.theme.rowText) === "accent" ? root.accent : root.foreground)
          selectedBackground: root.theme.selectedBackground || "transparent"
          selectedBorder: root.theme.selectedBorder || "transparent"
          bodySize: root.typeRow
          captionSize: root.typeCaption
          rowAlpha: root.theme.rowAlpha
          rowBorderAlpha: root.theme.rowBorderAlpha
          rowRadius: root.theme.rowRadius
        }

        ResultList {
          id: list
          anchors.top: root.actionHeight > 0 ? preview.bottom : field.bottom
          anchors.topMargin: root.listGap
          anchors.left: parent.left
          width: body.leftWidth
          height: root.listHeight
          visible: height > 0
          opacity: root.hasQuery ? 1 : 0
          rows: root.rows
          selectedIndex: root.selectedIndex
          rowHeight: root.rowHeight
          maxRows: root.maxRows
          emptyText: root.emptyLabel()
          foreground: root.foreground
          accent: root.accent
          selectedText: root.theme.selectedText || (String(root.theme.rowText) === "accent" ? root.accent : root.foreground)
          rowBackground: root.theme.rowBackground || "transparent"
          rowBorder: root.theme.rowBorder || "transparent"
          selectedBackground: root.theme.selectedBackground || "transparent"
          selectedBorder: root.theme.selectedBorder || "transparent"
          bodySize: root.typeRow
          captionSize: root.typeCaption
          selectionMs: root.motion(root.theme.selectionMs)
          rowAlpha: root.theme.rowAlpha
          rowRadius: root.theme.rowRadius
          rowBorderAlpha: root.theme.rowBorderAlpha
          revealBurst: root.revealBurst
          staggerMs: root.motion(root.theme.rowStaggerMs)
          animations: root.config.animations !== false
          Behavior on opacity {
            NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
          }
          onActivated: function(index) { root.activate(index) }
          onHovered: function(index) { root.selectIndex(index) }
        }

        Rectangle {
          id: divider
          visible: root.twoPane
          x: body.leftWidth + root.columnGap / 2
          y: 0
          width: 1
          height: body.height
          color: Util.alpha(root.foreground, 0.10)
        }

        // Preview column. Written inline on purpose: a separate QML component
        // here painted nothing inside the shell, and this keeps the bindings
        // free of that indirection.
        Item {
          id: previewPane
          z: 5
          visible: root.twoPane
          x: body.leftWidth + root.columnGap
          y: 0
          width: root.previewWidth
          height: body.height

          readonly property string mode: String(root.previewData.mode || "empty")
          readonly property string kind: String(root.previewData.kind || "other")
          readonly property string filePath: String(root.previewData.path || "")

          Rectangle {
            anchors.fill: parent
            radius: root.theme.rowRadius
            color: root.theme.previewBackground || "transparent"
            border.width: root.theme.previewBorder ? 1 : 0
            border.color: root.theme.previewBorder || "transparent"
          }

          function metaRows() {
            var rows = []
            var meta = root.previewData.meta || ({})
            if (root.previewData.size) rows.push({ label: strings.t("preview.size"), value: String(root.previewData.size) })
            if (meta.dimensions) rows.push({ label: strings.t("preview.dimensions"), value: String(meta.dimensions) })
            if (meta.duration) rows.push({ label: strings.t("preview.duration"), value: String(meta.duration) })
            if (meta.pages) rows.push({ label: strings.t("preview.pages"), value: String(meta.pages) })
            if (root.previewData.lines) rows.push({ label: strings.t("preview.lines"), value: String(root.previewData.lines) })
            if (previewPane.filePath.length > 0) {
              var slash = previewPane.filePath.lastIndexOf("/")
              rows.push({ label: strings.t("preview.folder"), value: slash > 0 ? previewPane.filePath.slice(0, slash) : previewPane.filePath })
            }
            return rows
          }

          Row {
            id: previewHeader
            x: 0
            y: 0
            width: previewPane.width
            spacing: Style.space(10)

            Text {
              id: previewGlyph
              textFormat: Text.PlainText
              text: root.fileGlyph(previewPane.kind)
              color: root.accent
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.title
              anchors.verticalCenter: parent.verticalCenter
            }

            Column {
              width: Math.max(0, previewPane.width - previewGlyph.width - Style.space(10))
              spacing: 1

              Text {
                textFormat: Text.PlainText
                text: String(root.previewData.title || "")
                color: root.foreground
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.body
                elide: Text.ElideMiddle
                width: parent.width
              }

              Text {
                textFormat: Text.PlainText
                text: String(root.previewData.subtitle || "")
                color: root.accent
                opacity: 0.7
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.caption
                elide: Text.ElideRight
                width: parent.width
              }
            }
          }

          Item {
            id: previewBody
            x: 0
            y: previewHeader.height + Style.space(8)
            width: previewPane.width
            height: Math.max(0, previewPane.height - y)

            Image {
              x: 0
              y: 0
              width: previewBody.width
              height: previewBody.height
              visible: previewPane.mode === "app" || (previewPane.mode === "file" && previewPane.kind === "image")
              source: previewPane.mode === "app"
                ? String(root.previewData.icon || "")
                : (previewPane.kind === "image" ? "file://" + previewPane.filePath : "")
              sourceSize.width: Math.round(width * 2)
              sourceSize.height: Math.round(height * 2)
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              cache: false
            }

            Text {
              x: 0
              y: previewBody.height - height
              width: previewBody.width - Style.space(10)
              visible: previewPane.mode === "file" && previewPane.kind === "image"
              textFormat: Text.PlainText
              text: {
                var bits = []
                if (root.previewData.size) bits.push(String(root.previewData.size))
                var meta = root.previewData.meta || ({})
                if (meta.dimensions) bits.push(String(meta.dimensions))
                return bits.join("  ·  ")
              }
              color: root.foreground
              opacity: 0.5
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }

            Flickable {
              id: codeView
              x: 0
              y: 0
              width: previewBody.width
              height: previewBody.height
              visible: previewPane.mode === "file"
                && (previewPane.kind === "code" || previewPane.kind === "text")
              clip: true
              contentWidth: previewBody.width
              contentHeight: previewText.height
              boundsBehavior: Flickable.StopAtBounds
              interactive: false

              readonly property string source: String(root.previewData.text || "")
              readonly property int lineCount: source.length === 0 ? 0 : source.split("\n").length
              readonly property real gutter: Style.space(26)

              Text {
                id: lineNumbers
                x: 0
                y: 0
                width: codeView.gutter
                textFormat: Text.PlainText
                text: {
                  var lines = []
                  for (var i = 1; i <= Math.min(codeView.lineCount, 400); i++) lines.push(i)
                  return lines.join("\n")
                }
                color: root.foreground
                opacity: 0.22
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.bodySmall
                lineHeight: 1.2
                horizontalAlignment: Text.AlignRight
              }

              Text {
                id: previewText
                x: codeView.gutter + Style.space(8)
                y: 0
                width: Math.max(previewBody.width - x, implicitWidth)
                textFormat: Text.RichText
                text: root.previewData.html ? String(root.previewData.html) : codeView.source
                color: root.foreground
                opacity: 0.9
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.bodySmall
                lineHeight: 1.2
                wrapMode: Text.NoWrap
              }
            }

            Rectangle {
              id: videoFrame
              x: 0
              y: 0
              width: previewBody.width
              height: previewBody.height - Style.space(42)
              radius: Style.space(10)
              color: Util.alpha("#000000", 0.25)
              border.width: 1
              border.color: Util.alpha(root.foreground, 0.12)
              clip: true
              visible: previewPane.mode === "file" && previewPane.kind === "video"

              Image {
                anchors.fill: parent
                anchors.margins: 1
                source: root.previewData.thumb ? String(root.previewData.thumb) : ""
                sourceSize.width: Math.round(width * 2)
                sourceSize.height: Math.round(height * 2)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
              }

              Text {
                x: parent.width - width - Style.space(8)
                y: Style.space(6)
                textFormat: Text.PlainText
                text: (root.previewData.meta && root.previewData.meta.duration)
                  ? String(root.previewData.meta.duration) : ""
                color: "#ffffff"
                opacity: 0.85
                font.family: Style.font.menuFamily
                font.pixelSize: Style.font.caption
              }
            }

            Text {
              x: 0
              y: (previewBody.height - Style.space(42)) / 2 - height / 2
              width: previewBody.width
              visible: previewPane.mode === "file" && previewPane.kind === "video"
                && !root.previewData.thumb
              textFormat: Text.PlainText
              text: "▶"
              color: root.accent
              opacity: 0.45
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.display
              horizontalAlignment: Text.AlignHCenter
            }

            Text {
              x: 0
              y: previewBody.height - height - Style.space(18)
              width: previewBody.width - Style.space(10)
              visible: previewPane.mode === "file"
                && (previewPane.kind === "video" || previewPane.kind === "audio")
              textFormat: Text.PlainText
              text: {
                var bits = []
                if (root.previewData.size) bits.push(String(root.previewData.size))
                var mediaMeta = root.previewData.meta || ({})
                if (mediaMeta.dimensions) bits.push(String(mediaMeta.dimensions))
                if (mediaMeta.duration) bits.push(String(mediaMeta.duration))
                return bits.join("  ·  ")
              }
              color: root.foreground
              opacity: 0.5
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }

            Text {
              x: 0
              y: previewBody.height - height
              width: previewBody.width - Style.space(10)
              visible: previewPane.mode === "file" && previewPane.kind === "audio"
              textFormat: Text.PlainText
              text: "♪  " + String(root.previewData.title || "")
              color: root.accent
              opacity: 0.8
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.body
              elide: Text.ElideRight
            }

            Text {
              x: 0
              y: previewBody.height - height
              width: previewBody.width - Style.space(10)
              visible: previewPane.mode === "file"
                && (previewPane.kind === "video" || previewPane.kind === "audio")
              textFormat: Text.PlainText
              text: strings.t("preview.mediaKeys")
              color: root.foreground
              opacity: 0.4
              font.family: Style.font.menuFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }

            Column {
              x: 0
              y: 0
              width: previewBody.width
              spacing: Style.space(5)
              visible: previewPane.mode === "file"
                && previewPane.kind !== "image"
                && previewPane.kind !== "code"
                && previewPane.kind !== "text"
                && previewPane.kind !== "video"
                && previewPane.kind !== "audio"

              Repeater {
                model: previewPane.metaRows()

                delegate: Row {
                  required property var modelData
                  width: previewBody.width
                  spacing: Style.space(8)

                  Text {
                    textFormat: Text.PlainText
                    text: String(modelData.label || "")
                    color: root.foreground
                    opacity: 0.4
                    font.family: Style.font.menuFamily
                    font.pixelSize: Style.font.caption
                    width: Style.space(78)
                  }

                  Text {
                    textFormat: Text.PlainText
                    text: String(modelData.value || "")
                    color: root.foreground
                    opacity: 0.8
                    font.family: Style.font.menuFamily
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideMiddle
                    width: previewBody.width - Style.space(86)
                  }
                }
              }
            }
          }
        }
      }
    }
  }
}
