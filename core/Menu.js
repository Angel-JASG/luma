// Luma's own menu: a tree of actions with icons and submenus, navigated inside
// the launcher. It replaces the "go to Omarchy's menu" step: every leaf is a
// command Luma runs, never a menu of another app.
//
// Labels are translated here; ids are stable.

var NODES = {
  root: {
    label: { es: "Menú", en: "Menu" },
    children: ["apps", "appearance", "setup", "system", "learn", "luma"]
  },

  apps: { icon: "󰀻", label: { es: "Aplicaciones", en: "Apps" }, action: "apps" },

  appearance: {
    icon: "󰉼", label: { es: "Apariencia", en: "Appearance" },
    sub: { es: "Temas, fondos y estilo", en: "Themes, wallpapers and style" },
    children: ["themes", "next-background", "style"]
  },
  themes: { icon: "󰏘", label: { es: "Temas instalados", en: "Installed themes" }, action: "themes" },
  "next-background": { icon: "󰸉", label: { es: "Siguiente fondo", en: "Next wallpaper" },
    command: ["omarchy", "theme", "bg", "next"] },
  style: { icon: "󰸱", label: { es: "Estilo de Luma", en: "Luma style" }, action: "settings" },

  setup: {
    icon: "󰒓", label: { es: "Ajustes", en: "Setup" },
    sub: { es: "Pantalla, red, sonido, entrada", en: "Display, network, audio, input" },
    children: ["display", "wifi", "bluetooth", "audio", "keyboard"]
  },
  display: { icon: "󰍹", label: { es: "Pantallas", en: "Displays" }, command: ["omarchy", "monitor", "menu"] },
  wifi: { icon: "󰖩", label: { es: "Wi-Fi", en: "Wi-Fi" }, command: ["omarchy", "wifi", "menu"] },
  bluetooth: { icon: "󰂯", label: { es: "Bluetooth", en: "Bluetooth" }, command: ["omarchy", "bluetooth", "menu"] },
  audio: { icon: "󰕾", label: { es: "Audio", en: "Audio" }, command: ["omarchy", "audio", "menu"] },
  keyboard: { icon: "󰌌", label: { es: "Teclado y atajos", en: "Keyboard and shortcuts" },
    command: ["omarchy-launch-terminal", "omarchy", "menu", "keybindings"] },

  system: {
    icon: "󰐥", label: { es: "Sistema", en: "System" },
    sub: { es: "Bloquear, salir, reiniciar", en: "Lock, log out, reboot" },
    children: ["lock", "logout", "reboot", "shutdown"]
  },
  lock: { icon: "󰌾", label: { es: "Bloquear", en: "Lock" }, command: ["omarchy", "system", "lock"] },
  logout: { icon: "󰍃", label: { es: "Cerrar sesión", en: "Log out" }, command: ["omarchy", "system", "logout"] },
  reboot: { icon: "󰜉", label: { es: "Reiniciar", en: "Reboot" }, command: ["omarchy", "system", "reboot"] },
  shutdown: { icon: "󰐥", label: { es: "Apagar", en: "Shut down" }, command: ["omarchy", "system", "shutdown"] },

  learn: {
    icon: "󰆧", label: { es: "Aprender", en: "Learn" },
    sub: { es: "Manuales de Omarchy y Hyprland", en: "Omarchy and Hyprland manuals" },
    children: ["manual-omarchy", "manual-hyprland"]
  },
  "manual-omarchy": { icon: "󰖟", label: { es: "Manual de Omarchy", en: "Omarchy manual" },
    url: "https://omarchy.org/manual/" },
  "manual-hyprland": { icon: "󰖟", label: { es: "Wiki de Hyprland", en: "Hyprland wiki" },
    url: "https://wiki.hypr.land/" },

  luma: {
    icon: "󰚩", label: { es: "Luma", en: "Luma" },
    sub: { es: "Ajustes del launcher", en: "Launcher settings" },
    children: ["settings-luma", "about-luma"]
  },
  "settings-luma": { icon: "󰒓", label: { es: "Ajustes de Luma", en: "Luma settings" }, action: "settings" },
  "about-luma": { icon: "󰋽", label: { es: "Acerca de Luma", en: "About Luma" }, action: "about" }
}

var ROOT_ENTRIES = ["menu", "system", "appearance", "setup", "luma"]

function labelOf(node, lang) {
  var label = node.label || ({})
  return lang === "en" ? (label.en || label.es || "") : (label.es || label.en || "")
}

function subOf(node, lang) {
  var sub = node.sub || ({})
  return lang === "en" ? (sub.en || "") : (sub.es || "")
}

function rowsFor(path, lang) {
  var ids = path && path.length > 0 ? path : ["root"]
  var node = NODES[ids[ids.length - 1]]
  var children = node && node.children ? node.children : []
  var rows = []

  for (var i = 0; i < children.length; i++) {
    var child = NODES[children[i]]
    if (!child) continue
    rows.push({
      kind: "menu",
      id: "menu:" + children[i],
      name: labelOf(child, lang),
      subtext: subOf(child, lang),
      icon: "",
      glyph: child.icon || "",
      hasChildren: !!(child.children && child.children.length),
      action: child.action || "",
      command: child.command || null,
      url: child.url || ""
    })
  }
  return rows
}

function nodeFor(id) {
  return NODES[id] || null
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { rowsFor: rowsFor, nodeFor: nodeFor, NODES: NODES, ROOT_ENTRIES: ROOT_ENTRIES }
}
