#!/usr/bin/env node

// Runner de una sola extensión. El orquestador lo lanza con --permission y
// solo los --allow-fs-read / --allow-child-process que el manifiesto declare.
// Aquí no hay vm: el aislamiento lo impone Node, no una API cosmética.

const fs = require("fs")
const path = require("path")
const Extensions = require("../core/Extensions.js")
const Commands = require("../core/Commands.js")

const HOME = process.env.HOME || ""
const MAX_TEXT = 65536
const TOKEN = process.env.LUMA_RESULT_TOKEN || ""

function configHome() {
  if (process.env.XDG_CONFIG_HOME) return process.env.XDG_CONFIG_HOME
  if (HOME) return path.join(HOME, ".config")
  return ""
}

function extensionRoot() {
  return path.join(configHome(), "luma", "extensions")
}

// La extensión se carga con require en este mismo proceso: podría redefinir
// JSON.stringify o process.stdout.write. Se capturan antes de cargarla.
const SAFE_STRINGIFY = JSON.stringify
const SAFE_WRITE = process.stdout.write.bind(process.stdout)

function output(value) {
  const json = SAFE_STRINGIFY(value)
  if (TOKEN) SAFE_WRITE("\n" + TOKEN + "\n" + json)
  else SAFE_WRITE(json)
}

function fail(error) {
  output({ ok: false, error: String(error && error.message ? error.message : error) })
  return 1
}

function allowedRoots(directory) {
  const roots = [directory]
  if (!HOME) return roots
  const standard = ["Documents", "Downloads", "Pictures", "Videos", "Desktop"]
  for (const name of standard) {
    const target = path.join(HOME, name)
    try {
      if (fs.existsSync(target)) roots.push(target)
    } catch (error) {
      // Node solo permite comprobar las carpetas que el orquestador autorizó.
    }
  }
  return roots
}

function underRoots(target, roots) {
  const real = fs.realpathSync(target)
  for (const root of roots) {
    const base = fs.realpathSync(root)
    if (real === base || real.startsWith(base + path.sep)) return real
  }
  throw new Error("ruta fuera de las carpetas permitidas")
}

function apiFor(manifest, directory) {
  const permissions = manifest.permissions || []
  const roots = allowedRoots(directory)
  const api = {
    permissions: permissions.slice(),
    log: function() { process.stderr.write(Array.prototype.join.call(arguments, " ") + "\n") }
  }

  if (permissions.indexOf("files") !== -1) {
    api.readText = function(target) {
      const real = underRoots(path.resolve(HOME, String(target)), roots)
      const stat = fs.statSync(real)
      if (!stat.isFile()) throw new Error("no es un archivo")
      if (stat.size > MAX_TEXT) throw new Error("archivo demasiado grande")
      return fs.readFileSync(real, "utf8")
    }
    api.list = function(target) {
      const real = underRoots(path.resolve(HOME, String(target)), roots)
      const stat = fs.statSync(real)
      if (!stat.isDirectory()) throw new Error("no es un directorio")
      return fs.readdirSync(real).slice(0, 256)
    }
  } else {
    api.readText = function() { throw new Error("permiso files no concedido") }
    api.list = function() { throw new Error("permiso files no concedido") }
  }

  if (permissions.indexOf("process") !== -1) {
    api.run = function(argv) {
      if (!Commands.validArgv(argv)) throw new Error("argv inválido")
      // require perezoso: sin --allow-child-process Node lo denegaría igual.
      const child = require("child_process")
      const result = child.spawnSync(argv[0], argv.slice(1), {
        cwd: HOME,
        timeout: 5000,
        maxBuffer: MAX_TEXT,
        encoding: "utf8",
        shell: false
      })
      return {
        ok: result.status === 0,
        code: result.status === null ? -1 : result.status,
        stdout: String(result.stdout || ""),
        stderr: String(result.stderr || ""),
        error: result.error ? String(result.error.message || result.error) : ""
      }
    }
  } else {
    api.run = function() { throw new Error("permiso process no concedido") }
  }

  return api
}

function load(directory, manifest) {
  const api = apiFor(manifest, directory)
  // La extensión no debe contaminar el JSON de stdout.
  console.log = function() { process.stderr.write(Array.prototype.join.call(arguments, " ") + "\n") }
  // Node ya bloquea la red sin --allow-net; se quitan también los globals para
  // que "network denegado" sea explícito en la API.
  global.fetch = undefined
  global.WebSocket = undefined
  global.XMLHttpRequest = undefined
  const extension = require(path.join(directory, "index.js"))
  return { exports: extension, api: api }
}

function query(directory, text) {
  const manifest = Extensions.validateManifest(
    JSON.parse(fs.readFileSync(path.join(directory, "extension.json"), "utf8")))
  if (!manifest.ok) return fail(manifest.error)

  let loaded
  try {
    loaded = load(directory, manifest.manifest)
  } catch (error) {
    return fail(error)
  }

  const rows = []
  try {
    const commands = Extensions.validateCommands(loaded.exports.commands, Commands)
    if (!commands.ok) throw new Error(commands.error)
    for (const row of Commands.match(commands.commands, text)) {
      if (rows.length >= 32) break
      rows.push({
        extensionId: manifest.manifest.id,
        extensionDir: directory,
        title: row.name,
        subtitle: row.subtext,
        value: row.keyword,
        item: { kind: "command", keyword: row.keyword, argv: row.argv }
      })
    }

    if (typeof loaded.exports.onQuery === "function") {
      const result = loaded.exports.onQuery(text, loaded.api)
      const items = result === undefined ? [] : result
      const checked = Extensions.validateRows(items)
      if (!checked.ok) throw new Error(checked.error)
      for (const item of items) {
        if (rows.length >= 32) break
        rows.push({
          extensionId: manifest.manifest.id,
          extensionDir: directory,
          title: item.title,
          subtitle: item.subtitle || "",
          value: item.value || "",
          item: item
        })
      }
    }
  } catch (error) {
    return fail(error)
  }

  output({ ok: true, rows: rows })
  return 0
}

function activate(directory, itemJson) {
  const manifest = Extensions.validateManifest(
    JSON.parse(fs.readFileSync(path.join(directory, "extension.json"), "utf8")))
  if (!manifest.ok) return fail(manifest.error)

  let item
  try {
    item = JSON.parse(itemJson || "{}")
  } catch (error) {
    return fail("item inválido")
  }

  let loaded
  try {
    loaded = load(directory, manifest.manifest)
  } catch (error) {
    return fail(error)
  }

  try {
    if (item.kind === "command") {
      if (manifest.manifest.permissions.indexOf("process") === -1)
        throw new Error("permiso process no concedido")
      if (!Commands.validArgv(item.argv)) throw new Error("argv inválido")
      const result = loaded.api.run(item.argv)
      if (!result.ok) throw new Error(result.error || result.stderr || "el comando falló")
      output({ ok: true })
      return 0
    }

    if (typeof loaded.exports.onActivate !== "function")
      throw new Error("la extensión no implementa onActivate")
    loaded.exports.onActivate(item, loaded.api)
    output({ ok: true })
    return 0
  } catch (error) {
    return fail(error)
  }
}

function main(argv) {
  const mode = argv[0]
  const directory = path.resolve(String(argv[1] || ""))
  if (!configHome()) return fail("HOME no está definido")
  if (!directory.startsWith(extensionRoot() + path.sep)) return fail("extensión fuera de luma/extensions")
  if (mode === "query") return query(directory, String(argv[2] || ""))
  if (mode === "activate") return activate(directory, String(argv[2] || "{}"))
  return fail("modo desconocido")
}

process.exitCode = main(process.argv.slice(2))
