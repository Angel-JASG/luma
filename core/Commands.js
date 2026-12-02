// Comandos personalizados de ~/.config/luma/commands.jsonc. Son datos: keyword,
// título y argv. No hay shell ni interpolación de texto.

var KEYWORD = /^[A-Za-z0-9][A-Za-z0-9._-]*$/

function validArgv(argv) {
  if (!Array.isArray(argv) || argv.length === 0 || argv.length > 32) return false
  for (var i = 0; i < argv.length; i++) {
    if (typeof argv[i] !== "string") return false
    if (argv[i].length === 0 || argv[i].length > 4096) return false
  }
  return true
}

function validateCommand(command) {
  if (!command || typeof command !== "object" || Array.isArray(command))
    return { ok: false, error: "el comando debe ser un objeto" }
  if (typeof command.keyword !== "string" || !KEYWORD.test(command.keyword))
    return { ok: false, error: "keyword inválido" }
  if (typeof command.title !== "string" || command.title.length === 0 || command.title.length > 120)
    return { ok: false, error: "title inválido" }
  if (!validArgv(command.argv)) return { ok: false, error: "argv inválido" }
  return { ok: true, error: "" }
}

function parse(value) {
  if (!value || typeof value !== "object" || Array.isArray(value))
    return { ok: false, error: "commands.jsonc debe ser un objeto", commands: [] }
  if (!Array.isArray(value.commands))
    return { ok: false, error: "falta el array commands", commands: [] }
  if (value.commands.length > 64)
    return { ok: false, error: "demasiados comandos", commands: [] }

  var commands = []
  for (var i = 0; i < value.commands.length; i++) {
    var checked = validateCommand(value.commands[i])
    if (!checked.ok) return { ok: false, error: "commands[" + i + "]: " + checked.error, commands: [] }
    commands.push({
      keyword: value.commands[i].keyword,
      title: value.commands[i].title,
      argv: value.commands[i].argv.slice()
    })
  }
  return { ok: true, error: "", commands: commands }
}

function match(commands, query) {
  var text = String(query === undefined || query === null ? "" : query).trim().toLowerCase()
  if (text.length === 0) return []
  var out = []
  for (var i = 0; i < commands.length; i++) {
    var command = commands[i]
    var keyword = String(command.keyword).toLowerCase()
    if (text !== keyword && text.indexOf(keyword + " ") !== 0) continue
    out.push({
      kind: "command",
      id: "command:" + command.keyword,
      name: command.title,
      subtext: command.argv.join(" "),
      icon: "",
      glyph: "❯",
      keyword: command.keyword,
      argv: command.argv.slice()
    })
  }
  return out
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    KEYWORD: KEYWORD,
    validArgv: validArgv,
    validateCommand: validateCommand,
    parse: parse,
    match: match
  }
}
