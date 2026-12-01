import QtQuick
import Quickshell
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
// Phase 1: greeting as the field placeholder, one search field, animated
// border, application search.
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
  // A card a step apart from the theme background reads as a surface on a dark
  // desktop, where the background itself is already the wallpaper's darkness.
  readonly property color surfaceBase: root.mix(Commons.Color.background,
    Commons.Color.foreground, 0.05)
  // Glass: a light veil over the blurred desktop instead of a flat dark panel.
  // Without blur the card goes opaque so text never sits on moving content.
  readonly property color surfaceColor: root.blurEnabled
    ? Util.alpha(root.mix(Commons.Color.background, Commons.Color.foreground, 0.14), 0.36)
    : Util.alpha(root.surfaceBase, 0.94)
  readonly property color scrimColor: Util.alpha(Commons.Color.background, 0.30)
  readonly property color hairline: Util.alpha(root.foreground, 0.28)
  readonly property color fieldFill: Util.alpha(root.foreground, 0.12)
  readonly property color fieldBorder: Util.alpha(root.foreground, 0.20)
  readonly property color glowColor: Util.alpha(root.accent, 0.55)
  readonly property var borderSpec: Border.flat(root.hairline, Style.space(2))
  readonly property int cornerRadius: Style.cornerRadius

  // -------------------------------------------------------------- metrics

  readonly property int padding: Style.space(10)
  readonly property int cardWidth: Math.min(Style.space(640), Math.round(panel.width * 0.46))
  readonly property int rowHeight: Style.space(44)
  readonly property int fieldHeight: Style.space(54)
  readonly property int maxRows: 7
  readonly property int listGap: Style.space(6)
  readonly property int listHeight: !root.hasQuery ? 0
    : (root.rows.length > 0 ? Math.min(root.rows.length, root.maxRows) * root.rowHeight : root.rowHeight)
  readonly property int cardHeight: root.padding * 2 + root.fieldHeight
    + (root.listHeight > 0 ? root.listGap + root.listHeight : 0)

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

    if (payload.query !== undefined && payload.query !== null)
      root.setQuery(String(payload.query))

    if (root.libraryReady && typeof root.appLibrary.refreshIcons === "function")
      root.appLibrary.refreshIcons()

    root.greetProgress = 0
    glass.replay()
    border.replay()
    greetTimer.restart()
    Qt.callLater(function() { if (input) input.forceActiveFocus() })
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
    interval: Style.duration(90)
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
    onLoaded: root.blurEnabled = text().trim() === "on"
    onLoadFailed: root.blurEnabled = false
  }

  FileView {
    id: omarchyLanguageFile
    path: Quickshell.env("OMARCHY_LANGUAGE_FILE")
      || ((Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config"))
        + "/omarchy/language")
    printErrors: false
    onLoaded: root.omarchyLanguageCode = text().trim()
    onLoadFailed: root.omarchyLanguageCode = ""
  }

  // ------------------------------------------------------------------- ui

  OverlayWindow {
    id: panel
    shown: root.opened
    WlrLayershell.namespace: "luma"

    Rectangle {
      anchors.fill: parent
      color: root.scrimColor
      opacity: (root.opened && !root.closing) ? 1 : 0
      Behavior on opacity {
        NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic }
      }
    }

    MouseArea {
      anchors.fill: parent
      onClicked: root.close()
    }

    BorderSurface {
      id: card
      width: root.cardWidth
      height: root.cardHeight
      radius: root.cornerRadius
      color: "transparent"
      borderSpec: root.borderSpec
      anchors.centerIn: parent
      opacity: (panel.contentRevealed && !root.closing) ? 1 : 0
      scale: (panel.contentRevealed && !root.closing) ? 1 : 0.97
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
        sheen: !root.closing
      }

      AnimatedBorder {
        id: border
        anchors.fill: parent
        cardRadius: root.cornerRadius
        color: root.glowColor
        highlight: root.foreground
        animate: !root.closing
        Behavior on color {
          ColorAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic }
        }
      }

      Item {
        id: body
        anchors.fill: parent
        anchors.margins: root.padding

        // The field is its own surface so the glass reads inside the box, not
        // only around the card.
        Rectangle {
          id: field
          anchors.top: parent.top
          anchors.left: parent.left
          anchors.right: parent.right
          height: root.fieldHeight
          radius: root.cornerRadius
          color: root.fieldFill
          border.width: Math.max(1, Style.space(1))
          border.color: root.fieldBorder
        }

        FilterInput {
          id: input
          anchors.fill: field
          leftPadding: Style.space(14)
          rightPadding: Style.space(14)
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
          opacity: (root.greeted && !root.hasQuery && panel.contentRevealed) ? 0.88 : 0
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
