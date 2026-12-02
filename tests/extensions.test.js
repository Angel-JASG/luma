#!/usr/bin/env node
// node tests/extensions.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Extensions = loadLibrary("core/Extensions.js")
const Commands = loadLibrary("core/Commands.js")

test("acepta un manifiesto mínimo y permisos conocidos", () => {
  const result = Extensions.validateManifest({
    apiVersion: 1,
    id: "hello",
    title: "Hello",
    permissions: ["files", "process"]
  })
  eq(result.ok, true)
  eq(result.manifest.permissions, ["files", "process"])
})

test("rechaza manifests inválidos y network", () => {
  eq(Extensions.validateManifest(null).ok, false)
  eq(Extensions.validateManifest({ apiVersion: 1, id: "Hello", title: "x" }).ok, false)
  eq(Extensions.validateManifest({ apiVersion: 1, id: "hello", title: "" }).ok, false)
  eq(Extensions.validateManifest({ apiVersion: 1, id: "hello", title: "x", permissions: ["network"] }).ok, false)
  eq(Extensions.validateManifest({ apiVersion: 1, id: "hello", title: "x", permissions: ["files", "root"] }).ok, false)
})

test("valida resultados y limita item", () => {
  eq(Extensions.validateRows([{ title: "ok" }]).ok, true)
  eq(Extensions.validateRows([{ title: "" }]).ok, false)
  eq(Extensions.validateRows([{ title: "x", subtitle: "s", value: "v", item: { a: 1 } }]).ok, true)
  eq(Extensions.validateRows([{ title: "x", item: { a: "x".repeat(9000) } }]).ok, false)
  eq(Extensions.validateRows(null).ok, false)
})

test("valida comandos estáticos con el módulo de comandos", () => {
  const ok = Extensions.validateCommands(
    [{ keyword: "echo", title: "Echo", argv: ["/bin/echo", "hola"] }], Commands)
  eq(ok.ok, true)
  eq(ok.commands.length, 1)

  const bad = Extensions.validateCommands([{ keyword: "echo", title: "Echo", argv: [] }], Commands)
  eq(bad.ok, false)
  eq(Extensions.validateCommands(undefined, Commands).ok, true)
})

summary("extensions.test.js")
