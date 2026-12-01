// Actions Luma runs itself. Omarchy's own menus are intentionally NOT called:
// each entry here is either a real command or an interactive tool in a
// terminal, with argv from a fixed allowlist and translations per language.
//
// Theme rows are generated from the installed themes, so "tema cat" offers
// "Aplicar tema Catppuccin" instead of opening a menu.

var DIRECT = [
  { id: "next-background", es: ["fondo", "fondos", "siguiente fondo", "wallpaper"],
    en: ["background", "wallpaper", "next background"],
    label: { es: "Siguiente fondo", en: "Next wallpaper" },
    sub: { es: "Cambia el fondo del tema actual", en: "Cycles the current theme wallpaper" },
    command: ["omarchy", "theme", "bg", "next"] },

  { id: "lock", es: ["bloquear", "bloqueo", "pantalla bloqueada"],
    en: ["lock", "lock screen"],
    label: { es: "Bloquear la pantalla", en: "Lock the screen" },
    sub: { es: "Sistema", en: "System" },
    command: ["omarchy", "system", "lock"] },

  { id: "logout", es: ["cerrar sesión", "salir", "logout"],
    en: ["log out", "logout", "sign out"],
    label: { es: "Cerrar sesión", en: "Log out" },
    sub: { es: "Cierra las aplicaciones y sale", en: "Closes apps and signs out" },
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
    sub: { es: "Al portapapeles", en: "To the clipboard" },
    command: ["omarchy", "capture", "screenshot", "smart", "copy"] },

  { id: "notifications", es: ["notificaciones", "silencio", "no molestar"],
    en: ["notifications", "silence", "do not disturb"],
    label: { es: "Silenciar notificaciones", en: "Silence notifications" },
    sub: { es: "Alterna no molestar", en: "Toggles do not disturb" },
    command: ["omarchy", "toggle", "notification", "silencing"] }
]

// Interactive tools: they open in a floating terminal, never inside Luma.
var TERMINAL = [
  { id: "update", es: ["actualizar", "actualización", "upgrade"],
    en: ["update", "upgrade"],
    label: { es: "Actualizar el sistema", en: "Update the system" },
    sub: { es: "Se abre en una terminal", en: "Opens in a terminal" },
    command: ["omarchy", "update"] },

  { id: "install", es: ["instalar", "instalación", "software"],
    en: ["install", "software"],
    label: { es: "Instalar software", en: "Install software" },
    sub: { es: "Se abre en una terminal", en: "Opens in a terminal" },
    command: ["omarchy", "install"] },

  { id: "remove", es: ["desinstalar", "quitar"],
    en: ["uninstall", "remove"],
    label: { es: "Desinstalar software", en: "Remove software" },
    sub: { es: "Se abre en una terminal", en: "Opens in a terminal" },
    command: ["omarchy", "remove"] },

  { id: "keybindings", es: ["atajos", "atajos de teclado"],
    en: ["keybindings", "shortcuts"],
    label: { es: "Atajos de teclado", en: "Keyboard shortcuts" },
    sub: { es: "Se abre en una terminal", en: "Opens in a terminal" },
    command: ["omarchy", "menu", "keybindings"] },

  { id: "plugins", es: ["plugins", "extensiones", "widgets"],
    en: ["plugins", "extensions", "widgets"],
    label: { es: "Plugins del shell", en: "Shell plugins" },
    sub: { es: "Se abre en una terminal", en: "Opens in a terminal" },
    command: ["omarchy", "menu", "plugin"] }
]

function normalize(value) {
  return String(value || "").toLowerCase().trim()
}

function score(entry, query, lang) {
  var text = normalize(query)
  if (text.length < 3) return -1
  if (/[\/.]/.test(text)) return -1

  var keys = (lang === "en" ? entry.en : entry.es).concat(entry.en)
  var total = 0
  for (var i = 0; i < keys.length; i++) {
    var key = normalize(keys[i])
    if (key === text) return 100
    if (key.indexOf(text) === 0) total = Math.max(total, 80 - (key.length - text.length))
    else if (key.indexOf(text) !== -1) total = Math.max(total, 50)
  }
  return total > 0 ? total : -1
}

function themeRows(query, lang, context) {
  var text = normalize(query)
  var themes = context && context.themes ? context.themes : []
  var out = []

  // "tema" alone lists every theme; "tema cat" narrows.
  var match = text.match(/^(?:tema|temas|theme|themes)\s*(.*)$/)
  if (!match) return out
  var needle = normalize(match[1])

  for (var i = 0; i < themes.length; i++) {
    var name = String(themes[i])
    if (name.length === 0) continue
    if (needle.length > 0 && normalize(name).indexOf(needle) === -1) continue
    var current = context && context.currentTheme === name
    out.push({
      kind: "system",
      id: "theme:" + name,
      name: (lang === "en" ? "Apply theme " : "Aplicar tema ") + name,
      subtext: current ? (lang === "en" ? "current" : "actual") : (lang === "en" ? "theme" : "tema"),
      icon: "",
      command: ["omarchy", "theme", "set", name]
    })
  }
  return out
}

function toRows(query, lang, context) {
  var language = lang === "en" ? "en" : "es"
  var rows = themeRows(query, language, context)

  var groups = [DIRECT, TERMINAL]
  for (var g = 0; g < groups.length; g++) {
    for (var i = 0; i < groups[g].length; i++) {
      var entry = groups[g][i]
      var value = score(entry, query, language)
      if (value < 0) continue
      var interactive = groups[g] === TERMINAL
      rows.push({
        kind: "system",
        id: "system:" + entry.id,
        name: language === "en" ? entry.label.en : entry.label.es,
        subtext: language === "en" ? entry.sub.en : entry.sub.es,
        icon: "",
        command: interactive ? ["omarchy-launch-terminal"].concat(entry.command) : entry.command
      })
    }
  }

  // The settings window is a first-class action, not a menu.
  if (language === "es" ? /ajustes|configuraci[oó]n|configurar luma/.test(normalize(query))
    : /settings|configure luma/.test(normalize(query))) {
    rows.unshift({
      kind: "system",
      id: "system:luma-settings",
      name: language === "en" ? "Luma settings" : "Ajustes de Luma",
      subtext: language === "en" ? "Theme, previews, animations, features" : "Tema, previews, animaciones, funciones",
      icon: "",
      settings: true,
      command: []
    })
  }

  return rows
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { toRows: toRows, score: score, themeRows: themeRows, DIRECT: DIRECT, TERMINAL: TERMINAL }
}
