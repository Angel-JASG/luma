import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Optional bar entry point. A click asks the shell to toggle the launcher by
// id, which works whether or not the overlay is loaded yet.
BarWidget {
  id: root
  moduleName: "angel-jasg.luma"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  function toggle() {
    if (root.bar && root.bar.shell && typeof root.bar.shell.toggle === "function") {
      root.bar.shell.toggle(root.moduleName, "{}")
    } else if (root.bar && typeof root.bar.run === "function") {
      root.bar.run("omarchy-shell shell toggle " + Util.shellQuote(root.moduleName))
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰍉"
    tooltipText: "Luma"
    onPressed: function(button) {
      if (button === Qt.LeftButton) root.toggle()
    }
  }
}
