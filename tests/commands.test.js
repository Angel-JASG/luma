#!/usr/bin/env node
// node tests/commands.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Commands = loadLibrary("core/Commands.js")

test("parsea comandos válidos", () => {
  const result = Commands.parse({
    commands: [
      { keyword: "ip", title: "Mi IP", argv: ["curl", "-s", "ifconfig.me"] },
      { keyword: "saludo", title: "Saludo", argv: ["/bin/echo", "hola"] }
    ]
  })
  eq(result.ok, true)
  eq(result.commands.length, 2)
  eq(result.commands[0].argv, ["curl", "-s", "ifconfig.me"])
})

test("rechaza keyword, argv y estructura inválidos", () => {
  eq(Commands.parse({}).ok, false)
  eq(Commands.parse({ commands: [{ keyword: "con espacio", title: "x", argv: ["true"] }] }).ok, false)
  eq(Commands.parse({ commands: [{ keyword: "x", title: "", argv: ["true"] }] }).ok, false)
  eq(Commands.parse({ commands: [{ keyword: "x", title: "x", argv: [] }] }).ok, false)
  eq(Commands.parse({ commands: [{ keyword: "x", title: "x", argv: ["true", 5] }] }).ok, false)
})

test("match exacto de keyword", () => {
  const commands = [
    { keyword: "ip", title: "Mi IP", argv: ["curl"] },
    { keyword: "ipsum", title: "Otro", argv: ["true"] }
  ]
  eq(Commands.match(commands, "i").length, 0)
  eq(Commands.match(commands, "ip").length, 1)
  eq(Commands.match(commands, "ips").length, 0)
  eq(Commands.match(commands, "ip algo").length, 1)
  eq(Commands.match(commands, "").length, 0)
  eq(Commands.match(commands, "zz").length, 0)
})

summary("commands.test.js")
