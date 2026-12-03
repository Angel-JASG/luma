#!/usr/bin/env node

// Importa un tema JSONC local a ~/.config/luma/themes/<id>. No hay red.
// Uso: node scripts/theme-import.js <ruta> [--force]

const fs = require("fs")
const os = require("os")
const path = require("path")
const { readTheme } = require("./theme-file.js")

const MAX_BYTES = 8 * 1024 * 1024
const MAX_ENTRIES = 500
const MAX_DEPTH = 32

function configHome() {
  const configured = process.env.XDG_CONFIG_HOME
  if (configured) {
    if (!path.isAbsolute(configured)) fail("XDG_CONFIG_HOME no es una ruta absoluta")
    return configured
  }
  const home = process.env.HOME || os.homedir()
  if (!path.isAbsolute(home)) fail("HOME no es una ruta absoluta")
  return path.join(home, ".config")
}

function stateHome() {
  const configured = process.env.XDG_STATE_HOME
  if (configured) {
    if (!path.isAbsolute(configured)) fail("XDG_STATE_HOME no es una ruta absoluta")
    return configured
  }
  const home = process.env.HOME || os.homedir()
  if (!path.isAbsolute(home)) fail("HOME no es una ruta absoluta")
  return path.join(home, ".local", "state")
}

function fail(message) {
  console.error("luma: " + message)
  process.exit(1)
}

function checkTree(dir, depth, state) {
  if (depth > MAX_DEPTH) throw new Error("el árbol de assets/shaders es demasiado profundo")
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    state.entries++
    if (state.entries > MAX_ENTRIES) throw new Error("el tema tiene demasiados archivos")

    const target = path.join(dir, entry.name)
    const stat = fs.lstatSync(target)
    if (stat.isSymbolicLink()) throw new Error("no se importan symlinks: " + target)
    if (stat.isDirectory()) {
      checkTree(target, depth + 1, state)
      continue
    }
    if (!stat.isFile()) throw new Error("no se importan archivos especiales: " + target)
    state.bytes += stat.size
    if (state.bytes > MAX_BYTES) throw new Error("el tema supera el límite de 8 MB")
  }
}

function main(argv) {
  let force = false
  let source = ""
  for (const arg of argv) {
    if (arg === "--force") force = true
    else if (arg.startsWith("-")) fail("opción desconocida: " + arg)
    else if (source.length === 0) source = arg
    else fail("sobra un argumento: " + arg)
  }
  if (source.length === 0) fail("uso: luma theme import <ruta> [--force]")

  const absolute = path.resolve(source)
  let stat
  try {
    stat = fs.statSync(absolute)
  } catch (error) {
    fail("no existe: " + source)
  }

  const isDir = stat.isDirectory()
  const file = isDir ? path.join(absolute, "theme.jsonc") : absolute
  const assetRoot = isDir ? absolute : path.dirname(absolute)
  if (!fs.existsSync(file)) fail("no existe: " + file)

  const result = readTheme(file, { requireDir: false })
  if (!result.ok) fail(result.error)

  const target = path.join(configHome(), "luma", "themes", result.id)
  if (path.resolve(file) === target || path.resolve(file).startsWith(target + path.sep))
    fail("el origen está dentro del destino; importa desde otra ruta")
  if (fs.existsSync(target) && !force)
    fail("ya existe " + target + "; usa --force para reemplazarlo")

  const themesDir = path.dirname(target)
  const lumaDir = path.dirname(themesDir)
  fs.mkdirSync(themesDir, { recursive: true })
  const staging = fs.mkdtempSync(path.join(lumaDir, ".tmp-" + result.id + "-"))
  let backup = ""

  try {
    fs.writeFileSync(path.join(staging, "theme.jsonc"), result.raw)

    const state = { entries: 0, bytes: 0 }
    for (const name of ["assets", "shaders"]) {
      const from = path.join(assetRoot, name)
      if (!fs.existsSync(from)) continue
      if (fs.lstatSync(from).isSymbolicLink()) throw new Error(name + " es un symlink")
      if (!fs.statSync(from).isDirectory()) throw new Error(name + " no es un directorio")
      checkTree(from, 0, state)
      fs.cpSync(from, path.join(staging, name), { recursive: true })
    }

    // Lo validado es el JSONC de origen; esto valida el árbol ya copiado,
    // incluidos shaders y assets que falten.
    const staged = readTheme(path.join(staging, "theme.jsonc"), { requireDir: false })
    if (!staged.ok) throw new Error("el tema copiado no valida: " + staged.error)

    if (fs.existsSync(target)) {
      const backupDir = path.join(stateHome(), "luma", "theme-backups")
      fs.mkdirSync(backupDir, { recursive: true })
      backup = path.join(backupDir, result.id + ".bak." + Date.now() + "-" + process.pid)
      try {
        fs.renameSync(target, backup)
      } catch (error) {
        if (error.code !== "EXDEV") throw error
        fs.cpSync(target, backup, { recursive: true })
        fs.rmSync(target, { recursive: true, force: true })
      }
      console.log("backup " + backup)
    }
    fs.renameSync(staging, target)
  } catch (error) {
    try { fs.rmSync(staging, { recursive: true, force: true }) } catch (cleanup) { /* best effort */ }
    if (backup.length > 0) {
      try { fs.renameSync(backup, target) } catch (restore) { /* queda el backup */ }
    }
    fail(String(error && error.message ? error.message : error))
  }

  console.log("ok " + result.id + " " + target)
}

main(process.argv.slice(2))
