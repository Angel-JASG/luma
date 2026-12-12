import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons

// Settings window shell. All state and callbacks come through `app`; content
// lives in the Settings* components so this file only owns window, keyboard
// and animation concerns.
PanelWindow {
  id: settingsWindow
  required property var app

  visible: app.settingsOpen && !!app.targetScreen
  screen: app.targetScreen
  implicitWidth: Math.min(Style.space(1000), Math.round(app.screenWidth * 0.72))
  implicitHeight: Math.min(Style.space(820), Math.round(app.screenHeight * 0.86))
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  anchors { top: true; left: true }
  margins {
    top: Math.max(0, Math.round((app.screenHeight - settingsWindow.implicitHeight) / 2))
    left: Math.max(0, Math.round((app.screenWidth - settingsWindow.implicitWidth) / 2))
  }
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
  WlrLayershell.namespace: "luma-settings"

  // A window that appears, not one that is switched on: fade and a breath of
  // scale, on the window's own content item so nothing has to be wrapped.
  function playIn() {
    if (!contentItem || !app.settingsOpen) return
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
    duration: app.motion(170)
    easing.type: Easing.OutCubic
  }
  PropertyAnimation {
    id: enterScale
    target: settingsWindow.contentItem
    property: "scale"
    to: 1
    duration: app.motion(220)
    easing.type: Easing.OutCubic
  }
  PropertyAnimation {
    id: leaveFade
    target: settingsWindow.contentItem
    property: "opacity"
    to: 0
    duration: app.motion(120)
    easing.type: Easing.InCubic
  }
  PropertyAnimation {
    id: leaveScale
    target: settingsWindow.contentItem
    property: "scale"
    to: 0.985
    duration: app.motion(120)
    easing.type: Easing.InCubic
  }

  Item {
    id: frame
    anchors.fill: parent
    anchors.margins: Style.space(34)

    GlassSurface {
      anchors.fill: parent
      radius: app.cornerRadius
      // A settings window has to be readable: the palette tint stays, but at
      // 98.5% it never lets the desktop through and under the text.
      tint: app.theme.settingsBackground
        ? Util.alpha(app.theme.settingsBackground, 0.985)
        : Util.alpha(app.theme.surfaceAlpha > 0.9 ? app.surfaceColor
          : app.mix(app.canvas, app.foreground, 0.18), 0.985)
      highlight: app.foreground
      accent: app.accent
      borderColor: app.theme.settingsBorder || app.theme.panelBorder || app.foreground
      rimColor: (typeof app.theme.rimTint === "string" && app.theme.rimTint.length > 0) ? app.theme.rimTint : app.accent
      stripe: (typeof app.theme.stripeTint === "string" && app.theme.stripeTint.length > 0) ? app.theme.stripeTint : "transparent"
      rimVisible: app.theme.glow || app.theme.sheen || (typeof app.theme.rimTint === "string" && app.theme.rimTint.length > 0)
      volumeAlpha: app.theme.volumeAlpha
      sweepGain: app.theme.sweepGain !== undefined ? app.theme.sweepGain : 0.07
      rimAlpha: app.theme.rimAlpha !== undefined ? app.theme.rimAlpha : 0.10
      borderAlpha: app.theme.borderAlpha
      borderStyle: String(app.theme.borderStyle || "hairline")
      specularAlpha: app.theme.specularAlpha
      bevelAlpha: app.theme.innerBevelAlpha
      borderWidth: String(app.theme.settingsBorder || "").length > 0
        ? Math.max(1, app.borderWidth(app.theme.settingsBorderWidth))
        : Math.max(1, Style.space(app.theme.borderWidth))
      borderInset: app.theme.borderInset || 0
      borderGradientColors: app.theme.borderGradientColors || []
      borderGradientSpeed: app.theme.borderGradientSpeed || 0
      borderGradientGlow: app.theme.borderGradientGlow || 0
      gradientRunning: app.settingsOpen && !settingsWindow.leaving
      glow: app.theme.glow && app.settingsOpen
      glowMs: app.theme.glowMs
      borderKeyframes: app.theme.borderKeyframes || []
      borderLoop: app.theme.borderLoop || "none"
      sheen: app.theme.sheen && app.settingsOpen
    }

    Text {
      x: Style.space(28)
      y: Style.space(22)
      textFormat: Text.PlainText
      text: app.i18n.t("settings.title")
      color: app.foreground
      font.family: app.menuFontFamily
      font.pixelSize: app.typeHeading
    }

    Rectangle {
      id: closeButton
      x: frame.width - width - Style.space(18)
      y: Style.space(16)
      width: Style.space(30)
      height: width
      radius: width / 2
      color: closeHover.containsMouse ? Util.alpha(app.foreground, 0.14) : "transparent"
      border.width: 1
      border.color: Util.alpha(app.foreground, 0.16)

      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: "✕"
        color: app.foreground
        opacity: 0.8
        font.family: Style.font.menuFamily
        font.pixelSize: Style.font.body
      }

      MouseArea {
        id: closeHover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: app.closeSettings()
      }
    }

    Text {
      x: Style.space(28)
      y: frame.height - Style.space(30)
      textFormat: Text.PlainText
      text: app.i18n.t("settings.closeHint")
      color: app.settingsMuted
      opacity: 1
      font.family: app.menuFontFamily
      font.pixelSize: Style.font.caption
    }

    // The settings window owns the keyboard while it is up, so Esc closes it
    // here instead of reaching the launcher behind.
    Item {
      anchors.fill: parent
      focus: true
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape) {
          app.closeSettings()
          event.accepted = true
          return
        }
        if (event.key === Qt.Key_Down || event.key === Qt.Key_Right) {
          app.settingsSection = Math.min(app.settingsSections.length - 1,
            app.settingsSection + 1)
          event.accepted = true
          return
        }
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Left) {
          app.settingsSection = Math.max(0, app.settingsSection - 1)
          event.accepted = true
        }
      }
    }

    // Sidebar
    SettingsSections {
      x: Style.space(24)
      y: Style.space(64)
      enabled: !settingsWindow.leaving
      fontFamily: app.menuFontFamily
      sections: app.settingsSections
      current: app.settingsSection
      glyphFor: function(key) { return app.settingsGlyph(key) }
      labelFor: function(key) { return app.i18n.t("settings.section." + key) }
      foreground: app.foreground
      accent: app.accent
      cornerRadius: app.cornerRadius
      hoverable: settingsWindow.visible
      motionDuration: app.motion(120)
      railDuration: app.motion(140)
      onSelect: function(index) {
        if (app.settingsSection === index) return
        app.settingsSection = index
      }
    }

    // Content
    Flickable {
      id: settingsContent
      enabled: !settingsWindow.leaving
      x: Style.space(230)
      y: Style.space(64)
      width: frame.width - x - Style.space(28)
      height: frame.height - y - Style.space(28)
      clip: true
      interactive: contentHeight > height
      boundsBehavior: Flickable.StopAtBounds
      contentWidth: width
      contentHeight: Math.max(appearancePane.height, featuresPane.height,
        providersPane.height, aboutPane.height)

      Connections {
        target: app
        function onSettingsSectionChanged() { settingsContent.contentY = 0 }
      }

      // -------------------------------------------------- appearance
      SettingsAppearance {
        id: appearancePane
        rowWidth: settingsContent.width
        fontFamily: app.menuFontFamily
        active: app.settingsSection === 0
        cards: app.appearanceCards()
        previewMode: app.config.preview
        focusLine: app.focusLine
        galleryLabel: app.i18n.t("settings.gallery")
        duplicateLabel: app.i18n.t("settings.duplicate")
        deleteHint: app.i18n.t("settings.deleteHint")
        previewLabel: app.i18n.t("settings.previewMode")
        resultOrderLabel: app.i18n.t("settings.resultOrder")
        resultOrderHint: app.i18n.t("settings.resultOrderHint")
        resultAppsLabel: app.i18n.t("settings.resultOrder.apps")
        resultConfigLabel: app.i18n.t("settings.resultOrder.config")
        resultFilesLabel: app.i18n.t("settings.resultOrder.files")
        resultOrderFirst: app.resultOrderFirst
        focusLabel: app.i18n.t("settings.focusLine")
        animations: app.config.animations !== false
        animationsLabel: app.i18n.t("settings.animations")
        activeLabel: app.i18n.t("settings.themeActive")
        onLabel: app.i18n.t("settings.on")
        offLabel: app.i18n.t("settings.off")
        canvas: app.canvas
        foreground: app.foreground
        accent: app.accent
        muted: app.settingsMuted
        sectionDuration: app.motion(140)
        cardMotion: app.motion(120)
        onApplyTheme: function(id) { app.applyTheme(id) }
        onRemoveTheme: function(id) { app.deleteTheme(id) }
        onDuplicateTheme: app.duplicateTheme()
        onChoosePreview: function(value) { app.setPreview(value) }
        onChooseResultOrder: function(value) { app.setResultOrderFirst(value) }
        onChooseFocus: function(value) { app.setFocusLine(value) }
        onChooseAnimations: function(value) { app.setAnimations(value) }
      }

      // -------------------------------------------------- features
      SettingsFeatures {
        id: featuresPane
        rowWidth: settingsContent.width
        fontFamily: app.menuFontFamily
        active: app.settingsSection === 1
        features: app.featureList
        config: app.config
        isEnabled: function(config, feature) { return app.isFeatureEnabled(config, feature) }
        labelFor: function(feature) { return app.i18n.t("settings.feature." + feature) }
        foreground: app.foreground
        accent: app.accent
        sectionDuration: app.motion(140)
        switchDuration: app.motion(120)
        onToggle: function(feature) { app.toggleFeature(feature) }
      }

      // -------------------------------------------------- providers
      SettingsProviders {
        id: providersPane
        rowWidth: settingsContent.width
        fontFamily: app.menuFontFamily
        active: app.settingsSection === 2
        browser: String(app.config.browser || "")
        agent: String(app.config.agent || "")
        browserTitle: app.i18n.t("settings.browser")
        agentTitle: app.i18n.t("settings.agent")
        autoLabel: app.i18n.t("settings.auto")
        foreground: app.foreground
        accent: app.accent
        muted: app.settingsMuted
        sectionDuration: app.motion(140)
        onChooseBrowser: function(value) { app.setBrowser(value) }
        onChooseAgent: function(value) { app.setAgent(value) }
      }

      // -------------------------------------------------- about
      SettingsAbout {
        id: aboutPane
        rowWidth: settingsContent.width
        fontFamily: app.menuFontFamily
        active: app.settingsSection === 3
        title: "Luma 0.1.4"
        subtitle: "MIT · Angel-JASG · plugin de Omarchy"
        configPath: "~/.config/luma/config.json"
        displayName: String(app.config.displayName || "")
        displayNameLabel: app.i18n.t("settings.displayName")
        displayNameHint: app.i18n.t("settings.displayNameHint")
        foreground: app.foreground
        accent: app.accent
        muted: app.settingsMuted
        sectionDuration: app.motion(140)
        onChooseName: function(value) { app.setDisplayName(value) }
      }
    }
  }
}
