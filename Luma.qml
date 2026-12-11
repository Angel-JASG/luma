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
import "core/CurrencyExpression.js" as CurrencyExpression
import "core/Files.js" as Files
import "core/Preview.js" as Preview
import "core/Highlight.js" as Highlight
import "core/Themes.js" as Themes
import "core/Config.js" as Config
import "core/OmarchyMenu.js" as OmarchyMenu
import "core/Units.js" as Units
import "core/Duration.js" as Duration
import "core/Timezones.js" as Timezones
import "core/Dmenu.js" as Dmenu
import "core/Agents.js" as Agents
import "core/Browsers.js" as Browsers
import "core/Jsonc.js" as Jsonc
import "core/Color.js" as Color
import "core/ThemeSpec.js" as ThemeSpec
import "core/Commands.js" as Commands
import "core/Presentation.js" as Presentation
import "core/Appearance.js" as Appearance
import "core/Settings.js" as Settings
import "core/Presets.js" as Presets

// Luma — minimalist universal command launcher.
// Phase 1: greeting as the field placeholder, one search field, liquid-glass
// card and application search. The window covers the card only, so the
// compositor's blur lands behind the glass and never over the whole desktop.
Item {
  id: root

  // Injected by omarchy-shell when this plugin is summoned.
  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  readonly property string homeName: (Quickshell.env("HOME") || "").split("/").pop()
  readonly property var i18n: strings
  readonly property var featureList: Config.FEATURES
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
  // Al abrir, el ratón suele estar quieto sobre una fila. Los delegates se
  // reciclan al escribir y vuelven a emitir containsMouse; sin este guard ese
  // hover fantasma cambia la selección justo antes de dar Enter.
  property bool mouseIgnoredUntilMoved: true
  property var rows: []
  property int currentHour: 8
  property bool blurEnabled: false
  property string omarchyLanguageCode: ""
  property real greetProgress: 0
  property var intent: ({ kind: "apps" })
  property string lastIntentKind: "apps"
  property var rates: ({})
  property string ratesKey: ""
  property string ratesDate: ""
  property string ratesSource: ""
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
  // Coincidencias del menú de Omarchy mezcladas en una búsqueda libre: se
  // conservan para que "configurar" no pierda la entrada exacta del menú.
  property var configRows: []
  readonly property string resultOrderFirst: Config.resultOrder(root.config.resultOrder)[0]
  property var extensionRows: []
  property int extensionGen: 0
  property string extensionQueryText: ""
  readonly property string extensionsHost: decodeURIComponent(
    String(Qt.resolvedUrl("scripts/extensions-host.js")).replace("file://", ""))
  readonly property string themesListScript: decodeURIComponent(
    String(Qt.resolvedUrl("scripts/themes-list.js")).replace("file://", ""))
  readonly property string pluginThemeRoot: root.themesListScript.replace(/\/scripts\/themes-list\.js$/, "")
  readonly property string themeIndexPath: root.pluginThemeRoot + "/themes/index.json"
  function ownValue(map, key) {
    return map && Object.prototype.hasOwnProperty.call(map, key) ? map[key] : undefined
  }
  // Temas JSONC disponibles: los curados del plugin y los del usuario. El
  // script resuelve ambos con el mismo validador; el de usuario gana por id.
  property var availableThemes: []
  property var themeErrors: []
  readonly property var availableThemeMap: {
    var map = {}
    for (var i = 0; i < root.availableThemes.length; i++) {
      var item = root.availableThemes[i]
      if (item && item.id) map[item.id] = item.theme
    }
    return map
  }
  readonly property var themeFilePaths: {
    var map = {}
    for (var i = 0; i < root.availableThemes.length; i++) {
      var item = root.availableThemes[i]
      if (item && item.id && item.file) map[item.id] = item.file
    }
    return map
  }
  property var activeThemeSpec: null
  property string activeThemeError: ""
  readonly property string requestedTheme: {
    var id = String(root.config.theme || root.themeId)
    // `terminal` se retiró del plugin: si no hay copia de usuario, migra a
    // `hacker` en lugar de caer a glass en silencio.
    if (id === "terminal"
      && !root.ownValue(root.availableThemeMap, "terminal")
      && !root.ownValue(root.themeFilePaths, "terminal")
      && !root.ownValue(root.config.themes, "terminal")) return "hacker"
    return id
  }
  readonly property bool validThemeId: /^[a-z0-9][a-z0-9._-]*$/.test(root.requestedTheme)
  readonly property string activeThemePath: !root.validThemeId || !root.homeOk ? ""
    : (root.ownValue(root.themeFilePaths, root.requestedTheme)
      || (root.pluginThemeRoot + "/themes/" + root.requestedTheme + "/theme.jsonc"))
  readonly property var theme: Themes.resolve(root.requestedTheme, root.config.themes,
    root.activeThemeSpec || root.ownValue(root.availableThemeMap, root.requestedTheme) || null)
  readonly property string themeBackgroundSource: {
    var background = root.theme.background
    if (!background || !background.image) return ""
    if (root.activeThemePath.length === 0) return ""
    var relative = String(background.image)
    if (relative.indexOf("assets/") !== 0 || relative.indexOf("..") !== -1) return ""
    var directory = root.activeThemePath.replace(/\/theme\.jsonc$/, "")
    return "file://" + encodeURI(directory + "/" + relative)
  }
  onThemeChanged: root.refreshPreviewColors()
  readonly property int typeHeading: root.theme.typography && root.theme.typography.size
    ? root.theme.typography.size : Style.font.heading
  readonly property int typeRow: root.theme.typography && root.theme.typography.rowSize
    ? root.theme.typography.rowSize : Style.font.body
  readonly property int typeCaption: root.theme.typography && root.theme.typography.rowSize
    ? Math.max(9, root.theme.typography.rowSize - 2) : Style.font.caption
  // `typography.family: "pixel"` usa la fuente incluida; el resto de familias
  // siguen la del shell para no cambiar los temas existentes.
  readonly property string menuFontFamily: root.theme.typography
    && String(root.theme.typography.family) === "pixel" && pixelFont.name.length > 0
    ? pixelFont.name : Style.font.menuFamily
  readonly property string textEffect: root.theme.typography && root.theme.typography.effect
    ? String(root.theme.typography.effect) : "none"
  readonly property color textEffectColor: root.theme.typography
    && Themes.text(root.theme.typography.effectColor).length > 0
    ? root.theme.typography.effectColor : "transparent"
  readonly property color rowMuted: Themes.text(root.theme.rowMuted).length > 0
    ? root.theme.rowMuted : Util.alpha(root.foreground, 0.4)
  readonly property color selectedMuted: Themes.text(root.theme.selectedMuted).length > 0
    ? root.theme.selectedMuted : Util.alpha(root.theme.selectedText || root.foreground, 0.4)
  readonly property real lineHeight: isFinite(root.theme.typography && root.theme.typography.lineHeight)
    ? Math.max(0.8, Math.min(2.5, Number(root.theme.typography.lineHeight))) : 1.2
  readonly property bool hasPreviewMuted: Themes.text(root.theme.previewMuted).length > 0
  readonly property color previewMuted: root.hasPreviewMuted
    ? root.theme.previewMuted : Util.alpha(root.foreground, 0.4)
  readonly property bool hasSettingsMuted: Themes.text(root.theme.settingsMuted).length > 0
  readonly property color settingsMuted: root.hasSettingsMuted
    ? root.theme.settingsMuted : Util.alpha(root.foreground, 0.5)
  readonly property color listMuted: Themes.text(root.theme.listMuted).length > 0
    ? root.theme.listMuted : Util.alpha(root.foreground, 0.45)
  // A missing width means one pixel; an explicit zero must stay zero.
  function borderWidth(value) {
    var n = Number(value)
    return isFinite(n) ? Math.max(0, Math.round(Style.space(n))) : 1
  }
  readonly property bool previewAllowed: root.config.preview !== "off"
  readonly property bool focusLine: root.config.focusLine !== false

  readonly property string userName: {
    var custom = String(root.config.displayName || "").trim()
    if (custom.length > 0) return Greeting.displayName(custom)
    return Greeting.displayName(Quickshell.env("USER"))
  }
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
  readonly property color fieldFill: Themes.text(root.theme.fieldBackground).length > 0
    ? root.theme.fieldBackground : Util.alpha(root.foreground, root.theme.fieldAlpha)
  readonly property color fieldBorder: Themes.text(root.theme.fieldBorder).length > 0
    ? root.theme.fieldBorder : Util.alpha(root.foreground, root.theme.fieldBorderAlpha)
  readonly property color fieldText: Themes.text(root.theme.fieldText).length > 0
    ? root.theme.fieldText : root.foreground
  readonly property color fieldMuted: Themes.text(root.theme.fieldMuted).length > 0
    ? root.theme.fieldMuted : root.foreground
  readonly property int fieldBorderWidth: root.theme.fieldBorderWidth !== undefined
    ? Math.max(0, Math.round(root.theme.fieldBorderWidth)) : 1
  readonly property int cornerRadius: Math.max(Style.space(root.theme.radius), Style.cornerRadius)
  readonly property int fieldRadius: root.theme.fieldRadius !== undefined
    ? Math.max(0, Style.space(root.theme.fieldRadius)) : Math.max(0, root.cornerRadius - Style.space(8))

  // -------------------------------------------------------------- metrics

  readonly property int padding: root.theme.spacing !== undefined
    ? Math.max(0, Math.round(root.theme.spacing)) : Style.space(8)
  readonly property int windowPad: root.theme.inset !== undefined
    ? Math.max(0, Math.round(root.theme.inset)) : Style.space(3)
  // `expand` ensancha la tarjeta solo cuando hay preview; `fixed` la mantiene
  // igual mientras la columna aparece dentro.
  readonly property bool previewExpanded: root.config.preview === "expand" && root.twoPane
  readonly property int cardWidth: root.previewExpanded
    ? Math.min(Style.space(1180), Math.round(root.screenWidth * 0.78))
    : Math.min(Style.space(980), Math.round(root.screenWidth * 0.64))
  readonly property int listWidth: root.twoPane
    ? Math.max(0, root.cardWidth - root.padding * 2 - root.previewWidth - root.columnGap)
    : root.cardWidth - root.padding * 2
  // The card hangs from a fixed line: growing results must not drag the field
  // up and down the screen while you type.
  readonly property int cardTop: Math.round(root.screenHeight * 0.22)
  readonly property int rowHeight: Style.space(44)
  readonly property int fieldHeight: root.theme.fieldHeight !== undefined
    ? Math.max(0, Math.round(Style.space(root.theme.fieldHeight))) : Style.space(54)
  readonly property int maxRows: Math.max(7,
    Math.min(12, Math.floor(root.screenHeight * 0.52 / root.rowHeight)))
  readonly property int listGap: Style.space(6)
  readonly property bool rowJoined: String(root.theme.rowJoin || "separate") === "joined"
  readonly property int rowGap: root.theme.rowGap !== undefined
    ? Math.max(0, Math.round(Style.space(root.theme.rowGap))) : Math.round(Style.space(2))
  // Optional inner surface for the results. Zero means the rows sit directly
  // on the card, as before; a theme that defines `parts.list` gets a rounded
  // panel with its own border and padding.
  readonly property string listSurface: String(root.theme.listBackground || "").length > 0
    ? root.theme.listBackground
    : (root.rowJoined ? String(root.theme.rowBackground || "") : "")
  readonly property bool hasListSurface: root.listSurface.length > 0
    || String(root.theme.listBorder || "").length > 0
  readonly property int listEdge: String(root.theme.listBorder || "").length > 0
    ? root.borderWidth(root.theme.listBorderWidth) : 0
  readonly property int listPad: {
    if (!root.hasListSurface) return 0
    var pad = root.theme.listPadding !== undefined ? Math.round(Style.space(root.theme.listPadding)) : 0
    // The frame border is painted inside its rect: rows need at least that gap.
    return Math.max(0, Math.max(pad, root.listEdge))
  }
  readonly property int listRadius: root.theme.listRadius !== undefined
    ? Math.max(0, Style.space(root.theme.listRadius))
    : Math.max(0, Math.round(Style.space(root.theme.rowRadius || 0)))
  readonly property bool currencyPane: root.previewAllowed && root.hasQuery
    && root.intent.kind === "currency" && root.intent.terms && root.intent.terms.length > 1
  readonly property bool twoPane: root.previewAllowed && root.hasQuery
    && ((root.intent.kind === "apps" && root.previewData.mode === "file") || root.currencyPane)
  readonly property bool widePreview: root.previewData.kind === "code" || root.previewData.kind === "text"
  readonly property int previewWidth: {
    var desired = Style.space(root.widePreview ? 470 : 320)
    var room = root.cardWidth - root.padding * 2 - root.columnGap - Style.space(240)
    return Math.max(Style.space(220), Math.min(desired, room))
  }
  readonly property int previewPad: root.theme.previewPadding !== undefined
    ? Math.max(0, Math.round(Style.space(root.theme.previewPadding))) : Style.space(12)
  readonly property int columnGap: Style.space(12)
  readonly property int actionHeight: root.listIntent ? 0
    : Math.max(root.rowHeight, root.typeRow + root.typeCaption + Style.space(22))
  readonly property int previewHeight: root.twoPane
    ? (root.currencyPane
      ? Math.max(Style.space(236), Style.space(90 + root.intent.terms.length * 22))
      : Style.space(236))
    : 0
  readonly property bool listIntent: root.intent.kind === "apps"
    || root.intent.kind === "system" || root.intent.kind === "settings"
    || root.intent.kind === "menu"
  readonly property bool rowsVisible: root.hasQuery
  readonly property int listHeight: (!root.listIntent || !root.rowsVisible) ? 0
    : (root.rows.length > 0
      ? Math.min(root.rows.length, root.maxRows) * root.rowHeight - root.rowGap
      : root.rowHeight)
  readonly property int listBlock: root.listHeight > 0
    ? root.listHeight + root.listPad * 2 : 0
  readonly property int contentHeight: {
    var rows = root.listBlock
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

  readonly property var conversion: {
    if (root.intent.kind !== "currency" || !root.intent.terms) return { ok: false, error: "loading" }
    var terms = root.intent.terms
    var needsRate = false
    for (var i = 0; i < terms.length; i++) {
      if (String(terms[i].code) !== String(root.intent.to)) needsRate = true
    }
    if (needsRate && Object.keys(root.rates).length === 0)
      return { ok: false, error: "loading" }
    return CurrencyExpression.convert(terms, root.rates, root.intent.to)
  }
  readonly property real converted: root.conversion.ok ? root.conversion.total : NaN
  readonly property string convertedText: root.conversion.ok
    ? Currency.formatAmount(root.conversion.total) + " " + root.intent.to : ""
  readonly property string currencyErrorText: {
    if (root.ratesError.length > 0) return root.ratesError
    if (!root.conversion.ok && root.conversion.error === "rate")
      return strings.t("intent.rateUnavailable").replace("%1", String(root.conversion.code || ""))
    return strings.t("intent.offline")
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
  // error queda en activeThemeError para que Ajustes o el log lo muestren.
  function loadThemeSpec(raw) {
    if (root.activeThemePath.length === 0) {
      root.activeThemeSpec = null
      root.activeThemeError = ""
      return
    }
    var content = String(raw === undefined || raw === null ? "" : raw)
    if (content.length > 65536) {
      root.activeThemeSpec = null
      root.activeThemeError = "tema demasiado grande"
      console.warn("Luma", root.activeThemeError)
      return
    }
    var parsed = Jsonc.parse(content)
    if (!parsed.ok) {
      root.activeThemeSpec = null
      root.activeThemeError = "tema inválido: " + parsed.error
      console.warn("Luma", root.activeThemeError)
      return
    }
    if (String(parsed.value.id) !== root.requestedTheme) {
      root.activeThemeSpec = null
      root.activeThemeError = "el id del archivo no coincide con " + root.requestedTheme
      console.warn("Luma", root.activeThemeError)
      return
    }
    var resolved = ThemeSpec.resolve(parsed.value, Themes.THEMES, Color)
    if (!resolved.ok) {
      root.activeThemeSpec = null
      root.activeThemeError = "tema inválido: " + resolved.error
      console.warn("Luma", root.activeThemeError)
      return
    }
    root.activeThemeSpec = resolved.theme
    root.activeThemeError = ""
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
    root.refreshThemes()
  }

  function playFx(name) {
    if (panel) panel.playFx(name)
  }

  function refreshThemes() {
    if (themesProbe.running) return
    themesProbe.command = ["timeout", "5s", "node", root.themesListScript]
    themesProbe.running = true
  }

  // Fallback sin Node: themes/index.json trae los curados ya resueltos. El
  // sondeo de Node sigue ganando cuando existe porque añade los temas de
  // usuario; aquí solo se conservan esos y se reemplazan los del plugin.
  function loadThemeIndex(raw) {
    var parsed = null
    try { parsed = JSON.parse(String(raw || "")) } catch (error) { return }
    if (!parsed || parsed.version !== 1 || !Array.isArray(parsed.themes)) return

    var next = []
    var seen = {}
    for (var i = 0; i < root.availableThemes.length; i++) {
      var item = root.availableThemes[i]
      if (!item || item.source !== "user" || !item.id) continue
      next.push(item)
      seen[item.id] = true
    }
    for (var j = 0; j < parsed.themes.length; j++) {
      var entry = parsed.themes[j]
      var id = entry && entry.id ? String(entry.id) : ""
      if (!/^[a-z0-9][a-z0-9._-]*$/.test(id) || !entry.theme || seen[id]) continue
      next.push({
        id: id,
        name: String(entry.name || id),
        theme: entry.theme,
        source: "plugin",
        file: ""
      })
      seen[id] = true
    }
    root.availableThemes = next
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
    root.mouseIgnoredUntilMoved = true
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
    panel.clearInput()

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
      panel.focusInput()
      panel.replayGlass()
      root.playFx("open")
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
    root.playFx("close")
    closeTimer.interval = Math.max(0, root.cardMs)
    closeTimer.restart()
  }

  function finishClose() {
    revealTimer.stop()
    root.cancelFileSearch()
    root.revealBurst = false
    panel.stopGlass()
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
    panel.clearInput()

    // Release what the preview was holding: 220 lines of highlighted text, the
    // decoded thumbnail and the image source. keepLoaded keeps the tree, not
    // its contents.
    root.rows = []
    root.appRows = []
    root.fileRows = []
    root.configRows = []
    root.previewPath = ""
    root.previewData = ({ mode: "empty" })
    root.selectedIndex = 0
    root.mouseIgnoredUntilMoved = true
  }

  // ---------------------------------------------------------------- search

  function setQuery(next) {
    var value = String(next === undefined || next === null ? "" : next)
    if (value === root.query) return
    root.query = value
    panel.setInputText(value)
    root.selectedIndex = 0
    root.playFx("type")
    root.refreshRows()
  }

  // El CLI comprueba que Luma está cargado antes de enviarle un payload dmenu.
  // Sin esta respuesta, el shim cae al binario original de Omarchy.
  function ping() { return "ok" }

  // --------------------------------------------------------------- dmenu


  function beginDmenu(payload) {
    var request = Dmenu.request(payload, [root.menuDirPrefix, "/tmp/luma-menu-"], strings)
    // Un request necesita las dos rutas y el mismo token. Si no, no se abre un
    // menú que no podría cerrarse ni devolver nada.
    if (!request) {
      root.dmenuActive = false
      return false
    }

    root.dmenuActive = true
    root.dmenuMode = request.mode
    root.dmenuPrompt = request.prompt
    root.dmenuOptions = request.options
    root.dmenuMultiple = request.multiple
    root.dmenuSelectionPath = request.selectionPath
    root.dmenuDonePath = request.donePath
    root.dmenuOnChange = request.onChange
    root.dmenuSelected = request.selected
    root.dmenuSaved = request.saved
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
    return Agents.resolve(agent, root.defaultAgent)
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

  function classify(text, appRows) {
    var trimmed = String(text).trim()

    // Explicit intents win over the menu: "color" is the colour picker, not a
    // menu row that happens to be called Color.
    var next = Router.classify(text, Calc, {
      quicklinks: root.config.quicklinks || ({}),
      // Duraciones y unidades comparten la intención "units"; el convertidor
      // de tiempo se prueba primero para no robar "5 km to miles".
      units: { parse: function(text) { return Units.parse(text) || Duration.parse(text) } },
      time: Timezones,
      currency: CurrencyExpression
    })
    if (next.kind !== "apps" && Config.enabled(root.config, Router.featureKey(next.kind)))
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
          icon: "", glyph: "󰏘", hasChildren: false, target: "", provider: "" })
      }
      if (rows.length > 0) return { kind: "menu", query: text, rows: rows }
    }

    if (/^(menu|menú|m)$/i.test(trimmed))
      return { kind: "menu", query: text, rows: root.menuRows(["root"]) }

    if (Config.enabled(root.config, "system")) {
      var menuHits = OmarchyMenu.search(root.menuDefinition, root.menuTranslations,
        trimmed, root.language === "en" ? "en" : "es", ["apps"])
      if (menuHits.length > 0) {
        // Antes se descartaban todas las coincidencias del menú si había apps,
        // así "configurar" mostraba "Configuración de impresión" y no la entrada
        // exacta "Configurar". Ahora se conservan y rebuildRows pone primero la
        // coincidencia exacta; el resto sigue el orden configurado por grupos.
        return { kind: "apps", query: text, menuRows: menuHits }
      }
    }

    return { kind: "apps", query: text }
  }

  function refreshRows() {
    if (root.dmenuActive) {
      root.refreshDmenu()
      return
    }
    if (root.menuNavigating && root.intent.kind === "menu") return

    var appRows = root.libraryReady ? root.queryApps(root.query) : []
    var next = root.classify(root.query, appRows)
    root.intent = next
    if (next.kind !== root.lastIntentKind) {
      root.lastIntentKind = next.kind
      if (next.kind !== "apps" && next.kind !== "menu" && next.kind !== "system" && next.kind !== "settings")
        root.playFx("resolve")
    }
    root.previewIconSource = root.providerIconSource()
    if (next.kind === "ai") root.probeAgent(next.agent)

    root.fileRows = []
    root.commandRows = []
    root.configRows = []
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
    root.appRows = appRows
    root.configRows = next.menuRows || []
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
    var exact = []
    var buckets = {
      apps: root.commandRows.slice().concat(root.appRows),
      config: [],
      files: root.fileRows.slice()
    }
    // Una coincidencia exacta del menú manda antes que cualquier grupo: así
    // "configurar" abre Configurar aunque también haya apps parecidas. Las
    // filas con acción (apagar, reiniciar) no se adelantan: siguen visibles
    // en su grupo, pero el Enter no puede caer sobre ellas por sorpresa.
    for (var i = 0; i < root.configRows.length; i++) {
      var row = root.configRows[i]
      if (row.score === 100 && !row.action) exact.push(row)
      else buckets.config.push(row)
    }
    if (root.extensionRows.length > 0) buckets.apps = buckets.apps.concat(root.extensionRows)
    var rows = exact.concat(Config.arrangeGroups(buckets, root.config.resultOrder))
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
    root.playFx("select")
    root.updatePreview()
  }

  // Sólo el hover pasa por aquí: las flechas siguen usando selectIndex, así
  // que el teclado nunca queda bloqueado por el guard del ratón.
  function hoverIndex(index) {
    if (root.mouseIgnoredUntilMoved) return
    root.selectIndex(index)
  }

  function noteMouseMoved() {
    root.mouseIgnoredUntilMoved = false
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
        // Omarchy's menu actions are shell snippets from its own definition
        // (never user input). This Hyprland uses Lua dispatch, so calling
        // `hyprctl dispatch exec` no longer works; run them the same way
        // Omarchy's own menu does.
        Quickshell.execDetached(["bash", "-lc", String(row.action)])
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
    root.playFx("copy")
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
    return Presentation.kindLabel(kind, path, strings, Preview.languageFor)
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
    } else if (kind === "video" || kind === "audio") {
      mediaProbe.target = row.path
      mediaProbe.command = ["timeout", "10s", "ffprobe", "-v", "error", "-protocol_whitelist", "file",
        "-show_entries", "stream=width,height:format=duration",
        "-of", "default=noprint_wrappers=1", row.path]
      mediaProbe.running = true
      if (kind === "video") root.buildThumb(row.path)
    }
  }

  // One frame, cached per file. The launcher shows a still and hands playback to
  // the user's own player (Enter), so it never grows a second keymap for
  // seeking and volume.
  function hashText(text) {
    var hash = 5381
    var source = String(text)
    for (var i = 0; i < source.length; i++)
      hash = ((hash << 5) + hash + source.charCodeAt(i)) | 0
    return (hash >>> 0).toString(16)
  }

  function buildThumb(path) {
    if (root.cacheDir.length === 0) return
    var stamp = root.hashText(path) + "-" + path.length
    var out = root.cacheDir + "/thumbs/" + stamp + ".jpg"
    thumbCheckProbe.target = path
    thumbCheckProbe.output = out
    thumbCheckProbe.command = ["test", "-f", out]
    thumbCheckProbe.running = true
  }

  function startThumb(path, out) {
    thumbProbe.target = path
    thumbProbe.output = out
    thumbProbe.command = ["timeout", "10s", "ffmpeg", "-y", "-loglevel", "error",
      "-protocol_whitelist", "file", "-ss", "1", "-i", path,
      "-frames:v", "1", "-vf", "scale=640:-1", out]
    thumbProbe.running = true
  }

  function codePalette() {
    return {
      keyword: root.accent.toString(),
      string: root.mix(root.accent, root.foreground, 0.55).toString(),
      number: root.mix(root.accent, Commons.Color.urgent, 0.55).toString(),
      comment: Util.alpha(root.foreground, 0.38).toString()
    }
  }

  // The syntax colours are baked into the rich text when the file is read.
  // A theme switch changes the pane background live, so the spans have to be
  // rebuilt or the code keeps the previous theme's palette.
  function refreshPreviewColors() {
    var data = root.previewData
    if (!data || String(data.mode || "") !== "file") return
    var kind = String(data.kind || "")
    if (kind !== "code" && kind !== "text") return
    var text = String(data.text || "")
    if (text.length === 0) return
    var clipped = Preview.clipText(text, Highlight.MAX_LINES)
    root.patchPreview({
      html: Highlight.toRichText(
        Highlight.highlight(clipped.text, Preview.extensionOf(root.previewPath)).lines,
        root.codePalette())
    })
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
    return Settings.settingValue(spec, root.config, strings, Config.enabled)
  }

  function themeCardIds() {
    // The gallery shows the two shell themes plus the curated set and the
    // user's own files; the other built-ins stay available as `extends` bases.
    var all = Themes.ids()
    var ids = []
    for (var b = 0; b < all.length; b++) {
      if (all[b] === "glass" || all[b] === "omarchy") ids.push(all[b])
    }
    for (var i = 0; i < root.availableThemes.length; i++) ids.push(root.availableThemes[i].id)
    return Settings.themeCardIds(ids, root.presetIds)
  }

  function appearanceCards() {
    return Appearance.cards(root.themeCardIds(), root.config, {
      resolve: Themes.resolve,
      isOwnCanvas: Themes.isOwnCanvas,
      text: Themes.text,
      mix: root.mix,
      tint: root.tintOf,
      background: Commons.Color.background,
      foreground: Commons.Color.foreground,
      accent: Commons.Color.accent
    }, root.availableThemeMap)
  }

  function applyTheme(id) {
    // Un press-and-hold puede borrar el preset y soltar con un click sobre el
    // id ya inexistente; no se guarda un tema que no resuelve.
    if (!Themes.THEMES[id] && !(root.config.themes && root.config.themes[id])
      && !(root.availableThemeMap && root.availableThemeMap[id])) return
    root.config = Presets.apply(root.config, id, Config.merge)
    root.saveConfig()
  }

  function isFeatureEnabled(config, feature) {
    return Config.enabled(config, feature)
  }

  function toggleFeature(feature) {
    root.config = Settings.toggleFeature(root.config, feature, Config.merge, Config.enabled)
    root.saveConfig()
  }

  function setSetting(key, value) {
    var config = Config.merge(JSON.stringify(root.config))
    config[key] = value
    root.config = config
    root.saveConfig()
  }

  function setPreview(value) {
    root.setSetting("preview", value)
  }

  function setFocusLine(value) {
    root.setSetting("focusLine", value)
  }

  function setAnimations(value) {
    root.setSetting("animations", value)
  }

  function setDisplayName(value) {
    root.setSetting("displayName", String(value || "").trim().slice(0, 40))
  }

  function setBrowser(value) {
    root.setSetting("browser", value)
  }

  function setAgent(value) {
    root.setSetting("agent", value)
  }

  // Choose which group leads; the other two keep their relative order.
  function setResultOrderFirst(group) {
    var first = String(group || "")
    if (Config.RESULT_GROUPS.indexOf(first) === -1) return
    var rest = []
    for (var i = 0; i < Config.RESULT_GROUPS.length; i++) {
      if (Config.RESULT_GROUPS[i] !== first) rest.push(Config.RESULT_GROUPS[i])
    }
    root.setSetting("resultOrder", [first].concat(rest))
  }

  function duplicateTheme() {
    var current = String(root.config.theme || "").toLowerCase()
    var base = Themes.THEMES[current] ? current : "glass"
    root.config = Presets.duplicate(root.config, base, Themes.snapshot(root.theme), Config.merge)
    root.saveConfig()
  }

  function deleteTheme(id) {
    var next = Presets.remove(root.config, id, Config.merge)
    if (next === null) return
    root.config = next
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
    return Presentation.settingsGlyph(key)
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
    root.refreshThemes()
    root.closing = false
    // The settings window is a window of its own: the launcher must not stay
    // behind it. The host keeps the plugin alive either way.
    root.launcherHidden = true
    panel.stopGlass()
    root.closing = false
    root.revealBurst = false
    root.settingsOpen = true
    root.launcherHidden = true
    root.query = ""
    panel.clearInput()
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
    root.playFx("execute")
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
      if (!root.agentAvailable(it.agent)) {
        root.playFx("error")
        return
      }
      var agentCommand = root.agentArgv(it.agent, it.prompt)
      if (agentCommand.length === 0) return
      root.finishClose()
      root.runLater(agentCommand)
      return
    }

    if (it.kind === "calc" && it.text) {
      root.playFx("copy")
      Quickshell.execDetached(["wl-copy", String(it.text)])
      root.finishClose()
      return
    }

    if (it.kind === "currency" && root.conversion.ok) {
      root.playFx("copy")
      Quickshell.execDetached(["wl-copy", root.convertedText])
      root.finishClose()
      return
    }
    if (it.kind === "currency") {
      root.playFx("error")
      return
    }

    if (it.kind === "units") {
      root.playFx("copy")
      Quickshell.execDetached(["wl-copy", Units.format(it.value) + " " + it.to])
      root.finishClose()
      return
    }

    if (it.kind === "time" && root.timeNow.length > 0) {
      root.playFx("copy")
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
    return Browsers.privateCommand(url, root.browserName, root.privateBrowsers)
  }

  property string timeNow: ""
  property string previewIconSource: ""

  function lookupTime(zone) {
    root.timeNow = ""
    timeProbe.target = zone
    timeProbe.command = ["env", "TZ=" + zone, "date", "+%H:%M"]
    timeProbe.running = true
  }

  function rateCodes() {
    if (root.intent.kind !== "currency" || !root.intent.terms) return []
    return CurrencyExpression.codes(root.intent.terms, root.intent.to)
  }

  function ensureRates() {
    var it = root.intent
    if (it.kind !== "currency" || !it.terms || !it.to) return
    var codes = CurrencyExpression.codes(it.terms, it.to)
    var provider = Currency.providerFor(codes)
    var key = provider + ":" + it.to + ":" + codes.join(",")
    if (root.ratesKey === key) return
    root.rates = ({})
    root.ratesDate = ""
    root.ratesSource = ""
    root.ratesError = ""
    root.ratesLoading = false
    root.ratesKey = key
  }

  function ingestCache(raw) {
    if (root.intent.kind !== "currency" || root.ratesKey.length === 0) return
    var it = root.intent
    var codes = CurrencyExpression.codes(it.terms, it.to)
    var cache = Currency.unwrap(raw)
    var parsed = Currency.parseAny(cache.payload)
    var valid = parsed.ok && parsed.base === it.to && Currency.hasRates(parsed, codes)

    if (valid) {
      root.rates = parsed.rates
      root.ratesDate = parsed.date
      root.ratesSource = parsed.source === "open.er-api"
        ? Currency.sourceName("erapi") : Currency.sourceName("frankfurter")
    }

    if (!valid || !Currency.isFresh(cache.savedAt, Date.now())) root.fetchRates()
  }

  function fetchRates() {
    if (root.ratesLoading || root.intent.kind !== "currency" || !root.intent.terms) return
    var it = root.intent
    var codes = CurrencyExpression.codes(it.terms, it.to)
    var provider = Currency.providerFor(codes)
    root.ratesLoading = true
    fetchProc.key = root.ratesKey
    fetchProc.provider = provider
    fetchProc.fallback = false
    fetchProc.url = Currency.urlFor(provider, it.to, codes)
    fetchProc.running = true
  }

  function formatAmount(value) {
    return Currency.formatAmount(value)
  }

  function previewGlyph() {
    return Presentation.intentGlyph(root.intent.kind)
  }

  function fileGlyph(kind) {
    return Presentation.fileGlyph(kind)
  }

  function previewContext() {
    return {
      strings: strings,
      formatAmount: Currency.formatAmount,
      formatUnits: Units.format,
      ratesDate: root.ratesDate,
      ratesSource: root.ratesSource,
      timeNow: root.timeNow,
      converted: root.converted,
      conversion: root.conversion,
      ratesError: root.ratesError,
      browserName: root.browserName,
      privateCommand: root.privateCommand,
      agentAvailable: root.agentAvailable,
      homeName: root.homeName
    }
  }

  function previewTitle() {
    return Presentation.previewTitle(root.intent, root.previewContext())
  }

  function previewSubtitle() {
    return Presentation.previewSubtitle(root.intent, root.previewContext())
  }

  function previewValue() {
    return Presentation.previewValue(root.intent, root.previewContext())
  }

  function agentAvailable(agent) {
    return Agents.available(agent, root.defaultAgent, root.agentInstalled)
  }

  function agentIconSource(agent) {
    var binary = root.agentBinary(agent)
    var name = Agents.icon(binary)
    if (name.length > 0) return Qt.resolvedUrl("assets/agents/" + name)
    return binary.length > 0 ? Quickshell.iconPath(binary, true) : ""
  }

  function providerIconSource() {
    var it = root.intent
    if (it.kind === "web") {
      if (it.provider === "brave") return Quickshell.iconPath("brave-desktop", true)
      if (it.provider === "google") return Quickshell.iconPath("google-chrome", true)
      if (it.provider === "bing") return Quickshell.iconPath("msedge", true)
      return ""
    }
    if (it.kind === "ai") return root.agentIconSource(it.agent)
    return ""
  }


  function previewValueIcon() {
    return Presentation.valueIcon(root.intent.kind)
  }

  function previewState() {
    return Presentation.previewState(root.intent, root.previewContext())
  }

  function emptyLabel() {
    return Presentation.emptyLabel(root.libraryReady, strings)
  }

  // ------------------------------------------------------------------ data

  Timer {
    id: closeTimer
    interval: Style.duration(130)
    onTriggered: root.finishClose()
  }

  // El saludo cambia si el launcher sigue abierto al pasar de hora.
  Timer {
    interval: 60000
    repeat: true
    running: root.opened
    onTriggered: root.currentHour = new Date().getHours()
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
    path: root.ratesKey.length > 0
      ? root.cacheDir + "/rates-" + root.hashText(root.ratesKey) + ".json" : ""
    printErrors: false
    onLoaded: root.ingestCache(text())
    onLoadFailed: if (root.ratesKey.length > 0) root.fetchRates()
  }

  Process {
    id: fetchProc
    property string url: ""
    property string key: ""
    property string provider: "frankfurter"
    property bool fallback: false
    command: url.length > 0
      ? ["curl", "-q", "-fsS", "--max-time", "6", "--max-filesize", "65536", url] : []
    running: false
    stdout: StdioCollector { id: fetchOut; waitForEnd: true }

    onExited: function(code) {
      if (fetchProc.key !== root.ratesKey) {
        root.ratesLoading = false
        return
      }
      var it = root.intent
      if (it.kind !== "currency" || !it.terms) {
        root.ratesLoading = false
        return
      }

      var codes = CurrencyExpression.codes(it.terms, it.to)
      var payload = fetchOut.text
      var parsed = Currency.parseAny(payload)
      var valid = parsed.ok && parsed.base === it.to && Currency.hasRates(parsed, codes)

      // Frankfurter no conoce ARS ni buena parte de Latinoamérica: si falta una
      // moneda se reintenta una vez con open.er-api, y la UI muestra la fuente.
      if (!valid && fetchProc.provider === "frankfurter" && !fetchProc.fallback) {
        fetchProc.fallback = true
        fetchProc.provider = "erapi"
        fetchProc.url = Currency.urlFor("erapi", it.to, codes)
        fetchProc.running = true
        return
      }

      root.ratesLoading = false
      if (!valid) {
        if (root.ratesDate.length === 0) root.ratesError = strings.t("intent.offline")
        return
      }
      root.rates = parsed.rates
      root.ratesDate = parsed.date
      root.ratesSource = parsed.source === "open.er-api"
        ? Currency.sourceName("erapi") : Currency.sourceName("frankfurter")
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
      var parts = size.toLowerCase().split("x")
      var meta = { dimensions: size.replace("x", " × ") }
      if (parts.length === 2) {
        var width = Number(parts[0])
        var height = Number(parts[1])
        if (isFinite(width) && isFinite(height)) {
          meta.width = width
          meta.height = height
        }
      }
      root.patchPreview({ meta: meta })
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
    id: thumbCheckProbe
    property string target: ""
    property string output: ""
    onExited: function(code) {
      if (thumbCheckProbe.target !== root.previewPath) return
      if (code === 0) {
        root.patchPreview({ thumb: "file://" + thumbCheckProbe.output + "?v=" + Date.now() })
        return
      }
      root.startThumb(thumbCheckProbe.target, thumbCheckProbe.output)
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
    id: themeIndexFile
    path: root.themeIndexPath
    printErrors: false
    watchChanges: true
    onLoaded: root.loadThemeIndex(text())
    onFileChanged: root.loadThemeIndex(text())
  }

  FileView {
    id: themeSpecFile
    path: root.activeThemePath
    printErrors: false
    watchChanges: true
    onPathChanged: {
      root.activeThemeSpec = null
      root.activeThemeError = ""
    }
    onLoaded: root.loadThemeSpec(text())
    onFileChanged: root.loadThemeSpec(text())
    onLoadFailed: {
      root.activeThemeSpec = null
      root.activeThemeError = ""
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
    onTriggered: panel.focusInput()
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
    id: themesProbe
    command: []
    running: false
    stdout: StdioCollector { id: themesOut; waitForEnd: true }
    onExited: function(code) {
      if (code !== 0) return
      var parsed = null
      try { parsed = JSON.parse(String(themesOut.text || "")) } catch (error) { return }
      root.availableThemes = parsed && Array.isArray(parsed.themes) ? parsed.themes : []
      root.themeErrors = parsed && Array.isArray(parsed.errors) ? parsed.errors : []
      if (root.themeErrors.length > 0)
        console.warn("Luma temas", JSON.stringify(root.themeErrors))

      // Persist the terminal -> hacker migration once, but never override a
      // user's own theme or a custom preset with that id.
      var hasTerminal = false
      for (var ti = 0; ti < root.availableThemes.length; ti++) {
        if (root.availableThemes[ti] && root.availableThemes[ti].id === "terminal") hasTerminal = true
      }
      if (root.config.theme === "terminal" && !hasTerminal
        && !root.ownValue(root.config.themes, "terminal"))
        root.setSetting("theme", "hacker")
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

  FontLoader {
    id: pixelFont
    source: Qt.resolvedUrl("assets/fonts/Silkscreen-Regular.ttf")
  }

  // ---------------------------------------------------------------- settings
  // A separate window, not a list inside the launcher: it has its own sidebar,
  // live theme gallery and room to grow.
  SettingsWindow {
    id: settingsWindow
    app: root
  }

  LauncherWindow {
    id: panel
    app: root
  }
}
