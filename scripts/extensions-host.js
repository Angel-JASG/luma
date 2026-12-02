#!/usr/bin/env node

// Orquestador de extensiones. No carga código de usuario: valida manifiestos y
// lanza un runner por extensión con el modelo de permisos de Node. Sin
// --allow-net y sin --allow-child-process salvo que el manifiesto lo declare.

const fs = require("fs")
const path = require("path")
const crypto = require("crypto")
const { spawnSync } = require("child_process")
const Extensions = require("../core/Extensions.js")

const ROOT = path.resolve(__dirname, "..")
const RUNNER = path.join(__dirname, "extension-runner.js")
const HOME = process.env.HOME || ""
const MAX_ROWS = 64
const RUNNER_TIMEOUT = 3000
const PERMISSION_FLAG = process.allowedNodeEnvironmentFlags.has("--permission")
  ? "--permission" : "--experimental-permission"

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

function error(value) {
  process.stderr.write(String(value) + "\n")
}

function allowedRoots(directory) {
  const roots = [directory]
  if (!HOME) return roots
  const standard = ["Documents", "Downloads", "Pictures", "Videos", "Desktop"]
  for (const name of standard) {
    const target = path.join(HOME, name)
    if (fs.existsSync(target)) roots.push(target)
  }
  return roots
}

function findExtension(directory) {
  const root = extensionRoot()
  if (!root || !HOME) throw new Error("HOME o XDG_CONFIG_HOME no está definido")
  if (!fs.existsSync(directory)) throw new Error("la extensión no existe")
  if (fs.lstatSync(directory).isSymbolicLink()) throw new Error("el directorio es un symlink")

  const realRoot = fs.realpathSync(root)
  const realDirectory = fs.realpathSync(directory)
  if (!realDirectory.startsWith(realRoot + path.sep)) throw new Error("extensión fuera de luma/extensions")

  const name = path.basename(realDirectory)
  const manifestPath = path.join(realDirectory, "extension.json")
  if (!fs.existsSync(manifestPath)) throw new Error("falta extension.json")
  if (fs.lstatSync(manifestPath).isSymbolicLink()) throw new Error("extension.json es un symlink")

  let manifest
  try {
    manifest = JSON.parse(fs.readFileSync(manifestPath, "utf8"))
  } catch (cause) {
    throw new Error("extension.json no es JSON")
  }
  const checked = Extensions.validateManifest(manifest)
  if (!checked.ok) throw new Error(checked.error)
  if (checked.manifest.id !== name) throw new Error("el id debe coincidir con el directorio")

  const index = path.join(realDirectory, "index.js")
  if (!fs.existsSync(index)) throw new Error("falta index.js")
  if (fs.lstatSync(index).isSymbolicLink()) throw new Error("index.js es un symlink")

  return { directory: realDirectory, manifest: checked.manifest }
}

function scan() {
  const root = extensionRoot()
  if (!root || !fs.existsSync(root)) return []
  const found = []
  for (const name of fs.readdirSync(root).sort()) {
    const directory = path.join(root, name)
    try {
      if (fs.lstatSync(directory).isSymbolicLink()) throw new Error("el directorio es un symlink")
      found.push(findExtension(directory))
    } catch (cause) {
      found.push({ directory: directory, error: String(cause.message || cause) })
    }
  }
  return found
}

function runnerEnv(token) {
  const env = {
    HOME: HOME,
    PATH: process.env.PATH || "",
    LANG: process.env.LANG || "",
    LC_ALL: process.env.LC_ALL || "",
    XDG_CONFIG_HOME: configHome(),
    XDG_RUNTIME_DIR: process.env.XDG_RUNTIME_DIR || "",
    LUMA_RESULT_TOKEN: token
  }
  return env
}

function runRunner(mode, directory, payload, manifest) {
  const flags = [
    PERMISSION_FLAG,
    "--max-old-space-size=128",
    "--allow-fs-read=" + ROOT,
    "--allow-fs-read=" + directory
  ]
  if (manifest.permissions.indexOf("files") !== -1) {
    for (const root of allowedRoots(directory)) flags.push("--allow-fs-read=" + root)
  }
  if (manifest.permissions.indexOf("process") !== -1) flags.push("--allow-child-process")
  flags.push(RUNNER, mode, directory, payload)

  const token = crypto.randomBytes(16).toString("hex")
  const result = spawnSync(process.execPath, flags, {
    env: runnerEnv(token),
    timeout: RUNNER_TIMEOUT,
    maxBuffer: 65536,
    encoding: "utf8"
  })
  if (result.error) return { ok: false, error: String(result.error.message || result.error) }

  const marker = "\n" + token + "\n"
  const output = String(result.stdout || "")
  const at = output.lastIndexOf(marker)
  if (at === -1) {
    return {
      ok: false,
      error: "sin respuesta JSON" + (result.stderr ? ": " + String(result.stderr).trim() : "")
    }
  }
  try {
    return { ok: true, value: JSON.parse(output.slice(at + marker.length)) }
  } catch (cause) {
    return { ok: false, error: "JSON inválido del runner" }
  }
}

function query(text) {
  const rows = []
  const errors = []
  for (const extension of scan()) {
    if (extension.error) {
      errors.push({ id: path.basename(extension.directory), error: extension.error })
      continue
    }
    const result = runRunner("query", extension.directory, text, extension.manifest)
    if (!result.ok || !result.value.ok || !Array.isArray(result.value.rows)) {
      errors.push({
        id: extension.manifest.id,
        error: result.ok ? (result.value.error || "respuesta sin rows") : result.error
      })
      continue
    }
    for (const row of result.value.rows) {
      if (rows.length >= MAX_ROWS) break
      rows.push(row)
    }
  }
  out({ ok: true, rows: rows, errors: errors })
  return 0
}

function activate(directory, itemJson) {
  let extension
  try {
    extension = findExtension(path.resolve(String(directory || "")))
  } catch (cause) {
    out({ ok: false, error: String(cause.message || cause) })
    return 1
  }
  const result = runRunner("activate", extension.directory, itemJson, extension.manifest)
  if (!result.ok) {
    out({ ok: false, error: result.error })
    return 1
  }
  out(result.value)
  return result.value.ok ? 0 : 1
}

function main(argv) {
  const mode = argv[0]
  if (!configHome() || !HOME) {
    out({ ok: false, error: "HOME o XDG_CONFIG_HOME no está definido" })
    return 1
  }
  if (mode === "query") return query(String(argv[1] || ""))
  if (mode === "activate") return activate(argv[1], String(argv[2] || "{}"))
  out({ ok: false, error: "uso: extensions-host.js query <texto> | activate <dir> <item-json>" })
  return 1
}

process.exitCode = main(process.argv.slice(2))
