// Nombres y argv de los agentes. La validación vive aquí, no en QML, para
// poder probarla con node. Un binario nunca puede empezar por guion ni ser
// ".", ".." o una ruta: se ejecuta por argv, no por shell.

var BINARY = /^[A-Za-z0-9][A-Za-z0-9._+-]*$/

var ICONS = {
  opencode: "opencode.svg",
  claude: "claude.svg",
  "claude-code": "claude.svg",
  codex: "codex.svg",
  openai: "codex.svg",
  gemini: "gemini.svg",
  pi: "pi.svg"
}

var LABELS = {
  opencode: "OpenCode",
  claude: "Claude Code",
  "claude-code": "Claude Code",
  codex: "Codex",
  openai: "Codex",
  gemini: "Gemini",
  pi: "Pi"
}

function icon(agent) {
  var name = binary(agent)
  return Object.prototype.hasOwnProperty.call(ICONS, name) ? ICONS[name] : ""
}

function label(agent) {
  var name = binary(agent)
  return Object.prototype.hasOwnProperty.call(LABELS, name) ? LABELS[name] : ""
}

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

function resolve(agent, defaultAgent) {
  var value = agent === "default" ? defaultAgent : agent
  return binary(String(value || ""))
}

// Unknown binaries count as available until the probe says otherwise; an
// explicit false or a failed probe hides them.
function available(agent, defaultAgent, installed) {
  var name = resolve(agent, defaultAgent)
  if (name.length === 0) return false
  var data = installed || {}
  if (!Object.prototype.hasOwnProperty.call(data, name)) return true
  return data[name] !== false
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    binary: binary,
    argv: argv,
    resolve: resolve,
    available: available,
    icon: icon,
    label: label,
    ICONS: ICONS,
    LABELS: LABELS,
    BINARY: BINARY
  }
}
