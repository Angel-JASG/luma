import QtQuick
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

  readonly property color foreground: Commons.Color.foreground
  readonly property color accent: Commons.Color.accent
  readonly property color surfaceBase: root.mix(Commons.Color.background,
    Commons.Color.foreground, 0.14)
  readonly property color surfaceColor: Util.alpha(root.surfaceBase,
    root.blurEnabled ? 0.34 : 0.94)
  readonly property color fieldFill: Util.alpha(root.foreground, 0.10)
  readonly property color fieldBorder: Util.alpha(root.foreground, 0.20)
  readonly property color glowColor: Util.alpha(root.accent, 0.6)
  readonly property int cornerRadius: Math.max(Style.space(18), Style.cornerRadius)
  readonly property int fieldRadius: Math.max(0, root.cornerRadius - Style.space(8))

  // -------------------------------------------------------------- metrics

  readonly property int padding: Style.space(8)
  readonly property int windowPad: Style.space(6)
  readonly property int cardWidth: Math.min(Style.space(620), Math.round(root.screenWidth * 0.46))
  readonly property int rowHeight: Style.space(44)
  readonly property int fieldHeight: Style.space(54)
  readonly property int maxRows: 7
  readonly property int listGap: Style.space(6)
  readonly property int listHeight: !root.hasQuery ? 0
    : (root.rows.length > 0 ? Math.min(root.rows.length, root.maxRows) * root.rowHeight : root.rowHeight)
  readonly property int cardHeight: root.padding * 2 + root.fieldHeight
    + (root.listHeight > 0 ? root.listGap + root.listHeight : 0)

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

  readonly property string greetingText: {
    var name = root.userName
    if (name.length === 0) return strings.t("search.placeholder")
    return Greeting.greetingText(
      strings.t("greeting." + Greeting.greetingKey(root.currentHour)), name)
  }

  // ------------------------------------------------------------- lifecycle

  function mix(base, tint, amount) {
    var t = Math.max(0, Math.min(1, Number(amount) || 0))
    return Qt.rgba(base.r + (tint.r - base.r) * t,
      base.g + (tint.g - base.g) * t,
      base.b + (tint.b - base.b) * t,
      1)
  }

  function open(payloadJson) {
    var payload = ({})
    try { payload = JSON.parse(payloadJson || "{}") } catch (e) { payload = ({}) }

    closeTimer.stop()
    root.closing = false
    root.opened = true
    root.greeted = false
    root.currentHour = new Date().getHours()
    root.selectedIndex = 0
    root.query = ""
    if (input.text.length > 0) input.text = ""
    root.refreshRows()

    if (typeof payload.query === "string") root.setQuery(payload.query)

    if (root.libraryReady && typeof root.appLibrary.refreshIcons === "function")
      root.appLibrary.refreshIcons()

    root.greetProgress = 0
    greetTimer.restart()
    Qt.callLater(function() {
      if (input) input.forceActiveFocus()
      glass.replay()
      border.replay()
    })
  }

  function close() {
    if (!root.opened || root.closing) return
    root.closing = true
    closeTimer.restart()
  }

  function finishClose() {
    root.opened = false
    root.closing = false
    root.query = ""
    if (input.text.length > 0) input.text = ""
    root.rows = []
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

  function refreshRows() {
    if (!root.libraryReady) { root.rows = []; return }
    var raw = root.appLibrary.sortedEntries(root.query) || []
    var lib = root.appLibrary
    root.rows = Apps.toRows(raw,
      function(entry) { return lib.entryName(entry) },
      function(entry) { return lib.entrySubtext(entry) },
      function(icon) { return lib.iconSource(icon) })
  }

  function selectIndex(index) {
    var next = Apps.clampIndex(index, root.rows.length)
    if (next !== root.selectedIndex) root.selectedIndex = next
  }

  function moveSelection(delta) {
    if (root.rows.length === 0) return
    root.selectIndex(root.selectedIndex + delta)
  }

  function activate(index) {
    var row = root.rows[index]
    if (!row || !root.libraryReady) return
    var lib = root.appLibrary
    if (typeof lib.launch === "function") lib.launch(row.id, row.name)
    root.finishClose()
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
    interval: Style.duration(80)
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
    duration: Style.duration(240 + Math.min(28, root.greetingText.length) * root.greetStep)
    easing.type: Easing.Linear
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

  PanelWindow {
    id: panel

    // Card-sized surface: Hyprland blurs what is behind this window and nothing
    // else, so the desktop keeps its own focus.
    implicitWidth: Math.round(root.cardWidth + root.windowPad * 2)
    implicitHeight: Math.round(root.cardHeight + root.windowPad * 2)
    screen: root.targetScreen
    visible: root.opened && !!root.targetScreen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; left: true }
    margins {
      top: Math.max(0, Math.round((root.screenHeight - panel.implicitHeight) / 2))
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
      anchors.centerIn: parent
      opacity: (panel.revealed && !root.closing) ? 1 : 0
      scale: (panel.revealed && !root.closing) ? 1 : 0.97
      transformOrigin: Item.Center

      Behavior on height {
        NumberAnimation { duration: Style.duration(150); easing.type: Easing.OutCubic }
      }
      Behavior on opacity {
        NumberAnimation {
          duration: Style.duration(root.closing ? 120 : 180)
          easing.type: Easing.OutCubic
        }
      }
      Behavior on scale {
        NumberAnimation {
          duration: Style.duration(180)
          easing.type: Easing.Bezier
          easing.bezierCurve: Style.easeOut
        }
      }

      GlassSurface {
        id: glass
        anchors.fill: parent
        radius: root.cornerRadius
        tint: root.surfaceColor
        highlight: root.foreground
        accent: root.accent
        sheen: root.opened && !root.closing
      }

      AnimatedBorder {
        id: border
        anchors.fill: parent
        cardRadius: root.cornerRadius
        color: root.glowColor
        highlight: root.foreground
        animate: root.opened && !root.closing
      }

      Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.padding

        Rectangle {
          id: field
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: root.fieldHeight
          radius: root.fieldRadius
          color: root.fieldFill
          border.width: 1
          border.color: root.fieldBorder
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
          font.pixelSize: Style.font.heading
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
              if (root.hasQuery) root.setQuery("")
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
              root.activate(root.selectedIndex)
              event.accepted = true
            }
          }
        }

        ResultList {
          id: list
          anchors.top: field.bottom
          anchors.topMargin: root.listGap
          anchors.left: parent.left
          anchors.right: parent.right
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
          Behavior on opacity {
            NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
          }
          onActivated: function(index) { root.activate(index) }
          onHovered: function(index) { root.selectIndex(index) }
        }
      }
    }
  }
}
