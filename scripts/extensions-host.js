#!/usr/bin/env node

// Orquestador de extensiones. No carga código de usuario: valida manifiestos y
// lanza un runner por extensión con el modelo de permisos de Node. Sin
// --allow-net y sin --allow-child-process salvo que el manifiesto lo declare.

const fs = require("fs")
const path = require("path")
const crypto = require("crypto")
const { execFile } = require("child_process")
const { promisify } = require("util")
const Extensions = require("../core/Extensions.js")

const ROOT = path.resolve(__dirname, "..")
const RUNNER = path.join(__dirname, "extension-runner.js")
const HOME = process.env.HOME || ""
const MAX_ROWS = 64
const RUNNER_TIMEOUT = Number(process.env.LUMA_RUNNER_TIMEOUT) || 6000
const PERMISSION_FLAG = process.allowedNodeEnvironmentFlags.has("--permission")
  ? "--permission" : "--experimental-permission"
function findBwrap() {
  const candidates = process.env.LUMA_BWRAP !== undefined
    ? [process.env.LUMA_BWRAP] : ["/usr/bin/bwrap", "/usr/local/bin/bwrap"]
  for (const candidate of candidates) {
    if (!candidate) continue
    try {
      fs.accessSync(candidate, fs.constants.X_OK)
      return candidate
    } catch (error) {
      // siguiente candidato
    }
  }
  return ""
}
const BWRAP = findBwrap()
const execFileAsync = promisify(execFile)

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
  // SSH_AUTH_SOCK no se pasa: con `process` se monta $HOME y el agente quedaría
  // al alcance si XDG_RUNTIME_DIR estuviera dentro de $HOME.
  const session = ["WAYLAND_DISPLAY", "DISPLAY", "DBUS_SESSION_BUS_ADDRESS",
    "HYPRLAND_INSTANCE_SIGNATURE", "XDG_SESSION_TYPE", "XDG_CURRENT_DESKTOP",
    "XDG_SESSION_DESKTOP"]
  for (const name of session) if (process.env[name]) env[name] = process.env[name]
  return env
}

async function runRunner(mode, directory, payload, manifest) {
  if (!BWRAP) {
    // Sin namespace de red no se ejecuta nada: Node no bloquea red por sí solo.
    return { ok: false, error: "las extensiones requieren bwrap para aislar la red" }
  }
  const wantsProcess = manifest.permissions.indexOf("process") !== -1

  // Con bwrap el plugin se monta en /luma y el runner se ejecuta desde ahí.
  const insideRoot = BWRAP ? "/luma" : ROOT
  const runner = BWRAP ? "/luma/scripts/extension-runner.js" : RUNNER
  const flags = [
    PERMISSION_FLAG,
    "--max-old-space-size=128",
    "--allow-fs-read=" + path.join(insideRoot, "core"),
    "--allow-fs-read=" + runner,
    "--allow-fs-read=" + directory
  ]
  if (manifest.permissions.indexOf("files") !== -1) {
    for (const root of allowedRoots(directory)) flags.push("--allow-fs-read=" + root)
  }
  if (wantsProcess) flags.push("--allow-child-process")
  flags.push(runner, mode, directory, payload)

  let command
  if (BWRAP) {
    const wrap = [
      BWRAP, "--unshare-net", "--unshare-pid", "--die-with-parent",
      "--ro-bind", "/usr", "/usr",
      "--ro-bind", "/lib", "/lib",
      "--ro-bind", "/lib64", "/lib64",
      "--symlink", "usr/bin", "/bin",
      "--symlink", "usr/bin", "/sbin",
      "--tmpfs", "/tmp",
      "--ro-bind", ROOT, "/luma"
    ]
    if (wantsProcess) {
      // process puede ejecutar CLI, pero no escribir en HOME ni hablar con el
      // bus de sesión, el portal o ssh-agent.
      wrap.push("--ro-bind", "/etc", "/etc")
      wrap.push("--ro-bind", HOME, HOME)
    } else {
      // HOME existe para cwd, pero vacío: los symlinks a .ssh no tienen destino.
      wrap.push("--dir", HOME)
      wrap.push("--dir", path.join(HOME, ".config"))
      wrap.push("--dir", path.join(HOME, ".config", "luma"))
      wrap.push("--dir", path.join(HOME, ".config", "luma", "extensions"))
      wrap.push("--ro-bind", directory, directory)
      for (const root of allowedRoots(directory)) wrap.push("--ro-bind", root, root)
    }
    wrap.push("--proc", "/proc", "--dev", "/dev", "--", "/usr/bin/node")
    command = wrap.concat(flags)
  } else {
    command = [process.execPath].concat(flags)
  }

  const token = crypto.randomBytes(16).toString("hex")
  const marker = "\n" + token + "\n"

  function parse(stdout, stderr) {
    const output = String(stdout || "")
    const at = output.indexOf(marker)
    if (at === -1) {
      return {
        ok: false,
        error: "sin respuesta JSON" + (stderr ? ": " + String(stderr).trim() : "")
      }
    }
    // La extensión corre en el mismo proceso y conoce el token. Elegir el
    // último marker permitiría falsificar la respuesta; solo se acepta uno.
    if (output.split(marker).length !== 2) {
      return {
        ok: false,
        error: "respuesta del runner ambigua" + (stderr ? ": " + String(stderr).trim() : "")
      }
    }
    try {
      return { ok: true, value: JSON.parse(output.slice(at + marker.length)) }
    } catch (cause) {
      return { ok: false, error: "JSON inválido del runner" }
    }
  }

  try {
    const result = await execFileAsync(command[0], command.slice(1), {
      env: runnerEnv(token),
      timeout: RUNNER_TIMEOUT,
      maxBuffer: 1024 * 1024,
      encoding: "utf8"
    })
    return parse(result.stdout, result.stderr)
  } catch (cause) {
    // El runner devuelve {ok:false,error} con exit 1; execFile rechaza, pero
    // stdout sigue teniendo el JSON. Se parsea antes de caer al error genérico.
    if (cause && cause.code === 1 && !cause.killed && cause.stdout) {
      const parsed = parse(cause.stdout, cause.stderr)
      if (parsed.ok) return parsed
    }
    return {
      ok: false,
      error: String(cause.message || cause)
        + (cause.stderr ? ": " + String(cause.stderr).trim() : "")
    }
  }
}

async function mapLimit(items, limit, fn) {
  const results = new Array(items.length)
  let next = 0
  async function worker() {
    while (next < items.length) {
      const index = next++
      results[index] = await fn(items[index])
    }
  }
  const workers = []
  for (let i = 0; i < Math.min(limit, items.length); i++) workers.push(worker())
  await Promise.all(workers)
  return results
}

async function query(text) {
  const scanned = scan()
  const results = await mapLimit(scanned, 4, async extension => {
    if (extension.error)
      return { error: { id: path.basename(extension.directory), error: extension.error } }

    const result = await runRunner("query", extension.directory, text, extension.manifest)
    if (!result.ok || !result.value.ok || !Array.isArray(result.value.rows))
      return { error: { id: extension.manifest.id, error: result.ok ? (result.value.error || "respuesta sin rows") : result.error } }

    const checkedRows = Extensions.validateRows(result.value.rows)
    if (!checkedRows.ok)
      return { error: { id: extension.manifest.id, error: checkedRows.error } }

    return { extension: extension, rows: result.value.rows }
  })

  const rows = []
  const errors = []
  for (const result of results) {
    if (result.error) {
      errors.push(result.error)
      continue
    }
    for (const row of result.rows) {
      if (rows.length >= MAX_ROWS) break
      // El host no confía en el extensionDir/id del runner: los fija al
      // manifiesto escaneado para que una extensión sin process no pueda
      // apuntar a otra con process.
      rows.push({
        extensionId: result.extension.manifest.id,
        extensionDir: result.extension.directory,
        title: row.title,
        subtitle: row.subtitle || "",
        value: row.value || "",
        item: row.item || {}
      })
    }
  }
  out({ ok: true, rows: rows, errors: errors })
  return 0
}

async function activate(directory, itemJson) {
  let extension
  try {
    extension = findExtension(path.resolve(String(directory || "")))
  } catch (cause) {
    out({ ok: false, error: String(cause.message || cause) })
    return 1
  }
  const result = await runRunner("activate", extension.directory, itemJson, extension.manifest)
  if (!result.ok) {
    out({ ok: false, error: result.error })
    return 1
  }
  out(result.value)
  return result.value.ok ? 0 : 1
}

async function main(argv) {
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

main(process.argv.slice(2)).then(code => { process.exitCode = code }).catch(cause => {
  out({ ok: false, error: String(cause.message || cause) })
  process.exitCode = 1
})
