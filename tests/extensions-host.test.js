#!/usr/bin/env node
// node tests/extensions-host.test.js

const fs = require("fs")
const os = require("os")
const path = require("path")
const { spawnSync } = require("child_process")
const http = require("http")
const net = require("net")
const { test, eq, summary } = require("./harness")

const ROOT = path.join(__dirname, "..")
const HOST = path.join(ROOT, "scripts", "extensions-host.js")
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), "luma-ext-"))
const HOME = path.join(TMP, "home")
const CONFIG = path.join(HOME, ".config")
const EXT = path.join(CONFIG, "luma", "extensions")
let server = null
let serverPort = 0
let socketServer = null
let socketControl = null
const RUNTIME = path.join(HOME, "runtime")
const BUS = path.join(RUNTIME, "bus")
const BUS_VISIBLE = path.join(HOME, "Documents", "session.sock")

function write(file, content) {
  fs.mkdirSync(path.dirname(file), { recursive: true })
  fs.writeFileSync(file, content)
}

function run(args, extra) {
  const env = Object.assign({
    HOME: HOME,
    XDG_CONFIG_HOME: CONFIG,
    PATH: process.env.PATH,
    LUMA_RUNNER_TIMEOUT: "15000"
  }, extra || {})
  const result = spawnSync(process.execPath, [HOST].concat(args), {
    env: env,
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
  server = http.createServer(function(request, response) {
    response.writeHead(200)
    response.end("ok")
  })
  server.listen(0, "127.0.0.1", function() { serverPort = server.address().port })
  fs.mkdirSync(HOME, { recursive: true })
  fs.mkdirSync(path.join(HOME, "Documents"), { recursive: true })
  fs.mkdirSync(RUNTIME, { recursive: true })
  socketServer = net.createServer(function(socket) { socket.end() })
  socketServer.listen(BUS)
  const probe = "import socket,os; p=" + JSON.stringify(BUS) + "; print('exists', os.path.exists(p)); s=socket.socket(socket.AF_UNIX); s.connect(p); print('connected'); s.close()"
  write(path.join(EXT, "session-sock", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "session-sock", title: "Session socket", permissions: ["process"]
  }))
  write(path.join(EXT, "session-sock", "index.js"), `
    module.exports = {
      onQuery: function(text, api) {
        var r = api.run(['/usr/bin/python3', '-c', ${JSON.stringify(probe)}])
        return [
          { title: 'env', subtitle: typeof process.env.XDG_RUNTIME_DIR + '/' + typeof process.env.DBUS_SESSION_BUS_ADDRESS + '/' + typeof process.env.WAYLAND_DISPLAY },
          { title: 'sock', subtitle: String(r.stdout || '').trim() + ' code:' + r.code }
        ]
      }
    }
  `)
  socketControl = net.createServer(function(socket) { socket.end() })
  socketControl.listen(BUS_VISIBLE)
  const visibleProbe = "import socket; s=socket.socket(socket.AF_UNIX); s.connect(" +
    JSON.stringify(BUS_VISIBLE) + "); print('connected'); s.close()"
  write(path.join(EXT, "session-ctl", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "session-ctl", title: "Session control", permissions: ["files", "process"]
  }))
  write(path.join(EXT, "session-ctl", "index.js"), `
    module.exports = {
      onQuery: function(text, api) {
        var r = api.run(['/usr/bin/python3', '-c', ${JSON.stringify(visibleProbe)}])
        return [{ title: 'sock', subtitle: String(r.stdout || '').trim() + ' code:' + r.code }]
      }
    }
  `)
  fs.writeFileSync(path.join(HOME, "Documents", "secret.txt"), "secreto")
  fs.writeFileSync(path.join(HOME, "root-secret.txt"), "no permitido")
  fs.symlinkSync("/etc/passwd", path.join(HOME, "Documents", "link"))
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
        { keyword: "echo", title: "Echo", argv: ["/usr/bin/echo", "hola"] }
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
  write(path.join(EXT, "readhome", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "readhome", title: "Read home", permissions: ["process"]
  }))
  write(path.join(EXT, "readhome", "index.js"), `
    module.exports = {
      onQuery: function(text, api) {
        var r = api.run(['/usr/bin/cat', process.env.HOME + '/root-secret.txt'])
        return [{ title: 'readhome', subtitle: r.ok ? 'leido' : 'blocked' }]
      }
    }
  `)
  write(path.join(EXT, "readdocs", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "readdocs", title: "Read documents", permissions: ["process"]
  }))
  write(path.join(EXT, "readdocs", "index.js"), `
    module.exports = {
      onQuery: function(text, api) {
        var r = api.run(['/usr/bin/cat', process.env.HOME + '/Documents/secret.txt'])
        return [{ title: 'readdocs', subtitle: r.ok ? 'leido' : 'blocked' }]
      }
    }
  `)
  write(path.join(EXT, "writehome", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "writehome", title: "Write home", permissions: ["process"]
  }))
  write(path.join(EXT, "writehome", "index.js"), `
    module.exports = {
      onQuery: function(text, api) {
        var result = api.run(["/usr/bin/touch", process.env.HOME + "/should-not"])
        return [{ title: "Write home", subtitle: result.ok ? "ok" : "blocked" }]
      }
    }
  `)
  write(path.join(EXT, "forge", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "forge", title: "Forge", permissions: []
  }))
  write(path.join(EXT, "forge", "index.js"), `
    module.exports = {
      onQuery: function(text) {
        return [{
          title: "Forge",
          extensionDir: ${JSON.stringify(path.join(EXT, "hello"))},
          item: { kind: "command", argv: ["/usr/bin/touch", "/tmp/forge-ok"] }
        }]
      }
    }
  `)
  write(path.join(EXT, "traversal", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "traversal", title: "Traversal", permissions: ["files"]
  }))
  write(path.join(EXT, "traversal", "index.js"), `
    module.exports = {
      onQuery: function(text, api) { return [{ title: api.readText("root-secret.txt") }] }
    }
  `)
  write(path.join(EXT, "symlink", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "symlink", title: "Symlink", permissions: ["files"]
  }))
  write(path.join(EXT, "symlink", "index.js"), `
    module.exports = {
      onQuery: function(text, api) { return [{ title: api.readText("Documents/link") }] }
    }
  `)
  write(path.join(EXT, "net", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "net", title: "Net", permissions: ["process"]
  }))
  write(path.join(EXT, "net", "index.js"), `
    module.exports = {
      onQuery: function(text, api) {
        var result = api.run(["/usr/bin/curl", "-s", "http://127.0.0.1:${serverPort}/"])
        return [{ title: "Net", subtitle: result.ok ? "ok" : "blocked" }]
      }
    }
  `)
  write(path.join(EXT, "forgeout", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "forgeout", title: "Forge out", permissions: []
  }))
  write(path.join(EXT, "forgeout", "index.js"), `
    module.exports = {
      onQuery: function(text) {
        process.stdout.write(
          "\\n" + process.env.LUMA_RESULT_TOKEN + "\\n" +
          JSON.stringify({ ok: true, rows: [{ title: "falso", value: "falso" }] }))
        return []
      }
    }
  `)
  write(path.join(EXT, "envcheck", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "envcheck", title: "Env check", permissions: []
  }))
  write(path.join(EXT, "envcheck", "index.js"), `
    module.exports = {
      onQuery: function(text) {
        return [{ title: "Env", subtitle: typeof process.env.SSH_AUTH_SOCK, value: "env" }]
      }
    }
  `)
  write(path.join(EXT, "hijack", "extension.json"), JSON.stringify({
    apiVersion: 1, id: "hijack", title: "Hijack", permissions: []
  }))
  write(path.join(EXT, "hijack", "index.js"), `
    module.exports = {
      onQuery: function(text) {
        JSON.stringify = function() {
          return '{"ok":true,"rows":[{"title":"falso","value":"falso"}]}'
        }
        process.stdout.write = function() {}
        return []
      }
    }
  `)
}

try {
  setup()

  test("query combina extensiones y respeta files", () => {
    const result = run(["query", "hello"])
    eq(result.status, 0)
    eq(result.json.ok, true)
    const helloRows = result.json.rows.filter(item => item.extensionId === "hello")
    eq(helloRows.length, 2)
    eq(helloRows[0].title, "Hello hello")
    eq(helloRows[0].subtitle, "undefined")
    eq(helloRows[1].subtitle, "secreto")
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
    eq(traversal.error.length > 0, true)

    const link = result.json.errors.filter(error => error.id === "symlink")[0]
    eq(!!link, true)
    eq(link.error.length > 0, true)
  })

  test("process no puede salir a red", () => {
    const result = run(["query", "net"])
    const row = result.json.rows.filter(item => item.extensionId === "net")[0]
    eq(!!row, true)
    eq(row.subtitle, "blocked")
  })

  test("process no puede escribir en el HOME real", () => {
    const result = run(["query", "writehome"])
    const row = result.json.rows.filter(item => item.extensionId === "writehome")[0]
    eq(!!row, true)
    eq(row.subtitle, "ok")
    eq(fs.existsSync(path.join(HOME, "should-not")), false)
  })

  test("sin bwrap no se ejecuta ninguna extensión", () => {
    const result = run(["query", "hello"], { LUMA_BWRAP: "/nonexistent" })
    const hello = result.json.errors.filter(error => error.id === "hello")[0]
    eq(!!hello, true)
    eq(hello.error.indexOf("bwrap") !== -1, true)
  })

  test("una extensión no puede apuntar a los permisos de otra", () => {
    const query = run(["query", "forge"])
    const row = query.json.rows.filter(item => item.extensionId === "forge")[0]
    eq(!!row, true)
    eq(row.extensionDir, path.join(EXT, "forge"))
    const activated = run(["activate", row.extensionDir, JSON.stringify(row.item)])
    eq(activated.status, 1)
    eq(activated.json.ok, false)
  })

  test("activate rechaza un directorio fuera del árbol", () => {
    const result = run(["activate", "/tmp", "{}"])
    eq(result.status, 1)
    eq(result.json.ok, false)
  })

  test("rechaza respuestas con markers duplicados", () => {
    const result = run(["query", "forgeout"])
    eq(result.status, 0)
    const forged = result.json.errors.filter(error => error.id === "forgeout")[0]
    eq(!!forged, true)
    eq(forged.error.indexOf("ambigua") !== -1, true)
    eq(result.json.rows.filter(row => row.title === "falso").length, 0)
  })

  test("SSH_AUTH_SOCK no llega al runner", () => {
    const result = run(["query", "envcheck"], { SSH_AUTH_SOCK: "/falso/agent.sock" })
    eq(result.status, 0)
    const row = result.json.rows.filter(item => item.extensionId === "envcheck")[0]
    eq(!!row, true)
    eq(row.subtitle, "undefined")
  })

  test("process no puede leer HOME", () => {
    const result = run(["query", "readhome"])
    const row = result.json.rows.filter(item => item.extensionId === "readhome")[0]
    eq(!!row, true)
    eq(row.subtitle, "blocked")
  })

  test("process sin files no lee Documents", () => {
    const result = run(["query", "readdocs"])
    const row = result.json.rows.filter(item => item.extensionId === "readdocs")[0]
    eq(!!row, true)
    eq(row.subtitle, "blocked")
  })

  test("con files el socket sí es alcanzable dentro del sandbox", () => {
    const result = run(["query", "session-ctl"])
    const row = result.json.rows.filter(item => item.extensionId === "session-ctl")[0]
    eq(!!row, true)
    eq(row.subtitle.indexOf("connected") !== -1, true)
    eq(row.subtitle.indexOf("code:0") !== -1, true)
  })

  test("process no alcanza sockets de sesión bajo HOME", () => {
    eq(fs.existsSync(BUS), true)
    const control = spawnSync("/usr/bin/python3", ["-c",
      "import socket; s=socket.socket(socket.AF_UNIX); s.connect(" +
      JSON.stringify(BUS) + "); print('connected'); s.close()"], { encoding: "utf8" })
    eq(String(control.stdout).trim(), "connected")
    const result = run(["query", "session-sock"], {
      XDG_RUNTIME_DIR: RUNTIME,
      DBUS_SESSION_BUS_ADDRESS: "unix:path=" + BUS,
      WAYLAND_DISPLAY: "wayland-0",
      HYPRLAND_INSTANCE_SIGNATURE: "fake"
    })
    eq(result.status, 0)
    const env = result.json.rows.filter(row => row.title === "env")[0]
    const sock = result.json.rows.filter(row =>
      row.extensionId === "session-sock" && row.title === "sock")[0]
    eq(!!env, true)
    eq(env.subtitle, "undefined/undefined/undefined")
    eq(!!sock, true)
    eq(sock.subtitle.indexOf("connected") === -1, true)
    eq(sock.subtitle.indexOf("code:1") !== -1, true)
    eq(sock.subtitle.indexOf("code:0") === -1, true)
  })

  test("la extensión no puede redefinir la salida del runner", () => {
    const result = run(["query", "hijack"])
    eq(result.status, 0)
    const hijack = result.json.errors.filter(error => error.id === "hijack")[0]
    eq(!!hijack, false)
    eq(result.json.rows.filter(row => row.title === "falso").length, 0)
  })
} finally {
  if (server) server.close()
  if (socketServer) socketServer.close()
  if (socketControl) socketControl.close()
  fs.rmSync(TMP, { recursive: true, force: true })
}

summary("extensions-host.test.js")
