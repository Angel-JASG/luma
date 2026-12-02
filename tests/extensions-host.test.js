#!/usr/bin/env node
// node tests/extensions-host.test.js

const fs = require("fs")
const os = require("os")
const path = require("path")
const { spawnSync } = require("child_process")
const { test, eq, summary } = require("./harness")

const ROOT = path.join(__dirname, "..")
const HOST = path.join(ROOT, "scripts", "extensions-host.js")
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), "luma-ext-"))
const HOME = path.join(TMP, "home")
const CONFIG = path.join(HOME, ".config")
const EXT = path.join(CONFIG, "luma", "extensions")

function write(file, content) {
  fs.mkdirSync(path.dirname(file), { recursive: true })
  fs.writeFileSync(file, content)
}

function run(args) {
  const result = spawnSync(process.execPath, [HOST].concat(args), {
    env: {
      HOME: HOME,
      XDG_CONFIG_HOME: CONFIG,
      PATH: process.env.PATH
    },
    encoding: "utf8"
  })
  let json = null
  try {
    json = JSON.parse(result.stdout)
  } catch (error) {
    json = null
  }
  return { status: result.status, json: json, stdout: result.stdout, stderr: result.stderr }
}

function setup() {
  fs.mkdirSync(HOME, { recursive: true })
  fs.mkdirSync(path.join(HOME, "Documents"), { recursive: true })
  fs.writeFileSync(path.join(HOME, "Documents", "secret.txt"), "secreto")
  fs.writeFileSync(path.join(HOME, "root-secret.txt"), "no permitido")
  write(path.join(EXT, "hello", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "hello", title: "Hello", permissions: ["files", "process"]
  }))
  write(path.join(EXT, "hello", "index.js"), `
    module.exports = {
      onQuery: function(text, api) {
        return [
          { title: "Hello " + text, subtitle: typeof fetch, value: "hello", item: { text: text } },
          { title: "Read", subtitle: api.readText("Documents/secret.txt"), value: "file" }
        ]
      },
      commands: [
        { keyword: "echo", title: "Echo", argv: ["/bin/echo", "hola"] }
      ],
      onActivate: function(item) {
        if (!item.item || item.item.text !== "hello") throw new Error("item incorrecto")
      }
    }
  `)
  write(path.join(EXT, "noproc", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "noproc", title: "No process", permissions: []
  }))
  write(path.join(EXT, "noproc", "index.js"), `
    module.exports = {
      onActivate: function() {
        require("child_process").execSync("true")
      }
    }
  `)
  write(path.join(EXT, "nofiles", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "nofiles", title: "No files", permissions: []
  }))
  write(path.join(EXT, "nofiles", "index.js"), `
    module.exports = {
      onQuery: function(text, api) { return [{ title: api.readText("Documents/secret.txt") }] }
    }
  `)
  write(path.join(EXT, "bad", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "bad", title: ""
  }))
  write(path.join(EXT, "traversal", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "traversal", title: "Traversal", permissions: ["files"]
  }))
  write(path.join(EXT, "traversal", "index.js"), `
    module.exports = {
      onQuery: function(text, api) { return [{ title: api.readText("root-secret.txt") }] }
    }
  `)
}

try {
  setup()

  test("query combina extensiones y respeta files", () => {
    const result = run(["query", "hello"])
    eq(result.status, 0)
    eq(result.json.ok, true)
    eq(result.json.rows.length, 2)
    eq(result.json.rows[0].title, "Hello hello")
    eq(result.json.rows[0].subtitle, "undefined")
    eq(result.json.rows[1].subtitle, "secreto")
    const ids = result.json.errors.map(error => error.id).sort()
    eq(ids.indexOf("nofiles") !== -1, true)
    eq(ids.indexOf("bad") !== -1, true)
  })

  test("onActivate recibe el resultado completo", () => {
    const query = run(["query", "hello"])
    const row = query.json.rows.filter(item => item.title === "Hello hello")[0]
    const activated = run(["activate", row.extensionDir, JSON.stringify(row.item)])
    eq(activated.status, 0)
    eq(activated.json.ok, true)
  })

  test("command estático y activate con process", () => {
    const query = run(["query", "echo"])
    eq(query.status, 0)
    const row = query.json.rows.filter(item => item.title === "Echo")[0]
    eq(!!row, true)
    const activated = run(["activate", row.extensionDir, JSON.stringify(row.item)])
    eq(activated.status, 0)
    eq(activated.json.ok, true)
  })

  test("sin process no puede lanzar", () => {
    const dir = path.join(EXT, "noproc")
    const activated = run(["activate", dir, "{}"])
    eq(activated.status, 1)
    eq(activated.json.ok, false)
    eq(activated.json.error.length > 0, true)
  })

  test("sin files no puede leer y el error no rompe query", () => {
    const result = run(["query", "hello"])
    const nofiles = result.json.errors.filter(error => error.id === "nofiles")[0]
    eq(!!nofiles, true)
    eq(nofiles.error.indexOf("files") !== -1, true)

    const traversal = result.json.errors.filter(error => error.id === "traversal")[0]
    eq(!!traversal, true)
    eq(traversal.error.indexOf("fuera") !== -1 || traversal.error.indexOf("restricted") !== -1, true)
  })

  test("activate rechaza un directorio fuera del árbol", () => {
    const result = run(["activate", "/tmp", "{}"])
    eq(result.status, 1)
    eq(result.json.ok, false)
  })
} finally {
  fs.rmSync(TMP, { recursive: true, force: true })
}

summary("extensions-host.test.js")
