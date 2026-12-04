#!/usr/bin/env node
// node tests/agents.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Agents = loadLibrary("core/Agents.js")

test("acepta nombres de binario normales", () => {
  eq(Agents.binary("opencode"), "opencode")
  eq(Agents.binary("claude-code"), "claude-code")
  eq(Agents.binary("pi"), "pi")
})

test("rechaza rutas, guiones iniciales y puntos", () => {
  eq(Agents.binary(""), "")
  eq(Agents.binary("."), "")
  eq(Agents.binary(".."), "")
  eq(Agents.binary("-e"), "")
  eq(Agents.binary("../opencode"), "")
  eq(Agents.binary("/usr/bin/opencode"), "")
  eq(Agents.binary("opencode --auto"), "")
})

test("opencode recibe el prompt por su bandera", () => {
  eq(Agents.argv("opencode", "analiza esto"),
    ["omarchy-launch-terminal", "opencode", "--prompt", "analiza esto"])
  eq(Agents.argv("grok", "hola"),
    ["omarchy-launch-terminal", "grok", "hola"])
  eq(Agents.argv("-e", "hola"), [])
})

test("resuelve el agente default y valida el binario", () => {
  eq(Agents.resolve("default", "claude"), "claude")
  eq(Agents.resolve("opencode", "claude"), "opencode")
  eq(Agents.resolve("default", ""), "")
  eq(Agents.resolve("default", "../opencode"), "")
  eq(Agents.resolve(false, "claude"), "")
})

test("iconos y etiquetas de agentes", () => {
  eq(Agents.icon("opencode"), "opencode.svg")
  eq(Agents.icon("claude-code"), "claude.svg")
  eq(Agents.icon("codex"), "codex.svg")
  eq(Agents.icon("gemini"), "gemini.svg")
  eq(Agents.icon("desconocido"), "")
  eq(Agents.label("gemini"), "Gemini")
  eq(Agents.label("default"), "")
})

test("disponibilidad según el sondeo", () => {
  eq(Agents.available("claude", "", {}), true)
  eq(Agents.available("claude", "", null), true)
  eq(Agents.available("claude", "", { claude: false }), false)
  eq(Agents.available("claude", "", { claude: true }), true)
  eq(Agents.available("claude", "", { claude: null }), true)
  eq(Agents.available("default", "codex", {}), true)
  eq(Agents.available("default", "codex", undefined), true)
  eq(Agents.available("default", "", {}), false)
})

summary("agents.test.js")
