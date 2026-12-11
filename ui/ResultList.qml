import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../core/Preview.js" as Preview

// Result rows for Luma. Deliberately dumb: it renders whatever flat rows it is
// given and reports the index the user activated or pointed at.
//
// Two things are animated here and nowhere else: the selection is a single pill
// that glides between rows (one rectangle instead of a background per row), and
// a fresh list rises row by row for a moment after the launcher opens.
Item {
  id: root

  property string fontFamily: Style.font.menuFamily
  property var rows: []
  property int selectedIndex: 0
  property int rowHeight: 44
  property int maxRows: 7
  property string emptyText: ""
  property color foreground: Commons.Color.foreground
  property color accent: Commons.Color.accent
  property color selectedText: Commons.Color.foreground
  property color rowBackground: "transparent"
  property color rowBorder: "transparent"
  property color selectedBackground: "transparent"
  property color selectedBorder: "transparent"
  property int bodySize: Style.font.body
  property int captionSize: Style.font.caption
  property string textEffect: "none"
  property color textEffectColor: "transparent"
  property color mutedColor: Commons.Color.foreground
  property color selectedMutedColor: Commons.Color.foreground
  property color emptyColor: Util.alpha(Commons.Color.foreground, 0.45)
  readonly property int textStyle: root.textEffect === "outline" ? Text.Outline
    : root.textEffect === "raised" ? Text.Raised
    : root.textEffect === "sunken" ? Text.Sunken : Text.Normal
  // How long the pill takes to travel, and how translucent it is.
  property real selectionMs: 120
  property real rowAlpha: 0.13
  property real rowRadius: 9
  property real rowBorderAlpha: 0.30
  property int rowBorderWidth: 1
  property int selectedBorderWidth: 1
  property bool joined: false
  property int rowGap: 2
  property int surfaceRadius: 0
  // Set by the launcher right after opening: only the delegates born in that
  // window stagger in, so typing does not make the list flicker.
  property bool revealBurst: false
  property real staggerMs: 0
  // Luma's own switch, on top of the desktop's reduce-motion setting.
  property bool animations: true

  signal activated(int index)
  signal hovered(int index)
  signal mouseMoved()

  readonly property bool empty: root.rows.length === 0
  readonly property int inset: 0
  readonly property int radius: isFinite(root.rowRadius) && root.rowRadius > 0
    ? Math.min(Math.round(root.delegateHeight / 2), Math.round(root.rowRadius)) : 0
  readonly property int delegateHeight: Math.max(1, root.rowHeight - root.rowGap)
  readonly property bool motion: root.animations && !Style.reduceMotion

  function glyphFor(row) {
    if (!row) return "·"
    if (row.kind === "app") return ""
    if (row.kind === "setting") return "󰒓"
    if (row.kind === "menu") return row.glyph || "󰅂"
    if (row.kind === "dmenu") return row.glyph || "·"
    if (row.kind === "extension") return row.glyph || "󰚩"
    if (row.kind === "command") return row.glyph || "❯"
    if (row.kind === "about") return "󰋽"

    var kind = Preview.kindFor(String(row.path || ""))
    if (kind === "image") return "󰋩"
    if (kind === "video") return "󰕧"
    if (kind === "audio") return "󰝚"
    if (kind === "pdf") return "󰈦"
    if (kind === "code") return "󰅩"
    if (kind === "text") return "󰈙"
    return "󰈔"
  }

  ListView {
    id: view
    anchors.fill: parent
    visible: !root.empty
    model: root.rows
    clip: true
    spacing: root.rowGap
    // Seven rows fit; anything else is built, laid out and thrown away.
    cacheBuffer: 0
    // Delegates are recycled instead of destroyed on every keystroke: the list
    // is rebuilt with a new array each time, and recreating ~50 objects per
    // letter was the lag you could feel while typing.
    reuseItems: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: false
    currentIndex: root.selectedIndex

    // The pill lives in the view's content item and takes its position from the
    // selected delegate, so it can never drift from the row it marks when the
    // list scrolls to follow the selection.
    Rectangle {
      id: cursor
      parent: view.contentItem
      width: view.width - root.inset * 2
      x: root.inset
      // Every delegate has the same height and the list has no spacing, so the
      // position in content coordinates is exact; being inside contentItem is
      // what keeps it glued to the row when the list scrolls.
      y: root.selectedIndex * (root.delegateHeight + root.rowGap)
      height: root.delegateHeight
      radius: root.joined && root.surfaceRadius > 0
        ? Math.min(root.radius, root.surfaceRadius) : root.radius
      color: root.selectedBackground.a > 0
        ? root.selectedBackground : Util.alpha(root.foreground, root.rowAlpha)
      border.width: root.selectedBorder.a > 0
        ? Math.max(0, root.selectedBorderWidth)
        : (root.rowBorderAlpha > 0 ? 1 : 0)
      border.color: root.selectedBorder.a > 0
        ? root.selectedBorder : Util.alpha(root.accent, root.rowBorderAlpha)
      visible: view.count > 0 && root.selectedIndex >= 0 && root.selectedIndex < view.count

      Behavior on y {
        enabled: root.motion
        NumberAnimation { duration: Style.duration(root.selectionMs); easing.type: Easing.OutCubic }
      }
      Behavior on height {
        enabled: root.motion
        NumberAnimation { duration: Style.duration(root.selectionMs); easing.type: Easing.OutCubic }
      }
      Behavior on color {
        ColorAnimation { duration: Style.duration(140) }
      }
    }

    onCurrentIndexChanged: if (count > 0) positionViewAtIndex(currentIndex, ListView.Contain)

    delegate: Rectangle {
      id: row
      required property var modelData
      required property int index

      readonly property bool hasCursor: index === root.selectedIndex

      x: root.inset
      width: view.width - root.inset * 2
      height: root.delegateHeight
      radius: !root.joined && !row.hasCursor ? root.radius : 0
      color: !root.joined && !row.hasCursor && root.rowBackground.a > 0
        ? root.rowBackground : "transparent"
      border.width: !root.joined && !row.hasCursor && root.rowBorder.a > 0
        ? Math.max(0, root.rowBorderWidth) : 0
      border.color: root.rowBorder

      // Joined mode: the list paints a single surface, so a row only owns the
      // separator line between itself and the next one.
      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.max(0, root.rowBorderWidth)
        visible: root.joined && root.rowBorder.a > 0 && root.rowBorderWidth > 0
          && row.index < view.count - 1
          && !row.hasCursor && row.index + 1 !== root.selectedIndex
        color: root.rowBorder
      }

      // The intro paints on top of these values and always ends at 1/0, so a
      // recycled delegate (reuseItems) can never stay half faded.
      opacity: 1
      property int lastIndex: -1

      transform: Translate { id: shift; y: 0 }

      SequentialAnimation {
        id: intro
        PauseAnimation { id: introWait; duration: 0 }
        ParallelAnimation {
          NumberAnimation {
            target: row; property: "opacity"; to: 1
            duration: Style.duration(150); easing.type: Easing.OutCubic
          }
          NumberAnimation {
            target: shift; property: "y"; to: 0
            duration: Style.duration(170); easing.type: Easing.OutCubic
          }
        }
      }

      function playIntro() {
        var firstUse = row.lastIndex === -1
        row.lastIndex = row.index
        if (firstUse && root.revealBurst && root.staggerMs > 0 && root.motion && row.index < 12) {
          row.opacity = 0
          shift.y = Style.space(4)
          introWait.duration = Math.round(row.index * root.staggerMs)
          intro.start()
        } else {
          intro.stop()
          row.opacity = 1
          shift.y = 0
        }
      }

      Component.onCompleted: if (row.lastIndex === -1) row.playIntro()
      onIndexChanged: row.playIntro()

      Text {
        id: glyph
        textFormat: Text.PlainText
        text: root.glyphFor(row.modelData)
        color: row.hasCursor ? root.selectedText : root.foreground
        opacity: row.hasCursor ? 1 : 0.55
        font.family: Style.font.menuFamily
        font.pixelSize: root.bodySize
        anchors.left: parent.left
        anchors.leftMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        visible: text.length > 0
        scale: row.hasCursor ? 1.06 : 1.0
        Behavior on scale {
          enabled: root.motion
          NumberAnimation { duration: Style.duration(90); easing.type: Easing.OutCubic }
        }
      }

      Image {
        id: icon
        anchors.left: parent.left
        anchors.leftMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(18)
        height: width
        source: row.modelData.icon || ""
        sourceSize.width: Math.round(width * 2)
        sourceSize.height: Math.round(height * 2)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        visible: source != ""
        scale: row.hasCursor ? 1.06 : 1.0
        Behavior on scale {
          enabled: root.motion
          NumberAnimation { duration: Style.duration(90); easing.type: Easing.OutCubic }
        }
      }

      Text {
        id: label
        textFormat: Text.PlainText
        text: String(row.modelData.name || "")
        color: row.hasCursor ? root.selectedText : root.foreground
        opacity: row.hasCursor ? 1 : 0.92
        font.family: root.fontFamily
        font.pixelSize: root.bodySize
        style: root.textStyle
        styleColor: root.textEffectColor
        elide: Text.ElideRight
        anchors.left: icon.visible ? icon.right : glyph.right
        anchors.leftMargin: icon.visible || glyph.visible ? Style.space(10) : Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, parent.width - x - Style.space(12) - subtext.width - Style.space(8))
      }

      Text {
        id: subtext
        textFormat: Text.PlainText
        text: String(row.modelData.subtext || "")
        color: row.hasCursor ? root.selectedMutedColor : root.mutedColor
        opacity: 1
        font.family: root.fontFamily
        font.pixelSize: root.captionSize
        style: root.textStyle
        styleColor: root.textEffectColor
        elide: Text.ElideRight
        visible: text.length > 0
        anchors.right: parent.right
        anchors.rightMargin: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(parent.width * 0.35, implicitWidth)
        horizontalAlignment: Text.AlignRight
      }

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onContainsMouseChanged: if (containsMouse) root.hovered(row.index)
        onPositionChanged: root.mouseMoved()
        onClicked: root.activated(row.index)
      }
    }
  }

  Text {
    textFormat: Text.PlainText
    text: root.emptyText
    visible: root.empty
    anchors.left: parent.left
    anchors.leftMargin: Style.space(18)
    anchors.right: parent.right
    anchors.rightMargin: Style.space(18)
    anchors.verticalCenter: parent.verticalCenter
    color: root.emptyColor
    opacity: 1
    font.family: root.fontFamily
    font.pixelSize: root.bodySize
    style: root.textStyle
    styleColor: root.textEffectColor
    elide: Text.ElideRight
  }
}
