import QtQuick
import qs.Commons

// Acciones animadas de un tema. No decide cuándo ocurren: Luma llama a play()
// con el nombre del evento y aquí se traduce al efecto que el tema declaró.
Item {
  id: root

  property var effects: ({})
  property color accent: "white"
  property bool enabled: true
  property real radius: 0

  property real flashOpacity: 0
  property color flashColor: "transparent"
  property int flashDuration: 140
  property real flashIntensity: 0.12
  property real shakeOffset: 0
  property real shakeAmplitude: 0
  property int shakeDuration: 220

  signal pulseRequested(real intensity, int duration, var color)

  function play(name) {
    if (!root.enabled || Style.reduceMotion) return
    var action = root.effects ? root.effects[String(name)] : null
    if (!action || action.effect === "none") return

    var duration = Number(action.duration)
    if (!isFinite(duration) || duration <= 0) duration = 160
    var intensity = Number(action.intensity)
    if (!isFinite(intensity)) intensity = 0.15
    intensity = Math.max(0, Math.min(1, intensity))
    var color = action.color ? action.color : root.accent

    if (action.effect === "pulse" || action.effect === "glow") {
      root.pulseRequested(intensity, Math.round(duration), color)
      return
    }

    if (action.effect === "flash") {
      root.flashColor = color
      root.flashDuration = Math.max(1, Math.round(duration))
      root.flashIntensity = intensity
      flashAnimation.restart()
      return
    }

    if (action.effect === "shake") {
      root.shakeAmplitude = intensity * Style.space(6)
      root.shakeDuration = Math.max(1, Math.round(duration))
      shakeAnimation.restart()
    }
  }

  Rectangle {
    anchors.fill: parent
    radius: root.radius
    color: root.flashColor
    opacity: root.flashOpacity
    visible: root.flashOpacity > 0
  }

  SequentialAnimation {
    id: flashAnimation
    NumberAnimation {
      target: root
      property: "flashOpacity"
      to: root.flashIntensity
      duration: Math.max(1, Math.round(root.flashDuration / 2))
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: root
      property: "flashOpacity"
      to: 0
      duration: Math.max(1, Math.round(root.flashDuration / 2))
      easing.type: Easing.InCubic
    }
  }

  SequentialAnimation {
    id: shakeAnimation
    NumberAnimation {
      target: root
      property: "shakeOffset"
      to: root.shakeAmplitude
      duration: Math.max(1, Math.round(root.shakeDuration / 4))
      easing.type: Easing.OutCubic
    }
    NumberAnimation {
      target: root
      property: "shakeOffset"
      to: -root.shakeAmplitude
      duration: Math.max(1, Math.round(root.shakeDuration / 2))
      easing.type: Easing.InOutSine
    }
    NumberAnimation {
      target: root
      property: "shakeOffset"
      to: 0
      duration: Math.max(1, Math.round(root.shakeDuration / 4))
      easing.type: Easing.InCubic
    }
    onStopped: root.shakeOffset = 0
  }
}
