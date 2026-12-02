#!/usr/bin/env node

// Host de extensiones de Luma. Corre en un proceso Node aparte: Luma nunca
// evalúa index.js dentro del shell. El proceso habla JSON por stdout y stderr.
//
// Uso:
//   node scripts/extensions-host.js query <texto>
//   node scripts/extensions-host.js activate <directorio> <item-json>
//
// Permisos: files y process. network no se expone. No es un sandbox del
// sistema operativo; el proceso corre como el usuario y el límite es la API.

const fs = require("fs")
const path = require("path")
const vm = require("vm")
const { spawnSync } = require("child_process")
const Extensions = require("../core/Extensions.js")
const Commands = require("../core/Commands.js")

const HOME = process.env.HOME || ""
const MAX_TEXT = 65536
const MAX_ROWS = 64

function configHome() {
  if (process.env.XDG_CONFIG_HOME) return process.env.XDG_CONFIG_HOME
  if (HOME) return path.join(HOME, ".config")
  return ""
}

function extensionRoot() {
  return path.join(configHome(), "luma", "extensions")
}

function out(value) {
  process.stdout.write(JSON.stringify(value))
}

function log(value) {
  process.stderr.write(String(value) + "\n")
}

function underHome(target) {
  if (!HOME) throw new Error("HOME no está definido")
  const home = fs.realpathSync(HOME)
  const real = fs.realpathSync(target)
  if (real !== home && !real.startsWith(home + path.sep)) throw new Error("ruta fuera de HOME")
  return real
}

function apiFor(manifest) {
  const api = {
    permissions: manifest.permissions.slice(),
    log: function() { log(Array.prototype.join.call(arguments, " ")) }
  }

  if (manifest.permissions.indexOf("files") !== -1) {
    api.readText = function(target) {
      const real = underHome(path.resolve(HOME, String(target)))
      const stat = fs.statSync(real)
      if (!stat.isFile()) throw new Error("no es un archivo")
      if (stat.size > MAX_TEXT) throw new Error("archivo demasiado grande")
      return fs.readFileSync(real, "utf8")
    }
    api.list = function(target) {
      const real = underHome(path.resolve(HOME, String(target)))
      const stat = fs.statSync(real)
      if (!stat.isDirectory()) throw new Error("no es un directorio")
      return fs.readdirSync(real).slice(0, 256)
    }
  }

  if (manifest.permissions.indexOf("process") !== -1) {
    api.run = function(argv) {
      if (!Commands.validArgv(argv)) throw new Error("argv inválido")
      try {
        const result = spawnSync(argv[0], argv.slice(1), {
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
          stderr: String(result.stderr || "")
        }
      } catch (error) {
        return { ok: false, code: -1, stdout: "", stderr: String(error.message || error) }
      }
    }
  } else {
    // Sin permiso process la extensión no puede lanzar nada. La función existe
    // para que el error sea explícito, no un TypeError confuso.
    api.run = function() {
      throw new Error("permiso process no concedido")
    }
  }

  return api
}

function loadExtension(directory, manifest) {
  const index = path.join(directory, "index.js")
  const code = fs.readFileSync(index, "utf8")
  const module = { exports: {} }
  const api = apiFor(manifest)
  const sandbox = {
    module: module,
    exports: module.exports,
    api: api,
    console: { log: log, error: log, warn: log }
  }
  vm.createContext(sandbox)
  vm.runInContext(code, sandbox, { timeout: 1000, filename: index })
  return { exports: module.exports, api: api }
}

function scan() {
  const root = extensionRoot()
  if (!fs.existsSync(root)) return []
  const found = []
  for (const name of fs.readdirSync(root).sort()) {
    const directory = path.join(root, name)
    let stat
    try {
      stat = fs.lstatSync(directory)
    } catch (error) {
      continue
    }
    if (!stat.isDirectory() || stat.isSymbolicLink()) continue
    const manifestPath = path.join(directory, "extension.json")
    let raw
    try {
      if (fs.lstatSync(manifestPath).isSymbolicLink()) {
        found.push({ directory: directory, error: "extension.json es un symlink" })
        continue
      }
      raw = fs.readFileSync(manifestPath, "utf8")
    } catch (error) {
      found.push({ directory: directory, error: "falta extension.json" })
      continue
    }
    let manifest
    try {
      manifest = JSON.parse(raw)
    } catch (error) {
      found.push({ directory: directory, error: "extension.json no es JSON" })
      continue
    }
    const checked = Extensions.validateManifest(manifest)
    if (!checked.ok) {
      found.push({ directory: directory, error: checked.error })
      continue
    }
    if (checked.manifest.id !== name) {
      found.push({ directory: directory, error: "el id debe coincidir con el directorio" })
      continue
    }
    const indexPath = path.join(directory, "index.js")
    if (!fs.existsSync(indexPath)) {
      found.push({ directory: directory, error: "falta index.js" })
      continue
    }
    if (fs.lstatSync(indexPath).isSymbolicLink()) {
      found.push({ directory: directory, error: "index.js es un symlink" })
      continue
    }
    found.push({ directory: directory, manifest: checked.manifest })
  }
  return found
}

function query(text) {
  const rows = []
  const errors = []

  for (const extension of scan()) {
    if (extension.error) {
      errors.push({ id: path.basename(extension.directory), error: extension.error })
      continue
    }
    let loaded
    try {
      loaded = loadExtension(extension.directory, extension.manifest)
    } catch (error) {
      errors.push({ id: extension.manifest.id, error: String(error.message || error) })
      continue
    }

    try {
      const commands = Extensions.validateCommands(loaded.exports.commands, Commands)
      if (!commands.ok) throw new Error(commands.error)
      const staticRows = Commands.match(commands.commands, text)
      for (const row of staticRows) {
        if (rows.length >= MAX_ROWS) break
        rows.push({
          extensionId: extension.manifest.id,
          extensionDir: extension.directory,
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
          if (rows.length >= MAX_ROWS) break
          rows.push({
            extensionId: extension.manifest.id,
            extensionDir: extension.directory,
            title: item.title,
            subtitle: item.subtitle || "",
            value: item.value || "",
            item: item
          })
        }
      }
    } catch (error) {
      errors.push({ id: extension.manifest.id, error: String(error.message || error) })
    }
  }

  out({ ok: true, rows: rows, errors: errors })
  return 0
}

function activate(directory, itemJson) {
  const manifestPath = path.join(directory, "extension.json")
  let manifest
  try {
    manifest = JSON.parse(fs.readFileSync(manifestPath, "utf8"))
  } catch (error) {
    out({ ok: false, error: "no se pudo leer extension.json" })
    return 1
  }
  const checked = Extensions.validateManifest(manifest)
  if (!checked.ok) {
    out({ ok: false, error: checked.error })
    return 1
  }

  let item
  try {
    item = JSON.parse(itemJson || "{}")
  } catch (error) {
    out({ ok: false, error: "item inválido" })
    return 1
  }

  let loaded
  try {
    loaded = loadExtension(directory, checked.manifest)
  } catch (error) {
    out({ ok: false, error: String(error.message || error) })
    return 1
  }

  try {
    if (item.kind === "command") {
      if (checked.manifest.permissions.indexOf("process") === -1)
        throw new Error("permiso process no concedido")
      if (!Commands.validArgv(item.argv)) throw new Error("argv inválido")
      const result = loaded.api.run(item.argv)
      if (!result.ok) throw new Error(result.stderr || "el comando falló")
      out({ ok: true })
      return 0
    }

    if (typeof loaded.exports.onActivate !== "function")
      throw new Error("la extensión no implementa onActivate")
    loaded.exports.onActivate(item, loaded.api)
    out({ ok: true })
    return 0
  } catch (error) {
    out({ ok: false, error: String(error.message || error) })
    return 1
  }
}

function main(argv) {
  const mode = argv[0]
  if (mode === "query") return query(argv[1] || "")
  if (mode === "activate") return activate(String(argv[1] || ""), String(argv[2] || "{}"))
  out({ ok: false, error: "uso: extensions-host.js query <texto> | activate <dir> <item-json>" })
  return 1
}

process.exitCode = main(process.argv.slice(2))
