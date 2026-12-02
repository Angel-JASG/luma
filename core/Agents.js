// Nombres y argv de los agentes. La validación vive aquí, no en QML, para
// poder probarla con node. Un binario nunca puede empezar por guion ni ser
// ".", ".." o una ruta: se ejecuta por argv, no por shell.

var BINARY = /^[A-Za-z0-9][A-Za-z0-9._+-]*$/

function binary(value) {
  var text = String(value === undefined || value === null ? "" : value).trim()
  if (text === "." || text === "..") return ""
  return BINARY.test(text) ? text : ""
}

function argv(value, prompt) {
  var name = binary(value)
  if (name.length === 0) return []
  if (name === "opencode") return ["omarchy-launch-terminal", name, "--prompt", String(prompt)]
  return ["omarchy-launch-terminal", name, String(prompt)]
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { binary: binary, argv: argv, BINARY: BINARY }
}
