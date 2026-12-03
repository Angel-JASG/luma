import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Ui

// Reference only: manifest.json no longer exposes a bar widget, so Luma does
// not add an icon to the Omarchy bar. The file stays as an optional recipe.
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
