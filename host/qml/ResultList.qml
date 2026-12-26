import QtQuick
import "../Icons.js" as Icons

// Lista de resultados del anfitrión F1: una sola píldora de selección que se
// desliza entre filas, escalonado al abrir, iconos XDG/SVG y hover con cursor.
Item {
  id: root
  property var rows: []
  property int selectedIndex: 0
  property int rowHeight: 44
  property int rowGap: 2
  property int rowRadius: 9
  property int listRadius: 9
  property int listPadding: 0
  property bool rowJoined: false
  property bool revealBurst: false
  property int selectionMs: 120
  property int rowStaggerMs: 0
  property bool reduceMotion: false
  property string fontFamily: ""
  property int textSize: 14
  property int captionSize: 12
  property int textEffect: Text.Normal
  property color effectColor: "transparent"
  property color ink: "#edf5f0"
  property color muted: "#8e9490"
  property color accent: "#8fe6c6"
  property color selectedInk: "#edf5f0"
  property color selectedMuted: "#8e9490"
  property color rowBackground: "transparent"
  property color rowBorder: "transparent"
  property int rowBorderWidth: 0
  property color selectedBackground: "#298fe6c6"
  property color selectedBorder: "transparent"
  property int selectedBorderWidth: 1
  property string emptyText: ""
  property color emptyColor: "#8e9490"

  signal activated(int index)
  signal hovered(int index)
  signal mouseMoved()
  signal wheel(int delta)

  readonly property bool motion: !root.reduceMotion
  readonly property int delegateHeight: Math.max(1, root.rowHeight - root.rowGap)
  readonly property bool empty: root.rows.length === 0

  ListView {
    id: view
    anchors.fill: parent
    visible: !root.empty
    model: root.rows
    clip: true
    spacing: root.rowGap
    cacheBuffer: 0
    reuseItems: true
    boundsBehavior: Flickable.StopAtBounds
    interactive: false
    currentIndex: root.selectedIndex

    WheelHandler {
      onWheel: function(event) {
        root.wheel(event.angleDelta.y > 0 ? -1 : 1)
        event.accepted = true
      }
    }
    onCurrentIndexChanged: if (count > 0) positionViewAtIndex(currentIndex, ListView.Contain)

    // La píldora vive en contentItem: sigue a la fila aunque la lista se
    // desplace y se anima con `animations.selection` del tema.
    Rectangle {
      id: cursor
      parent: view.contentItem
      width: view.width - root.listPadding * 2
      x: root.listPadding
      y: root.selectedIndex * (root.delegateHeight + root.rowGap)
      height: root.delegateHeight
      radius: root.rowJoined && root.listRadius > 0
        ? Math.min(root.rowRadius, root.listRadius) : root.rowRadius
      color: root.selectedBackground.a > 0 ? root.selectedBackground : root.accent
      border.width: root.selectedBorder.a > 0 ? root.selectedBorderWidth : 0
      border.color: root.selectedBorder
      visible: view.count > 0 && root.selectedIndex >= 0 && root.selectedIndex < view.count

      Behavior on y {
        enabled: root.motion
        NumberAnimation {
          duration: root.selectionMs
          easing.type: Easing.OutCubic
        }
      }
    }

    delegate: Rectangle {
      id: row
      required property var modelData
      required property int index
      readonly property bool hasCursor: index === root.selectedIndex

      x: root.listPadding
      width: view.width - root.listPadding * 2
      height: root.delegateHeight
      radius: !root.rowJoined && !row.hasCursor ? root.rowRadius : 0
      color: !root.rowJoined && !row.hasCursor && root.rowBackground.a > 0
        ? root.rowBackground : "transparent"
      border.width: !root.rowJoined && !row.hasCursor && root.rowBorder.a > 0
        ? root.rowBorderWidth : 0
      border.color: root.rowBorder

      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.max(0, root.rowBorderWidth)
        visible: root.rowJoined && root.rowBorder.a > 0 && root.rowBorderWidth > 0
          && row.index < view.count - 1 && !row.hasCursor && row.index + 1 !== root.selectedIndex
        color: root.rowBorder
      }

      opacity: 1
      property int lastIndex: -1
      transform: Translate { id: shift; y: 0 }

      SequentialAnimation {
        id: intro
        PauseAnimation { id: introWait; duration: 0 }
        ParallelAnimation {
          NumberAnimation {
            target: row
            property: "opacity"
            to: 1
            duration: 150
            easing.type: Easing.OutCubic
          }
          NumberAnimation {
            target: shift
            property: "y"
            to: 0
            duration: 170
            easing.type: Easing.OutCubic
          }
        }
      }

      function playIntro() {
        var firstUse = row.lastIndex === -1
        row.lastIndex = row.index
        if (firstUse && root.revealBurst && root.rowStaggerMs > 0 && root.motion
            && row.index < 12) {
          row.opacity = 0
          shift.y = 4
          introWait.duration = Math.round(row.index * root.rowStaggerMs)
          intro.start()
        } else {
          intro.stop()
          row.opacity = 1
          shift.y = 0
        }
      }

      Component.onCompleted: if (row.lastIndex === -1) row.playIntro()
      onIndexChanged: row.playIntro()

      Image {
        id: appIcon
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        height: 18
        source: row.modelData.kind === "app"
          ? "image://luma/app/" + row.modelData.id : ""
        sourceSize.width: 36
        sourceSize.height: 36
        visible: row.modelData.kind === "app" && status === Image.Ready
        asynchronous: true
        scale: row.hasCursor ? 1.06 : 1
        Behavior on scale {
          enabled: root.motion
          NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
        }
      }

      Image {
        id: svgIcon
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 18
        height: 18
        source: Icons.uri(Icons.forRow(row.modelData),
          row.hasCursor ? root.selectedInk : root.accent)
        visible: status === Image.Ready
          && (row.modelData.kind !== "app" || appIcon.status !== Image.Ready)
        asynchronous: true
        scale: row.hasCursor ? 1.06 : 1
        Behavior on scale {
          enabled: root.motion
          NumberAnimation { duration: 90; easing.type: Easing.OutCubic }
        }
      }

      Text {
        id: subtext
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        text: String(row.modelData.subtext || "")
        color: row.hasCursor ? root.selectedMuted : root.muted
        font.family: root.fontFamily
        font.pixelSize: root.captionSize
        style: root.textEffect
        styleColor: root.effectColor
        elide: Text.ElideRight
        visible: text.length > 0
        width: Math.min(parent.width * 0.35, implicitWidth)
        horizontalAlignment: Text.AlignRight
        textFormat: Text.PlainText
      }

      Text {
        anchors.left: parent.left
        anchors.leftMargin: 36
        anchors.right: subtext.visible ? subtext.left : parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        text: row.modelData.kind === "app" ? row.modelData.name : row.modelData.relative
        color: row.hasCursor ? root.selectedInk : root.ink
        opacity: row.hasCursor ? 1 : 0.92
        font.family: root.fontFamily
        font.pixelSize: root.textSize
        style: root.textEffect
        styleColor: root.effectColor
        elide: Text.ElideRight
        textFormat: Text.PlainText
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
    anchors.left: parent.left
    anchors.leftMargin: 18
    anchors.right: parent.right
    anchors.rightMargin: 18
    anchors.verticalCenter: parent.verticalCenter
    text: root.emptyText
    visible: root.empty && root.emptyText.length > 0
    color: root.emptyColor
    font.family: root.fontFamily
    font.pixelSize: root.textSize
    style: root.textEffect
    styleColor: root.effectColor
    elide: Text.ElideRight
    textFormat: Text.PlainText
  }
}
