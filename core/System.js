// Omarchy actions Luma can offer as results: a fixed allowlist of argv commands,
// with Spanish and English keywords. Nothing here interpolates user text into a
// command and nothing here is a shell string.
//
// These are Omarchy's own menus and commands; Luma does not reimplement them.

var ACTIONS = [
  { id: "theme", es: ["tema", "temas", "apariencia", "colores", "estilo"],
    en: ["theme", "themes", "appearance", "colors", "style"],
    label: { es: "Temas y apariencia", en: "Themes and appearance" },
    sub: { es: "Menú de Omarchy", en: "Omarchy menu" },
    command: ["omarchy-menu", "toggle", "theme"] },

  { id: "background", es: ["fondo", "fondos", "wallpaper", "imagen de fondo"],
    en: ["background", "backgrounds", "wallpaper"],
    label: { es: "Fondos de pantalla", en: "Wallpapers" },
    sub: { es: "Menú de Omarchy", en: "Omarchy menu" },
    command: ["omarchy-menu", "toggle", "background"] },

  { id: "setup", es: ["ajustes", "configurar", "configuración", "pantalla", "monitor", "monitores"],
    en: ["settings", "configure", "display", "monitor", "monitors"],
    label: { es: "Ajustes y pantallas", en: "Settings and displays" },
    sub: { es: "Menú de Omarchy", en: "Omarchy menu" },
    command: ["omarchy-menu", "toggle", "setup"] },

  { id: "install", es: ["instalar", "instalación", "software"],
    en: ["install", "software"],
    label: { es: "Instalar software", en: "Install software" },
    sub: { es: "Menú de Omarchy", en: "Omarchy menu" },
    command: ["omarchy-menu", "toggle", "install"] },

  { id: "remove", es: ["desinstalar", "quitar", "borrar software"],
    en: ["uninstall", "remove"],
    label: { es: "Desinstalar software", en: "Remove software" },
    sub: { es: "Menú de Omarchy", en: "Omarchy menu" },
    command: ["omarchy-menu", "toggle", "remove"] },

  { id: "update", es: ["actualizar", "actualización", "upgrade"],
    en: ["update", "upgrade"],
    label: { es: "Actualizar el sistema", en: "Update the system" },
    sub: { es: "Menú de Omarchy", en: "Omarchy menu" },
    command: ["omarchy-menu", "toggle", "update"] },

  { id: "keybindings", es: ["atajos", "atajos de teclado", "keybinds"],
    en: ["keybindings", "shortcuts", "keybinds"],
    label: { es: "Atajos de teclado", en: "Keyboard shortcuts" },
    sub: { es: "Menú de Omarchy", en: "Omarchy menu" },
    command: ["omarchy", "menu", "keybindings"] },

  { id: "plugins", es: ["plugins", "extensiones", "widgets"],
    en: ["plugins", "extensions", "widgets"],
    label: { es: "Plugins del shell", en: "Shell plugins" },
    sub: { es: "Menú de Omarchy", en: "Omarchy menu" },
    command: ["omarchy", "menu", "plugin", "enable"] },

  { id: "lock", es: ["bloquear", "bloqueo", "cerrar sesión"],
    en: ["lock", "lock screen"],
    label: { es: "Bloquear la pantalla", en: "Lock the screen" },
    sub: { es: "Sistema", en: "System" },
    command: ["omarchy", "system", "lock"] },

  { id: "logout", es: ["cerrar sesión", "salir"],
    en: ["log out", "logout", "sign out"],
    label: { es: "Cerrar sesión", en: "Log out" },
    sub: { es: "Sistema", en: "System" },
    command: ["omarchy", "system", "logout"] },

  { id: "reboot", es: ["reiniciar", "reinicio"],
    en: ["reboot", "restart"],
    label: { es: "Reiniciar", en: "Reboot" },
    sub: { es: "Sistema", en: "System" },
    command: ["omarchy", "system", "reboot"] },

  { id: "shutdown", es: ["apagar", "apagado"],
    en: ["shutdown", "power off"],
    label: { es: "Apagar", en: "Shut down" },
    sub: { es: "Sistema", en: "System" },
    command: ["omarchy", "system", "shutdown"] },

  { id: "screenshot", es: ["captura", "captura de pantalla", "screenshot"],
    en: ["screenshot", "capture", "screen capture"],
    label: { es: "Captura de pantalla", en: "Screenshot" },
    sub: { es: "Copiar al portapapeles", en: "Copy to clipboard" },
    command: ["omarchy", "capture", "screenshot", "smart", "copy"] },

  { id: "notifications", es: ["notificaciones", "silencio", "no molestar"],
    en: ["notifications", "silence", "do not disturb"],
    label: { es: "Silenciar notificaciones", en: "Silence notifications" },
    sub: { es: "Alternar", en: "Toggle" },
    command: ["omarchy", "toggle", "notification", "silencing"] }
]

function normalize(value) {
  return String(value || "").toLowerCase().trim()
}

function words(query, lang) {
  var text = normalize(query)
  var out = []
  var parts = text.split(/\s+/)
  for (var i = 0; i < parts.length; i++) if (parts[i].length > 0) out.push(parts[i])
  return out
}

function score(action, query, lang) {
  var text = normalize(query)
  if (text.length < 3) return -1
  // A path or a filename is never a system action.
  if (/[\/.]/.test(text)) return -1

  var keys = (lang === "en" ? action.en : action.es).concat(action.en)
  var total = 0

  for (var i = 0; i < keys.length; i++) {
    var key = normalize(keys[i])
    if (key === text) return 100
    if (key.indexOf(text) === 0) total = Math.max(total, 80 - (key.length - text.length))
    else if (key.indexOf(text) !== -1) total = Math.max(total, 50)
  }

  if (total === 0) return -1

  // Every word must appear somewhere in the action, so "actualizar" does not
  // drag in unrelated entries.
  var parts = words(text, lang)
  var haystack = normalize(keys.join(" ") + " " + action.label.es + " " + action.label.en)
  for (var j = 0; j < parts.length; j++) {
    if (haystack.indexOf(parts[j]) === -1) return -1
  }
  return total
}

function search(query, lang) {
  var rows = []
  for (var i = 0; i < ACTIONS.length; i++) {
    var value = score(ACTIONS[i], query, lang)
    if (value < 0) continue
    rows.push({ action: ACTIONS[i], score: value })
  }
  rows.sort(function(a, b) {
    if (a.score !== b.score) return b.score - a.score
    return a.action.id < b.action.id ? -1 : 1
  })
  return rows
}

function toRows(query, lang) {
  var found = search(query, lang)
  var out = []
  for (var i = 0; i < found.length; i++) {
    var action = found[i].action
    out.push({
      kind: "system",
      id: "system:" + action.id,
      name: lang === "en" ? action.label.en : action.label.es,
      subtext: lang === "en" ? action.sub.en : action.sub.es,
      icon: "",
      command: action.command
    })
  }
  return out
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { search: search, toRows: toRows, ACTIONS: ACTIONS }
}
