import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Ui

// Launcher window shell. All state and callbacks come through `app`; the card,
// preview and result list live in their own components.
PanelWindow {
  id: panel
  required property var app

  // The input field lives inside this window; the root drives it through these
  // five members instead of reaching into the TextField.
  function setInputText(value) {
    if (!input) return
    if (input.text !== value) input.text = value
  }
  function clearInput() {
    if (!input) return
    if (input.text.length > 0) input.text = ""
  }
  function focusInput() {
    if (input) input.forceActiveFocus()
  }
  function replayGlass() {
    if (glass) glass.replay()
  }
  function stopGlass() {
    if (glass) glass.stop()
  }
  function playFx(name) {
    if (fx) fx.play(name)
  }

  // Card-sized surface: Hyprland blurs what is behind this window and nothing
  // else, so the desktop keeps its own focus. Slide animations need air on both
  // sides or the card is clipped by its own surface.
  readonly property int slidePad: (String(app.theme.entranceStyle || "").indexOf("slide-") === 0
    || String(app.theme.exitStyle || "").indexOf("slide-") === 0) ? Style.space(40) : 0
  // Extra transparent margin so the blurred gradient halo fades out before the
  // layer-shell surface ends instead of being cut by it. A theme without a
  // gradient border must not reserve it: otherwise the desktop behind shows as
  // a stray line in the empty strip above the card.
  readonly property bool hasGradientHalo: !!(app.theme.borderGradientColors
    && app.theme.borderGradientColors.length >= 2)
  readonly property int glowPad: hasGradientHalo ? Style.space(40) : 0
  implicitWidth: Math.round(app.cardWidth + (app.windowPad + glowPad) * 2 + slidePad * 2)
  implicitHeight: Math.round(app.cardHeight + (app.windowPad + glowPad) * 2)
  screen: app.targetScreen
  visible: app.opened && !app.launcherHidden && !!app.targetScreen
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  anchors { top: true; left: true }
  margins {
    top: Math.max(0, app.cardTop - app.windowPad - glowPad)
    left: Math.max(0, Math.round((app.screenWidth - panel.implicitWidth) / 2))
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
    width: app.cardWidth
    height: app.cardHeight
    radius: app.cornerRadius
    color: "transparent"
    borderSpec: Border.none()
    enabled: !app.closing
    readonly property real centeredX: Math.round((parent.width - width) / 2)
    readonly property bool shown: panel.revealed && !app.closing
    readonly property bool framed: app.motionStyle === "rise" || app.motionStyle === "fall"
    readonly property bool sliding: app.motionStyle === "slide-left" || app.motionStyle === "slide-right"
    readonly property bool popping: app.motionStyle === "pop"
    y: app.windowPad + glowPad + (shown || !framed ? 0 : Style.space(10))
    x: centeredX + (shown || !sliding ? 0 : (app.motionStyle === "slide-left" ? -Style.space(36) : Style.space(36)))
    opacity: shown ? 1 : 0
    scale: shown ? 1 : (popping ? 0.86 : (app.motionStyle === "scale" || app.motionStyle === "shrink" ? 0.96 : 1))
    transformOrigin: Item.Center

    // Always enabled: disabling a Behavior in flight snaps the property. The
    // values themselves do not move unless the style uses them.
    Behavior on opacity {
      NumberAnimation { duration: app.cardMs; easing.type: Easing.OutCubic }
    }
    Behavior on scale {
      NumberAnimation { duration: app.cardMs; easing.type: card.popping ? Easing.OutBack : Easing.OutCubic }
    }
    Behavior on x {
      NumberAnimation { duration: app.cardMs; easing.type: Easing.OutCubic }
    }
    Behavior on y {
      NumberAnimation { duration: app.cardMs; easing.type: Easing.OutCubic }
    }

    // Movimiento real sobre cualquier parte de la tarjeta, no sólo sobre un
    // delegate: liberar el guard aquí evita perder el primer hover al entrar
    // desde el campo o desde un hueco entre filas.
    HoverHandler {
      id: mouseTracker
      onPositionChanged: app.noteMouseMoved()
    }

    GlassSurface {
      id: glass
      anchors.fill: parent
      radius: app.cornerRadius
      tint: app.surfaceColor
      background: app.theme.background || null
      backgroundSource: app.themeBackgroundSource
      backgroundAnimations: app.config.animations !== false
      highlight: app.foreground
      accent: app.accent
      borderColor: app.theme.panelBorder || app.foreground
      rimColor: (typeof app.theme.rimTint === "string" && app.theme.rimTint.length > 0) ? app.theme.rimTint : app.accent
      stripe: (typeof app.theme.stripeTint === "string" && app.theme.stripeTint.length > 0) ? app.theme.stripeTint : "transparent"
      rimVisible: app.theme.glow || app.theme.sheen
        || (typeof app.theme.rimTint === "string" && app.theme.rimTint.length > 0)
      volumeAlpha: app.theme.volumeAlpha
    sweepGain: app.theme.sweepGain !== undefined ? app.theme.sweepGain : 0.07
    rimAlpha: app.theme.rimAlpha !== undefined ? app.theme.rimAlpha : 0.10
      borderAlpha: app.theme.borderAlpha
      borderStyle: String(app.theme.borderStyle || "hairline")
      specularAlpha: app.theme.specularAlpha
      bevelAlpha: app.theme.innerBevelAlpha
      glow: app.theme.glow && app.opened && !app.closing
      glowMs: app.theme.glowMs
      borderKeyframes: app.theme.borderKeyframes || []
      borderLoop: app.theme.borderLoop || "none"
      borderWidth: Math.max(1, Style.space(app.theme.borderWidth))
      borderInset: app.theme.borderInset || 0
      borderGradientColors: app.theme.borderGradientColors || []
      borderGradientSpeed: app.theme.borderGradientSpeed || 0
      borderGradientGlow: app.theme.borderGradientGlow || 0
      gradientRunning: app.opened && !app.launcherHidden && !app.closing
      sheen: app.theme.sheen && app.opened && !app.closing && !app.hasQuery
    }

    ActionFx {
      id: fx
      anchors.fill: parent
      radius: app.cornerRadius
      effects: app.theme.actions || ({})
      accent: app.accent
      enabled: app.config.animations !== false && !Style.reduceMotion
      onPulseRequested: function(intensity, duration, color) {
        glass.triggerAction(intensity, duration, color)
      }
    }

    Item {
      id: body
      anchors.fill: parent
      anchors.margins: app.padding
      transform: Translate { x: fx.shakeOffset }

      readonly property int leftWidth: app.listWidth

      Rectangle {
        id: field
        anchors.top: parent.top
        anchors.left: parent.left
        width: body.leftWidth
        height: app.fieldHeight
        radius: app.fieldRadius
        color: app.fieldFill
        border.width: app.fieldBorderWidth
        border.color: app.fieldBorder
      }

      // Writing line: on a dark card the input's own edge disappears, so a
      // thin accent rule under the text says where the caret is. It can be
      // turned off in Ajustes.
      Rectangle {
        id: focusRule
        visible: app.focusLine
        anchors.bottom: field.bottom
        anchors.bottomMargin: Style.space(7)
        anchors.horizontalCenter: field.horizontalCenter
        width: Math.max(0, field.width - Style.space(30))
        height: Math.max(1, Style.space(1))
        radius: height / 2
        color: app.accent
        opacity: input.activeFocus ? 0.55 : 0.18
        Behavior on opacity { NumberAnimation { duration: app.motion(140) } }
      }

      FilterInput {
        id: input
        anchors.fill: field
        leftPadding: Style.space(15)
        rightPadding: Style.space(15)
        color: app.fieldText
        selectionColor: Util.alpha(app.accent, 0.35)
        selectedTextColor: app.fieldText
        font.family: app.menuFontFamily
        font.pixelSize: app.typeHeading
        verticalAlignment: TextInput.AlignVCenter
        keyHandler: keyHandler
        onTextEdited: app.setQuery(text)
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
        text: app.greetingText
        fontFamily: app.menuFontFamily
        pixelSize: input.font.pixelSize
        color: app.fieldMuted
        progress: app.greetProgress
        step: app.greetStep
        opacity: (app.greeted && !app.hasQuery && panel.revealed) ? 0.88 : 0
        visible: opacity > 0.01

        Behavior on opacity {
          NumberAnimation { duration: Style.duration(app.hasQuery ? 110 : 180); easing.type: Easing.OutCubic }
        }
      }

      // FilterInput forwards every key it does not type here, so Escape,
      // arrows and Enter stay out of the text.
      Item {
        id: keyHandler
        anchors.fill: parent

        Keys.onPressed: function(event) {
          if (event.key === Qt.Key_Escape) {
            if (app.dmenuActive) {
              app.dmenuFinish(null)
              event.accepted = true
              return
            }
            if (app.menuStack.length > 1) {
              app.menuStack = app.menuStack.slice(0, app.menuStack.length - 1)
              if (app.menuStack.length <= 1) {
                app.menuStack = []
                app.menuNavigating = false
                app.rows = []
                app.intent = { kind: "apps", query: "" }
              } else {
                app.rows = app.menuRows(app.menuStack)
              }
              app.selectedIndex = 0
            } else if (app.settingsOpen && !app.hasQuery) app.closeSettings()
            else if (app.hasQuery) app.setQuery("")
            else app.close()
            event.accepted = true
          } else if (event.key === Qt.Key_Up) {
            app.moveSelection(-1)
            event.accepted = true
          } else if (event.key === Qt.Key_Down) {
            app.moveSelection(1)
            event.accepted = true
          } else if (event.key === Qt.Key_PageUp) {
            app.moveSelection(-5)
            event.accepted = true
          } else if (event.key === Qt.Key_PageDown) {
            app.moveSelection(5)
            event.accepted = true
          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (app.dmenuActive) app.execute()
            else if (event.modifiers & Qt.ShiftModifier) app.copySelectedPath()
            else app.execute()
            event.accepted = true
          }
        }
      }

      ActionPreview {
        id: preview
        anchors.top: field.bottom
        anchors.topMargin: app.listGap
        anchors.left: parent.left
        width: body.leftWidth
        height: app.actionHeight
        visible: height > 0
        selected: !app.listIntent
        fontFamily: app.menuFontFamily
        glyph: app.previewGlyph()
        iconSource: app.previewIconSource
        valueIcon: app.previewValueIcon()
        title: app.previewTitle()
        subtitle: app.previewSubtitle()
        value: app.previewValue()
        state: app.previewState()
        foreground: app.foreground
        accent: app.accent
        rowHeight: app.rowHeight
        selectedText: app.theme.selectedText || (String(app.theme.rowText) === "accent" ? app.accent : app.foreground)
        selectedBackground: app.theme.selectedBackground || "transparent"
        selectedBorder: app.theme.selectedBorder || "transparent"
        bodySize: app.typeRow
        captionSize: app.typeCaption
        textEffect: app.textEffect
        textEffectColor: app.textEffectColor
        mutedColor: app.selectedMuted
        rowAlpha: app.theme.rowAlpha
        rowBorderAlpha: app.theme.rowBorderAlpha
        rowRadius: app.theme.rowRadius
        selectedBorderWidth: app.borderWidth(app.theme.selectedBorderWidth)
      }

      // Optional inner surface: a theme can give the results their own rounded
      // panel, border and padding. With no `parts.list` it stays invisible and
      // the rows sit on the card exactly as before.
      Rectangle {
        id: listFrame
        anchors.top: app.actionHeight > 0 ? preview.bottom : field.bottom
        anchors.topMargin: app.listGap
        anchors.left: parent.left
        width: body.leftWidth
        height: app.listBlock
        visible: app.listHeight > 0 && app.hasListSurface
        // The surface settles its corners when the list appears; the card
        // itself already handles the fade/rise.
        property bool settled: false
        Component.onCompleted: settled = visible
        onVisibleChanged: {
          settled = false
          if (visible) Qt.callLater(function() { listFrame.settled = true })
        }
        radius: Math.max(0, app.listRadius - (settled ? 0 : Style.space(5)))
        color: app.listSurface.length > 0 ? app.listSurface : "transparent"
        border.width: String(app.theme.listBorder || "").length > 0
          ? app.borderWidth(app.theme.listBorderWidth) : 0
        border.color: app.theme.listBorder || "transparent"
        Behavior on radius {
          NumberAnimation {
            duration: app.motion(app.theme.exitMs !== undefined ? app.theme.exitMs : 180)
            easing.type: Easing.OutCubic
          }
        }
      }

      ResultList {
        id: list
        anchors.top: listFrame.top
        anchors.topMargin: app.listPad
        anchors.left: parent.left
        anchors.leftMargin: app.listPad
        width: Math.max(0, body.leftWidth - app.listPad * 2)
        height: app.listHeight
        visible: height > 0
        opacity: app.hasQuery ? 1 : 0
        fontFamily: app.menuFontFamily
        rows: app.rows
        selectedIndex: app.selectedIndex
        rowHeight: app.rowHeight
        maxRows: app.maxRows
        emptyText: app.emptyLabel()
        foreground: app.foreground
        accent: app.accent
        selectedText: app.theme.selectedText || (String(app.theme.rowText) === "accent" ? app.accent : app.foreground)
        rowBackground: app.theme.rowBackground || "transparent"
        rowBorder: app.theme.rowBorder || "transparent"
        selectedBackground: app.theme.selectedBackground || "transparent"
        selectedBorder: app.theme.selectedBorder || "transparent"
        bodySize: app.typeRow
        captionSize: app.typeCaption
        textEffect: app.textEffect
        textEffectColor: app.textEffectColor
        mutedColor: app.rowMuted
        selectedMutedColor: app.selectedMuted
        emptyColor: app.listMuted
        selectionMs: app.motion(app.theme.selectionMs)
        rowAlpha: app.theme.rowAlpha
        rowRadius: app.theme.rowRadius
        rowBorderAlpha: app.theme.rowBorderAlpha
        rowBorderWidth: app.borderWidth(app.theme.rowBorderWidth)
        selectedBorderWidth: app.borderWidth(app.theme.selectedBorderWidth)
        joined: app.rowJoined
        rowGap: app.rowGap
        surfaceRadius: app.listRadius
        revealBurst: app.revealBurst
        staggerMs: app.motion(app.theme.rowStaggerMs)
        animations: app.config.animations !== false
        Behavior on opacity {
          NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
        }
        onActivated: function(index) { app.activate(index) }
        onHovered: function(index) { app.hoverIndex(index) }
        onMouseMoved: app.noteMouseMoved()
      }

      Rectangle {
        id: divider
        visible: app.twoPane
        x: body.leftWidth + app.columnGap / 2
        y: 0
        width: 1
        height: body.height
        color: Util.alpha(app.foreground, 0.10)
      }

      // Preview column. Written inline on purpose: a separate QML component
      // here painted nothing inside the shell, and this keeps the bindings
      // free of that indirection.
      Item {
        id: previewPane
        z: 5
        visible: app.twoPane
        x: body.leftWidth + app.columnGap
        y: 0
        width: app.previewWidth
        height: body.height

        readonly property string mode: String(app.previewData.mode || "empty")
        readonly property string kind: String(app.previewData.kind || "other")
        readonly property string filePath: String(app.previewData.path || "")
        readonly property bool animatedImage: /\.(gif|webp)$/i.test(filePath)
          && (Number(app.previewData.meta && app.previewData.meta.width) || 0) > 0
          && (Number(app.previewData.meta && app.previewData.meta.height) || 0) > 0
          && (Number(app.previewData.meta.width) * Number(app.previewData.meta.height)) <= 4096 * 4096

        Rectangle {
          anchors.fill: parent
          radius: app.theme.rowRadius
          color: app.theme.previewBackground || "transparent"
          border.width: String(app.theme.previewBorder || "").length > 0
            ? app.borderWidth(app.theme.previewBorderWidth) : 0
          border.color: app.theme.previewBorder || "transparent"
        }

        function metaRows() {
          var rows = []
          var meta = app.previewData.meta || ({})
          if (app.previewData.size) rows.push({ label: app.i18n.t("preview.size"), value: String(app.previewData.size) })
          if (meta.dimensions) rows.push({ label: app.i18n.t("preview.dimensions"), value: String(meta.dimensions) })
          if (meta.duration) rows.push({ label: app.i18n.t("preview.duration"), value: String(meta.duration) })
          if (meta.pages) rows.push({ label: app.i18n.t("preview.pages"), value: String(meta.pages) })
          if (app.previewData.lines) rows.push({ label: app.i18n.t("preview.lines"), value: String(app.previewData.lines) })
          if (previewPane.filePath.length > 0) {
            var slash = previewPane.filePath.lastIndexOf("/")
            rows.push({ label: app.i18n.t("preview.folder"), value: slash > 0 ? previewPane.filePath.slice(0, slash) : previewPane.filePath })
          }
          return rows
        }

        CurrencyBreakdown {
          anchors.fill: parent
          visible: app.currencyPane
          conversion: app.conversion
          intent: app.intent
          source: app.ratesSource
          date: app.ratesDate
          errorText: app.currencyErrorText
          loading: !app.conversion.ok && app.conversion.error === "loading"
          foreground: app.foreground
          muted: app.hasPreviewMuted ? app.previewMuted : app.rowMuted
          accent: app.accent
          fontFamily: app.menuFontFamily
          bodySize: app.typeRow
          captionSize: app.typeCaption
          pad: app.previewPad
          formatAmount: app.formatAmount
        }

        Row {
          id: previewHeader
          x: app.previewPad
          y: app.previewPad
          width: Math.max(0, previewPane.width - app.previewPad * 2)
          spacing: Style.space(10)
          visible: !app.currencyPane

          Text {
            id: previewGlyph
            textFormat: Text.PlainText
            text: app.fileGlyph(previewPane.kind)
            color: app.accent
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.title
            anchors.verticalCenter: parent.verticalCenter
          }

          Column {
            width: Math.max(0, previewHeader.width - previewGlyph.width - Style.space(10))
            spacing: 1

            Text {
              textFormat: Text.PlainText
              text: String(app.previewData.title || "")
              color: app.foreground
              font.family: app.menuFontFamily
              font.pixelSize: Style.font.body
              elide: Text.ElideMiddle
              width: parent.width
            }

            Text {
              textFormat: Text.PlainText
              text: String(app.previewData.subtitle || "")
              color: app.hasPreviewMuted ? app.previewMuted : app.accent
              opacity: app.hasPreviewMuted ? 1 : 0.7
              font.family: app.menuFontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
              width: parent.width
            }
          }
        }

        Item {
          id: previewBody
          x: app.previewPad
          y: previewHeader.y + previewHeader.height + Style.space(8)
          width: Math.max(0, previewPane.width - app.previewPad * 2)
          height: Math.max(0, previewPane.height - y - app.previewPad)
          clip: true
          visible: !app.currencyPane

          Rectangle {
            id: imageFrame
            x: 0
            y: 0
            width: previewBody.width
            height: Math.max(0, previewBody.height
              - (imageFooter.visible ? imageFooter.height + Style.space(6) : 0))
            radius: app.theme.rowRadius
            color: app.theme.previewBackground || "transparent"
            clip: true
            visible: previewPane.mode === "app"
              || (previewPane.mode === "file" && previewPane.kind === "image")

            Image {
              anchors.fill: parent
              visible: !previewPane.animatedImage
              source: previewPane.mode === "app"
                ? String(app.previewData.icon || "")
                : (previewPane.kind === "image" ? "file://" + previewPane.filePath : "")
              sourceSize.width: Math.round(width * 2)
              sourceSize.height: Math.round(height * 2)
              fillMode: Image.PreserveAspectFit
              asynchronous: true
              cache: false
            }

            AnimatedImage {
              anchors.fill: parent
              visible: previewPane.animatedImage
              source: previewPane.animatedImage ? "file://" + previewPane.filePath : ""
              sourceSize.width: Math.round(width * 2)
              sourceSize.height: Math.round(height * 2)
              fillMode: Image.PreserveAspectFit
              playing: app.config.animations !== false
              cache: false
            }
          }

          Text {
            id: imageFooter
            x: 0
            y: previewBody.height - height
            width: previewBody.width
            visible: previewPane.mode === "file" && previewPane.kind === "image"
            textFormat: Text.PlainText
            text: {
              var bits = []
              if (app.previewData.size) bits.push(String(app.previewData.size))
              var meta = app.previewData.meta || ({})
              if (meta.dimensions) bits.push(String(meta.dimensions))
              return bits.join("  ·  ")
            }
            color: app.foreground
            opacity: 0.65
            font.family: app.menuFontFamily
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

            readonly property string source: String(app.previewData.text || "")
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
              color: app.foreground
              opacity: 0.22
              font.family: app.menuFontFamily
              font.pixelSize: Style.font.bodySmall
              lineHeight: app.lineHeight
              horizontalAlignment: Text.AlignRight
            }

            Text {
              id: previewText
              x: codeView.gutter + Style.space(8)
              y: 0
              width: Math.max(0, previewBody.width - x - Style.space(8))
              textFormat: Text.RichText
              text: app.previewData.html ? String(app.previewData.html) : codeView.source
              color: app.foreground
              opacity: 0.9
              font.family: app.menuFontFamily
              font.pixelSize: Style.font.bodySmall
              lineHeight: app.lineHeight
              wrapMode: Text.NoWrap
              elide: Text.ElideRight
            }
          }

          Rectangle {
            id: videoFrame
            x: 0
            y: 0
            width: previewBody.width
            height: Math.max(0, previewBody.height - mediaInfo.height - Style.space(8))
            radius: app.theme.rowRadius
            color: Util.alpha("#000000", 0.25)
            border.width: 1
            border.color: Util.alpha(app.foreground, 0.12)
            clip: true
            visible: previewPane.mode === "file" && previewPane.kind === "video"

            Image {
              anchors.fill: parent
              anchors.margins: 1
              source: app.previewData.thumb ? String(app.previewData.thumb) : ""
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
              text: (app.previewData.meta && app.previewData.meta.duration)
                ? String(app.previewData.meta.duration) : ""
              color: "#ffffff"
              opacity: 0.85
              font.family: app.menuFontFamily
              font.pixelSize: Style.font.caption
            }
          }

          Text {
            x: 0
            y: videoFrame.height / 2 - height / 2
            width: videoFrame.width
            visible: previewPane.mode === "file" && previewPane.kind === "video"
              && !app.previewData.thumb
            textFormat: Text.PlainText
            text: "▶"
            color: app.accent
            opacity: 0.45
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.display
            horizontalAlignment: Text.AlignHCenter
          }

          Text {
            x: 0
            y: 0
            width: previewBody.width
            height: Math.max(0, previewBody.height - mediaInfo.height - Style.space(8))
            visible: previewPane.mode === "file" && previewPane.kind === "audio"
            textFormat: Text.PlainText
            text: "♪"
            color: app.accent
            opacity: 0.22
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.display
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
          }

          // Size, title and keys shared one y before, so long audio metadata
          // stacked on top of itself. They are one column now.
          Column {
            id: mediaInfo
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            spacing: Style.space(4)
            visible: previewPane.mode === "file"
              && (previewPane.kind === "video" || previewPane.kind === "audio")

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: {
                var bits = []
                if (app.previewData.size) bits.push(String(app.previewData.size))
                var mediaMeta = app.previewData.meta || ({})
                if (mediaMeta.dimensions) bits.push(String(mediaMeta.dimensions))
                if (mediaMeta.duration) bits.push(String(mediaMeta.duration))
                return bits.join("  ·  ")
              }
              color: app.foreground
              opacity: 0.5
              font.family: app.menuFontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              visible: previewPane.kind === "audio"
              textFormat: Text.PlainText
              text: "♪  " + String(app.previewData.title || "")
              color: app.accent
              opacity: 0.8
              font.family: app.menuFontFamily
              font.pixelSize: Style.font.body
              elide: Text.ElideRight
            }

            Text {
              width: parent.width
              textFormat: Text.PlainText
              text: app.i18n.t("preview.mediaKeys")
              color: app.previewMuted
              opacity: 1
              font.family: app.menuFontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
            }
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
                  color: app.previewMuted
                  opacity: 1
                  font.family: app.menuFontFamily
                  font.pixelSize: Style.font.caption
                  width: Style.space(78)
                }

                Text {
                  textFormat: Text.PlainText
                  text: String(modelData.value || "")
                  color: app.foreground
                  opacity: 0.8
                  font.family: app.menuFontFamily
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
